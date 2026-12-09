-- The arithmetic unit of the FPU of DEVICES.md §11: one operation of
-- src/fpu_pkg.vhd at a time, on values of an IEEE 754 binary format with
-- G_EBITS bits of exponent and G_FBITS of fraction, binary64 in the FPU.
-- The widths are generics so that tb_fpu_unit can check every pair of
-- values of a small format against emulator/test/fpu_model.py.
--
-- THEORY OF OPERATION
-- The unit unpacks its operands into a sign, an exponent, and a
-- significand of P = G_FBITS + 1 bits whose top bit is 1, which takes a
-- cycle, and a few more for a subnormal operand, whose fraction is
-- shifted left until its top bit is 1. The special operands, NaNs,
-- infinities, and zeros, give their results at once, as the model's
-- cases do.
--
-- A finite result is formed in the accumulator ACC of N bits, N at least
-- P + 4, with the exponent E of its top bit. It need not be exact: the
-- bits that a step drops are ORed into bit 0 of ACC, the sticky bit, which
-- is far enough below the bit that the rounding looks at, the guard bit,
-- that no later shift of one bit brings it there. A shift of more than one
-- bit to the left happens only to an exact value. Then ACC is normalized,
-- shifted left until its top bit is 1, and rounded. DONE is high in the
-- cycle after the one that forms the result.
--
-- ACC is shifted by any distance in a cycle. To the right, one shifter
-- takes the distance from the register AMT, for the alignment of ADD,
-- the conversions to an integer, and a result below the smallest normal
-- exponent. To the left, a shift of one bit is taken at once. For a
-- longer one, the cycle that finds the top bits 0 leaves ACC as it is,
-- and the number of its bits of 0 above the top 1, which every cycle
-- counts, is in the register LZ for the shift in the next. So neither
-- the count nor the shift waits for the other. Only the significand of
-- a subnormal operand, which is rare, is shifted 16, 4, or 1 bit in a
-- cycle.
--
-- The rounding takes a grid: the main format, the short format, binary32
-- in the FPU, or the whole numbers. A result below the smallest normal
-- exponent of the grid is first shifted right to it, which makes it a
-- subnormal, or on the grid of the whole numbers puts the units in the
-- last place kept. Then P bits, or the short format's precision, are kept,
-- and the guard bit and the sticky bits decide the increment. With SHORT,
-- the arithmetic rounds on the grid of the short format, with its range,
-- and gives the result in the main format: the S bit of §11.3, which then
-- takes one rounding. A result that is a subnormal of the short format is
-- normalized again for the main format, which is exact.
--
-- * ADD and SUB shift the significand of the smaller operand, in ACC,
--   right by the difference of the exponents, then add it to that of the
--   larger, or subtract it.
-- * MUL multiplies the significands G_CHUNK bits of B at a time, a product
--   of P by G_CHUNK bits in each cycle, registered before it is added, so
--   that synthesis can map it to DSP blocks. Every cycle forms the product
--   of A and the low G_CHUNK bits of B, so the first one is ready when the
--   operation starts to add, and B is shifted down for the next. In the
--   FPU G_CHUNK is 27, two products for the 53 bits of binary64. Of the 2P
--   bits of the product, the top N go to ACC and the rest to the sticky
--   bit.
-- * MULERR is SCALE10's fma(A, B, -p), where p is the product rounded. If
--   the exact product is in the normal range, p drops its low P bits, and
--   the error is those bits, or their distance to the next unit if p was
--   rounded up, exact in P bits, which are then rounded. Below the normal
--   range the error is less than half the smallest subnormal, so it rounds
--   to a zero, whose sign is that of the error: the rounding of the product
--   tells it. With KEEP, it takes the product that MUL left, and does not
--   multiply again.
-- * DIV is a restoring division, P + 2 bits of the quotient, two of them
--   in each cycle, with a remainder that is not 0 in the sticky bit.
-- * SQRT takes the root of the significand, shifted left by 1 if the
--   exponent is odd, 2 bits of it for a bit of the root in each of P + 1
--   steps, two steps in each cycle, with the remainder in the sticky bit,
--   which rounds as the exact root does.
-- * A cycle of DIV or SQRT forms the results of its two steps side by
--   side, for each value of the first bit, and no step waits for the
--   one before it. So each takes an even number of steps: where P + 2 or
--   P + 1 is odd, a step more comes first, which gives a bit of 0.
-- * FMOD subtracts the significand of B from that of A, shifted, for each
--   bit of the difference of their exponents, as long division does, and
--   keeps the remainder, which is exact. Its steps are those of DIV, with
--   DIV's divisor, two in each cycle, and one alone where their number is
--   odd.
-- * INTEGRAL rounds on the grid of the whole numbers, and rounds the
--   result again, exactly, in the main format.
-- * The conversions to an integer shift the significand right until the
--   units are in bit 0, without a sticky bit, and saturate.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) START is high for one cycle, while BUSY is low. The operands, the
--    operation, the rounding mode, SHORT, K, and KEEP are taken in that
--    cycle. SHORT is high only for ADD, SUB, MUL, DIV, and SQRT, with
--    RND_EVEN.
-- b) G_EBITS >= 3, G_FBITS >= 2, and the short format is no wider than the
--    main one in either field.
-- c) KEEP is high only for MULERR, and only if the operation before it
--    was MUL of the same A and B, with no reset since.
--
-- RESET
-- Reset ends an operation. DONE stays low, and BUSY goes low.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std.all;

library work;
   use work.fpu_pkg.all;

entity fpu_unit is
   generic (
      G_EBITS  : natural := 11;
      G_FBITS  : natural := 52;
      G_SEBITS : natural := 8;
      G_SFBITS : natural := 23;
      G_CHUNK  : natural := 27
   );
   port (
      clk_i    : in  std_logic;
      rst_i    : in  std_logic;

      start_i  : in  std_logic;
      op_i     : in  t_fpu_op;
      rnd_i    : in  t_fpu_rnd;
      short_i  : in  std_logic;
      a_i      : in  std_logic_vector(G_EBITS + G_FBITS downto 0);
      b_i      : in  std_logic_vector(G_EBITS + G_FBITS downto 0);
      k_i      : in  std_logic_vector(15 downto 0);
      keep_i   : in  std_logic := '0';

      busy_o   : out std_logic;
      done_o   : out std_logic;
      result_o : out std_logic_vector(G_EBITS + G_FBITS downto 0);
      flags_o  : out std_logic_vector(2 downto 0)
   );
end entity fpu_unit;

architecture synthesis of fpu_unit is

   constant C_W    : natural := 1 + G_EBITS + G_FBITS;
   constant C_F    : natural := G_FBITS;
   constant C_P    : natural := G_FBITS + 1;
   constant C_BIAS : integer := 2 ** (G_EBITS - 1) - 1;
   constant C_EMIN : integer := 1 - C_BIAS;
   constant C_EMAX : integer := C_BIAS;

   constant C_SW    : natural := 1 + G_SEBITS + G_SFBITS;
   constant C_SP    : natural := G_SFBITS + 1;
   constant C_SBIAS : integer := 2 ** (G_SEBITS - 1) - 1;
   constant C_SEMIN : integer := 1 - C_SBIAS;
   constant C_SEMAX : integer := C_SBIAS;

   -- The width of ACC, and of the integers of OP_ITOF and the like, which
   -- are C_W bits wide.
   constant C_N   : natural := maximum(C_W, C_P + 4);
   constant C_EW  : natural := G_EBITS + 4;
   constant C_NCH : natural := (C_P + G_CHUNK - 1) / G_CHUNK;

   -- A step more for DIV, and for SQRT, where its steps are odd in number.
   -- DIV then divides by twice the divisor, which gives a bit of 0 and
   -- then the bits of the quotient, with twice the remainder. SQRT then
   -- has two bits of 0 above the radicand, whose step leaves a root and a
   -- remainder of 0. FMOD has DIV's divisor, so it doubles its dividend
   -- with it, and halves the remainder it leaves.
   constant C_DIV_PAD  : natural := (C_P + 2) mod 2;
   constant C_SQRT_PAD : natural := (C_P + 1) mod 2;

   -- The top bit of the radicand of SQRT, with those two bits.
   constant C_RAD : natural := C_P + 2 * C_SQRT_PAD;

   -- The longest step of the shift of a subnormal operand: 16 bits, or 4
   -- in a narrow unit.
   constant C_S3 : natural := 16 * boolean'pos(C_N >= 32) + 4 * boolean'pos(C_N < 32);

   -- The bits of a distance within ACC: the least with 2^C_LB >= C_N.
   function clog2(n : natural) return natural is
      variable res_v : natural;
   begin
      res_v := 0;
      while 2 ** res_v < n loop
         res_v := res_v + 1;
      end loop;
      return res_v;
   end function clog2;

   constant C_LB : natural := clog2(C_N);

   subtype t_exp is signed(C_EW - 1 downto 0);

   subtype t_acc is unsigned(C_N - 1 downto 0);

   subtype t_sig is unsigned(C_P - 1 downto 0);

   -- An operand, unpacked. M has the top bit set unless the value is a zero
   -- or a subnormal one, whose top bits are 0.
   type t_unp is record
      s    : std_logic;
      e    : t_exp;
      m    : t_sig;
      zero : std_logic;
      inf  : std_logic;
      nan  : std_logic;
      snan : std_logic;
   end record t_unp;

   -- The grid of the rounding.
   type t_grid is (GRID_MAIN, GRID_SHORT, GRID_WHOLE);

   type t_state is (
      IDLE_ST, LOAD_ST, NORMA_ST, NORMB_ST, DISPATCH_ST, ALIGN_ST, SUM_ST, MUL_ST, MUL_FIN_ST,
      DIV_ST, SQRT_ST, FMOD_ST, TOINT_ST, NORM_ST, NSHIFT_ST, DENORM_ST, ROUND_ST, DONE_ST
   );

   function bool_to_sl(b : boolean) return std_logic is
   begin
      if b then
         return '1';
      end if;
      return '0';
   end function bool_to_sl;

   -- The value a, of a format of ebits and fbits, unpacked, with its
   -- significand at the top of the P bits.
   function unpack(a     : std_logic_vector;
                   ebits : natural;
                   fbits : natural) return t_unp is
      constant C_B   : integer := 2 ** (ebits - 1) - 1;
      variable res_v : t_unp;
      variable exp_v : unsigned(ebits - 1 downto 0);
      variable frc_v : unsigned(fbits - 1 downto 0);
   begin
      exp_v      := unsigned(a(ebits + fbits - 1 downto fbits));
      frc_v      := unsigned(a(fbits - 1 downto 0));
      res_v.s    := a(ebits + fbits);
      res_v.e    := to_signed(1 - C_B, C_EW);
      res_v.m    := (others => '0');
      res_v.zero := '0';
      res_v.inf  := '0';
      res_v.nan  := '0';
      res_v.snan := '0';
      res_v.m(C_P - 2 downto C_P - 1 - fbits) := frc_v;
      if exp_v = 0 then
         if frc_v = 0 then
            res_v.zero := '1';
         end if;
      elsif exp_v = (exp_v'range => '1') then
         if frc_v = 0 then
            res_v.inf := '1';
         else
            res_v.nan  := '1';
            res_v.snan := not frc_v(fbits - 1);
         end if;
      else
         res_v.e          := to_signed(to_integer(exp_v) - C_B, C_EW);
         res_v.m(C_P - 1) := '1';
      end if;
      return res_v;
   end function unpack;

   -- The packed values of the main format.
   function pack(s     : std_logic;
                 bexp  : natural;
                 frac  : unsigned) return std_logic_vector is
      variable res_v : std_logic_vector(C_W - 1 downto 0);
   begin
      res_v(C_W - 1)                := s;
      res_v(C_W - 2 downto C_F)     := std_logic_vector(to_unsigned(bexp, G_EBITS));
      res_v(C_F - 1 downto 0)       := std_logic_vector(frac(C_F - 1 downto 0));
      return res_v;
   end function pack;

   function inf_of(s : std_logic) return std_logic_vector is
   begin
      return pack(s, 2 ** G_EBITS - 1, to_unsigned(0, C_F));
   end function inf_of;

   function zero_of(s : std_logic) return std_logic_vector is
   begin
      return pack(s, 0, to_unsigned(0, C_F));
   end function zero_of;

   -- The canonical NaN: the quiet bit only, and the sign 0.
   function qnan return std_logic_vector is
   begin
      return pack('0', 2 ** G_EBITS - 1, shift_left(to_unsigned(1, C_F), C_F - 1));
   end function qnan;

   constant C_QNAN : std_logic_vector(C_W - 1 downto 0) := qnan;

   -- The same in the short format, in the low bits.
   function short_of(s    : std_logic;
                     bexp : natural;
                     frac : unsigned) return std_logic_vector is
      variable res_v : std_logic_vector(C_W - 1 downto 0) := (others => '0');
   begin
      res_v(C_SW - 1)                   := s;
      res_v(C_SW - 2 downto G_SFBITS)   := std_logic_vector(to_unsigned(bexp, G_SEBITS));
      res_v(G_SFBITS - 1 downto 0)      := std_logic_vector(frac(G_SFBITS - 1 downto 0));
      return res_v;
   end function short_of;

   function short_qnan return std_logic_vector is
   begin
      return short_of('0', 2 ** G_SEBITS - 1, shift_left(to_unsigned(1, G_SFBITS), G_SFBITS - 1));
   end function short_qnan;

   constant C_SQNAN : std_logic_vector(C_W - 1 downto 0) := short_qnan;

   -- Whether the operation has a second operand.
   function has_b(op : t_fpu_op) return boolean is
   begin
      return op = OP_ADD or op = OP_SUB or op = OP_MUL or op = OP_MULERR or op = OP_DIV or
             op = OP_FMOD;
   end function has_b;

   -- Whether the top k bits of v are all 0.
   function top_zero(v : unsigned;
                     k : natural) return boolean is
   begin
      return v(v'high downto v'high - k + 1) = 0;
   end function top_zero;

   -- ACC's v shifted right by k bits, any k, with the bits shifted out
   -- ORed into bit 0 if jam is '1'. A mask of the low k bits finds them
   -- in v, beside the shift.
   function shr_jam(v   : unsigned;
                    k   : natural;
                    jam : std_logic) return unsigned is
      variable k_v    : unsigned(C_EW downto 0);
      variable sh_v   : natural range 0 to 2 ** C_LB - 1;
      variable in_v   : unsigned(v'length - 1 downto 0);
      variable res_v  : unsigned(v'length - 1 downto 0);
      variable mask_v : unsigned(v'length - 1 downto 0);
   begin
      in_v := v;
      k_v  := to_unsigned(k, C_EW + 1);
      sh_v := to_integer(k_v(C_LB - 1 downto 0));
      if k_v(C_EW downto C_LB) /= 0 then
         res_v  := (others => '0');
         mask_v := (others => '1');
      else
         res_v := shift_right(in_v, sh_v);
         for i in mask_v'range loop
            mask_v(i) := bool_to_sl(i < sh_v);
         end loop;
      end if;
      if jam = '1' and (in_v and mask_v) /= 0 then
         res_v(0) := '1';
      end if;
      return res_v;
   end function shr_jam;

   -- The number of bits of 0 above the top 1 of ACC's v, which is not 0,
   -- as a tree: a block of 2^l bits takes the count of its upper half,
   -- or, if that is all 0, the count of its lower half with bit l - 1
   -- set. v is padded below to 2^C_LB bits.
   function clz(v : unsigned) return unsigned is
      constant C_M    : natural := 2 ** C_LB;
      type     t_cnt is array (0 to C_M - 1) of unsigned(C_LB - 1 downto 0);
      variable pad_v  : unsigned(C_M - 1 downto 0);
      variable cnt_v  : t_cnt;
      variable zero_v : std_logic_vector(0 to C_M - 1);
   begin
      pad_v := (others => '1');
      pad_v(C_M - 1 downto C_M - v'length) := v;
      for i in 0 to C_M - 1 loop
         zero_v(i) := not pad_v(C_M - 1 - i);
         cnt_v(i)  := (others => '0');
      end loop;
      for l in 1 to C_LB loop
         for i in 0 to C_M / 2 ** l - 1 loop
            if zero_v(2 * i) = '1' then
               cnt_v(i)        := cnt_v(2 * i + 1);
               cnt_v(i)(l - 1) := '1';
            else
               cnt_v(i) := cnt_v(2 * i);
            end if;
            zero_v(i) := zero_v(2 * i) and zero_v(2 * i + 1);
         end loop;
      end loop;
      return cnt_v(0);
   end function clz;

   -- One step of a left shift that brings the top bit of v, the
   -- significand of a subnormal operand, which is not 0, to the top.
   procedure shl_step(v    : inout unsigned;
                      step : out   natural) is
   begin
      if v'length > C_S3 and top_zero(v, C_S3) then
         v    := shift_left(v, C_S3);
         step := C_S3;
      elsif v'length > 4 and top_zero(v, 4) then
         v    := shift_left(v, 4);
         step := 4;
      else
         v    := shift_left(v, 1);
         step := 1;
      end if;
   end procedure shl_step;

   -- Whether the magnitude m of an integer is out of range: above
   -- 2^k - 1, or with neg above 2^k. Each is a test of bits, and needs no
   -- comparison. A loop, as a slice above the top of m would be null.
   function over(m   : unsigned;
                 k   : natural;
                 neg : boolean) return boolean is
      variable mv : unsigned(m'length - 1 downto 0);
      variable hi : boolean;
      variable at : boolean;
      variable lo : boolean;
   begin
      mv := m;
      hi := false;
      at := false;
      lo := false;
      for i in mv'range loop
         if mv(i) = '1' then
            if i > k then
               hi := true;
            elsif i = k then
               at := true;
            else
               lo := true;
            end if;
         end if;
      end loop;
      return hi or (at and (lo or not neg));
   end function over;

   signal state_r : t_state := IDLE_ST;
   signal op_r    : t_fpu_op;
   signal rnd_r   : t_fpu_rnd;
   signal a_r     : std_logic_vector(C_W - 1 downto 0);
   signal b_r     : std_logic_vector(C_W - 1 downto 0);
   signal k_r     : signed(15 downto 0);

   -- The unpacked operands.
   signal sa_r : std_logic;
   signal ea_r : t_exp := (others => '0');
   signal ma_r : t_sig := (others => '0');
   signal sb_r : std_logic;
   signal eb_r : t_exp := (others => '0');
   signal mb_r : t_sig := (others => '0');

   -- The result being formed: its sign, the exponent of the top bit of ACC,
   -- ACC, the larger operand of ADD, and the distance of a shift of ACC
   -- to the right.
   signal s_r   : std_logic := '0';
   signal e_r   : t_exp     := (others => '0');
   signal acc_r : t_acc     := (others => '0');
   signal opb_r : t_acc;
   signal amt_r : integer range 0 to 2 ** C_EW;
   signal sub_r : std_logic;

   -- The number of bits of 0 above the top 1 of ACC, formed in every
   -- cycle for NSHIFT_ST, which comes after a cycle of NORM_ST that does
   -- not change ACC.
   signal lz_r : unsigned(C_LB - 1 downto 0);

   -- The grid and the mode of the rounding, whether the result is then
   -- MULERR's zero, and the sign of the product for it.
   signal grid_r   : t_grid;
   signal wide_r   : std_logic;
   signal mode_r   : t_fpu_rnd;
   signal zerr_r   : std_logic;
   signal prod_s_r : std_logic;

   -- The multiplier: the step, the product of A and the low chunk of B,
   -- formed in every cycle, the high part of the sum so far, and the bits
   -- below it.
   signal cnt_r : integer range 0 to 2 ** C_EW;
   signal pp_r  : unsigned(C_P + G_CHUNK - 1 downto 0);
   signal hi_r  : unsigned(C_P - 1 downto 0);
   signal lo_r  : unsigned(G_CHUNK * C_NCH - 1 downto 0);

   -- The rounding of ACC, formed in every cycle from ACC, E, the grid,
   -- and the mode, for ROUND_ST in the next: the bits kept, the guard and
   -- sticky bits, whether to add one, whether that carries out of the
   -- precision, whether the result is 0, whether its top bit is set, and
   -- whether its exponent is above the grid's largest. ROUND_ST follows
   -- NORM_ST or DENORM_ST in a cycle that changes none of them, so that
   -- only the addition and the packing are left to it.
   signal rk_r    : unsigned(C_P downto 0);
   signal rg_r    : std_logic;
   signal rs_r    : std_logic;
   signal ri_r    : std_logic;
   signal rc_r    : std_logic;
   signal rz_r    : std_logic;
   signal rn_r    : std_logic;
   signal rover_r : std_logic;

   -- The comparisons that DISPATCH_ST chooses by, formed in every cycle:
   -- whether A is at least B in magnitude, and whether its exponent is
   -- below B's, at least F, 0, below 0, and at least W. DISPATCH_ST comes
   -- after NORMA_ST or NORMB_ST in a cycle that changes neither operand,
   -- or after LOAD_ST, which forms them from the operands as it unpacks
   -- them.
   signal dge_r    : boolean;
   signal dlt_r    : boolean;
   signal dwhole_r : boolean;
   signal dzero_r  : boolean;
   signal dneg_r   : boolean;
   signal dbig_r   : boolean;

   -- The sum of the exponents of a product, and whether it, and it plus
   -- 1, are at least EMIN, formed in every cycle for MUL_FIN_ST, which
   -- comes after MUL_ST or DISPATCH_ST, which change neither exponent.
   signal esum_r  : integer range -2 ** (C_EW - 1) to 2 ** (C_EW - 1) - 1 := 0;
   signal emin0_r : boolean;
   signal emin1_r : boolean;

   -- The largest magnitudes of a conversion to an integer, positive and
   -- negative, which depend on the operation only, formed in every cycle.
   signal lim_p_r : unsigned(C_N downto 0);
   signal lim_n_r : unsigned(C_N downto 0);

   -- The divider, the root, and FMOD: the remainder, the quotient or the
   -- root, and the bits of the radicand still to take.
   signal rem_r : unsigned(C_P + 3 downto 0) := (others => '0');
   signal quo_r : unsigned(C_P + 1 downto 0);
   signal rad_r : unsigned(C_RAD downto 0);

   -- Three times the divisor of DIV and FMOD, formed in every cycle for
   -- DIV_ST and FMOD_ST, which come after DISPATCH_ST, which does not
   -- change B.
   signal div3_r : unsigned(C_P + 3 downto 0) := (others => '0');

   signal res_r   : std_logic_vector(C_W - 1 downto 0) := (others => '0');
   signal flags_r : std_logic_vector(2 downto 0)       := (others => '0');
   signal keep_r  : std_logic                          := '0';

begin

   busy_o   <= '0' when state_r = IDLE_ST else '1';
   done_o   <= '1' when state_r = DONE_ST else '0';
   result_o <= res_r;
   flags_o  <= flags_r;


   p_fsm : process (clk_i)
      variable ua_v    : t_unp;
      variable ub_v    : t_unp;
      variable ms_v    : t_sig;
      variable step_v  : natural;
      variable shr_v   : t_acc;
      variable acc_v   : t_acc;
      variable opb_v   : t_acc;
      variable sum_v   : unsigned(C_N downto 0);
      variable t_v     : unsigned(C_P + G_CHUNK downto 0);
      variable prod_v  : unsigned(2 * C_P - 1 downto 0);
      variable wide_v  : unsigned(2 * C_P + C_N - 1 downto 0);
      variable low_v   : unsigned(C_P downto 0);
      variable up_v    : std_logic;
      variable en_v    : integer;
      variable eok_v   : boolean;
      variable tr_v    : unsigned(C_P + 3 downto 0);
      variable div_v   : unsigned(C_P + 3 downto 0);
      variable rem2_v  : unsigned(C_P + 3 downto 0);
      variable ge_v    : boolean;
      variable two_v   : unsigned(C_P + 3 downto 0);
      variable qq_v    : unsigned(1 downto 0);
      variable u_v     : signed(C_P + 4 downto 0);
      variable q1_v    : signed(C_P + 4 downto 0);
      variable q2_v    : signed(C_P + 4 downto 0);
      variable q3_v    : signed(C_P + 4 downto 0);
      variable d1_v    : signed(C_P + 4 downto 0);
      variable d2_v    : signed(C_P + 4 downto 0);
      variable d3_v    : signed(C_P + 4 downto 0);
      variable prec_v  : natural;
      variable emin_v  : integer;
      variable kept_v  : unsigned(C_P downto 0);
      variable half_v  : unsigned(C_P downto 0);
      variable guard_v : std_logic;
      variable stk_v   : std_logic;
      variable inc_v   : std_logic;
      variable carry_v : std_logic;
      variable emax_v  : integer;
      variable e2_v    : integer;
      variable m_v     : unsigned(C_N - 1 downto 0);
      variable bits_v  : natural;
      variable lim_v   : unsigned(C_N downto 0);
      variable ovf_v   : boolean;
      variable int_v   : signed(C_N downto 0);
   begin
      if rising_edge(clk_i) then
         dge_r    <= ea_r > eb_r or (ea_r = eb_r and ma_r >= mb_r);
         dlt_r    <= ea_r < eb_r;
         dwhole_r <= ea_r >= C_F;
         dzero_r  <= ea_r = 0;
         dneg_r   <= ea_r < 0;
         dbig_r   <= ea_r >= C_W;
         esum_r   <= to_integer(ea_r + eb_r);
         emin0_r  <= to_integer(ea_r + eb_r) >= C_EMIN;
         emin1_r  <= to_integer(ea_r + eb_r) + 1 >= C_EMIN;

         -- ACC shifted right by AMT, formed here for ALIGN_ST, TOINT_ST,
         -- and DENORM_ST, so that they have one shifter. Only TOINT_ST
         -- drops the bits it shifts out.
         shr_v := shr_jam(acc_r, amt_r, bool_to_sl(state_r /= TOINT_ST));
         lz_r  <= clz(acc_r);

         div_v  := shift_left(resize(mb_r, C_P + 4), C_DIV_PAD);
         div3_r <= div_v + shift_left(div_v, 1);

         -- The product of A and the low chunk of B, formed here for
         -- MUL_ST, which adds it in the next cycle: DISPATCH_ST and MUL_ST
         -- shift B down by a chunk, so the product of chunk 0 is that of
         -- the cycle of DISPATCH_ST.
         pp_r <= ma_r * resize(mb_r, G_CHUNK);

         -- The two steps of a cycle of DIV_ST and FMOD_ST, formed here for
         -- both. A step gives a bit of 1 and leaves 2(R - D) if the
         -- remainder R is at least the divisor D, and else a bit of 0 and
         -- 2R. After a first bit of 0, the second is 1 if 2R >= D. After
         -- a first bit of 1, it is 1 if 2(R - D) >= D, which is
         -- 2R >= 3D. So the three comparisons and the three differences
         -- all start from registers.
         rem2_v := shift_left(rem_r, 1);
         ge_v   := rem_r >= div_v;
         if ge_v then
            if rem2_v >= div3_r then
               two_v := shift_left(rem2_v - div3_r, 1);
               qq_v  := "11";
            else
               two_v := shift_left(rem_r - div_v, 2);
               qq_v  := "10";
            end if;
         elsif rem2_v >= div_v then
            two_v := shift_left(rem2_v - div_v, 1);
            qq_v  := "01";
         else
            two_v := shift_left(rem_r, 2);
            qq_v  := "00";
         end if;

         if op_r = OP_FTOW then
            bits_v := C_W / 2;
         else
            bits_v := C_W;
         end if;
         if op_r = OP_FTOU then
            lim_p_r <= shift_left(to_unsigned(1, C_N + 1), bits_v) - 1;
            lim_n_r <= (others => '0');
         else
            lim_p_r <= shift_left(to_unsigned(1, C_N + 1), bits_v - 1) - 1;
            lim_n_r <= shift_left(to_unsigned(1, C_N + 1), bits_v - 1);
         end if;

         -- The rounding, a cycle ahead of ROUND_ST.
         if grid_r = GRID_SHORT then
            prec_v := C_SP;
            emax_v := C_SEMAX;
         else
            prec_v := C_P;
            emax_v := C_EMAX;
         end if;
         kept_v  := resize(shift_right(acc_r, C_N - prec_v), C_P + 1);
         guard_v := acc_r(C_N - prec_v - 1);
         acc_v   := shift_left(acc_r, prec_v + 1);
         stk_v   := bool_to_sl(acc_v /= 0);
         case mode_r is
            when RND_EVEN  => inc_v := guard_v and (stk_v or kept_v(0));
            when RND_TRUNC => inc_v := '0';
            when RND_FLOOR => inc_v := (guard_v or stk_v) and s_r;
            when RND_CEIL  => inc_v := (guard_v or stk_v) and not s_r;
            when RND_AWAY  => inc_v := guard_v;
         end case;
         -- Adding one carries out of the precision only from all ones,
         -- and sets the top bit, below it, only from all ones below it.
         carry_v := inc_v and bool_to_sl(kept_v = shift_left(to_unsigned(1, C_P + 1), prec_v) - 1);
         rk_r    <= kept_v;
         rg_r    <= guard_v;
         rs_r    <= stk_v;
         ri_r    <= inc_v;
         rc_r    <= carry_v;
         rz_r    <= bool_to_sl(kept_v = 0 and inc_v = '0');
         half_v  := shift_left(to_unsigned(1, C_P + 1), prec_v - 1);
         rn_r    <= carry_v or kept_v(prec_v - 1) or (inc_v and bool_to_sl(kept_v = half_v - 1));
         if carry_v = '1' then
            rover_r <= bool_to_sl(e_r >= emax_v);
         else
            rover_r <= bool_to_sl(e_r > emax_v);
         end if;

         case state_r is

            when IDLE_ST =>
               if start_i = '1' then
                  op_r    <= op_i;
                  rnd_r   <= rnd_i;
                  a_r     <= a_i;
                  b_r     <= b_i;
                  k_r     <= signed(k_i);
                  keep_r  <= keep_i;
                  flags_r <= (others => '0');
                  zerr_r  <= '0';
                  grid_r  <= GRID_MAIN;
                  wide_r  <= short_i;
                  if short_i = '1' then
                     grid_r <= GRID_SHORT;
                  end if;
                  mode_r  <= RND_EVEN;
                  state_r <= LOAD_ST;
               end if;

            -- The special operands, and the unpacked ones.
            when LOAD_ST =>
               if op_r = OP_FROMSHORT then
                  ua_v := unpack(a_r(C_SW - 1 downto 0), G_SEBITS, G_SFBITS);
               else
                  ua_v := unpack(a_r, G_EBITS, G_FBITS);
               end if;
               ub_v := unpack(b_r, G_EBITS, G_FBITS);
               if op_r = OP_SUB then
                  ub_v.s := not ub_v.s;
               end if;
               sa_r    <= ua_v.s;
               ea_r    <= ua_v.e;
               ma_r    <= ua_v.m;
               sb_r    <= ub_v.s;
               eb_r    <= ub_v.e;
               mb_r    <= ub_v.m;
               state_r <= NORMA_ST;
               if ua_v.m(C_P - 1) = '1' and (ub_v.m(C_P - 1) = '1' or not has_b(op_r)) then
                  -- No operand is subnormal, so none is shifted: the
                  -- comparisons of DISPATCH_ST from the operands here.
                  state_r  <= DISPATCH_ST;
                  dge_r    <= ua_v.e > ub_v.e or (ua_v.e = ub_v.e and ua_v.m >= ub_v.m);
                  dlt_r    <= ua_v.e < ub_v.e;
                  dwhole_r <= ua_v.e >= C_F;
                  dzero_r  <= ua_v.e = 0;
                  dneg_r   <= ua_v.e < 0;
                  dbig_r   <= ua_v.e >= C_W;
               end if;

               case op_r is

                  when OP_ADD | OP_SUB =>
                     if ua_v.nan = '1' or ub_v.nan = '1' then
                        res_r                  <= C_QNAN;
                        flags_r(C_FL_INVALID)  <= ua_v.snan or ub_v.snan;
                        state_r                <= DONE_ST;
                     elsif ua_v.inf = '1' and ub_v.inf = '1' and ua_v.s /= ub_v.s then
                        res_r                  <= C_QNAN;
                        flags_r(C_FL_INVALID)  <= '1';
                        state_r                <= DONE_ST;
                     elsif ua_v.inf = '1' then
                        res_r   <= inf_of(ua_v.s);
                        state_r <= DONE_ST;
                     elsif ub_v.inf = '1' then
                        res_r   <= inf_of(ub_v.s);
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' and ub_v.zero = '1' then
                        res_r   <= zero_of(ua_v.s and ub_v.s);
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' and wide_r = '0' then
                        res_r   <= ub_v.s & b_r(C_W - 2 downto 0);
                        state_r <= DONE_ST;
                     elsif ub_v.zero = '1' and wide_r = '0' then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' then
                        -- With SHORT, the other operand, rounded as TOSHORT
                        -- rounds it.
                        sa_r <= ub_v.s;
                        ea_r <= ub_v.e;
                        ma_r <= ub_v.m;
                        op_r <= OP_TOSHORT;
                     elsif ub_v.zero = '1' then
                        op_r <= OP_TOSHORT;
                     end if;

                  when OP_MUL | OP_MULERR =>
                     if ua_v.nan = '1' or ub_v.nan = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan or ub_v.snan;
                        state_r               <= DONE_ST;
                     elsif op_r = OP_MULERR and (ua_v.zero = '1' or ub_v.zero = '1') then
                        res_r   <= zero_of('0');
                        state_r <= DONE_ST;
                     elsif ua_v.inf = '1' or ub_v.inf = '1' then
                        if ua_v.zero = '1' or ub_v.zero = '1' then
                           res_r                 <= C_QNAN;
                           flags_r(C_FL_INVALID) <= '1';
                        else
                           res_r <= inf_of(ua_v.s xor ub_v.s);
                        end if;
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' or ub_v.zero = '1' then
                        res_r   <= zero_of(ua_v.s xor ub_v.s);
                        state_r <= DONE_ST;
                     end if;

                  when OP_DIV =>
                     if ua_v.nan = '1' or ub_v.nan = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan or ub_v.snan;
                        state_r               <= DONE_ST;
                     elsif ua_v.inf = '1' then
                        if ub_v.inf = '1' then
                           res_r                 <= C_QNAN;
                           flags_r(C_FL_INVALID) <= '1';
                        else
                           res_r <= inf_of(ua_v.s xor ub_v.s);
                        end if;
                        state_r <= DONE_ST;
                     elsif ub_v.inf = '1' then
                        res_r   <= zero_of(ua_v.s xor ub_v.s);
                        state_r <= DONE_ST;
                     elsif ub_v.zero = '1' then
                        if ua_v.zero = '1' then
                           res_r                 <= C_QNAN;
                           flags_r(C_FL_INVALID) <= '1';
                        else
                           res_r                 <= inf_of(ua_v.s xor ub_v.s);
                           flags_r(C_FL_DIVZERO) <= '1';
                        end if;
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' then
                        res_r   <= zero_of(ua_v.s xor ub_v.s);
                        state_r <= DONE_ST;
                     end if;

                  when OP_SQRT =>
                     if ua_v.nan = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan;
                        state_r               <= DONE_ST;
                     elsif ua_v.zero = '1' then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     elsif ua_v.s = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= '1';
                        state_r               <= DONE_ST;
                     elsif ua_v.inf = '1' then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     end if;

                  when OP_FMOD =>
                     if ua_v.nan = '1' or ub_v.nan = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan or ub_v.snan;
                        state_r               <= DONE_ST;
                     elsif ua_v.inf = '1' or ub_v.zero = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= '1';
                        state_r               <= DONE_ST;
                     elsif ub_v.inf = '1' or ua_v.zero = '1' then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     end if;

                  when OP_TOSHORT =>
                     if ua_v.nan = '1' then
                        res_r                 <= C_SQNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan;
                        state_r               <= DONE_ST;
                     elsif ua_v.inf = '1' then
                        res_r   <= short_of(ua_v.s, 2 ** G_SEBITS - 1, to_unsigned(0, G_SFBITS));
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' then
                        res_r   <= short_of(ua_v.s, 0, to_unsigned(0, G_SFBITS));
                        state_r <= DONE_ST;
                     end if;

                  when OP_FROMSHORT =>
                     if ua_v.nan = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan;
                        state_r               <= DONE_ST;
                     elsif ua_v.inf = '1' then
                        res_r   <= inf_of(ua_v.s);
                        state_r <= DONE_ST;
                     elsif ua_v.zero = '1' then
                        res_r   <= zero_of(ua_v.s);
                        state_r <= DONE_ST;
                     end if;

                  when OP_INTEGRAL | OP_SCALE2 | OP_GETMANT | OP_GETEXP =>
                     if ua_v.nan = '1' then
                        res_r                 <= C_QNAN;
                        flags_r(C_FL_INVALID) <= ua_v.snan;
                        state_r               <= DONE_ST;
                     elsif op_r = OP_GETEXP and ua_v.zero = '1' then
                        res_r                 <= inf_of('1');
                        flags_r(C_FL_DIVZERO) <= '1';
                        state_r               <= DONE_ST;
                     elsif op_r = OP_GETEXP and ua_v.inf = '1' then
                        res_r   <= inf_of('0');
                        state_r <= DONE_ST;
                     elsif ua_v.inf = '1' or ua_v.zero = '1' then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     end if;

                  when OP_FTOI | OP_FTOU | OP_FTOW =>
                     if ua_v.nan = '1' or ua_v.inf = '1' then
                        -- 0 for a NaN, and an infinity saturates as a large
                        -- value does, in TOINT_ST.
                        res_r                 <= (others => '0');
                        flags_r(C_FL_INVALID) <= '1';
                        if ua_v.inf = '1' then
                           -- All ones saturates, as in DISPATCH_ST for a
                           -- value out of range of every width.
                           amt_r   <= 0;
                           acc_r   <= (others => '1');
                           state_r <= TOINT_ST;
                        else
                           state_r <= DONE_ST;
                        end if;
                     elsif ua_v.zero = '1' then
                        res_r   <= (others => '0');
                        state_r <= DONE_ST;
                     end if;

                  when OP_ITOF | OP_UTOF =>
                     if unsigned(a_r) = 0 then
                        res_r   <= zero_of('0');
                        state_r <= DONE_ST;
                     else
                        -- The magnitude, which for the smallest integer is the
                        -- negation that wraps, read as unsigned.
                        acc_v := resize(unsigned(a_r), C_N);
                        s_r   <= '0';
                        if op_r = OP_ITOF and a_r(C_W - 1) = '1' then
                           acc_v := resize(unsigned(-signed(a_r)), C_N);
                           s_r   <= '1';
                        end if;
                        acc_r   <= acc_v;
                        e_r     <= to_signed(C_N - 1, C_EW);
                        state_r <= NORM_ST;
                     end if;

                  when OP_ILOGB =>
                     null;

               end case;

            -- A subnormal operand: its significand shifted left until the
            -- top bit is 1. NORMB_ST is skipped where B needs no shift.
            when NORMA_ST =>
               if ma_r(C_P - 1) = '1' or ma_r = 0 then
                  if mb_r(C_P - 1) = '1' or mb_r = 0 or not has_b(op_r) then
                     state_r <= DISPATCH_ST;
                  else
                     state_r <= NORMB_ST;
                  end if;
               else
                  ms_v := ma_r;
                  shl_step(ms_v, step_v);
                  ma_r <= ms_v;
                  ea_r <= ea_r - step_v;
               end if;

            when NORMB_ST =>
               if mb_r(C_P - 1) = '1' or mb_r = 0 or not has_b(op_r) then
                  state_r <= DISPATCH_ST;
               else
                  ms_v := mb_r;
                  shl_step(ms_v, step_v);
                  mb_r <= ms_v;
                  eb_r <= eb_r - step_v;
               end if;

            when DISPATCH_ST =>
               acc_v := (others => '0');
               acc_v(C_N - 1 downto C_N - C_P) := ma_r;
               acc_r <= acc_v;
               e_r   <= ea_r;
               s_r   <= sa_r;

               case op_r is

                  when OP_ADD | OP_SUB =>
                     -- OPB gets the operand of the larger magnitude, and
                     -- ACC the other, which ALIGN_ST shifts.
                     opb_v := (others => '0');
                     if dge_r then
                        opb_v(C_N - 1 downto C_N - C_P) := ma_r;
                        acc_v(C_N - 1 downto C_N - C_P) := mb_r;
                        amt_r <= to_integer(ea_r - eb_r);
                     else
                        opb_v(C_N - 1 downto C_N - C_P) := mb_r;
                        e_r   <= eb_r;
                        s_r   <= sb_r;
                        amt_r <= to_integer(eb_r - ea_r);
                     end if;
                     acc_r   <= acc_v;
                     opb_r   <= opb_v;
                     sub_r   <= sa_r xor sb_r;
                     state_r <= ALIGN_ST;

                  when OP_MUL | OP_MULERR =>
                     if op_r = OP_MULERR and keep_r = '1' then
                        -- HI and LO hold the product of these operands.
                        state_r <= MUL_FIN_ST;
                     else
                        cnt_r   <= 1;
                        mb_r    <= shift_right(mb_r, G_CHUNK);
                        hi_r    <= (others => '0');
                        lo_r    <= (others => '0');
                        state_r <= MUL_ST;
                     end if;

                  when OP_DIV =>
                     rem_r   <= resize(ma_r, C_P + 4);
                     quo_r   <= (others => '0');
                     cnt_r   <= C_P + 2 + C_DIV_PAD;
                     state_r <= DIV_ST;

                  when OP_SQRT =>
                     -- The radicand has two bits above the point: the
                     -- significand, shifted left by 1 if the exponent is odd.
                     if ea_r(0) = '1' then
                        rad_r <= resize(ma_r & '0', C_RAD + 1);
                     else
                        rad_r <= resize('0' & ma_r, C_RAD + 1);
                     end if;
                     rem_r   <= (others => '0');
                     quo_r   <= (others => '0');
                     e_r     <= shift_right(ea_r, 1);
                     cnt_r   <= C_P + 1 + C_SQRT_PAD;
                     mode_r  <= rnd_r;
                     state_r <= SQRT_ST;

                  when OP_FMOD =>
                     if dlt_r then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     else
                        rem_r   <= shift_left(resize(ma_r, C_P + 4), C_DIV_PAD);
                        cnt_r   <= to_integer(ea_r - eb_r);
                        state_r <= FMOD_ST;
                     end if;

                  when OP_TOSHORT =>
                     grid_r  <= GRID_SHORT;
                     state_r <= NORM_ST;

                  when OP_FROMSHORT | OP_GETMANT =>
                     if op_r = OP_GETMANT then
                        e_r <= (others => '0');
                     end if;
                     state_r <= NORM_ST;

                  when OP_SCALE2 =>
                     e_r     <= ea_r + resize(k_r, C_EW);
                     state_r <= NORM_ST;

                  when OP_INTEGRAL =>
                     if dwhole_r then
                        res_r   <= a_r;
                        state_r <= DONE_ST;
                     else
                        grid_r  <= GRID_WHOLE;
                        mode_r  <= rnd_r;
                        state_r <= NORM_ST;
                     end if;

                  when OP_GETEXP =>
                     if dzero_r then
                        res_r   <= zero_of('0');
                        state_r <= DONE_ST;
                     else
                        acc_r   <= resize(unsigned(abs(ea_r)), C_N);
                        s_r     <= ea_r(C_EW - 1);
                        e_r     <= to_signed(C_N - 1, C_EW);
                        state_r <= NORM_ST;
                     end if;

                  when OP_ILOGB =>
                     res_r   <= std_logic_vector(resize(ea_r, C_W));
                     state_r <= DONE_ST;

                  when OP_FTOI | OP_FTOU | OP_FTOW =>
                     -- The units of the integer go to bit 0 of ACC.
                     if dneg_r then
                        acc_r   <= (others => '0');
                        amt_r   <= 0;
                        state_r <= TOINT_ST;
                     elsif dbig_r then
                        -- Out of range of every width: all ones saturates.
                        amt_r                 <= 0;
                        acc_r                 <= (others => '1');
                        flags_r(C_FL_INVALID) <= '1';
                        state_r               <= TOINT_ST;
                     else
                        amt_r   <= C_N - 1 - to_integer(ea_r);
                        state_r <= TOINT_ST;
                     end if;

                  when OP_ITOF | OP_UTOF =>
                     null;

               end case;

            -- ADD: the smaller operand shifted right to the exponent of the
            -- larger.
            when ALIGN_ST =>
               acc_r   <= shr_v;
               state_r <= SUM_ST;

            when SUM_ST =>
               if sub_r = '1' then
                  acc_v := opb_r - acc_r;
                  acc_r <= acc_v;
                  if acc_v = 0 then
                     -- x - x is +0 when rounding to nearest.
                     res_r   <= zero_of('0');
                     state_r <= DONE_ST;
                  else
                     state_r <= NORM_ST;
                  end if;
               else
                  sum_v := ('0' & acc_r) + ('0' & opb_r);
                  if sum_v(C_N) = '1' then
                     acc_r    <= sum_v(C_N downto 1);
                     acc_r(0) <= sum_v(1) or sum_v(0);
                     e_r      <= e_r + 1;
                  else
                     acc_r <= sum_v(C_N - 1 downto 0);
                  end if;
                  state_r <= NORM_ST;
               end if;

            -- MUL: step i, from 1, adds the product of A and chunk i - 1 of
            -- B, from the low end, to the sum, and the product of chunk i
            -- is registered beside it.
            when MUL_ST =>
               -- The chunks of B are shifted down, rather than chosen by the
               -- step, so that the multiplier's input is a register.
               mb_r <= shift_right(mb_r, G_CHUNK);
               t_v  := ('0' & resize(hi_r, C_P + G_CHUNK)) + ('0' & pp_r);
               hi_r <= resize(shift_right(t_v, G_CHUNK), C_P);
               lo_r <= t_v(G_CHUNK - 1 downto 0) & lo_r(lo_r'high downto G_CHUNK);
               if cnt_r = C_NCH then
                  state_r <= MUL_FIN_ST;
               end if;
               cnt_r <= cnt_r + 1;

            when MUL_FIN_ST =>
               wide_v := resize(hi_r & lo_r, 2 * C_P + C_N);
               prod_v := wide_v(2 * C_P - 1 downto 0);
               s_r    <= sa_r xor sb_r;
               prod_s_r <= sa_r xor sb_r;
               -- The product normalized, with the exponent of its top bit.
               if prod_v(2 * C_P - 1) = '0' then
                  prod_v := shift_left(prod_v, 1);
                  en_v   := esum_r;
                  eok_v := emin0_r;
               else
                  en_v   := esum_r + 1;
                  eok_v := emin1_r;
               end if;
               if op_r = OP_MULERR and eok_v then
                  low_v := resize(prod_v(C_P - 1 downto 0), C_P + 1);
                  up_v  := prod_v(C_P - 1) and
                           (prod_v(C_P) or bool_to_sl(prod_v(C_P - 2 downto 0) /= 0));
                  if up_v = '1' then
                     low_v := shift_left(to_unsigned(1, C_P + 1), C_P) - low_v;
                  end if;
                  -- The error is 0 if the low bits are, which needs no
                  -- subtraction: if they round up, their top bit is 1.
                  if prod_v(C_P - 1 downto 0) = 0 then
                     res_r   <= zero_of('0');
                     state_r <= DONE_ST;
                  else
                     acc_v := (others => '0');
                     acc_v(C_N - 1 downto C_N - C_P) := low_v(C_P - 1 downto 0);
                     acc_r   <= acc_v;
                     e_r     <= to_signed(en_v - C_P, C_EW);
                     s_r     <= sa_r xor sb_r xor up_v;
                     state_r <= NORM_ST;
                  end if;
               else
                  wide_v := prod_v & to_unsigned(0, C_N);
                  acc_v  := wide_v(2 * C_P + C_N - 1 downto 2 * C_P);
                  if wide_v(2 * C_P - 1 downto 0) /= 0 then
                     acc_v(0) := '1';
                  end if;
                  acc_r   <= acc_v;
                  e_r     <= to_signed(en_v, C_EW);
                  zerr_r  <= bool_to_sl(op_r = OP_MULERR);
                  state_r <= NORM_ST;
               end if;

            -- DIV: P + 2 bits of the quotient of the significands, which is
            -- between 1/2 and 2, so that P + 1 of them are significant,
            -- two steps in a cycle, as formed above.
            when DIV_ST =>
               if cnt_r = 0 then
                  acc_v := (others => '0');
                  acc_v(C_N - 1 downto C_N - C_P - 2) := quo_r;
                  if rem_r /= 0 then
                     acc_v(0) := '1';
                  end if;
                  acc_r   <= acc_v;
                  e_r     <= ea_r - eb_r;
                  s_r     <= sa_r xor sb_r;
                  state_r <= NORM_ST;
               else
                  rem_r <= two_v;
                  quo_r <= quo_r(C_P - 1 downto 0) & qq_v;
                  cnt_r <= cnt_r - 2;
               end if;

            -- SQRT: P + 1 bits of the root, the first of them 1, as the
            -- radicand is at least 1. A step takes the next two bits of
            -- the radicand in below the remainder R, and with the root so
            -- far, Q, gives a bit of 1 and leaves that less 4Q + 1 if it
            -- is at least 4Q + 1. A cycle takes two steps. With the next
            -- four bits of the radicand below R in U, the first bit is 1
            -- if U >= 16Q + 4. After a first bit of 0, the second is 1 if
            -- U >= 8Q + 1. After a first bit of 1, the root is 2Q + 1, and
            -- the second is 1 if U - (16Q + 4) >= 8Q + 5, which is
            -- U >= 24Q + 9. So the three differences all start from
            -- registers, and their signs are the comparisons. Before the
            -- last cycle, Q has at most P - 1 bits, and R, which is at
            -- most 2Q, at most P.
            when SQRT_ST =>
               if cnt_r = 0 then
                  acc_v := (others => '0');
                  acc_v(C_N - 1 downto C_N - C_P - 1) := quo_r(C_P downto 0);
                  if rem_r /= 0 then
                     acc_v(0) := '1';
                  end if;
                  acc_r   <= acc_v;
                  state_r <= NORM_ST;
               else
                  u_v   := signed('0' & rem_r(C_P - 1 downto 0) & rad_r(C_RAD downto C_RAD - 3));
                  q1_v  := signed(resize(quo_r(C_P - 2 downto 0) & "001", C_P + 5));
                  q2_v  := signed(resize(quo_r(C_P - 2 downto 0) & "0100", C_P + 5));
                  q3_v  := signed(resize(quo_r(C_P - 2 downto 0) & "1000", C_P + 5));
                  d1_v  := u_v - q1_v;
                  d2_v  := u_v - q2_v;
                  d3_v  := u_v - q3_v - q1_v;
                  rad_r <= shift_left(rad_r, 4);
                  if d2_v(C_P + 4) = '0' then
                     if d3_v(C_P + 4) = '0' then
                        rem_r <= resize(unsigned(d3_v), C_P + 4);
                        quo_r <= quo_r(C_P - 1 downto 0) & "11";
                     else
                        rem_r <= resize(unsigned(d2_v), C_P + 4);
                        quo_r <= quo_r(C_P - 1 downto 0) & "10";
                     end if;
                  elsif d1_v(C_P + 4) = '0' then
                     rem_r <= resize(unsigned(d1_v), C_P + 4);
                     quo_r <= quo_r(C_P - 1 downto 0) & "01";
                  else
                     rem_r <= resize(unsigned(u_v), C_P + 4);
                     quo_r <= quo_r(C_P - 1 downto 0) & "00";
                  end if;
                  cnt_r <= cnt_r - 2;
               end if;

            -- FMOD: long division of the significands, which keeps only the
            -- remainder, a step for each bit of the difference of the
            -- exponents, and then a subtraction with no shift. The steps
            -- are those of DIV, two in a cycle, and the last alone where
            -- their number is odd. The divisor is DIV's too, twice B
            -- where DIV takes a step more, so the remainder is twice
            -- FMOD's there.
            when FMOD_ST =>
               if cnt_r = 0 then
                  if ge_v then
                     tr_v := rem_r - div_v;
                  else
                     tr_v := rem_r;
                  end if;
                  -- The remainder is 0 if it was the divisor or 0, which
                  -- needs no subtraction.
                  if rem_r = div_v or rem_r = 0 then
                     res_r   <= zero_of(sa_r);
                     state_r <= DONE_ST;
                  else
                     acc_v := (others => '0');
                     acc_v(C_N - 1 downto C_N - C_P) := tr_v(C_P - 1 + C_DIV_PAD downto C_DIV_PAD);
                     acc_r   <= acc_v;
                     e_r     <= eb_r;
                     state_r <= NORM_ST;
                  end if;
               elsif cnt_r = 1 then
                  if ge_v then
                     rem_r <= shift_left(rem_r - div_v, 1);
                  else
                     rem_r <= rem2_v;
                  end if;
                  cnt_r <= 0;
               else
                  rem_r <= two_v;
                  cnt_r <= cnt_r - 2;
               end if;

            -- A conversion to an integer: ACC shifted right until its units
            -- are in bit 0, then saturated.
            when TOINT_ST =>
               if amt_r /= 0 then
                  acc_r <= shr_v;
                  amt_r <= 0;
               else
                  m_v := acc_r;
                  -- The largest magnitude for the sign, and whether the
                  -- value is above it.
                  if sa_r = '1' then
                     lim_v := lim_n_r;
                  else
                     lim_v := lim_p_r;
                  end if;
                  case op_r is
                     when OP_FTOU =>
                        ovf_v := over(m_v, C_W, false) or (sa_r = '1' and m_v /= 0);
                     when OP_FTOW =>
                        ovf_v := over(m_v, C_W / 2 - 1, sa_r = '1');
                     when others =>
                        ovf_v := over(m_v, C_W - 1, sa_r = '1');
                  end case;
                  -- The value and the limit are negated apart from the
                  -- comparison, so that it only chooses between them.
                  int_v := signed('0' & m_v);
                  if sa_r = '1' then
                     int_v := -int_v;
                  end if;
                  if ovf_v then
                     int_v := signed(lim_v);
                     if sa_r = '1' then
                        int_v := -int_v;
                     end if;
                     flags_r(C_FL_INVALID) <= '1';
                  end if;
                  res_r   <= std_logic_vector(int_v(C_W - 1 downto 0));
                  state_r <= DONE_ST;
               end if;

            -- ACC is shifted left until its top bit is 1: by one bit here,
            -- and by more in NSHIFT_ST. DENORM_ST, which gets its distance
            -- here, is skipped where it has nothing to shift.
            when NORM_ST =>
               case grid_r is
                  when GRID_MAIN  => emin_v := C_EMIN;
                  when GRID_SHORT => emin_v := C_SEMIN;
                  when GRID_WHOLE => emin_v := C_F;
               end case;
               if acc_r = 0 or (acc_r(C_N - 1) = '1' and e_r >= emin_v) then
                  state_r <= ROUND_ST;
               elsif acc_r(C_N - 1) = '1' then
                  amt_r   <= emin_v - to_integer(e_r);
                  state_r <= DENORM_ST;
               elsif acc_r(C_N - 2) = '1' then
                  acc_r <= shift_left(acc_r, 1);
                  e_r   <= e_r - 1;
               else
                  state_r <= NSHIFT_ST;
               end if;

            -- LZ is the count of ACC, which NORM_ST left as it was.
            when NSHIFT_ST =>
               acc_r   <= shift_left(acc_r, to_integer(lz_r));
               e_r     <= e_r - to_integer(lz_r);
               state_r <= NORM_ST;

            -- A value below the smallest normal exponent of the grid is
            -- shifted right to it, and E is then that exponent.
            when DENORM_ST =>
               case grid_r is
                  when GRID_MAIN  => emin_v := C_EMIN;
                  when GRID_SHORT => emin_v := C_SEMIN;
                  when GRID_WHOLE => emin_v := C_F;
               end case;
               if e_r < emin_v then
                  acc_r <= shr_v;
                  e_r   <= to_signed(emin_v, C_EW);
               else
                  state_r <= ROUND_ST;
               end if;

            when ROUND_ST =>
               kept_v := rk_r;
               if ri_r = '1' then
                  kept_v := kept_v + 1;
               end if;
               e2_v   := to_integer(e_r);
               if rc_r = '1' then
                  kept_v := shift_right(kept_v, 1);
                  e2_v   := e2_v + 1;
               end if;
               state_r <= DONE_ST;

               case grid_r is

                  when GRID_WHOLE =>
                     -- The whole number, rounded again in the main format,
                     -- which is exact.
                     if rz_r = '1' then
                        res_r <= zero_of(s_r);
                     else
                        acc_v := (others => '0');
                        acc_v(C_N - 1 downto C_N - C_P) := kept_v(C_P - 1 downto 0);
                        acc_r   <= acc_v;
                        e_r     <= to_signed(e2_v, C_EW);
                        grid_r  <= GRID_MAIN;
                        mode_r  <= RND_EVEN;
                        state_r <= NORM_ST;
                     end if;

                  when GRID_MAIN =>
                     if rover_r = '1' then
                        if mode_r = RND_TRUNC then
                           res_r <= pack(s_r, 2 ** G_EBITS - 2, (C_F - 1 downto 0 => '1'));
                        else
                           res_r                  <= inf_of(s_r);
                           flags_r(C_FL_OVERFLOW) <= '1';
                        end if;
                     elsif rn_r = '1' then
                        res_r <= pack(s_r, e2_v + C_BIAS, kept_v);
                     else
                        res_r <= pack(s_r, 0, kept_v);
                     end if;
                     if zerr_r = '1' then
                        -- MULERR below the normal range: a zero with the sign
                        -- of the error, which is that of the product if it
                        -- was rounded down, or the other if up.
                        res_r <= zero_of((rg_r or rs_r) and (prod_s_r xor ri_r));
                     end if;

                  when GRID_SHORT =>
                     if rover_r = '1' then
                        res_r <= short_of(s_r, 2 ** G_SEBITS - 1, to_unsigned(0, G_SFBITS));
                        if wide_r = '1' then
                           res_r <= inf_of(s_r);
                        end if;
                        flags_r(C_FL_OVERFLOW) <= '1';
                     elsif wide_r = '0' and rn_r = '1' then
                        res_r <= short_of(s_r, e2_v + C_SBIAS, kept_v);
                     elsif wide_r = '0' then
                        res_r <= short_of(s_r, 0, kept_v);
                     elsif rn_r = '1' then
                        res_r <= pack(s_r, e2_v + C_BIAS, shift_left(kept_v, C_P - C_SP));
                     elsif rz_r = '1' then
                        res_r <= zero_of(s_r);
                     else
                        -- A subnormal of the short format, normalized again
                        -- for the main format, which is exact.
                        acc_v := (others => '0');
                        acc_v(C_N - 1 downto C_N - C_SP) := kept_v(C_SP - 1 downto 0);
                        acc_r   <= acc_v;
                        e_r     <= to_signed(e2_v, C_EW);
                        grid_r  <= GRID_MAIN;
                        state_r <= NORM_ST;
                     end if;

               end case;

            -- DONE is high in this cycle.
            when DONE_ST =>
               state_r <= IDLE_ST;

         end case;

         if rst_i = '1' then
            state_r <= IDLE_ST;
         end if;
      end if;
   end process p_fsm;

end architecture synthesis;

