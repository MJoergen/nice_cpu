-- A simple multi-cycle NICE core. It runs one step at a time, one
-- instruction (ISA.md §5). It is a
-- reference for the pipelined core of doc/MICROARCH.md, not a replacement.
--
-- THEORY OF OPERATION
-- A state machine follows the steps of ISA.md §5 in order:
--
--   BOUNDARY  Pause, stop at a breakpoint, or start an instruction.
--   FETCH     Read the instruction word, then each constant word, through
--             the instruction bus. Each read increments R15. A quick
--             instruction (§5.4) has its constant in its word, and runs
--             from here on as the instruction it stands for.
--   COND      Test the condition. Run a control instruction.
--   SRC       Evaluate s0, then s1, with their side effects. A memory
--             operand is read through the data bus.
--   MOD33     For C<C and C>C only, reduce the count mod 33.
--   EXEC      Compute the result, write the destination, apply its side
--             effect, and update the flags. A memory destination is written
--             through the data bus.
--   DEST_ADJ  For a register destination with mode 001 or 010 only, step
--             the register after the result, so that the step is not in
--             series with the ALU.
--   RETIRE    Report the step on retire_o, and an instruction on
--             instret_o.
--   PAUSED    Wait before the next step, while pause_i is '1', or after a
--             breakpoint or a watchpoint's hit.
--
-- The instruction bus is 64 bits wide, as MICROARCH.md §1 requires of both
-- cores. A read returns the aligned pair of words 2a and 2a + 1 for the pair
-- address a, the lower word in bits 31..0. The core reads one pair per word
-- it needs, at bits 31..1 of R15, and keeps the half that bit 0 selects.
--
-- Each bus access is one pipelined Wishbone transaction, and the core waits
-- for its ACK before it moves on. So the data accesses happen exactly once
-- and in program order, as ISA.md §8.2 requires, and a store always takes
-- effect before the next instruction is fetched.
--
-- The registers are flip-flops. R0 is held at 0 and bit 24 of R14 at 1:
-- every write goes through set_reg, which applies the rules of ISA.md §4.3.
-- So every read sees the register as getReg in the emulator would.
--
-- PAUSE (MICROARCH.md §6.1). While pause_i is '1', the core goes from
-- BOUNDARY to PAUSED instead of starting a step. paused_o is '1' there.
-- When pause_i is '0', it goes back to BOUNDARY and runs one step,
-- whatever pause_i is then: after_go marks that step
-- until it is reported. No bus cycle is open in BOUNDARY, PAUSED, or
-- HALTED, so paused_o and halted_o rise only once the core is quiet, as in
-- src/pipeline.vhd.
--
-- BREAKPOINTS (doc/DEBUG.md §6). Breakpoint i, for i below G_BREAKS, is
-- enabled when brk_en_i(i) is '1', at the address brk_addr_i(i). BOUNDARY
-- compares R15 with them after its check for a pause, and the first step
-- after a pause is exempt from it, as from the pause. At a breakpoint the core pauses, as for a
-- pause request of its own, and brk_wait holds it paused until pause_i
-- has been '1' and is '0' again. So a system sees paused_o rise while
-- pause_i is '0', and has time to raise pause_i. Then go on and step work
-- as after any pause. The system finds the breakpoint by R15 on regs_o.
--
-- WATCHPOINTS (doc/DEBUG.md §6). Watchpoint i, for i below G_WATCHES,
-- watches the reads at the address wch_addr_i(i) when wch_en_i(2i) is
-- '1', and the writes there when wch_en_i(2i + 1) is. Each data access
-- that the core starts is checked against them: a hit sets a bit of wch,
-- and wch_pc takes the address of the step, R15 at its BOUNDARY. At the
-- next BOUNDARY the core pauses before anything else, with brk_wait as at
-- a breakpoint, and the go on clears wch. wch_hit_o and wch_pc_o show
-- them.
--
-- REGISTER WRITES (doc/DEBUG.md §6). In PAUSED_ST, in a cycle with pause_i
-- and reg_we_i at '1', the core writes reg_data_i into the register
-- reg_idx_i through set_reg, as a register-direct write of an instruction
-- does: R0 is unchanged, and R14 gets bit 24. No flags are computed.
-- BOUNDARY fetches from the new R15 at the go on.
-- In every other cycle reg_we_i changes nothing.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) The bus slaves acknowledge every request.
-- b) pause_i comes from a flip-flop.
-- c) A system that raises pause_i waits for paused_o or halted_o, as the
--    core may halt before it pauses.
-- d) brk_addr_i, brk_en_i, wch_addr_i, and wch_en_i come from flip-flops.
--    A system that enables breakpoints or watchpoints raises pause_i once
--    paused_o rises without it, and lowers it to go on.
-- e) reg_we_i, reg_idx_i, and reg_data_i come from flip-flops, and
--    reg_we_i is '1' only while paused_o and pause_i are '1'.
--
-- RESET
-- Synchronous. It sets the state of ISA.md §8.1 and drops any bus request.
-- Memory is not changed.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;

   use work.nice_pkg.all;
   use work.trace_pkg.all;

entity multicycle is
   generic (
      -- Adds the invariants that formal/multicycle.sby needs.
      G_FORMAL   : boolean                       := false;
      -- The number of breakpoints, from 0 to 8 (doc/DEBUG.md §6)
      G_BREAKS   : natural range 0 to C_BREAKS_MAX := 0;
      -- The number of watchpoints, from 0 to 4 (doc/DEBUG.md §6)
      G_WATCHES  : natural range 0 to C_WATCHES_MAX := 0;
      -- The words whose write changes the memory map, as for the
      -- pipelined core. This core fetches nothing ahead, so it keeps the
      -- rule of ISA.md §8.2 without them, and ignores them.
      G_MAP_BASE : std_logic_vector(31 downto 0)  := (others => '0');
      G_MAP_MASK : std_logic_vector(31 downto 0)  := (others => '0')
   );
   port (
      clk_i         : in  std_logic;
      rst_i         : in  std_logic;

      -- Instruction bus: read only
      ibus_cyc_o    : out std_logic                     := '0';
      ibus_stb_o    : out std_logic                     := '0';
      ibus_stall_i  : in  std_logic;
      ibus_ack_i    : in  std_logic;
      ibus_addr_o   : out std_logic_vector(30 downto 0) := (others => '0');
      ibus_data_i   : in  std_logic_vector(63 downto 0);

      -- Data bus: read and write
      dbus_cyc_o    : out std_logic                     := '0';
      dbus_stb_o    : out std_logic                     := '0';
      dbus_stall_i  : in  std_logic;
      dbus_ack_i    : in  std_logic;
      dbus_we_o     : out std_logic                     := '0';
      dbus_addr_o   : out std_logic_vector(31 downto 0) := (others => '0');
      dbus_data_o   : out std_logic_vector(31 downto 0) := (others => '0');
      dbus_data_i   : in  std_logic_vector(31 downto 0);

      -- Pause before the next step, and '1' while paused (MICROARCH.md §6.1)
      pause_i       : in  std_logic;
      paused_o      : out std_logic;

      -- The breakpoints: addresses, and one enable bit each (above)
      brk_addr_i    : in  t_brk_addrs;
      brk_en_i      : in  std_logic_vector(C_BREAKS_MAX - 1 downto 0);

      -- The watchpoints: addresses, and two enable bits each, of the reads
      -- and the writes; and while paused, those that the step before the
      -- pause hit, and the address of its instruction (above)
      wch_addr_i    : in  t_wch_addrs := (others => (others => '0'));
      wch_en_i      : in  std_logic_vector(2 * C_WATCHES_MAX - 1 downto 0) := (others => '0');
      wch_hit_o     : out std_logic_vector(C_WATCHES_MAX - 1 downto 0);
      wch_pc_o      : out std_logic_vector(31 downto 0);

      -- A write of a register while paused (above)
      reg_we_i      : in  std_logic                     := '0';
      reg_idx_i     : in  std_logic_vector(3 downto 0)  := (others => '0');
      reg_data_i    : in  std_logic_vector(31 downto 0) := (others => '0');

      -- '1' once the core has halted, and no bus cycle is open (ISA.md §1.4)
      halted_o      : out std_logic;

      -- Why the core halted, while halted_o is '1' (ISA.md §1.4)
      halt_reason_o : out t_halt;

      -- '1' for one cycle when an instruction completes, for the
      -- instruction counter (DEVICES.md §3)
      instret_o     : out std_logic;

      -- R0-R15 as the core holds them, from registers, for a monitor that
      -- shows them. In the cycle after a step is reported on retire_o, they
      -- are the registers of that report.
      regs_o        : out t_regs;

      -- One report per step, for sim/trace.vhd
      retire_o      : out t_retire
   );
end entity multicycle;

architecture synthesis of multicycle is

   type t_state is (
      BOUNDARY_ST,
      FETCH_ST,
      FETCH_WAIT_ST,
      COND_ST,
      SRC_ST,
      SRC_WAIT_ST,
      MOD33_ST,
      EXEC_ST,
      DEST_ADJ_ST,
      DEST_WAIT_ST,
      RETIRE_ST,
      PAUSED_ST,
      HALTED_ST
   );

   type t_consts is array (0 to 2) of std_logic_vector(31 downto 0);

   procedure set_reg(regs : inout t_regs;
                     x    : natural range 0 to 15;
                     v    : std_logic_vector(31 downto 0)) is
   begin
      regs(x) := regval(x, v);
   end procedure set_reg;

   signal state : t_state;
   signal regs  : t_regs;

   signal after_go : std_logic;                       -- The first step after a pause
   signal brk_wait : std_logic;                       -- Stopped at a breakpoint, before pause_i
   -- The watchpoints that the step hit, and the address of the step
   signal wch    : std_logic_vector(C_WATCHES_MAX - 1 downto 0);
   signal wch_pc : std_logic_vector(31 downto 0);
   signal halt   : t_halt;

   -- The current instruction
   signal iw         : std_logic_vector(31 downto 0);
   signal xiw        : std_logic_vector(31 downto 0);   -- What it runs as (quick_iw)
   signal consts     : t_consts;
   signal fetch_iw   : std_logic;                       -- FETCH reads the instruction word
   signal fetch_need : std_logic_vector(0 to 2);        -- Constant words still to read
   signal src_idx    : natural range 1 to 2;            -- The source field in SRC
   signal srcs       : t_consts;                        -- The source values, at 1 and 2
   signal src2_count : t_shift_count;                   -- shift_count(srcs(2))

   -- The step being reported
   signal rep_addr    : std_logic_vector(31 downto 0);
   signal rep_skipped : std_logic;
   signal rep_mem_we  : std_logic;

   signal pause    : boolean;
   signal brk_hit  : boolean;
   signal brk_stop : boolean;
   signal wch_stop : boolean;

begin

   -- A stop after a watchpoint's hit goes first, then a pause.
   wch_stop <= state = BOUNDARY_ST and rst_i = '0' and wch /= (wch'range => '0');
   pause    <= state = BOUNDARY_ST and rst_i = '0' and pause_i = '1' and after_go = '0' and
               not wch_stop;

   -- R15 is the address of an enabled breakpoint.
   p_brk_hit : process (all)
   begin
      brk_hit <= false;
      for i in 0 to G_BREAKS - 1 loop
         if brk_en_i(i) = '1' and brk_addr_i(i) = regs(15) then
            brk_hit <= true;
         end if;
      end loop;
   end process p_brk_hit;

   -- A breakpoint goes after a pause.
   brk_stop <= state = BOUNDARY_ST and rst_i = '0' and after_go = '0' and brk_hit and
               not pause and not wch_stop;

   halted_o      <= '1' when state = HALTED_ST else '0';
   paused_o      <= '1' when state = PAUSED_ST else '0';
   halt_reason_o <= halt when state = HALTED_ST else HALT_NONE;
   instret_o     <= '1' when state = RETIRE_ST else '0';
   regs_o        <= regs;
   wch_hit_o     <= wch;
   wch_pc_o      <= wch_pc;

   -- A quick instruction runs as the one it stands for (ISA.md §5.4).
   xiw <= quick_iw(iw);


   p_fsm : process (clk_i)
      variable regs_v : t_regs;
      variable f_v    : std_logic_vector(6 downto 0);
      variable x_v    : natural range 0 to 15;
      variable addr_v : std_logic_vector(31 downto 0);
      variable need_v : std_logic_vector(0 to 2);
      variable word_v : std_logic_vector(31 downto 0);
      variable res_v  : t_result;
      variable whit_v : std_logic_vector(C_WATCHES_MAX - 1 downto 0);

      -- Start a data bus access, and check it against the watchpoints.
      procedure dbus_start(we   : std_logic;
                           addr : std_logic_vector(31 downto 0);
                           data : std_logic_vector(31 downto 0)) is
         variable k_v : natural range 0 to 1;
      begin
         dbus_cyc_o  <= '1';
         dbus_stb_o  <= '1';
         dbus_we_o   <= we;
         dbus_addr_o <= addr;
         dbus_data_o <= data;
         k_v         := 1 when we = '1' else 0;
         for i in 0 to G_WATCHES - 1 loop
            if wch_en_i(2 * i + k_v) = '1' and wch_addr_i(i) = addr then
               whit_v(i) := '1';
            end if;
         end loop;
      end procedure dbus_start;

      -- Read the constant word of the first field in need, or go on to the
      -- condition.
      procedure fetch_next(need : std_logic_vector(0 to 2)) is
      begin
         fetch_need <= need;
         state      <= FETCH_ST when need /= "000" else COND_ST;
      end procedure fetch_next;

      -- The value of source i is known.
      procedure src_done(i : natural range 1 to 2;
                         v : std_logic_vector(31 downto 0)) is
         variable cnt_v : t_shift_count;
      begin
         srcs(i) <= v;
         if i = 2 then
            -- The reduced counts of a shift. mod 33 is slow, and gets
            -- MOD33_ST of its own.
            cnt_v          := shift_count(v, false);
            src2_count.sat <= cnt_v.sat;
            src2_count.nz  <= cnt_v.nz;
         end if;
         if i = 1 then
            src_idx <= 2;
            state   <= SRC_ST;
         elsif xiw(27) = '1' and xiw(23 downto 21) = "101" then
            state <= MOD33_ST;
         else
            state <= EXEC_ST;
         end if;
      end procedure src_done;

   begin
      if rising_edge(clk_i) then
         regs_v := regs;
         whit_v := (others => '0');

         -- Wishbone: a request is accepted when STALL is low.
         if ibus_stall_i = '0' then
            ibus_stb_o <= '0';
         end if;
         if dbus_stall_i = '0' then
            dbus_stb_o <= '0';
         end if;

         case state is
            when BOUNDARY_ST =>
               rep_skipped <= '0';
               rep_mem_we  <= '0';
               rep_addr    <= regs(15);
               if wch_stop then
                  brk_wait <= '1';
                  state    <= PAUSED_ST;
               elsif pause then
                  state <= PAUSED_ST;
               elsif brk_stop then
                  brk_wait <= '1';
                  state    <= PAUSED_ST;
               else
                  fetch_iw <= '1';
                  state    <= FETCH_ST;
               end if;

            -- ISA.md §5 steps 1 and 2
            when FETCH_ST =>
               ibus_cyc_o  <= '1';
               ibus_stb_o  <= '1';
               ibus_addr_o <= regs(15)(31 downto 1);
               state       <= FETCH_WAIT_ST;

            when FETCH_WAIT_ST =>
               if ibus_ack_i = '1' then
                  ibus_cyc_o <= '0';
                  if regs(15)(0) = '1' then
                     word_v := ibus_data_i(63 downto 32);
                  else
                     word_v := ibus_data_i(31 downto 0);
                  end if;
                  set_reg(regs_v, 15, regs(15) + 1);
                  if fetch_iw = '1' then
                     fetch_iw <= '0';
                     iw       <= word_v;
                     need_v   := const_fields(word_v);
                     -- The constant of a quick instruction is in its word.
                     if is_quick(word_v) then
                        consts(quick_field(word_v)) <= quick_const(word_v);
                     end if;
                  else
                     need_v := fetch_need;
                     for i in 0 to 2 loop
                        if need_v(i) = '1' then
                           consts(i) <= word_v;
                           need_v(i) := '0';
                           exit;
                        end if;
                     end loop;
                  end if;
                  fetch_next(need_v);
               end if;

            -- ISA.md §5 steps 3 and 4
            when COND_ST =>
               src_idx <= 1;
               state   <= SRC_ST;

               if condition(iw, regs(14)) = '0' then
                  rep_skipped <= '1';
                  state       <= RETIRE_ST;
               elsif is_short(iw) then
                  -- ISA.md §5.3: a jump or a call of one word. R15 already
                  -- holds the next instruction's address. A call pushes it
                  -- through R13 and then jumps.
                  set_reg(regs_v, 15, regs(15) + short_dist(iw));
                  state <= RETIRE_ST;
                  if iw(22) = '1' then
                     set_reg(regs_v, 13, regs(13) - 1);
                     dbus_start('1', regs(13) - 1, regs(15));
                     rep_mem_we <= '1';
                     state      <= DEST_WAIT_ST;
                  end if;
               elsif is_ctrl(xiw) then
                  -- ISA.md §5.3: HALT is command 0 with bits 20..0 at 0,
                  -- and every other control word is reserved and halts too.
                  state <= RETIRE_ST;
                  if iw(25 downto 0) = 0 then
                     halt <= HALT_HALT;
                  else
                     halt <= HALT_RESERVED;
                  end if;
               end if;

            -- ISA.md §4.1 and §5 step 5
            when SRC_ST =>
               f_v := field(xiw, src_idx);
               x_v := to_integer(f_v(3 downto 0));
               case f_v(6 downto 4) is
                  when "000" =>
                     src_done(src_idx, regs(x_v));
                  when "001" =>
                     set_reg(regs_v, x_v, regs(x_v) - 1);
                     src_done(src_idx, regs_v(x_v));
                  when "010" =>
                     set_reg(regs_v, x_v, regs(x_v) + 1);
                     src_done(src_idx, regs(x_v));
                  when "011" =>
                     src_done(src_idx, regs(x_v) + consts(src_idx));
                  when "100" =>
                     dbus_start('0', regs(x_v), X"00000000");
                     state <= SRC_WAIT_ST;
                  when "101" =>
                     set_reg(regs_v, x_v, regs(x_v) - 1);
                     dbus_start('0', regs_v(x_v), X"00000000");
                     state <= SRC_WAIT_ST;
                  when "110" =>
                     set_reg(regs_v, x_v, regs(x_v) + 1);
                     dbus_start('0', regs(x_v), X"00000000");
                     state <= SRC_WAIT_ST;
                  when others =>
                     dbus_start('0', regs(x_v) + consts(src_idx), X"00000000");
                     state <= SRC_WAIT_ST;
               end case;

            when SRC_WAIT_ST =>
               if dbus_ack_i = '1' then
                  dbus_cyc_o <= '0';
                  src_done(src_idx, dbus_data_i);
               end if;

            -- The count of C<C and C>C, n mod 33
            when MOD33_ST =>
               src2_count.m33 <= mod33(srcs(2));
               state          <= EXEC_ST;

            -- ISA.md §5 steps 6 to 8
            when EXEC_ST =>
               if xiw(27) = '1' then
                  res_v := shift(xiw(24 downto 21), srcs(1), srcs(2), regs(14)(C_SR_C),
                                 src2_count);
               else
                  res_v := alu(xiw(24 downto 21), srcs(1), srcs(2), xiw(26) and regs(14)(C_SR_C));
               end if;

               -- The destination (ISA.md §4.2)
               f_v   := field(xiw, 0);
               x_v   := to_integer(f_v(3 downto 0));
               state <= RETIRE_ST;
               case f_v(6 downto 4) is
                  when "000" =>
                     set_reg(regs_v, x_v, res_v.r);
                  when "001" | "010" =>
                     -- The step of the register follows in DEST_ADJ_ST.
                     set_reg(regs_v, x_v, res_v.r);
                     state <= DEST_ADJ_ST;
                  when "100" =>
                     addr_v := regs_v(x_v);
                  when "101" =>
                     set_reg(regs_v, x_v, regs_v(x_v) - 1);
                     addr_v := regs_v(x_v);
                  when "110" =>
                     addr_v := regs_v(x_v);
                     set_reg(regs_v, x_v, regs_v(x_v) + 1);
                  when others =>
                     -- 011 and 111
                     addr_v := regs_v(x_v) + consts(0);
               end case;

               if f_v(6) = '1' or f_v(5 downto 4) = "11" then
                  dbus_start('1', addr_v, res_v.r);
                  rep_mem_we <= '1';
                  state      <= DEST_WAIT_ST;
               end if;

               -- The flags (ISA.md §6)
               if xiw(25) = '1' and not (x_v = 14 and f_v(6 downto 4) <= "010") then
                  set_reg(regs_v, 14, flags(regs_v(14), res_v));
               end if;

            -- The step after the result, of modes 001 and 010
            when DEST_ADJ_ST =>
               f_v := field(xiw, 0);
               x_v := to_integer(f_v(3 downto 0));
               if f_v(4) = '1' then
                  set_reg(regs_v, x_v, regs(x_v) - 1);
               else
                  set_reg(regs_v, x_v, regs(x_v) + 1);
               end if;
               state <= RETIRE_ST;

            when DEST_WAIT_ST =>
               if dbus_ack_i = '1' then
                  dbus_cyc_o <= '0';
                  state      <= RETIRE_ST;
               end if;

            when RETIRE_ST =>
               after_go <= '0';
               state    <= HALTED_ST when halt /= HALT_NONE else BOUNDARY_ST;

            when PAUSED_ST =>
               if pause_i = '1' then
                  brk_wait <= '0';
                  if reg_we_i = '1' then
                     set_reg(regs_v, to_integer(reg_idx_i), reg_data_i);
                  end if;
               elsif brk_wait = '0' then
                  after_go <= '1';
                  wch      <= (others => '0');
                  state    <= BOUNDARY_ST;
               end if;

            when HALTED_ST =>
               null;
         end case;

         regs <= regs_v;

         -- A hit of the access started now, at the address of the step
         if whit_v /= (whit_v'range => '0') then
            wch    <= wch or whit_v;
            wch_pc <= rep_addr;
         end if;

         if rst_i = '1' then
            state      <= BOUNDARY_ST;
            regs       <= C_REGS_RESET;
            after_go   <= '0';
            brk_wait   <= '0';
            wch        <= (others => '0');
            wch_pc     <= (others => '0');
            halt       <= HALT_NONE;
            fetch_iw   <= '0';
            ibus_cyc_o <= '0';
            ibus_stb_o <= '0';
            dbus_cyc_o <= '0';
            dbus_stb_o <= '0';
         end if;
      end if;
   end process p_fsm;


   -- The report of the step, in the cycle after it completed, when regs
   -- holds its result.
   p_retire : process (all)
   begin
      retire_o          <= C_RETIRE_NONE;
      retire_o.valid    <= '1' when state = RETIRE_ST else '0';
      retire_o.addr     <= rep_addr;
      retire_o.iw       <= iw;
      retire_o.skipped  <= rep_skipped;
      retire_o.regs     <= regs;
      retire_o.mem_we   <= rep_mem_we;
      retire_o.mem_addr <= dbus_addr_o;
      retire_o.mem_data <= dbus_data_o;
      retire_o.halt     <= halt;
   end process p_retire;


   gen_formal : if G_FORMAL generate
      signal dbus_wait : boolean;
   begin
      -- The state has one of its 13 values, each bus is busy in its wait
      -- states and only there, and brk_wait is '1' only in PAUSED_ST.
      -- Without this the k-induction of formal/multicycle.sby starts from
      -- states that reset never leads to, such as a pending fetch in
      -- HALTED_ST.
      dbus_wait <= state = SRC_WAIT_ST or state = DEST_WAIT_ST;

      -- psl default clock is rising_edge(clk_i);

      -- psl f_state      : assert always rst_i = '0' -> state <= HALTED_ST;
      -- psl f_ibus_state : assert always
      --    rst_i = '0' -> (ibus_cyc_o = '1') = (state = FETCH_WAIT_ST);
      -- psl f_dbus_state : assert always
      --    rst_i = '0' -> (dbus_cyc_o = '1') = dbus_wait;
      -- psl f_brk_wait : assert always
      --    rst_i = '0' -> (brk_wait = '1' -> state = PAUSED_ST);
   end generate gen_formal;

end architecture synthesis;
