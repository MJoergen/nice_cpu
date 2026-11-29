-- The sound of DEVICES.md §12: an FM synthesizer whose registers are the
-- YM2151's, with a FIFO of 64 writes, as eight words of I/O.
--
--   0  OPM_WRITE   1  OPM_STATUS   2-7  read 0
--
-- THEORY OF OPERATION
-- A write of OPM_WRITE goes into the FIFO, its bits 15..8 the register
-- and 7..0 the data. The sample clock adds 3579545 to an accumulator in
-- each cycle, and is due each time the sum reaches 64 times G_CLK_HZ,
-- which it subtracts, as DEVICES.md §12.3 says. When a sample is due,
-- src/opm_engine.vhd takes the oldest write in the FIFO, if any, applies
-- it, and computes the sample, which it gives on sample_valid_o,
-- sample_left_o, and sample_right_o. The engine takes at most 422 cycles
-- for a sample, and a sample is due once in 64 * G_CLK_HZ / 3579545
-- cycles, which must be more. A sample that is due while the engine
-- computes the one before waits for it, and a simulation fails if a
-- third is due meanwhile.
--
-- The port is a pipelined Wishbone slave. It acknowledges each request
-- in the cycle after it accepts it, but a write of OPM_WRITE while the
-- FIFO is full: that one waits, with STALL high, until a sample takes a
-- write from the FIFO, and is acknowledged in the cycle after it goes in.
-- So a full FIFO holds off the acknowledge, as §12.3 asks.
--
-- A write of OPM_STATUS with bit 31 set resets the sound, as rst_i does:
-- it empties the FIFO at once, so that a write in the next cycle goes
-- into the empty FIFO, and clear_r resets the sample clock and the
-- engine in the next cycle. A sample that the engine computes then is
-- not given. A read of the status never has bit 31 set, so a program
-- that writes back what it read never resets the sound.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) The master holds STB and the request while STALL is high.
-- b) STB is high only for requests to the sound: the bus decoder decodes
--    the address. The sound's words are offsets 0 and 1 of
--    0xFFFFFF08-0xFFFFFF0F, and the offset is address bits 2..0. Beside
--    the sample player, pcm.vhd, the decoder gives the sound the requests
--    to offsets 0 and 1 alone, and on a system without it all eight.
--
-- RESET
-- Reset, by rst_i or by a write of the status, empties the FIFO, starts
-- the sample clock anew, and resets the engine, which is silent after it.
--
-- FORMAL
-- With G_FORMAL, free stand-ins replace the sample clock and the engine,
-- so that formal/formal_opm.vhd proves the bus and the FIFO for every
-- order of samples and writes. A sample is due in any cycle, and the
-- engine is ready again in any cycle after a start or a reset. As the
-- simulation asserts, a sample is due only when the one before it has
-- started, which the stand-ins assume. tb_opm checks the samples and
-- their rate. f_owed counts the requests accepted and not yet
-- acknowledged, and the assertions below say that at most one is owed,
-- that STALL is high exactly while a write is held, that every other
-- request is acknowledged in the next cycle, that a write is held only
-- while the FIFO is full, that a held write goes in at the next sample
-- and is acknowledged in the cycle after, and that a reset leaves none
-- held. G_FIFO_BITS = 2 makes the FIFO short enough for the covers.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std.all;

entity opm is
   generic (
      -- The frequency of clk_i in hertz. It sets the rate of the samples.
      -- At least 24 MHz, so that a sample's 422 cycles end before the
      -- next is due, and at most 268 MHz, so that 64 times it, and
      -- 3579545 more, fit the 34 bits of the accumulator.
      G_CLK_HZ    : natural range 24000000 to 268000000 := 100000000;
      -- The envelope's counter after reset, for a test (src/opm_engine.vhd).
      G_ENV_START : natural range 0 to 65535 := 0;
      -- The FIFO holds 2 ** G_FIFO_BITS writes. DEVICES.md §12.3 wants
      -- 64; a formal check takes fewer.
      G_FIFO_BITS : natural range 2 to 6       := 6;
      -- Free stand-ins for the sample clock and the engine, and the
      -- assertions of the bus, for formal/formal_opm.vhd.
      G_FORMAL    : boolean                    := false
   );
   port (
      clk_i          : in  std_logic;
      rst_i          : in  std_logic;

      wb_cyc_i       : in  std_logic;
      wb_stb_i       : in  std_logic;
      wb_stall_o     : out std_logic;
      wb_ack_o       : out std_logic := '0';
      wb_we_i        : in  std_logic;
      wb_addr_i      : in  std_logic_vector(2 downto 0);
      wb_data_i      : in  std_logic_vector(31 downto 0);
      wb_data_o      : out std_logic_vector(31 downto 0) := (others => '0');

      -- High for one cycle with each sample, left and right
      sample_valid_o : out std_logic;
      sample_left_o  : out std_logic_vector(15 downto 0);
      sample_right_o : out std_logic_vector(15 downto 0)
   );
end entity opm;

architecture synthesis of opm is

   constant C_CHIP_HZ : unsigned(33 downto 0) := to_unsigned(3579545, 34);
   constant C_LIMIT   : unsigned(33 downto 0) := shift_left(to_unsigned(G_CLK_HZ, 34), 6);
   constant C_DEPTH   : natural               := 2 ** G_FIFO_BITS;

   type t_fifo is array (0 to C_DEPTH - 1) of std_logic_vector(15 downto 0);

   signal fifo    : t_fifo                             := (others => (others => '0'));
   signal head_r  : unsigned(G_FIFO_BITS - 1 downto 0) := (others => '0');
   signal count_r : unsigned(G_FIFO_BITS downto 0)     := (others => '0');

   -- The FIFO is small, and its oldest write is read at once, so it is
   -- distributed RAM. Synthesis would otherwise take a block RAM for it,
   -- with its read address from the bus, as a write of the status
   -- empties it.
   attribute ram_style : string;
   attribute ram_style of fifo : signal is "distributed";

   signal due       : std_logic;
   signal pending_r : std_logic := '0';

   signal accept    : std_logic;
   signal hold_r    : std_logic := '0';
   signal held_r    : std_logic_vector(15 downto 0) := (others => '0');
   signal push      : std_logic;
   signal push_data : std_logic_vector(15 downto 0);
   signal pop       : std_logic;

   -- A write of the status with bit 31 set, in the cycle after it is
   -- accepted, and the reset of the sample clock and the engine.
   signal clear_r    : std_logic := '0';
   signal engine_rst : std_logic;

   signal oldest : std_logic_vector(15 downto 0);
   signal ready  : std_logic;
   signal start  : std_logic;

begin

   -----------------------------------------------------------------------------
   -- The sample clock.
   -----------------------------------------------------------------------------

   gen_clock : if not G_FORMAL generate
      signal acc_r : unsigned(33 downto 0) := (others => '0');
      signal due_r : std_logic             := '0';
   begin

      p_clock : process (clk_i)
         variable sum_v : unsigned(33 downto 0);
      begin
         if rising_edge(clk_i) then
            sum_v := acc_r + C_CHIP_HZ;
            due_r <= '0';
            if sum_v >= C_LIMIT then
               sum_v := sum_v - C_LIMIT;
               due_r <= '1';
            end if;
            acc_r <= sum_v;

            if engine_rst = '1' then
               acc_r <= (others => '0');
               due_r <= '0';
            end if;
         end if;
      end process p_clock;

      due <= due_r;

   end generate gen_clock;

   p_pending : process (clk_i)
   begin
      if rising_edge(clk_i) then
         if start = '1' then
            pending_r <= '0';
         end if;
         if due = '1' then
            assert pending_r = '0' or start = '1'
               report "opm: a sample is due while the one before it waits"
               severity failure;
            pending_r <= '1';
         end if;

         if engine_rst = '1' then
            pending_r <= '0';
         end if;
      end if;
   end process p_pending;

   engine_rst <= rst_i or clear_r;
   start      <= pending_r and ready;
   oldest     <= fifo(to_integer(head_r));
   pop        <= '1' when start = '1' and count_r /= 0 else
                 '0';


   -----------------------------------------------------------------------------
   -- The port and the FIFO.
   -----------------------------------------------------------------------------

   accept     <= wb_cyc_i and wb_stb_i and not hold_r;
   wb_stall_o <= hold_r;

   -- A write goes in while the FIFO was not full in the cycle before.
   push      <= '1' when count_r < C_DEPTH and (hold_r = '1' or
                         (accept = '1' and wb_we_i = '1' and wb_addr_i = "000")) else
                '0';
   push_data <= held_r when hold_r = '1' else
                wb_data_i(15 downto 0);

   p_fifo : process (clk_i)
   begin
      if rising_edge(clk_i) then
         if push = '1' then
            fifo(to_integer(head_r + count_r(G_FIFO_BITS - 1 downto 0))) <= push_data;
         end if;
      end if;
   end process p_fifo;


   p_port : process (clk_i)
   begin
      if rising_edge(clk_i) then
         wb_ack_o <= '0';
         clear_r  <= '0';
         if pop = '1' then
            head_r <= head_r + 1;
         end if;
         if push = '1' and pop = '0' then
            count_r <= count_r + 1;
         elsif push = '0' and pop = '1' then
            count_r <= count_r - 1;
         end if;

         if hold_r = '1' then
            if push = '1' then
               hold_r   <= '0';
               wb_ack_o <= '1';
            end if;
         elsif accept = '1' then
            if wb_we_i = '1' and wb_addr_i = "000" and push = '0' then
               hold_r <= '1';
               held_r <= wb_data_i(15 downto 0);
            else
               wb_ack_o  <= '1';
               wb_data_o <= (others => '0');
               if wb_we_i = '0' and wb_addr_i = "001" then
                  wb_data_o(31 downto 16) <= X"2151";
                  wb_data_o(14 downto 8)  <= std_logic_vector(resize(count_r, 7));
                  if count_r /= 0 then
                     wb_data_o(7) <= '1';
                  end if;
               end if;
               if wb_we_i = '1' and wb_addr_i = "001" and wb_data_i(31) = '1' then
                  -- A reset by a program: the FIFO at once, the rest next.
                  head_r  <= (others => '0');
                  count_r <= (others => '0');
                  clear_r <= '1';
               end if;
            end if;
         end if;

         if rst_i = '1' then
            head_r   <= (others => '0');
            count_r  <= (others => '0');
            hold_r   <= '0';
            wb_ack_o <= '0';
            clear_r  <= '0';
         end if;
      end if;
   end process p_port;


   -----------------------------------------------------------------------------
   -- The synthesizer.
   -----------------------------------------------------------------------------

   gen_engine : if not G_FORMAL generate

      i_opm_engine : entity work.opm_engine
         generic map (
            G_ENV_START => G_ENV_START
         )
         port map (
            clk_i   => clk_i,
            rst_i   => engine_rst,
            ready_o => ready,
            start_i => start,
            write_i => pop,
            reg_i   => oldest(15 downto 8),
            data_i  => oldest(7 downto 0),
            valid_o => sample_valid_o,
            left_o  => sample_left_o,
            right_o => sample_right_o
         ); -- i_opm_engine

   end generate gen_engine;


   -----------------------------------------------------------------------------
   -- The stand-ins and the properties, for formal/formal_opm.vhd.
   -----------------------------------------------------------------------------

   gen_formal : if G_FORMAL generate
      signal f_due   : std_logic;
      signal f_end   : std_logic;
      signal f_left  : std_logic_vector(15 downto 0);
      signal f_right : std_logic_vector(15 downto 0);

      attribute anyseq : boolean;
      attribute anyseq of f_due   : signal is true;
      attribute anyseq of f_end   : signal is true;
      attribute anyseq of f_left  : signal is true;
      attribute anyseq of f_right : signal is true;

      signal f_busy : std_logic            := '1';
      signal f_owed : natural range 0 to 2 := 0;
      signal f_fast : std_logic;            -- A request that no write holds up
   begin

      -- The engine is busy from a start or a reset until it ends, in any
      -- cycle after, and gives a sample at the end of one it started.
      due            <= f_due;
      ready          <= not f_busy;
      sample_valid_o <= f_busy and f_end;
      sample_left_o  <= f_left;
      sample_right_o <= f_right;

      p_engine : process (clk_i)
      begin
         if rising_edge(clk_i) then
            if start = '1' or engine_rst = '1' then
               f_busy <= '1';
            elsif f_end = '1' then
               f_busy <= '0';
            end if;
         end if;
      end process p_engine;

      f_fast <= '0' when wb_we_i = '1' and wb_addr_i = "000" and push = '0' else
                '1';

      p_owed : process (clk_i)
      begin
         if rising_edge(clk_i) then
            if accept = '1' and wb_ack_o = '0' and f_owed < 2 then
               f_owed <= f_owed + 1;
            elsif accept = '0' and wb_ack_o = '1' and f_owed > 0 then
               f_owed <= f_owed - 1;
            end if;

            if rst_i = '1' then
               f_owed <= 0;
            end if;
         end if;
      end process p_owed;

      -- psl default clock is rising_edge(clk_i);
      -- psl f_due_late : assume always due -> (not pending_r or start);

      -- psl f_count : assert always count_r <= C_DEPTH;
      -- psl f_owed_max : assert always f_owed <= 1;
      -- psl f_ack_owed : assert always wb_ack_o -> f_owed = 1;
      -- psl f_stall : assert always wb_stall_o = '1' -> (f_owed = 1 and wb_ack_o = '0');
      -- psl f_stall_wait : assert always (f_owed = 1 and wb_ack_o = '0') -> wb_stall_o = '1';
      -- psl f_fast_ack : assert always {accept and f_fast and not rst_i} |=> {wb_ack_o};
      -- psl f_hold_full : assert always hold_r -> count_r >= C_DEPTH - 1;
      -- psl f_hold_ends : assert always {hold_r and start and not rst_i} |=> {push or not hold_r};
      -- psl f_hold_ack : assert always
      --    {hold_r and push and not rst_i} |=> {wb_ack_o and not hold_r};
      -- psl f_ack_reset : assert always rst_i |=> not wb_ack_o and not wb_stall_o;

      -- psl c_held : cover {hold_r and not start; hold_r[*2]; start; push; wb_ack_o};
      -- psl c_clear_write : cover {clear_r = '1' and count_r = 0 and push = '1'; count_r = 1};
      -- psl c_sample : cover {start and pop; f_busy[*2]; sample_valid_o};

   end generate gen_formal;

end architecture synthesis;
