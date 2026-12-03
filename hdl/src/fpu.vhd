-- The floating-point unit, FPU, of DEVICES.md §11: eight words of I/O
-- over a stack of up to 16 binary64 values, which a program pushes,
-- commands, and reads.
--
--   0  X_LO   2  X_S   4  CMD      6  REL
--   1  X_HI   3  X_W   5  STATUS   7  reads 0
--
-- THEORY OF OPERATION
-- The stack is a ring of 16 values with the index of X and the depth. A
-- push writes the slot after X, which on a full stack holds the deepest
-- value, so that the push drops it, as §11.4 asks. A missing operand reads
-- as the canonical NaN. X and Y are registers too, which each cycle sets
-- from how the stack moves in it: to the value pushed, to X or Y, or to
-- slots of the ring read at addresses from registers, so that neither
-- the port nor a command reads the ring for them (#211). Each cycle
-- writes at most one slot, and reads four, the two below Y, the copy of
-- PICK, and the slot below it, so that synthesis can map the ring to
-- distributed RAM.
--
-- A command pops its operands into registers, as §11.4 says, computes its
-- results, and pushes them, one in a cycle. NEG and ABS push their result
-- in the cycle that forms it, and so do MIN, MAX, and CMP unless an
-- operand is a NaN. The arithmetic is that of src/fpu_unit.vhd, one
-- operation at a time: a state starts an operation, and UWAIT_ST waits
-- for it and goes on to the state named in RET, or for RESULT_ST pushes
-- the unit's result itself, in the cycle it ends. The sequences of
-- DEVICES.md §11.3 are chains of such states:
-- * ROUND32 rounds through the short format and back. The S bit is the
--   unit's input SHORT, which rounds the exact result once.
-- * ISQRT is SQRT toward zero, then INTEGRAL toward zero.
-- * XMUL is MUL, then MULERR of the same operands for the error, with
--   KEEP, so that the unit takes the product it has and does not
--   multiply again.
-- * SCALE2 and SCALE10 convert X with FTOI and clamp it. SCALE10 then
--   multiplies or divides by an exact power of ten, or multiplies pairs
--   of values by Dekker's steps, with MULERR for the error of a product.
-- * DIGITS takes the binary exponent with ILOGB, and from it the decimal
--   exponent e = ceil((E + 1) log10 2), which a 32-bit constant gives
--   exactly for every binary64 value. That e is the largest that can give
--   n digits, so a loop of SCALE10, a rounding to D, and a comparison with
--   10^(n-1), lowering e until there are n digits, ends with the largest
--   e for which D >= 10^(n-1). Where D is then exactly 10^(n-1), the
--   digits may have rounded up to it, so the loop tries the e below once:
--   if its D is below 10^n, that e and D are the model's, the smallest e
--   for which D < 10^n; if not, 10^(n-1) and the e above are. D rounds
--   once: SCALE10 leaves its pair, (h, l), unsummed, or for a count of at
--   most 22, the product or quotient h and l with the sign of its error,
--   from MULERR. D is NEAREST of h, and one more toward l where h is
--   halfway between two whole numbers. The digits go to BCD by shifting
--   and adding 3 to each digit of 5 or more, then left to the top.
-- * FROMBCD multiplies by 10 and adds a digit, 16 times, then UTOF.
-- * The word operators convert their operands with FTOW, compute in 32
--   bits, IDIV and MOD with a restoring divider of the magnitudes, and
--   convert back with ITOF.
--
-- The functions of §11.3 run on a microcode engine: the steps of each,
-- from src/fpu_seq_pkg.vhd, in a ROM with a ROM of their constants. A
-- function starts as a command does, and on operands that are not NaNs
-- pushes them again and runs its steps from STEP_ST, which reads the
-- step that the ROM gave for pc_r. A step that is a command runs the
-- states of a command, which go back to STEP_ST at the end in place of
-- IDLE_ST. A step with bit 13 set is a command that the unit computes
-- from its operands as they are, two of them if bit 12 is set: ADD, SUB,
-- MUL, DIV, XMUL, SQRT, TRUNC, NEAREST, ITOF, GETEXP, and GETMANT.
-- STEP_ST pops them and starts the unit itself, without CMD_ST and
-- ARITH_ST. emulator/test/fpu_seq.py sets the two bits, so that the pop
-- does not wait for a decode of the command. K pushes its constant from
-- the second ROM a cycle later, KX pops X and pushes the entry of a
-- table in that ROM that the low 6 bits of X give, two cycles later, PUT
-- pops X and writes it n below the new top, JZ pops X and jumps if it is
-- zero, JMP jumps, and POLE notes that an infinite result is a pole. The
-- ROM reads ahead: in STEP_ST, pc_r is the address after the step's, so
-- that the next step comes in the next cycle. PUT, POLE, and a JZ that
-- does not jump take one cycle. A jump waits a cycle in FETCH_ST for the
-- ROM, and a command, K, or KX holds pc_r until it ends, and then steps
-- it. END sets the flags of the function, those from before it and a
-- stack fault of its steps, as the emulator's src/fpu.zig does.
--
-- The class of X, REL, and the views X_LO and X_HI are logic on the
-- registers of X and Y, read at once. X_S and X_W are operations of the unit: a read of them
-- waits for it.
--
-- The port is a pipelined Wishbone slave, as src/mpu.vhd is. It takes
-- each request into a register as it comes, so that no logic of the FPU
-- follows the system's address decode, and serves it in the next cycle,
-- with its ACK in the cycle after: two cycles after it was accepted. A
-- request is served only while no command runs, but a read of CMD, which
-- is served at once unless a read of X_S or X_W waits for the unit before
-- it. A request that is not served waits in a second register, with
-- STALL high, so that one more can be taken behind it but no other, and
-- is served first when the command ends. So the requests are served, and
-- acknowledged, in order. A command runs after its write is served. A
-- read of X_S or X_W is acknowledged when the unit ends. A write of X_S
-- or X_W is acknowledged at once, and its push, an operation of the
-- unit, runs as a command does.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) The master holds STB and the request while STALL is high.
-- b) STB is high only for requests to the FPU: the bus decoder decodes the
--    address. The FPU is at 0xFFFFFF88-0xFFFFFF8F, so the offset is
--    address bits 2..0.
--
-- FORMAL
-- With G_FORMAL, a free stand-in replaces the arithmetic unit: it ends an
-- operation in any cycle after its start, with any result and any flags,
-- and free values replace the ROMs of the functions, so that
-- formal/formal_fpu.vhd proves the bus for every command and any step. With
-- G_STACK too, the master writes only the commands of the stack and
-- neither X_S nor X_W, and the assertions below say that the stack is
-- that of a model of §11.4. The model shifts its values, X first. It
-- keeps the requests it sees accepted in a queue, and applies the oldest
-- when the FPU serves it in IDLE_ST. So it is ahead only while requests
-- wait. It must match whenever no command runs: the depth, the flags, and
-- each value. The invariants that make that inductive say that the
-- model's queue holds the FPU's two registers, in order, that the ACKs
-- owed are those of the requests held, of the one acknowledged, and of a
-- read that waits for the unit, and which states a command of the stack
-- passes through.
--
-- RESET
-- Reset empties the stack, clears the flags, and ends a command.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std.all;

library work;
   use work.fpu_pkg.all;
   use work.fpu_seq_pkg.all;

entity fpu is
   generic (
      G_FORMAL : boolean := false;
      G_STACK  : boolean := false
   );
   port (
      clk_i      : in  std_logic;
      rst_i      : in  std_logic;

      wb_cyc_i   : in  std_logic;
      wb_stb_i   : in  std_logic;
      wb_stall_o : out std_logic;
      wb_ack_o   : out std_logic := '0';
      wb_we_i    : in  std_logic;
      wb_addr_i  : in  std_logic_vector(2 downto 0);
      wb_data_i  : in  std_logic_vector(31 downto 0);
      wb_data_o  : out std_logic_vector(31 downto 0) := (others => '0')
   );
end entity fpu;

architecture synthesis of fpu is

   subtype t_word64 is std_logic_vector(63 downto 0);

   type t_words64 is array (natural range <>) of t_word64;

   constant C_QNAN : t_word64 := X"7FF8000000000000";
   constant C_ONE  : t_word64 := X"3FF0000000000000";
   constant C_MONE : t_word64 := X"BFF0000000000000";

   -- The flags, bits 11..8 of STATUS.
   constant C_INVALID  : natural := 0;
   constant C_DIVZERO  : natural := 1;
   constant C_OVERFLOW : natural := 2;
   constant C_STACK    : natural := 3;

   -- ceil(log10 2 * 2^32): ceil((E + 1) * C_LOG10_2 / 2^32) is the smallest
   -- e with 10^e >= 2^(E + 1), for every E from -1074 to 1023.
   constant C_LOG10_2 : signed(31 downto 0) := to_signed(1292913987, 32);
   constant C_CEIL    : signed(47 downto 0) := shift_left(to_signed(1, 48), 32) - 1;

   -- CONST n, the binary64 value nearest each number of §11.3.
   constant C_CONSTS : t_words64(0 to 15) := (
      X"0000000000000000", -- 0
      X"3FF0000000000000", -- 1
      X"4024000000000000", -- 10
      X"400921FB54442D18", -- pi
      X"4005BF0A8B145769", -- e
      X"3FE62E42FEFA39EF", -- ln 2
      X"40026BB1BBB55516", -- ln 10
      X"3FD34413509F79FF", -- log10 2
      X"3FD45F306DC9C883", -- 1/pi
      X"3FB999999999999A", -- 1/10
      X"3FF921FB54442D18", -- pi/2
      X"401921FB54442D18", -- 2 pi
      X"3FF71547652B82FE", -- log2 e
      X"3FDBCB7B1526E50E", -- log10 e
      X"400A934F0979A371", -- log2 10
      X"3FF6A09E667F3BCD"  -- sqrt 2
   );

   -- 10^k for k from 0 to 22, each exact.
   constant C_TENS : t_words64(0 to 22) := (
      X"3FF0000000000000", -- 10^0
      X"4024000000000000", -- 10^1
      X"4059000000000000", -- 10^2
      X"408F400000000000", -- 10^3
      X"40C3880000000000", -- 10^4
      X"40F86A0000000000", -- 10^5
      X"412E848000000000", -- 10^6
      X"416312D000000000", -- 10^7
      X"4197D78400000000", -- 10^8
      X"41CDCD6500000000", -- 10^9
      X"4202A05F20000000", -- 10^10
      X"42374876E8000000", -- 10^11
      X"426D1A94A2000000", -- 10^12
      X"42A2309CE5400000", -- 10^13
      X"42D6BCC41E900000", -- 10^14
      X"430C6BF526340000", -- 10^15
      X"4341C37937E08000", -- 10^16
      X"4376345785D8A000", -- 10^17
      X"43ABC16D674EC800", -- 10^18
      X"43E158E460913D00", -- 10^19
      X"4415AF1D78B58C40", -- 10^20
      X"444B1AE4D6E2EF50", -- 10^21
      X"4480F0CF064DD592"  -- 10^22
   );

   -- The high parts of 10^(2^i), i from 0 to 8.
   constant C_TEN_HI : t_words64(0 to 8) := (
      X"4024000000000000", -- i = 0
      X"4059000000000000", -- i = 1
      X"40C3880000000000", -- i = 2
      X"4197D78400000000", -- i = 3
      X"4341C37937E08000", -- i = 4
      X"4693B8B5B5056E17", -- i = 5
      X"4D384F03E93FF9F5", -- i = 6
      X"5A827748F9301D32", -- i = 7
      X"75154FDD7F73BF3C"  -- i = 8
   );

   -- The high parts of 10^(-2^i), i from 0 to 8.
   constant C_TENTH_HI : t_words64(0 to 8) := (
      X"3FB999999999999A", -- i = 0
      X"3F847AE147AE147B", -- i = 1
      X"3F1A36E2EB1C432D", -- i = 2
      X"3E45798EE2308C3A", -- i = 3
      X"3C9CD2B297D889BC", -- i = 4
      X"3949F623D5A8A733", -- i = 5
      X"32A50FFD44F4A73D", -- i = 6
      X"255BBA08CF8C979D", -- i = 7
      X"0AC8062864AC6F43"  -- i = 8
   );

   -- The low parts of 10^(2^i), i from 0 to 8.
   constant C_TEN_LO : t_words64(0 to 8) := (
      X"0000000000000000", -- i = 0
      X"0000000000000000", -- i = 1
      X"0000000000000000", -- i = 2
      X"0000000000000000", -- i = 3
      X"0000000000000000", -- i = 4
      X"C333107F00000000", -- i = 5
      X"C9C2AC340948E389", -- i = 6
      X"D72901CC86649E4A", -- i = 7
      X"F1A7222446FE4670"  -- i = 8
   );

   -- The low parts of 10^(-2^i), i from 0 to 8.
   constant C_TENTH_LO : t_words64(0 to 8) := (
      X"BC5999999999999A", -- i = 0
      X"BC0EB851EB851EB8", -- i = 1
      X"BBB6A161E4F765FE", -- i = 2
      X"BAD03023DF2D4C94", -- i = 3
      X"3925B4C2EBE68799", -- i = 4
      X"B5EA2CC10F3892D4", -- i = 5
      X"2F3A53F2398D747B", -- i = 6
      X"A1FAFA9C1A60497D", -- i = 7
      X"07539FA911155FF0"  -- i = 8
   );

   type t_state is (
      IDLE_ST, UWAIT_ST, VIEW_ST, WPUSH_ST, CMD_ST, PUSH_ST, ARITH_ST, ARITH2_ST, RESULT_ST,
      LONG_ST, ISQRT_ST, SCALE_ST, SCALE2_ST, SCALE10_ST, S10_ST, S10_SMALL_ST, S10_LOOP_ST,
      MP1_ST, MP2_ST, MP3_ST, MP4_ST, MP5_ST, MP6_ST, MP7_ST, MP8_ST, MP9_ST, MP10_ST,
      XMUL_ST, XMUL2_ST,
      S10_FIN_ST, DIGITS_ST, DLOG_ST, DMUL_ST, DEXP_ST, DLOOP_ST, DQP_ST, DQE_ST, DQR_ST, DERR_ST,
      DSCALE_ST, DFRAC_ST, DHALF_ST, DNEAR_ST, DINT_ST,
      BCD_ST, ALIGN_ST, DPUSH_ST, FROMBCD_ST, UTOF_ST, WORD_ST, WORDY_ST, WORDX_ST, IDIV_ST,
      WORD_END_ST, STEP_ST, FETCH_ST, K_ST, KX_ST
   );

   -- The stack.
   signal ram_r   : t_words64(0 to 15);
   signal top_r   : unsigned(3 downto 0)       := (others => '0');
   signal depth_r : natural range 0 to 16      := 0;
   signal flags_r : std_logic_vector(3 downto 0) := (others => '0');

   -- X and Y in registers, which follow every change of the stack, so
   -- that the reads of the port start from a register (#211), and the
   -- copy of PICK; each the canonical NaN for a value that is not there.
   signal xs_r : t_word64 := C_QNAN;
   signal ys_r : t_word64 := C_QNAN;
   signal pick : t_word64;

   -- The port: the request taken in the cycle before, the request that
   -- waits, which is STALL, the head of the two, whether it is served,
   -- and whether a read of X_S or X_W waits for the unit. Each request
   -- carries whether its data is a binary32 value that X_S takes
   -- directly, found as it is taken (#211).
   signal accept      : std_logic;
   signal in_r        : std_logic := '0';
   signal in_we_r     : std_logic;
   signal in_addr_r   : std_logic_vector(2 downto 0);
   signal in_data_r   : std_logic_vector(31 downto 0);
   signal in_sd_r     : boolean;
   signal pend_r      : std_logic := '0';
   signal pend_we_r   : std_logic;
   signal pend_addr_r : std_logic_vector(2 downto 0);
   signal pend_data_r : std_logic_vector(31 downto 0);
   signal pend_sd_r   : boolean;
   signal head_v      : std_logic;
   signal head_we     : std_logic;
   signal head_addr   : std_logic_vector(2 downto 0);
   signal head_data   : std_logic_vector(31 downto 0);
   signal head_sd     : boolean;
   signal go          : std_logic;
   signal view_r      : std_logic := '0';

   signal state_r : t_state := IDLE_ST;
   signal ret_r   : t_state := IDLE_ST;
   -- Where a command goes when it ends: STEP_ST in a function.
   signal cmd_end : t_state;

   -- The functions: the address of the step, the step a cycle after it,
   -- and the constant of that step a cycle after that; whether a function
   -- runs, the flags from before it, whether its operands are finite, and
   -- whether POLE ran. fn_r and fn2_r say, from CMD_ST on, whether the
   -- command is a function, and one of two operands, so that ARITH2_ST
   -- does not decode num_r on its way to the stack, and base_r the
   -- address of its first step, so that the decode is not on the way to
   -- pc_r either (#194).
   signal pc_r   : natural range 0 to C_SEQ_STEPS'length := 0;
   signal base_r : natural range 0 to C_SEQ_STEPS'length - 1 := 0;
   signal fn_r   : boolean;
   signal fn2_r  : boolean;
   signal step_r : std_logic_vector(19 downto 0);
   signal kval_r : t_word64;
   -- The address of KX's entry: its table's first, which is a multiple
   -- of 64, ORed with the low 6 bits of X. The ROM reads ahead, so in
   -- KX_ST step_r is the next step, and the ROM of constants takes kx_r
   -- while kxon_r is set.
   signal kx_r   : std_logic_vector(C_SEQ_KBITS - 1 downto 0);
   signal kxon_r : std_logic := '0';
   -- The address of the constant that the ROM reads: one address, so
   -- that synthesis keeps one ROM of the constants, and step_r the
   -- output register of the ROM of the steps.
   signal kaddr : std_logic_vector(C_SEQ_KBITS - 1 downto 0);

   -- The table of constants is a block RAM, as step_r, which addresses
   -- it, comes from one: in LUTs, the decode of step_r's fan-out takes
   -- most of the cycle.
   attribute rom_style : string;
   attribute rom_style of kval_r : signal is "block";
   signal seq_r    : std_logic := '0';
   signal fsave_r  : std_logic_vector(3 downto 0);
   signal finite_r : boolean;
   signal pole_r   : std_logic;

   -- The command, its operands, and its results.
   signal num_r    : std_logic_vector(7 downto 0);
   signal n_r      : natural range 0 to 255;
   signal sbit_r   : std_logic;
   signal x_r      : t_word64 := (others => '0');
   signal y_r      : t_word64 := (others => '0');
   signal res_r    : t_word64;
   signal res2_r   : t_word64;
   signal npush_r  : natural range 0 to 2;
   signal cflags_r : std_logic_vector(2 downto 0);
   signal noovf_r  : std_logic;

   -- The arithmetic unit.
   signal u_start  : std_logic := '0';
   signal u_op     : t_fpu_op;
   signal u_rnd    : t_fpu_rnd;
   signal u_short  : std_logic;
   signal u_a      : t_word64;
   signal u_b      : t_word64;
   signal u_k      : std_logic_vector(15 downto 0);
   signal u_keep   : std_logic := '0';
   signal u_busy   : std_logic;
   signal u_done   : std_logic;
   signal u_result : t_word64;
   signal u_flags  : std_logic_vector(2 downto 0);

   -- SCALE10: Y, the count and its sign, the bit of the count, the pair
   -- r, the pair of the table, the steps of Dekker's product, and the
   -- state to go on with.
   signal s10_y_r   : t_word64;
   signal s10_neg_r : std_logic;
   signal s10_k_r   : unsigned(9 downto 0);
   signal s10_i_r   : natural range 0 to 11;
   signal s10_res_r : t_word64;
   signal s10_ret_r : t_state := SCALE10_ST;
   signal rh_r      : t_word64;
   signal rl_r      : t_word64;
   signal bh_r      : t_word64;
   signal bl_r      : t_word64;
   signal p_r       : t_word64;
   signal e_r       : t_word64;
   signal h_r       : t_word64;

   -- The tests of x_r and y_r, registered in every cycle for ARITH2_ST
   -- and DIGITS_ST: their comparison, whether each is a NaN, a signaling
   -- NaN, zero, or infinite, whether X is whole or infinite, whether Y is
   -- infinite or zero, whether each fits a word, and whether X is 16 BCD
   -- digits.
   signal p_cmp_r   : integer range -1 to 2;
   signal p_xnan_r  : boolean;
   signal p_xsnan_r : boolean;
   signal p_xzero_r : boolean;
   signal p_xinf_r  : boolean;
   signal p_xwi_r   : boolean;
   signal p_ynan_r  : boolean;
   signal p_ysnan_r : boolean;
   signal p_yinf_r  : boolean;
   signal p_yiz_r   : boolean;
   signal p_xfits_r : boolean;
   signal p_yfits_r : boolean;
   signal p_bcd_r   : boolean;

   -- DIGITS: n, e, |X|, and the conversion to BCD. n - 1 and 10^(n-1)
   -- are registers, set when DIGITS starts, and so is the comparison of
   -- the unit's result with 10^(n-1), a cycle after the result, so that
   -- none of them is logic in the state that uses it.
   signal dexp_r : signed(15 downto 0);
   signal elog_r : signed(15 downto 0);
   signal prod_r : signed(47 downto 0);
   signal nm1_r  : integer range -1 to 254;
   signal tens_r : t_word64 := (others => '0');
   signal ge_r   : std_logic;
   -- 10^n, whether the unit's result is 10^(n-1), and whether it is
   -- below 10^n, a cycle after it as ge_r, and whether the loop tries
   -- the e below one whose D is 10^(n-1).
   signal tenn_r : t_word64 := (others => '0');
   signal eq_r   : std_logic;
   signal lt_r   : std_logic;
   signal dtry_r : boolean;
   -- D rounds once from SCALE10's pair (rh, rl): the high part rounded,
   -- and whether the high part is that plus 1/2 with a low part above 0,
   -- or minus 1/2 with one below, which moves D by one toward it, a cycle
   -- after the difference as ge_r.
   signal dint_r  : t_word64;
   signal hup_r   : boolean;
   signal hdown_r : boolean;
   -- Whether the unit's result is infinite, a NaN, or a zero, a cycle
   -- after it, for the states that UWAIT_ST goes on to.
   signal uinf_r  : boolean;
   signal unan_r  : boolean;
   signal uzero_r : boolean;
   signal ax_r    : t_word64;
   signal bin_r   : unsigned(63 downto 0);
   signal bcd_r   : unsigned(63 downto 0);
   signal cnt_r   : natural range 0 to 63;

   -- The word operators, and FROMBCD's sum.
   signal wy_r  : signed(31 downto 0);
   signal wx_r  : signed(31 downto 0);
   signal dq_r  : unsigned(31 downto 0);
   signal dr_r  : unsigned(32 downto 0);
   signal sum_r : unsigned(63 downto 0);

   function bool_to_int(b : boolean) return natural is
   begin
      if b then
         return 1;
      end if;
      return 0;
   end function bool_to_int;

   function bool_to_sl(b : boolean) return std_logic is
   begin
      if b then
         return '1';
      end if;
      return '0';
   end function bool_to_sl;

   function f_exp(v : t_word64) return unsigned is
   begin
      return unsigned(v(62 downto 52));
   end function f_exp;

   function f_nan(v : t_word64) return boolean is
   begin
      return f_exp(v) = 2047 and unsigned(v(51 downto 0)) /= 0;
   end function f_nan;

   function f_snan(v : t_word64) return boolean is
   begin
      return f_nan(v) and v(51) = '0';
   end function f_snan;

   function f_inf(v : t_word64) return boolean is
   begin
      return f_exp(v) = 2047 and unsigned(v(51 downto 0)) = 0;
   end function f_inf;

   function f_zero(v : t_word64) return boolean is
   begin
      return unsigned(v(62 downto 0)) = 0;
   end function f_zero;

   -- Whether a binary32 value w is a binary64 value by moving its bits:
   -- a normal value, an infinity, or a zero. A NaN and a subnormal value
   -- go through the unit.
   function short_direct(w : std_logic_vector(31 downto 0)) return boolean is
   begin
      return (w(30 downto 23) /= X"00" and w(30 downto 23) /= X"FF") or
             unsigned(w(30 downto 0)) = 0 or
             (w(30 downto 23) = X"FF" and unsigned(w(22 downto 0)) = 0);
   end function short_direct;

   -- That binary64 value.
   function widen(w : std_logic_vector(31 downto 0)) return t_word64 is
   begin
      if unsigned(w(30 downto 0)) = 0 then
         return w(31) & (62 downto 0 => '0');
      elsif w(30 downto 23) = X"FF" then
         return w(31) & "11111111111" & (51 downto 0 => '0');
      end if;
      return w(31) & std_logic_vector(resize(unsigned(w(30 downto 23)), 11) + 896) &
             w(22 downto 0) & (28 downto 0 => '0');
   end function widen;

   -- Whether a binary64 value v is a binary32 value by moving its bits, the
   -- other way.
   function long_direct(v : t_word64) return boolean is
   begin
      return unsigned(v(62 downto 0)) = 0 or
             (f_exp(v) = 2047 and unsigned(v(51 downto 0)) = 0) or
             (f_exp(v) >= 897 and f_exp(v) <= 1150 and unsigned(v(28 downto 0)) = 0);
   end function long_direct;

   -- That binary32 value.
   function narrow(v : t_word64) return std_logic_vector is
   begin
      if unsigned(v(62 downto 0)) = 0 then
         return v(63) & (30 downto 0 => '0');
      elsif f_exp(v) = 2047 then
         return v(63) & X"FF" & (22 downto 0 => '0');
      end if;
      return v(63) & std_logic_vector(resize(f_exp(v) - 896, 8)) & v(51 downto 29);
   end function narrow;

   -- Y compared with X: -1, 0, or 1, and 2 if either is a NaN. -0 = +0.
   function f_cmp(y : t_word64;
                  x : t_word64) return integer is
      variable my_v : unsigned(62 downto 0);
      variable mx_v : unsigned(62 downto 0);
   begin
      if f_nan(y) or f_nan(x) then
         return 2;
      end if;
      my_v := unsigned(y(62 downto 0));
      mx_v := unsigned(x(62 downto 0));
      if my_v = 0 and mx_v = 0 then
         return 0;
      end if;
      if y(63) /= x(63) then
         if y(63) = '1' then
            return -1;
         end if;
         return 1;
      end if;
      if my_v = mx_v then
         return 0;
      end if;
      if (my_v < mx_v) = (y(63) = '0') then
         return -1;
      end if;
      return 1;
   end function f_cmp;

   -- Whether a finite v is whole: no bit of its fraction is below the
   -- point, where bit i is below it if i + E - 1023 < 52 for the exponent
   -- field E. Each bit is a compare of E with a constant, rather than a
   -- count of trailing zeros.
   function f_whole(v : t_word64) return boolean is
      variable ex_v   : natural range 0 to 2047;
      variable frac_v : boolean;
   begin
      ex_v := to_integer(f_exp(v));
      if ex_v = 2047 then
         return false;
      end if;
      if f_zero(v) then
         return true;
      end if;
      if ex_v < 1023 then
         return false;
      end if;
      frac_v := false;
      for i in 0 to 51 loop
         frac_v := frac_v or (v(i) = '1' and ex_v < 1075 - i);
      end loop;
      return not frac_v;
   end function f_whole;

   -- Whether v, rounded toward zero, is a signed 32-bit integer.
   function f_fits(v : t_word64) return boolean is
      variable e_v : integer;
   begin
      if f_exp(v) = 2047 then
         return false;
      end if;
      e_v := to_integer(f_exp(v)) - 1023;
      if e_v < 31 then
         return true;
      end if;
      -- Only values from -2^31 down to above -2^31 - 1 have e = 31 and fit.
      return e_v = 31 and v(63) = '1' and unsigned(v(51 downto 21)) = 0;
   end function f_fits;

   -- The class of v, bits 21..16 of STATUS.
   function f_class(v : t_word64) return std_logic_vector is
      variable c_v : std_logic_vector(5 downto 0);
   begin
      c_v(0) := v(63);
      c_v(1) := bool_to_sl(f_zero(v));
      c_v(2) := bool_to_sl(f_inf(v));
      c_v(3) := bool_to_sl(f_nan(v));
      c_v(4) := bool_to_sl(f_whole(v));
      c_v(5) := bool_to_sl(f_fits(v));
      return c_v;
   end function f_class;

   -- The magnitude of a count of SCALE10, at most 1023.
   function magnitude(k : integer) return unsigned is
   begin
      if k < 0 then
         return to_unsigned(-k, 10);
      end if;
      return to_unsigned(k, 10);
   end function magnitude;

   -- The commands of §11.3: whether a number is one, the values it pops,
   -- the bits of n it uses, and whether S applies.
   type t_info is record
      valid : boolean;
      pops  : natural range 0 to 2;
      nmask : std_logic_vector(7 downto 0);
      s_ok  : boolean;
   end record t_info;

   function info(num : std_logic_vector(7 downto 0)) return t_info is
   begin
      case num is
         when X"00" | X"02" | X"05" =>
            return (true, 0, X"00", false);
         when X"01" =>
            return (true, 0, X"01", false);
         when X"03" | X"06" | X"30" =>
            return (true, 0, X"FF", false);
         when X"10" | X"11" | X"12" | X"13" =>
            return (true, 2, X"00", true);
         when X"14" =>
            return (true, 1, X"00", true);
         when X"04" | X"17" | X"18" | X"1D" | X"1E" | X"38" | X"39" |
              X"60" | X"61" | X"62" | X"64" | X"65" | X"66" | X"67" =>
            return (true, 2, X"00", false);
         when X"1C" =>
            return (true, 2, X"07", false);
         when X"3A" =>
            return (true, 1, X"FF", false);
         when X"15" | X"16" | X"19" | X"1A" | X"1B" | X"1F" | X"20" | X"21" | X"22" | X"23" | X"24" |
              X"28" | X"29" | X"2A" | X"2B" | X"3B" | X"3C" | X"3D" | X"63" =>
            return (true, 1, X"00", false);
         when others =>
            -- A function, or a number that is not defined.
            return (seq_pops(num) /= 0, seq_pops(num), X"00", false);
      end case;
   end function info;

begin

   accept     <= wb_cyc_i and wb_stb_i and not pend_r;
   wb_stall_o <= pend_r;

   head_v    <= in_r or pend_r;
   head_we   <= pend_we_r when pend_r = '1' else in_we_r;
   head_addr <= pend_addr_r when pend_r = '1' else in_addr_r;
   head_data <= pend_data_r when pend_r = '1' else in_data_r;
   head_sd   <= pend_sd_r when pend_r = '1' else in_sd_r;
   go        <= head_v when state_r = IDLE_ST or
                            (head_we = '0' and head_addr = "100" and view_r = '0') else
                '0';

   pick <= ram_r(to_integer(top_r - n_r mod 16)) when n_r < depth_r else C_QNAN;

   cmd_end <= STEP_ST when seq_r = '1' else IDLE_ST;


   gen_unit : if not G_FORMAL generate

      i_fpu_unit : entity work.fpu_unit
         port map (
            clk_i    => clk_i,
            rst_i    => rst_i,
            start_i  => u_start,
            op_i     => u_op,
            rnd_i    => u_rnd,
            short_i  => u_short,
            a_i      => u_a,
            b_i      => u_b,
            k_i      => u_k,
            keep_i   => u_keep,
            busy_o   => u_busy,
            done_o   => u_done,
            result_o => u_result,
            flags_o  => u_flags
         ); -- i_fpu_unit

      kaddr <= kx_r when kxon_r = '1' else
               step_r(C_SEQ_KBITS - 1 downto 0);

      -- The ROMs of the functions, read in every cycle.
      p_rom : process (clk_i)
      begin
         if rising_edge(clk_i) then
            -- pc_r is one past the last step when that step, END, runs.
            if pc_r < C_SEQ_STEPS'length then
               step_r <= C_SEQ_STEPS(pc_r);
            end if;
            kval_r <= C_SEQ_CONSTS(to_integer(unsigned(kaddr)));
         end if;
      end process p_rom;

   end generate gen_unit;

   gen_formal : if G_FORMAL generate
      signal f_busy   : std_logic := '0';
      signal f_end    : std_logic;
      signal f_result : t_word64;
      signal f_flags  : std_logic_vector(2 downto 0);
      signal f_step   : std_logic_vector(19 downto 0);
      signal f_kval   : t_word64;

      attribute anyseq : boolean;
      attribute anyseq of f_end    : signal is true;
      attribute anyseq of f_result : signal is true;
      attribute anyseq of f_flags  : signal is true;
      attribute anyseq of f_step   : signal is true;
      attribute anyseq of f_kval   : signal is true;

      -- The model: the values, X first, the depth, and the flags.
      signal f_stk : t_words64(0 to 15);
      signal f_dep : natural range 0 to 16      := 0;
      signal f_flg : std_logic_vector(3 downto 0) := (others => '0');
      -- The requests accepted and not yet served, oldest first, each we,
      -- addr, and data, and how many; the requests accepted and not yet
      -- acknowledged; and whether each of the two is one of the stack.
      signal f_q0    : std_logic_vector(35 downto 0);
      signal f_q1    : std_logic_vector(35 downto 0);
      signal f_qn    : natural range 0 to 3 := 0;
      signal f_held  : natural range 0 to 2;
      signal f_owed  : natural range 0 to 7 := 0;
      signal f_sum   : natural range 0 to 7;
      signal f_ok0   : boolean;
      signal f_ok1   : boolean;
      signal f_match : boolean;
      signal f_quiet : boolean;
      signal f_view  : boolean;
      signal f_cmd   : boolean;
   begin

      -- The stand-in for the unit.
      u_busy   <= f_busy;
      u_done   <= f_busy and f_end;
      u_result <= f_result;
      u_flags  <= f_flags;
      step_r   <= f_step;
      kval_r   <= f_kval;

      p_unit : process (clk_i)
      begin
         if rising_edge(clk_i) then
            if u_start = '1' then
               f_busy <= '1';
            elsif f_end = '1' then
               f_busy <= '0';
            end if;
            if rst_i = '1' then
               f_busy <= '0';
            end if;
         end if;
      end process p_unit;

      p_model : process (clk_i)
         variable stk_v : t_words64(0 to 15);
         variable dep_v : natural range 0 to 16;
         variable flg_v : std_logic_vector(3 downto 0);
         variable n_v   : natural range 0 to 255;
         variable x_v   : t_word64;
         variable y_v   : t_word64;
         variable req_v : std_logic_vector(35 downto 0);
         variable q0_v  : std_logic_vector(35 downto 0);
         variable q1_v  : std_logic_vector(35 downto 0);
         variable qn_v  : natural range 0 to 3;
         variable pop_v : boolean;

         procedure mpush(v : t_word64) is
         begin
            stk_v := v & stk_v(0 to 14);
            if dep_v = 16 then
               flg_v(C_STACK) := '1';
            else
               dep_v := dep_v + 1;
            end if;
         end procedure mpush;

         procedure mpop(k : natural) is
         begin
            for i in 1 to 16 loop
               if i <= k then
                  stk_v := stk_v(1 to 15) & C_QNAN;
               end if;
            end loop;
            if k > dep_v then
               flg_v(C_STACK) := '1';
               dep_v          := 0;
            else
               dep_v := dep_v - k;
            end if;
         end procedure mpop;

         -- Value i, or the canonical NaN and the fault if it is missing.
         procedure mget(i : natural;
                        v : out t_word64) is
         begin
            v := C_QNAN;
            for j in 0 to 15 loop
               if j = i and j < dep_v then
                  v := stk_v(j);
               end if;
            end loop;
            if i >= dep_v then
               flg_v(C_STACK) := '1';
            end if;
         end procedure mget;

      begin
         if rising_edge(clk_i) then
            stk_v := f_stk;
            dep_v := f_dep;
            flg_v := f_flg;
            -- The oldest request, which the FPU serves when no command
            -- runs, and a read of CMD at once but while a view waits.
            req_v := f_q0;
            n_v   := to_integer(unsigned(req_v(15 downto 8)));
            pop_v := f_qn > 0 and
                     (state_r = IDLE_ST or (req_v(35 downto 32) = "0100" and not f_view));
            if state_r = IDLE_ST and f_qn > 0 and req_v(35) = '1' then
               case req_v(34 downto 32) is
                  when "000" =>
                     mpush(X"00000000" & req_v(31 downto 0));
                  when "001" =>
                     if dep_v = 0 then
                        flg_v(C_STACK) := '1';
                     else
                        stk_v(0)(63 downto 32) := req_v(31 downto 0);
                     end if;
                  when "101" =>
                     flg_v := req_v(11 downto 8);
                  when "100" =>
                     case req_v(7 downto 0) is
                        when X"00" =>
                           flg_v(C_INVALID) := flg_v(C_INVALID) or bool_to_sl(n_v /= 0);
                        when X"01" =>
                           if n_v > 1 then
                              flg_v(C_INVALID) := '1';
                           else
                              dep_v := 0;
                              if n_v = 1 then
                                 flg_v := (others => '0');
                              end if;
                           end if;
                        when X"02" | X"05" =>
                           if n_v /= 0 then
                              flg_v(C_INVALID) := '1';
                           else
                              mget(bool_to_int(req_v(2) = '1'), x_v);
                              mpush(x_v);
                           end if;
                        when X"03" =>
                           if n_v = 0 then
                              mpop(1);
                           else
                              mpop(n_v);
                           end if;
                        when X"04" =>
                           if n_v /= 0 then
                              flg_v(C_INVALID) := '1';
                           else
                              mget(0, x_v);
                              mget(1, y_v);
                              mpop(2);
                              -- The fault of a missing operand is mpop's.
                              mpush(x_v);
                              mpush(y_v);
                           end if;
                        when others =>
                           mget(n_v, x_v);
                           mpush(x_v);
                     end case;
                  when others =>
                     null;
               end case;
            end if;
            f_stk <= stk_v;
            f_dep <= dep_v;
            f_flg <= flg_v;
            -- The queue: the served request leaves it, an accepted one
            -- joins it.
            q0_v := f_q0;
            q1_v := f_q1;
            qn_v := f_qn;
            if pop_v then
               q0_v := q1_v;
               qn_v := qn_v - 1;
            end if;
            if accept = '1' and qn_v < 3 then
               if qn_v = 0 then
                  q0_v := wb_we_i & wb_addr_i & wb_data_i;
               else
                  q1_v := wb_we_i & wb_addr_i & wb_data_i;
               end if;
               qn_v := qn_v + 1;
            end if;
            f_q0 <= q0_v;
            f_q1 <= q1_v;
            f_qn <= qn_v;
            if accept = '1' and wb_ack_o = '0' and f_owed < 7 then
               f_owed <= f_owed + 1;
            elsif accept = '0' and wb_ack_o = '1' and f_owed > 0 then
               f_owed <= f_owed - 1;
            end if;
            if rst_i = '1' then
               f_dep  <= 0;
               f_flg  <= (others => '0');
               f_qn   <= 0;
               f_owed <= 0;
            end if;
         end if;
      end process p_model;

      f_match <= depth_r = f_dep and flags_r = f_flg and
                 (f_dep < 1 or ram_r(to_integer(top_r)) = f_stk(0)) and
                 (f_dep < 2 or ram_r(to_integer(top_r - 1)) = f_stk(1)) and
                 (f_dep < 3 or ram_r(to_integer(top_r - 2)) = f_stk(2)) and
                 (f_dep < 4 or ram_r(to_integer(top_r - 3)) = f_stk(3)) and
                 (f_dep < 5 or ram_r(to_integer(top_r - 4)) = f_stk(4)) and
                 (f_dep < 6 or ram_r(to_integer(top_r - 5)) = f_stk(5)) and
                 (f_dep < 7 or ram_r(to_integer(top_r - 6)) = f_stk(6)) and
                 (f_dep < 8 or ram_r(to_integer(top_r - 7)) = f_stk(7)) and
                 (f_dep < 9 or ram_r(to_integer(top_r - 8)) = f_stk(8)) and
                 (f_dep < 10 or ram_r(to_integer(top_r - 9)) = f_stk(9)) and
                 (f_dep < 11 or ram_r(to_integer(top_r - 10)) = f_stk(10)) and
                 (f_dep < 12 or ram_r(to_integer(top_r - 11)) = f_stk(11)) and
                 (f_dep < 13 or ram_r(to_integer(top_r - 12)) = f_stk(12)) and
                 (f_dep < 14 or ram_r(to_integer(top_r - 13)) = f_stk(13)) and
                 (f_dep < 15 or ram_r(to_integer(top_r - 14)) = f_stk(14)) and
                 (f_dep < 16 or ram_r(to_integer(top_r - 15)) = f_stk(15));

      -- The requests the FPU holds, and those it owes an ACK: those it
      -- holds, the one it acknowledges, and a view that waits.
      f_held <= 2 when in_r = '1' and pend_r = '1' else
                1 when in_r = '1' or pend_r = '1' else
                0;
      f_sum  <= f_held + bool_to_int(wb_ack_o = '1') + bool_to_int(view_r = '1');

      -- A request of the stack task: no write of X_S or X_W, and only
      -- the commands of the stack.
      f_ok0 <= f_q0(35) = '0' or
               (f_q0(34 downto 32) /= "010" and f_q0(34 downto 32) /= "011" and
                 (f_q0(34 downto 32) /= "100" or
                    (unsigned(f_q0(31 downto 16)) = 0 and unsigned(f_q0(7 downto 0)) <= 6)));
      f_ok1 <= f_q1(35) = '0' or
               (f_q1(34 downto 32) /= "010" and f_q1(34 downto 32) /= "011" and
                 (f_q1(34 downto 32) /= "100" or
                    (unsigned(f_q1(31 downto 16)) = 0 and unsigned(f_q1(7 downto 0)) <= 6)));

      -- No command runs.
      f_view  <= (state_r = UWAIT_ST and ret_r = VIEW_ST) or state_r = VIEW_ST;
      f_quiet <= state_r = IDLE_ST or f_view;

      -- The states of a command of the stack.
      f_cmd <= state_r = CMD_ST or (state_r = ARITH_ST and num_r = X"04") or
               (state_r = PUSH_ST and num_r = X"04" and npush_r >= 1 and cflags_r = "000");

      -- psl default clock is rising_edge(clk_i);

      -- psl f_state_ok : assert always
      --    state_r <= t_state'high and ret_r <= t_state'high and
      --    (s10_ret_r = SCALE10_ST or s10_ret_r = DSCALE_ST);
      -- psl f_depth_ok : assert always depth_r <= 16 and f_dep <= 16;
      -- psl f_sd : assert always
      --    (in_r = '1' -> in_sd_r = short_direct(in_data_r)) and
      --    (pend_r = '1' -> pend_sd_r = short_direct(pend_data_r));
      -- X and Y are the slots at the top of the RAM, or the canonical NaN.
      -- psl f_xs : assert always
      --    (depth_r >= 1 -> xs_r = ram_r(to_integer(top_r))) and
      --    (depth_r = 0 -> xs_r = C_QNAN);
      -- psl f_ys : assert always
      --    (depth_r >= 2 -> ys_r = ram_r(to_integer(top_r - 1))) and
      --    (depth_r < 2 -> ys_r = C_QNAN);
      -- The bus: each request accepted is held, acknowledged, or a view
      -- that waits, so that each gets one ACK, in order, and the FPU owes
      -- at most three.
      -- psl f_owed_sum : assert always f_owed = f_sum;
      -- psl f_owed_max : assert always f_owed <= 3;
      -- psl f_ack_reset : assert always rst_i |=> not wb_ack_o and not pend_r;
      -- A reset ends a function too: the command after it is no step of one.
      -- psl f_seq_reset : assert always rst_i |=> seq_r = '0' and state_r = IDLE_ST;
      -- psl f_view_r : assert always view_r = '1' <-> f_view;
      -- psl f_ack_view : assert always f_view -> wb_ack_o = '0';
      -- The model's queue is the FPU's: the head, and the one taken after it.
      -- psl f_queue : assert always f_qn = f_held;
      -- psl f_head : assert always
      --    f_qn >= 1 -> f_q0 = head_we & head_addr & head_data;
      -- psl f_second : assert always
      --    f_qn = 2 -> (pend_r = '1' and f_q1 = in_we_r & in_addr_r & in_data_r);
      -- psl c_view : cover {view_r = '1'; view_r = '1'; view_r = '1'; wb_ack_o = '1'};
      -- psl c_pending : cover {pend_r = '1' and pend_we_r = '1' and pend_addr_r = "101" and
      --    state_r /= IDLE_ST; state_r = IDLE_ST; wb_ack_o = '1'};
      -- psl c_full : cover {f_owed = 3};

      gen_stack : if G_STACK generate
         -- psl f_stack : assert always f_quiet -> f_match;
         -- psl f_states : assert always f_quiet or f_cmd;
         -- psl f_queue_stack : assert always
         --    (f_qn >= 1 -> f_ok0) and (f_qn = 2 -> f_ok1);
         -- psl f_cmd_num : assert always
         --    state_r = CMD_ST -> (unsigned(num_r) <= 6 or num_r = X"FF");
         -- psl f_no_function : assert always seq_r = '0';
      end generate gen_stack;

   end generate gen_formal;


   p_main : process (clk_i)
      -- How the stack moves in a cycle, and so where X and Y come from.
      type     t_move is (
         MV_KEEP, MV_PUSH, MV_POP1, MV_POP2, MV_POPN, MV_HI, MV_PUT,
         MV_EMPTY
      );
      variable we_v    : boolean;
      variable waddr_v : unsigned(3 downto 0);
      variable wdata_v : t_word64;
      variable top_v   : unsigned(3 downto 0);
      variable depth_v : natural range 0 to 16;
      variable move_v  : t_move;
      variable info_v  : t_info;
      variable num_v   : std_logic_vector(7 downto 0);
      variable n_v     : natural range 0 to 255;
      variable c_v     : integer;
      variable k_v     : integer;
      variable bcd_v   : unsigned(63 downto 0);
      variable t10_v   : t_word64;
      variable wr_v    : signed(32 downto 0);
      variable ok_v    : boolean;
      variable end_v   : boolean;
      variable tr_v    : unsigned(32 downto 0);
      variable a_v     : t_word64;

      -- Starts an operation of the unit, and goes to ret when it ends.
      procedure ucall(op  : t_fpu_op;
                      a   : t_word64;
                      b   : t_word64;
                      ret : t_state) is
      begin
         u_start <= '1';
         u_op    <= op;
         u_rnd   <= RND_EVEN;
         u_short <= '0';
         u_a     <= a;
         u_b     <= b;
         ret_r   <= ret;
         state_r <= UWAIT_ST;
      end procedure ucall;

      -- At the end of a command in a function, the next step: the ROM has
      -- read it at pc_r since the command started.
      procedure next_step is
      begin
         if seq_r = '1' then
            pc_r <= pc_r + 1;
         end if;
      end procedure next_step;

      -- Pushes v: the slot after X, which on a full stack is the deepest.
      procedure push(v : t_word64) is
      begin
         we_v    := true;
         waddr_v := top_r + 1;
         wdata_v := v;
         top_v   := top_r + 1;
         move_v  := MV_PUSH;
         if depth_r = 16 then
            flags_r(C_STACK) <= '1';
         else
            depth_v := depth_r + 1;
         end if;
      end procedure push;

      -- Pops k values, or as many as there are, with the stack fault.
      procedure pop(k : natural) is
      begin
         if k > depth_r then
            flags_r(C_STACK) <= '1';
            top_v            := top_r - depth_r mod 16;
            depth_v          := 0;
            move_v           := MV_EMPTY;
         else
            top_v   := top_r - k mod 16;
            depth_v := depth_r - k;
            case k is
               when 0 => move_v := MV_KEEP;
               when 1 => move_v := MV_POP1;
               when 2 => move_v := MV_POP2;
               -- Only DROP n pops more, and its n is n_r.
               when others => move_v := MV_POPN;
            end case;
         end if;
      end procedure pop;

      -- Ends a command: its flags, and its results pushed.
      procedure finish(r1 : t_word64;
                       r2 : t_word64;
                       np : natural;
                       fl : std_logic_vector(2 downto 0)) is
      begin
         res_r    <= r1;
         res2_r   <= r2;
         npush_r  <= np;
         cflags_r <= fl;
         state_r  <= PUSH_ST;
      end procedure finish;

      -- Ends a command that sets no flag: its one result pushed at once.
      procedure finish1(r1 : t_word64) is
      begin
         push(r1);
         state_r <= cmd_end;
         next_step;
      end procedure finish1;

      -- Serves a request: at once, or by starting the unit.
      procedure serve(we   : std_logic;
                      addr : std_logic_vector(2 downto 0);
                      data : std_logic_vector(31 downto 0);
                      sd   : boolean) is
         variable status_v : std_logic_vector(31 downto 0);
         variable rel_v    : integer;
      begin
         if we = '1' then
            wb_ack_o <= '1';
            case addr is
               when "000" =>
                  push(X"00000000" & data);
               when "001" =>
                  if depth_r = 0 then
                     flags_r(C_STACK) <= '1';
                  else
                     we_v    := true;
                     waddr_v := top_r;
                     wdata_v := data & xs_r(31 downto 0);
                     move_v  := MV_HI;
                  end if;
               when "010" =>
                  -- The unit's inputs are set for any write, so that only
                  -- its start depends on the value.
                  u_op    <= OP_FROMSHORT;
                  u_rnd   <= RND_EVEN;
                  u_short <= '0';
                  u_a     <= X"00000000" & data;
                  u_b     <= C_QNAN;
                  ret_r   <= WPUSH_ST;
                  if sd then
                     push(widen(data));
                  else
                     u_start <= '1';
                     state_r <= UWAIT_ST;
                  end if;
               when "011" =>
                  ucall(OP_ITOF, std_logic_vector(resize(signed(data), 64)), C_QNAN, WPUSH_ST);
               when "100" =>
                  num_r   <= data(7 downto 0);
                  n_r     <= to_integer(unsigned(data(15 downto 8)));
                  sbit_r  <= data(16);
                  state_r <= CMD_ST;
                  -- The bits 31..17 make the word not valid; CMD_ST sees
                  -- them as a number that is not defined.
                  if unsigned(data(31 downto 17)) /= 0 then
                     num_r <= X"FF";
                  end if;
               when "101" =>
                  flags_r <= data(11 downto 8);
               when others =>
                  null;
            end case;
         else
            status_v := (others => '0');
            status_v(4 downto 0)   := std_logic_vector(to_unsigned(depth_r, 5));
            status_v(11 downto 8)  := flags_r;
            status_v(21 downto 16) := f_class(xs_r);
            rel_v := f_cmp(ys_r, xs_r);
            case addr is
               when "000" => wb_data_o <= xs_r(31 downto 0);
               when "001" => wb_data_o <= xs_r(63 downto 32);
               when "101" => wb_data_o <= status_v;
               when "110" => wb_data_o <= std_logic_vector(to_signed(rel_v, 32));
               when others => wb_data_o <= (others => '0');
            end case;
            -- The views through the unit: its inputs are set for any read
            -- of X_S or X_W, so that only its start depends on X.
            if addr = "010" or addr = "011" then
               u_a     <= xs_r;
               u_b     <= C_QNAN;
               u_rnd   <= RND_EVEN;
               u_short <= '0';
               ret_r   <= VIEW_ST;
               if addr = "010" then
                  u_op <= OP_TOSHORT;
               else
                  u_op <= OP_FTOW;
               end if;
            end if;
            if addr = "010" and long_direct(xs_r) then
               wb_data_o <= narrow(xs_r);
               wb_ack_o  <= '1';
            elsif addr = "010" or addr = "011" then
               -- The ACK waits until the unit ends.
               view_r  <= '1';
               u_start <= '1';
               state_r <= UWAIT_ST;
            else
               wb_ack_o <= '1';
            end if;
         end if;
      end procedure serve;

   begin
      if rising_edge(clk_i) then
         we_v     := false;
         waddr_v  := (others => '0');
         wdata_v  := (others => '0');
         top_v    := top_r;
         depth_v  := depth_r;
         move_v   := MV_KEEP;
         u_start  <= '0';
         u_keep   <= '0';
         wb_ack_o <= '0';
         -- Positive values compare as their bits do. DNEAR_ST reads it a
         -- cycle after UWAIT_ST, where the result is the same.
         ge_r     <= bool_to_sl(unsigned(u_result) >= unsigned(tens_r));
         eq_r     <= bool_to_sl(u_result = tens_r);
         lt_r     <= bool_to_sl(unsigned(u_result) < unsigned(tenn_r));
         uinf_r   <= f_inf(u_result);
         hup_r    <= u_result = X"3FE0000000000000" and rl_r(63) = '0' and not f_zero(rl_r);
         hdown_r  <= u_result = X"BFE0000000000000" and rl_r(63) = '1' and not f_zero(rl_r);
         unan_r   <= f_nan(u_result);
         uzero_r  <= f_zero(u_result);
         -- The tests of the operands, for ARITH2_ST and DIGITS_ST, which
         -- follow ARITH_ST, a cycle after CMD_ST set them.
         p_cmp_r   <= f_cmp(y_r, x_r);
         p_xnan_r  <= f_nan(x_r);
         p_xsnan_r <= f_snan(x_r);
         p_xzero_r <= f_zero(x_r);
         p_xinf_r  <= f_inf(x_r);
         p_xwi_r   <= f_whole(x_r) or f_inf(x_r);
         p_ynan_r  <= f_nan(y_r);
         p_ysnan_r <= f_snan(y_r);
         p_yinf_r  <= f_inf(y_r);
         p_yiz_r   <= f_inf(y_r) or f_zero(y_r);
         p_xfits_r <= f_fits(x_r);
         p_yfits_r <= f_fits(y_r);
         ok_v      := true;
         for i in 0 to 15 loop
            if unsigned(x_r(4 * i + 3 downto 4 * i)) > 9 then
               ok_v := false;
            end if;
         end loop;
         p_bcd_r   <= ok_v;

         -- The head is served when no command runs, and a read of CMD
         -- at once, unless a view waits for the unit, whose ACK comes
         -- first.
         if go = '1' then
            serve(head_we, head_addr, head_data, head_sd);
         end if;

         -- The queue: a head that is not served waits, and the request
         -- taken after it moves up when it is served. While none waits,
         -- STALL is low, and a request is taken as it comes.
         if pend_r = '1' then
            if go = '1' then
               pend_r      <= in_r;
               pend_we_r   <= in_we_r;
               pend_addr_r <= in_addr_r;
               pend_data_r <= in_data_r;
               pend_sd_r   <= in_sd_r;
               in_r        <= '0';
            end if;
         else
            if in_r = '1' and go = '0' then
               pend_r      <= '1';
               pend_we_r   <= in_we_r;
               pend_addr_r <= in_addr_r;
               pend_data_r <= in_data_r;
               pend_sd_r   <= in_sd_r;
            end if;
            in_r      <= accept;
            in_we_r   <= wb_we_i;
            in_addr_r <= wb_addr_i;
            in_data_r <= wb_data_i;
            in_sd_r   <= short_direct(wb_data_i);
         end if;

         case state_r is

            when IDLE_ST =>
               null;

            when UWAIT_ST =>
               if u_done = '1' and ret_r = RESULT_ST then
                  -- The result of the unit is the result of the command.
                  push(u_result);
                  flags_r(2 downto 0) <= flags_r(2 downto 0) or u_flags;
                  state_r             <= cmd_end;
                  next_step;
               elsif u_done = '1' then
                  state_r <= ret_r;
               end if;

            when VIEW_ST =>
               wb_ack_o  <= '1';
               wb_data_o <= u_result(31 downto 0);
               view_r    <= '0';
               state_r   <= IDLE_ST;

            when WPUSH_ST =>
               push(u_result);
               state_r <= IDLE_ST;

            when PUSH_ST =>
               if npush_r = 2 then
                  push(res_r);
                  res_r   <= res2_r;
                  npush_r <= 1;
               else
                  if npush_r = 1 then
                     push(res_r);
                  end if;
                  flags_r(2 downto 0) <= flags_r(2 downto 0) or cflags_r;
                  state_r             <= cmd_end;
                  next_step;
               end if;

            -- A command: the word checked, the operands popped. A command
            -- of the stack ends here.
            when CMD_ST =>
               end_v  := true;
               num_v  := num_r;
               n_v    := n_r;
               info_v := info(num_v);
               fn_r   <= seq_pops(num_v) /= 0;
               fn2_r  <= seq_pops(num_v) = 2;
               base_r <= seq_base(num_v);
               x_r    <= xs_r;
               y_r    <= ys_r;
               noovf_r <= '0';
               state_r <= cmd_end;
               if not info_v.valid or (sbit_r = '1' and not info_v.s_ok) or
                  (std_logic_vector(to_unsigned(n_v, 8)) and not info_v.nmask) /= X"00" then
                  flags_r(C_INVALID) <= '1';
               else
                  pop(info_v.pops);
                  case num_v is
                     when X"00" => null;
                     when X"01" =>
                        top_v   := top_r;
                        depth_v := 0;
                        move_v  := MV_EMPTY;
                        if n_v = 1 then
                           flags_r <= (others => '0');
                        end if;
                     -- DUP, OVER, and PICK n: a copy, the canonical NaN
                     -- with the stack fault if the value is missing.
                     when X"02" =>
                        push(xs_r);
                        if depth_r = 0 then
                           flags_r(C_STACK) <= '1';
                        end if;
                     when X"05" =>
                        push(ys_r);
                        if depth_r < 2 then
                           flags_r(C_STACK) <= '1';
                        end if;
                     when X"06" =>
                        push(pick);
                        if n_v >= depth_r then
                           flags_r(C_STACK) <= '1';
                        end if;
                     when X"03" =>
                        if n_v = 0 then
                           pop(1);
                        else
                           pop(n_v);
                        end if;
                     when others =>
                        state_r <= ARITH_ST;
                        end_v   := false;
                  end case;
               end if;
               if end_v then
                  next_step;
               end if;

            -- The commands on the popped operands.
            when ARITH_ST =>
               -- The unit's operands, set for every command, so that only
               -- its start depends on the command: B is X, and A is Y for
               -- the operations of two operands, else X.
               u_b <= x_r;
               if num_r = X"10" or num_r = X"11" or num_r = X"12" or num_r = X"13" or
                  num_r = X"1D" or num_r = X"1E" then
                  u_a <= y_r;
               else
                  u_a <= x_r;
               end if;
               case num_r is
                  when X"04" =>
                     finish(x_r, y_r, 2, "000");
                  when X"10" | X"11" | X"12" | X"13" | X"14" =>
                     case num_r(2 downto 0) is
                        when "000"  => ucall(OP_ADD, y_r, x_r, RESULT_ST);
                        when "001"  => ucall(OP_SUB, y_r, x_r, RESULT_ST);
                        when "010"  => ucall(OP_MUL, y_r, x_r, RESULT_ST);
                        when "011"  => ucall(OP_DIV, y_r, x_r, RESULT_ST);
                        when others => ucall(OP_SQRT, x_r, x_r, RESULT_ST);
                     end case;
                     -- The S bit: the unit rounds once, to binary32.
                     u_short <= sbit_r;
                  when X"15" => finish1(not x_r(63) & x_r(62 downto 0));
                  when X"16" => finish1('0' & x_r(62 downto 0));
                  when X"19" =>
                     ucall(OP_TOSHORT, x_r, x_r, LONG_ST);
                  when X"1A" =>
                     ucall(OP_SQRT, x_r, x_r, ISQRT_ST);
                     u_rnd <= RND_TRUNC;
                  when X"1D" => ucall(OP_FMOD, y_r, x_r, RESULT_ST);
                  when X"1E" => ucall(OP_MUL, y_r, x_r, XMUL_ST);
                  when X"20" | X"21" | X"22" | X"23" | X"24" =>
                     ucall(OP_INTEGRAL, x_r, x_r, RESULT_ST);
                     case num_r(2 downto 0) is
                        when "000"  => u_rnd <= RND_FLOOR;
                        when "001"  => u_rnd <= RND_CEIL;
                        when "010"  => u_rnd <= RND_TRUNC;
                        when "011"  => u_rnd <= RND_EVEN;
                        when others => u_rnd <= RND_AWAY;
                     end case;
                  when X"28" => ucall(OP_ITOF, x_r, x_r, RESULT_ST);
                  when X"29" => ucall(OP_UTOF, x_r, x_r, RESULT_ST);
                  when X"2A" => ucall(OP_FTOI, x_r, x_r, RESULT_ST);
                  when X"2B" => ucall(OP_FTOU, x_r, x_r, RESULT_ST);
                  when X"30" =>
                     if n_r < 16 then
                        finish(C_CONSTS(n_r mod 16), x_r, 1, "000");
                     else
                        finish(C_QNAN, x_r, 1, "001");
                     end if;
                  when X"3A" => state_r <= DIGITS_ST;
                  when X"3C" => ucall(OP_GETEXP, x_r, x_r, RESULT_ST);
                  when X"3D" => ucall(OP_GETMANT, x_r, x_r, RESULT_ST);
                  when others =>
                     -- The commands that test X or Y, on the tests a cycle later.
                     state_r <= ARITH2_ST;
               end case;

            -- The commands that test their operands, with the tests of
            -- x_r and y_r registered in the cycle before.
            when ARITH2_ST =>
               case num_r is
                  when X"17" | X"18" =>
                     c_v := p_cmp_r;
                     if c_v = 2 then
                        finish(C_QNAN, x_r, 1, "00" & bool_to_sl(p_ysnan_r or p_xsnan_r));
                     elsif c_v = 0 then
                        -- Equal values differ only as zeros: -0 < +0.
                        if (num_r = X"18") = (y_r(63) = '0') then
                           finish1(y_r);
                        else
                           finish1(x_r);
                        end if;
                     elsif (c_v > 0) = (num_r = X"18") then
                        finish1(y_r);
                     else
                        finish1(x_r);
                     end if;
                  -- CHOP: the low word cleared, the canonical NaN for a NaN.
                  when X"1F" =>
                     if p_xnan_r then
                        finish(C_QNAN, x_r, 1, "00" & bool_to_sl(p_xsnan_r));
                     else
                        finish(x_r(63 downto 32) & X"00000000", x_r, 1, "000");
                     end if;
                  when X"1B" =>
                     if p_xnan_r then
                        finish(C_QNAN, x_r, 1, "00" & bool_to_sl(p_xsnan_r));
                     elsif p_xzero_r then
                        finish((others => '0'), x_r, 1, "000");
                     elsif x_r(63) = '1' then
                        finish(C_MONE, x_r, 1, "000");
                     else
                        finish(C_ONE, x_r, 1, "000");
                     end if;
                  when X"1C" =>
                     c_v := p_cmp_r;
                     if c_v = 2 then
                        finish((others => '0'), x_r, 1, "001");
                     elsif to_unsigned(n_r, 8)(c_v + 1) = '1' then
                        finish1(C_MONE);
                     else
                        finish1((others => '0'));
                     end if;
                  when X"38" | X"39" =>
                     -- X must be whole, or infinite, which counts as the
                     -- largest count.
                     if p_xnan_r or not p_xwi_r then
                        finish(C_QNAN, x_r, 1, "001");
                     elsif p_ynan_r then
                        finish(C_QNAN, x_r, 1, "00" & bool_to_sl(p_ysnan_r));
                     elsif p_yiz_r then
                        finish(y_r, x_r, 1, "000");
                     else
                        noovf_r <= bool_to_sl(p_xinf_r);
                        ucall(OP_FTOI, x_r, x_r, SCALE_ST);
                     end if;
                  when X"3B" =>
                     if p_bcd_r then
                        sum_r   <= (others => '0');
                        cnt_r   <= 15;
                        state_r <= FROMBCD_ST;
                     else
                        finish(C_QNAN, x_r, 1, "001");
                     end if;
                  when others =>
                     if fn_r then
                        -- A function: the canonical NaN for a NaN operand,
                        -- else its operands pushed again and its steps.
                        if p_xnan_r or (fn2_r and p_ynan_r) then
                           finish(C_QNAN, x_r, 1,
                                  "00" & bool_to_sl(p_xsnan_r or (fn2_r and p_ysnan_r)));
                        else
                           fsave_r  <= flags_r;
                           finite_r <= not p_xinf_r and (not fn2_r or not p_yinf_r);
                           pole_r   <= '0';
                           seq_r    <= '1';
                           pc_r     <= base_r;
                           if fn2_r then
                              finish(y_r, x_r, 2, "000");
                           else
                              finish(x_r, x_r, 1, "000");
                           end if;
                        end if;
                     -- The word operators.
                     elsif not p_xfits_r or (num_r /= X"63" and not p_yfits_r) then
                        finish(C_QNAN, x_r, 1, "001");
                     else
                        ucall(OP_FTOW, y_r, y_r, WORDY_ST);
                     end if;
               end case;

            -- Never entered: for a ret_r of RESULT_ST, UWAIT_ST pushes the
            -- result of the unit itself.
            when RESULT_ST =>
               null;

            -- XMUL: p, then its error by MULERR, +0 for a zero. An infinite
            -- p has the error +0, and a NaN p the canonical NaN.
            when XMUL_ST =>
               p_r      <= u_result;
               cflags_r <= u_flags;
               if unan_r then
                  finish(C_QNAN, C_QNAN, 2, u_flags);
               elsif uinf_r then
                  finish(u_result, X"0000000000000000", 2, u_flags);
               else
                  -- The unit holds the product of these operands: KEEP,
                  -- which is high with this start only.
                  ucall(OP_MULERR, y_r, x_r, XMUL2_ST);
                  u_keep <= '1';
               end if;
            when XMUL2_ST =>
               if uzero_r then
                  finish(p_r, X"0000000000000000", 2, cflags_r);
               else
                  finish(p_r, u_result, 2, cflags_r);
               end if;

            -- ROUND32: the short value, in the main format again.
            when LONG_ST =>
               cflags_r <= u_flags;
               ucall(OP_FROMSHORT, u_result, u_result, ISQRT_ST);

            -- After ROUND32, the result; after ISQRT's root, TRUNC.
            when ISQRT_ST =>
               if num_r = X"1A" and u_op = OP_SQRT then
                  cflags_r <= u_flags;
                  ucall(OP_INTEGRAL, u_result, u_result, ISQRT_ST);
                  u_rnd <= RND_TRUNC;
               elsif num_r = X"1A" then
                  finish(u_result, x_r, 1, cflags_r or u_flags);
               else
                  finish(u_result, x_r, 1, cflags_r);
               end if;

            -- SCALE2 and SCALE10: the count clamped.
            when SCALE_ST =>
               if num_r = X"38" then
                  if signed(u_result) > 2100 then
                     k_v := 2100;
                  elsif signed(u_result) < -2100 then
                     k_v := -2100;
                  else
                     k_v := to_integer(signed(u_result(15 downto 0)));
                  end if;
                  u_k <= std_logic_vector(to_signed(k_v, 16));
                  ucall(OP_SCALE2, y_r, y_r, SCALE2_ST);
               else
                  if signed(u_result) > 650 then
                     k_v := 650;
                  elsif signed(u_result) < -650 then
                     k_v := -650;
                  else
                     k_v := to_integer(signed(u_result(15 downto 0)));
                  end if;
                  s10_y_r   <= y_r;
                  s10_neg_r <= bool_to_sl(k_v < 0);
                  s10_k_r   <= magnitude(k_v);
                  s10_ret_r <= SCALE10_ST;
                  state_r   <= S10_ST;
               end if;

            when SCALE2_ST =>
               if noovf_r = '1' then
                  finish(u_result, x_r, 1, u_flags and "011");
               else
                  finish(u_result, x_r, 1, u_flags);
               end if;

            when SCALE10_ST =>
               if noovf_r = '1' then
                  finish(s10_res_r, x_r, 1, cflags_r and "011");
               else
                  finish(s10_res_r, x_r, 1, cflags_r);
               end if;

            -- SCALE10's sequence on s10_y_r, s10_k_r, and s10_neg_r, with
            -- the result in s10_res_r and the flags in cflags_r.
            when S10_ST =>
               -- A count of at most 22 is its low 5 bits.
               if s10_k_r <= 22 then
                  t10_v := C_TENS(minimum(to_integer(s10_k_r(4 downto 0)), 22));
                  if s10_neg_r = '1' then
                     ucall(OP_DIV, s10_y_r, t10_v, S10_SMALL_ST);
                  else
                     ucall(OP_MUL, s10_y_r, t10_v, S10_SMALL_ST);
                  end if;
               else
                  rh_r    <= s10_y_r;
                  rl_r    <= (others => '0');
                  s10_i_r <= 0;
                  state_r <= S10_LOOP_ST;
               end if;

            when S10_SMALL_ST =>
               s10_res_r <= u_result;
               cflags_r  <= u_flags;
               t10_v     := C_TENS(minimum(to_integer(s10_k_r(4 downto 0)), 22));
               if s10_ret_r /= DSCALE_ST then
                  state_r <= s10_ret_r;
               elsif s10_neg_r = '1' then
                  -- For DIGITS, the sign of the error: of a quotient q,
                  -- that of the remainder Y - q · 10^k, which is
                  -- (Y - p) - (q · 10^k - p) for the product p rounded,
                  -- and of a product, its error.
                  ucall(OP_MUL, u_result, t10_v, DQP_ST);
               else
                  ucall(OP_MULERR, s10_y_r, t10_v, DERR_ST);
               end if;

            when DQP_ST =>
               p_r   <= u_result;
               t10_v := C_TENS(minimum(to_integer(s10_k_r(4 downto 0)), 22));
               ucall(OP_MULERR, s10_res_r, t10_v, DQE_ST);
            when DQE_ST =>
               e_r <= u_result;
               -- p is within an ulp of Y, so Y - p is exact.
               ucall(OP_SUB, s10_y_r, p_r, DQR_ST);
            when DQR_ST => ucall(OP_SUB, u_result, e_r, DERR_ST);
            when DERR_ST =>
               rl_r    <= u_result;
               state_r <= DSCALE_ST;

            -- For each bit i of the count, from 0 to 8, a product with the
            -- pair of bit i, and for bit 9, two with that of bit 8.
            when S10_LOOP_ST =>
               if s10_i_r = 11 or (s10_i_r >= 9 and s10_k_r(9) = '0') then
                  if s10_ret_r = DSCALE_ST then
                     -- DIGITS rounds the pair itself.
                     s10_res_r <= rh_r;
                     state_r   <= DSCALE_ST;
                  else
                     ucall(OP_ADD, rh_r, rl_r, S10_FIN_ST);
                  end if;
               elsif s10_i_r >= 9 or s10_k_r(s10_i_r) = '1' then
                  if s10_neg_r = '1' then
                     bh_r <= C_TENTH_HI(minimum(s10_i_r, 8));
                     bl_r <= C_TENTH_LO(minimum(s10_i_r, 8));
                  else
                     bh_r <= C_TEN_HI(minimum(s10_i_r, 8));
                     bl_r <= C_TEN_LO(minimum(s10_i_r, 8));
                  end if;
                  s10_i_r <= s10_i_r + 1;
                  state_r <= MP1_ST;
               else
                  s10_i_r <= s10_i_r + 1;
               end if;

            -- Dekker's product of (rh, rl) and (bh, bl).
            when MP1_ST => ucall(OP_MUL, rh_r, bh_r, MP2_ST);
            when MP2_ST =>
               p_r <= u_result;
               -- The result, set in either case, as it is read only after
               -- the sequence ends, which sets it again if it goes on.
               s10_res_r <= u_result;
               if uinf_r then
                  -- The product is infinite, and so is every later one.
                  cflags_r  <= "100";
                  state_r   <= s10_ret_r;
               else
                  ucall(OP_MULERR, rh_r, bh_r, MP3_ST);
               end if;
            when MP3_ST =>
               e_r <= u_result;
               ucall(OP_MUL, rh_r, bl_r, MP4_ST);
            when MP4_ST => ucall(OP_ADD, e_r, u_result, MP5_ST);
            when MP5_ST =>
               e_r <= u_result;
               ucall(OP_MUL, rl_r, bh_r, MP6_ST);
            when MP6_ST => ucall(OP_ADD, e_r, u_result, MP7_ST);
            when MP7_ST =>
               e_r <= u_result;
               ucall(OP_ADD, p_r, u_result, MP8_ST);
            when MP8_ST =>
               h_r       <= u_result;
               s10_res_r <= u_result;
               if uinf_r then
                  cflags_r  <= "100";
                  state_r   <= s10_ret_r;
               else
                  ucall(OP_SUB, u_result, p_r, MP9_ST);
               end if;
            when MP9_ST => ucall(OP_SUB, e_r, u_result, MP10_ST);
            when MP10_ST =>
               rh_r    <= h_r;
               rl_r    <= u_result;
               state_r <= S10_LOOP_ST;

            when S10_FIN_ST =>
               s10_res_r <= u_result;
               cflags_r  <= u_flags;
               state_r   <= s10_ret_r;

            -- DIGITS n.
            when DIGITS_ST =>
               nm1_r  <= n_r - 1;
               -- n is 1 to 15 where it counts: n - 1 is its low 4 bits.
               tens_r <= C_TENS((n_r + 15) mod 16);
               tenn_r <= C_TENS(n_r mod 16);
               dtry_r <= false;
               if p_xnan_r or p_xinf_r or n_r = 0 or n_r > 15 then
                  finish(C_QNAN, C_QNAN, 2, "001");
               elsif p_xzero_r then
                  finish((others => '0'), (others => '0'), 2, "000");
               else
                  ax_r <= '0' & x_r(62 downto 0);
                  ucall(OP_ILOGB, '0' & x_r(62 downto 0), x_r, DLOG_ST);
               end if;

            when DLOG_ST =>
               elog_r  <= signed(u_result(15 downto 0)) + 1;
               state_r <= DMUL_ST;

            when DMUL_ST =>
               -- e = ceil((E + 1) log10 2): the floor of the product
               -- plus 2^32 - 1, over 2^32.
               prod_r  <= elog_r * C_LOG10_2 + C_CEIL;
               state_r <= DEXP_ST;

            when DEXP_ST =>
               dexp_r  <= prod_r(47 downto 32);
               state_r <= DLOOP_ST;

            when DLOOP_ST =>
               s10_y_r   <= ax_r;
               k_v       := nm1_r - to_integer(dexp_r);
               s10_neg_r <= bool_to_sl(k_v < 0);
               s10_k_r   <= magnitude(k_v);
               s10_ret_r <= DSCALE_ST;
               state_r   <= S10_ST;

            -- D from the pair (s10_res_r, rl_r): the high part rounded,
            -- then one more toward the low part where the high part is
            -- halfway, by an ADD, of +0 if not, so that ge_r, eq_r, and
            -- lt_r compare D.
            when DSCALE_ST =>
               ucall(OP_INTEGRAL, s10_res_r, s10_res_r, DFRAC_ST);
            when DFRAC_ST =>
               dint_r <= u_result;
               ucall(OP_SUB, s10_res_r, u_result, DHALF_ST);
            when DHALF_ST =>
               if hup_r then
                  ucall(OP_ADD, dint_r, C_ONE, DNEAR_ST);
               elsif hdown_r then
                  ucall(OP_ADD, dint_r, C_MONE, DNEAR_ST);
               else
                  ucall(OP_ADD, dint_r, (others => '0'), DNEAR_ST);
               end if;

            when DNEAR_ST =>
               if dtry_r then
                  -- The e below one whose D is 10^(n-1).
                  if lt_r = '1' then
                     ucall(OP_FTOU, u_result, u_result, DINT_ST);
                  else
                     dexp_r <= dexp_r + 1;
                     ucall(OP_FTOU, tens_r, tens_r, DINT_ST);
                  end if;
               elsif ge_r = '1' and eq_r = '1' then
                  dtry_r  <= true;
                  dexp_r  <= dexp_r - 1;
                  state_r <= DLOOP_ST;
               elsif ge_r = '1' then
                  ucall(OP_FTOU, u_result, u_result, DINT_ST);
               else
                  dexp_r  <= dexp_r - 1;
                  state_r <= DLOOP_ST;
               end if;

            when DINT_ST =>
               -- Fewer than 15 digits fit 50 bits: they go to the top, and
               -- 50 steps of the double dabble convert them.
               bin_r   <= shift_left(unsigned(u_result), 14);
               bcd_r   <= (others => '0');
               cnt_r   <= 49;
               state_r <= BCD_ST;

            when BCD_ST =>
               bcd_v := bcd_r;
               for i in 0 to 15 loop
                  if bcd_v(4 * i + 3 downto 4 * i) >= 5 then
                     bcd_v(4 * i + 3 downto 4 * i) := bcd_v(4 * i + 3 downto 4 * i) + 3;
                  end if;
               end loop;
               bcd_r <= bcd_v(62 downto 0) & bin_r(63);
               bin_r <= shift_left(bin_r, 1);
               if cnt_r = 0 then
                  cnt_r   <= 16 - n_r mod 16;
                  state_r <= ALIGN_ST;
               else
                  cnt_r <= cnt_r - 1;
               end if;

            -- The n digits moved to the top.
            when ALIGN_ST =>
               if cnt_r = 0 then
                  res2_r <= std_logic_vector(bcd_r);
                  ucall(OP_ITOF, std_logic_vector(resize(dexp_r, 64)), x_r, DPUSH_ST);
               else
                  bcd_r <= shift_left(bcd_r, 4);
                  cnt_r <= cnt_r - 1;
               end if;

            when DPUSH_ST =>
               finish(res2_r, u_result, 2, "000");

            -- FROMBCD: ten times the sum plus the next digit, the top one
            -- of X, which then moves up a digit.
            when FROMBCD_ST =>
               sum_r <= shift_left(sum_r, 3) + shift_left(sum_r, 1) +
                        resize(unsigned(x_r(63 downto 60)), 64);
               x_r   <= x_r(59 downto 0) & "0000";
               if cnt_r = 0 then
                  state_r <= UTOF_ST;
               else
                  cnt_r <= cnt_r - 1;
               end if;

            when UTOF_ST =>
               ucall(OP_UTOF, std_logic_vector(sum_r), x_r, WORD_END_ST);

            when WORDY_ST =>
               wy_r <= signed(u_result(31 downto 0));
               ucall(OP_FTOW, x_r, x_r, WORDX_ST);

            when WORDX_ST =>
               wx_r <= signed(u_result(31 downto 0));
               state_r <= WORD_ST;
               if num_r = X"66" or num_r = X"67" then
                  if signed(u_result(31 downto 0)) = 0 then
                     finish(C_QNAN, x_r, 1, "001");
                  else
                     dq_r    <= resize(unsigned(abs(resize(wy_r, 33))), 32);
                     dr_r    <= (others => '0');
                     cnt_r   <= 32;
                     state_r <= IDIV_ST;
                  end if;
               end if;

            -- The magnitudes divided, a bit in each step.
            when IDIV_ST =>
               if cnt_r = 0 then
                  state_r <= WORD_ST;
               else
                  tr_v := dr_r(31 downto 0) & dq_r(31);
                  if tr_v >= unsigned(abs(resize(wx_r, 33))) then
                     dr_r <= tr_v - unsigned(abs(resize(wx_r, 33)));
                     dq_r <= dq_r(30 downto 0) & '1';
                  else
                     dr_r <= tr_v;
                     dq_r <= dq_r(30 downto 0) & '0';
                  end if;
                  cnt_r <= cnt_r - 1;
               end if;

            when WORD_ST =>
               ok_v := true;
               wr_v := (others => '0');
               case num_r is
                  when X"60" => wr_v := resize(wy_r and wx_r, 33);
                  when X"61" => wr_v := resize(wy_r or wx_r, 33);
                  when X"62" => wr_v := resize(wy_r xor wx_r, 33);
                  when X"63" => wr_v := resize(not wx_r, 33);
                  when X"64" | X"65" =>
                     if wx_r < 0 then
                        ok_v := false;
                     elsif wx_r < 32 then
                        if num_r = X"64" then
                           wr_v := resize(shift_left(wy_r, to_integer(wx_r)), 33);
                        else
                           wr_v := resize(signed(shift_right(unsigned(wy_r), to_integer(wx_r))), 33);
                        end if;
                     end if;
                  when X"66" =>
                     wr_v := signed('0' & dq_r);
                     if wy_r(31) /= wx_r(31) then
                        wr_v := -wr_v;
                     end if;
                  when others =>
                     wr_v := signed(dr_r);
                     if wy_r(31) = '1' then
                        wr_v := -wr_v;
                     end if;
               end case;
               if ok_v then
                  ucall(OP_ITOF, std_logic_vector(resize(wr_v, 64)), x_r, WORD_END_ST);
               else
                  finish(C_QNAN, x_r, 1, "001");
               end if;

            when WORD_END_ST =>
               finish(u_result, x_r, 1, "000");

            -- A step of a function, from the ROM, with pc_r the address
            -- after it.
            when STEP_ST =>
               case step_r(19 downto 17) is
                  when C_SEQ_CMD =>
                     num_r   <= step_r(7 downto 0);
                     n_r     <= to_integer(unsigned(step_r(11 downto 8)));
                     sbit_r  <= step_r(16);
                     state_r <= CMD_ST;
                     if step_r(13) = '1' then
                        -- A command that the unit computes from its
                        -- operands as they are: they are popped here, two
                        -- of them if bit 12 is set, and the unit starts.
                        x_r <= xs_r;
                        y_r <= ys_r;
                        if step_r(12) = '1' then
                           pop(2);
                           a_v := ys_r;
                        else
                           pop(1);
                           a_v := xs_r;
                        end if;
                        case step_r(7 downto 0) is
                           when X"10"  => ucall(OP_ADD, a_v, xs_r, RESULT_ST);
                           when X"11"  => ucall(OP_SUB, a_v, xs_r, RESULT_ST);
                           when X"12"  => ucall(OP_MUL, a_v, xs_r, RESULT_ST);
                           when X"13"  => ucall(OP_DIV, a_v, xs_r, RESULT_ST);
                           when X"1E"  => ucall(OP_MUL, a_v, xs_r, XMUL_ST);
                           when X"14"  => ucall(OP_SQRT, a_v, xs_r, RESULT_ST);
                           when X"22"  =>
                              ucall(OP_INTEGRAL, a_v, xs_r, RESULT_ST);
                              u_rnd <= RND_TRUNC;
                           when X"23"  => ucall(OP_INTEGRAL, a_v, xs_r, RESULT_ST);
                           when X"28"  => ucall(OP_ITOF, a_v, xs_r, RESULT_ST);
                           when X"3C"  => ucall(OP_GETEXP, a_v, xs_r, RESULT_ST);
                           when others => ucall(OP_GETMANT, a_v, xs_r, RESULT_ST);
                        end case;
                     end if;
                  when C_SEQ_K =>
                     state_r <= K_ST;
                  when C_SEQ_KX =>
                     pop(1);
                     kx_r    <= step_r(C_SEQ_KBITS - 1 downto 0) or
                                std_logic_vector(resize(unsigned(xs_r(5 downto 0)), C_SEQ_KBITS));
                     kxon_r  <= '1';
                     state_r <= KX_ST;
                  when C_SEQ_PUT =>
                     pop(1);
                     we_v    := true;
                     waddr_v := top_r - 1 - unsigned(step_r(3 downto 0));
                     move_v  := MV_PUT;
                     wdata_v := xs_r;
                     pc_r    <= pc_r + 1;
                  when C_SEQ_JZ =>
                     pop(1);
                     if f_zero(xs_r) then
                        pc_r    <= to_integer(unsigned(step_r(16 downto 0)));
                        state_r <= FETCH_ST;
                     else
                        pc_r <= pc_r + 1;
                     end if;
                  when C_SEQ_JMP =>
                     pc_r    <= to_integer(unsigned(step_r(16 downto 0)));
                     state_r <= FETCH_ST;
                  when C_SEQ_POLE =>
                     pole_r <= '1';
                     pc_r   <= pc_r + 1;
                  when others =>
                     -- END: the flags of the function.
                     seq_r   <= '0';
                     state_r <= IDLE_ST;
                     flags_r <= fsave_r or (flags_r and "1000");
                     if f_nan(xs_r) then
                        flags_r(C_INVALID) <= '1';
                     elsif f_inf(xs_r) and finite_r then
                        if pole_r = '1' then
                           flags_r(C_DIVZERO) <= '1';
                        else
                           flags_r(C_OVERFLOW) <= '1';
                        end if;
                     end if;
               end case;

            -- The ROM gives the step at the address jumped to.
            when FETCH_ST =>
               pc_r    <= pc_r + 1;
               state_r <= STEP_ST;

            -- The ROM reads the entry of KX's table.
            when KX_ST =>
               kxon_r  <= '0';
               state_r <= K_ST;

            when K_ST =>
               push(kval_r);
               pc_r    <= pc_r + 1;
               state_r <= STEP_ST;

         end case;

         if we_v then
            ram_r(to_integer(waddr_v)) <= wdata_v;
         end if;

         -- The stack as it is after this cycle, and X and Y from it. The
         -- RAM is read at addresses from registers only, as the new top
         -- and the write come late in the cycle: the move chooses among
         -- X, Y, the value pushed, and the slots below Y and below n.
         top_r   <= top_v;
         depth_r <= depth_v;
         -- Each value is the canonical NaN if the stack is too shallow
         -- for it after the move, which the depth before the move says.
         case move_v is
            when MV_KEEP =>
               null;
            when MV_PUSH =>
               -- Y is X, the canonical NaN on an empty stack.
               xs_r <= wdata_v;
               ys_r <= xs_r;
            when MV_POP1 =>
               xs_r <= ys_r;
               ys_r <= ram_r(to_integer(top_r - 2));
               if depth_r < 3 then
                  ys_r <= C_QNAN;
               end if;
            when MV_POP2 =>
               xs_r <= ram_r(to_integer(top_r - 2));
               ys_r <= ram_r(to_integer(top_r - 3));
               if depth_r < 3 then
                  xs_r <= C_QNAN;
               end if;
               if depth_r < 4 then
                  ys_r <= C_QNAN;
               end if;
            when MV_POPN =>
               xs_r <= ram_r(to_integer(top_r - n_r mod 16));
               ys_r <= ram_r(to_integer(top_r - n_r mod 16 - 1));
               if n_r >= depth_r then
                  xs_r <= C_QNAN;
               end if;
               if n_r + 1 >= depth_r then
                  ys_r <= C_QNAN;
               end if;
            when MV_HI =>
               -- The write of X_HI, from the request that is served.
               xs_r(63 downto 32) <= head_data;
            when MV_PUT =>
               -- PUT pops X and writes it n below the new top: as X for
               -- n = 0, and as Y for n = 1.
               if unsigned(step_r(3 downto 0)) /= 0 then
                  xs_r <= ys_r;
               end if;
               if unsigned(step_r(3 downto 0)) = 1 then
                  ys_r <= xs_r;
               else
                  ys_r <= ram_r(to_integer(top_r - 2));
               end if;
               if depth_r < 2 then
                  xs_r <= C_QNAN;
               end if;
               if depth_r < 3 then
                  ys_r <= C_QNAN;
               end if;
            when MV_EMPTY =>
               xs_r <= C_QNAN;
               ys_r <= C_QNAN;
         end case;

         if rst_i = '1' then
            state_r  <= IDLE_ST;
            depth_r  <= 0;
            top_r    <= (others => '0');
            xs_r     <= C_QNAN;
            ys_r     <= C_QNAN;
            flags_r  <= (others => '0');
            in_r     <= '0';
            pend_r   <= '0';
            view_r   <= '0';
            seq_r    <= '0';
            kxon_r   <= '0';
            wb_ack_o <= '0';
            u_start  <= '0';
         end if;
      end if;
   end process p_main;

end architecture synthesis;

