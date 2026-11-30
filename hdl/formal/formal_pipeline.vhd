-- The pipelined core with the checkers of its bus ports, for SymbiYosys.
-- Every input is free, so the solver tries every slave, every pause, and
-- every instruction stream that keeps to the checkers' assumptions.
--
-- THEORY OF OPERATION
-- core_check holds the checkers and the rules of a stopped core. Besides
-- their assertions, the core's own, in its process
-- p_check, hold here: no two instructions counted on instret_o in one
-- cycle, no read of PREPARE on the bus together with a store of WRITE,
-- and no flush while a data read waits to be issued or its data is owed.
-- The last is the data access rule of MICROARCH.md §9: every data read
-- belongs to an instruction that retires. So do the properties of FETCH
-- under G_FORMAL, and the properties of the halt and the pause that
-- formal_multicycle proves of the multi-cycle core: the core goes quiet
-- when it halts or pauses and stays quiet until reset or until it goes
-- on, regs_o does not change while paused but for a register write on its
-- free port, and once the core goes on it
-- reports a step before it pauses again. Two breakpoints, with free
-- addresses and enable bits that change only in a reset, as a change
-- while the core runs may miss an instruction (src/pipeline.vhd), and two
-- watchpoints with free addresses and enable bits: the core pauses
-- without pause_i only when R15 was an enabled breakpoint or after a step
-- that hit a watchpoint, and then stays paused until pause_i has been
-- '1'; it pauses right after the step that hit, with no step between,
-- which PREPARE's hold of the reads for a watchpoint ensures; the hits
-- hold while it is paused and are gone once it goes on; and it never runs an
-- instruction at an enabled breakpoint without a stop first, but as the
-- first step after pause_i was '1'. The pipeline is too deep for
-- k-induction without many invariants, so pipeline.sby checks a bounded
-- number of cycles from reset, and from a core paused at reset
-- (G_PAUSED, below). formal_pipe_write proves the last for
-- every cycle at the level of WRITE. That a halted core makes no data
-- access holds for every cycle too, by the proofs of WRITE's halt,
-- PREPARE's f_rd_run, and the definition of halted_o.
--
-- REGISTER WRITES
-- A register write comes only while the core is paused and pause_i is
-- '1', contract e) of src/pipeline.vhd. G_REG_WRITES false ties reg_we_i
-- to '0', for the bmc task of pipeline.sby, which is many times slower
-- with the write.
--
-- RESET
-- The first cycle is a reset, so the core starts from the state of
-- ISA.md §8.1. G_PAUSED leaves the core paused after it, as after a pause
-- on pause_i, for the bmc_paused task of pipeline.sby: a step after a
-- pause comes some 8 cycles earlier than from a running core, and so
-- inside the bound, with the go on's exemption from a breakpoint and its
-- report before the next pause.

library ieee;
   use ieee.std_logic_1164.all;

   use work.nice_pkg.all;
   use work.trace_pkg.all;

entity formal_pipeline is
   generic (
      -- false ties reg_we_i to '0'
      G_REG_WRITES : boolean := true;
      -- The core is paused after a reset
      G_PAUSED     : boolean := false
   );
   port (
      clk_i        : in  std_logic;
      rst_i        : in  std_logic;
      ibus_stall_i : in  std_logic;
      ibus_ack_i   : in  std_logic;
      ibus_data_i  : in  std_logic_vector(63 downto 0);
      dbus_stall_i : in  std_logic;
      dbus_ack_i   : in  std_logic;
      dbus_data_i  : in  std_logic_vector(31 downto 0);
      pause_i      : in  std_logic;
      brk_addr_i   : in  t_brk_addrs;
      brk_en_i     : in  std_logic_vector(C_BREAKS_MAX - 1 downto 0);
      wch_addr_i   : in  t_wch_addrs;
      wch_en_i     : in  std_logic_vector(2 * C_WATCHES_MAX - 1 downto 0);
      reg_we_i     : in  std_logic;
      reg_idx_i    : in  std_logic_vector(3 downto 0);
      reg_data_i   : in  std_logic_vector(31 downto 0)
   );
end entity formal_pipeline;

architecture synthesis of formal_pipeline is

   signal ibus_cyc  : std_logic;
   signal ibus_stb  : std_logic;
   signal ibus_addr : std_logic_vector(30 downto 0);
   signal dbus_cyc  : std_logic;
   signal dbus_stb  : std_logic;
   signal dbus_we   : std_logic;
   signal dbus_addr : std_logic_vector(31 downto 0);
   signal dbus_data : std_logic_vector(31 downto 0);
   signal paused    : std_logic;
   signal halted    : std_logic;
   signal reason    : t_halt;
   signal instret   : std_logic;
   signal retire    : t_retire;
   signal regs      : t_regs;
   signal reg_we    : std_logic;

   constant C_BREAKS  : natural := 2;
   constant C_WATCHES : natural := 2;

   signal wch_hit : std_logic_vector(C_WATCHES_MAX - 1 downto 0);
   signal wch_pc  : std_logic_vector(31 downto 0);

   -- The breakpoints of the cycle before
   signal brk_addr_d : t_brk_addrs;
   signal brk_en_d   : std_logic_vector(C_BREAKS_MAX - 1 downto 0);
   -- pause_i has been '1' since the last step was reported, or since a
   -- reset with G_PAUSED
   signal asked_r    : std_logic := '0';

   -- addr is an enabled breakpoint.
   function hit(addrs : t_brk_addrs;
                en    : std_logic_vector;
                addr  : std_logic_vector(31 downto 0)) return boolean is
   begin
      for i in 0 to C_BREAKS - 1 loop
         if en(i) = '1' and addrs(i) = addr then
            return true;
         end if;
      end loop;
      return false;
   end function hit;

begin

   reg_we <= reg_we_i when G_REG_WRITES else '0';

   -- psl default clock is rising_edge(clk_i);
   -- psl f_initial_reset : assume rst_i;

   -- The breakpoints change only in a reset.
   -- psl f_brk_stable : assume always rst_i = '0' ->
   --    (brk_addr_i(0 to C_BREAKS - 1) = brk_addr_d(0 to C_BREAKS - 1) and
   --     brk_en_i(C_BREAKS - 1 downto 0) = brk_en_d(C_BREAKS - 1 downto 0));

   -- A register write comes only while the core is paused and pause_i is
   -- '1', as contract e) of src/pipeline.vhd asks.
   -- psl f_reg_paused : assume always reg_we_i = '1' -> (paused = '1' and pause_i = '1');

   -- No instruction at a breakpoint runs without a stop first, but the
   -- first after pause_i was '1'.
   -- psl f_brk_miss : assert always
   --    (rst_i = '0' and retire.valid = '1' and asked_r = '0') ->
   --    not hit(brk_addr_i, brk_en_i, retire.addr);


   -- From a core paused at reset, it goes on, reports a step, and pauses
   -- again, so the bound of bmc_paused holds the end of f_go_report.
   gen_paused : if G_PAUSED generate
      -- psl c_go_pause : cover {rst_i = '0' and paused = '1';
      --    (rst_i = '0' and paused = '0')[+];
      --    rst_i = '0' and paused = '1'};
   end generate gen_paused;


   i_pipeline : entity work.pipeline
      generic map (
         G_FORMAL  => true,
         G_PAUSED  => G_PAUSED,
         G_BREAKS  => C_BREAKS,
         G_WATCHES => C_WATCHES
      )
      port map (
         clk_i         => clk_i,
         rst_i         => rst_i,
         ibus_cyc_o    => ibus_cyc,
         ibus_stb_o    => ibus_stb,
         ibus_stall_i  => ibus_stall_i,
         ibus_ack_i    => ibus_ack_i,
         ibus_addr_o   => ibus_addr,
         ibus_data_i   => ibus_data_i,
         dbus_cyc_o    => dbus_cyc,
         dbus_stb_o    => dbus_stb,
         dbus_stall_i  => dbus_stall_i,
         dbus_ack_i    => dbus_ack_i,
         dbus_we_o     => dbus_we,
         dbus_addr_o   => dbus_addr,
         dbus_data_o   => dbus_data,
         dbus_data_i   => dbus_data_i,
         pause_i       => pause_i,
         paused_o      => paused,
         brk_addr_i    => brk_addr_i,
         brk_en_i      => brk_en_i,
         wch_addr_i    => wch_addr_i,
         wch_en_i      => wch_en_i,
         wch_hit_o     => wch_hit,
         wch_pc_o      => wch_pc,
         reg_we_i      => reg_we,
         reg_idx_i     => reg_idx_i,
         reg_data_i    => reg_data_i,
         halted_o      => halted,
         halt_reason_o => reason,
         instret_o     => instret,
         regs_o        => regs,
         retire_o      => retire,
         stats_o       => open
      ); -- i_pipeline


   i_core_check : entity work.core_check
      generic map (
         G_IBUS_PENDING => 8,
         G_DBUS_PENDING => 4,
         G_BREAKS       => C_BREAKS,
         G_PAUSED       => G_PAUSED
      )
      port map (
         clk_i        => clk_i,
         rst_i        => rst_i,
         ibus_cyc_i   => ibus_cyc,
         ibus_stb_i   => ibus_stb,
         ibus_stall_i => ibus_stall_i,
         ibus_ack_i   => ibus_ack_i,
         ibus_addr_i  => ibus_addr,
         dbus_cyc_i   => dbus_cyc,
         dbus_stb_i   => dbus_stb,
         dbus_stall_i => dbus_stall_i,
         dbus_ack_i   => dbus_ack_i,
         dbus_we_i    => dbus_we,
         dbus_addr_i  => dbus_addr,
         dbus_data_i  => dbus_data,
         pause_i      => pause_i,
         paused_i     => paused,
         halted_i     => halted,
         reason_i     => reason,
         retire_i     => retire,
         regs_i       => regs,
         brk_addr_i   => brk_addr_i,
         brk_en_i     => brk_en_i,
         wch_hit_i    => wch_hit,
         wch_pc_i     => wch_pc,
         reg_we_i     => reg_we,
         reg_idx_i    => reg_idx_i,
         reg_data_i   => reg_data_i,
         ibus_wait_o  => open,
         dbus_wait_o  => open,
         own_o        => open,
         last_o       => open
      ); -- i_core_check


   -- The breakpoints of the cycle before, and asked_r
   p_brk_d : process (clk_i)
   begin
      if rising_edge(clk_i) then
         brk_addr_d <= brk_addr_i;
         brk_en_d   <= brk_en_i;
         if pause_i = '1' then
            asked_r <= '1';
         elsif retire.valid = '1' then
            asked_r <= '0';
         end if;
         -- A pause on pause_i, with G_PAUSED
         if rst_i = '1' then
            asked_r <= to_sl(G_PAUSED);
         end if;
      end if;
   end process p_brk_d;

end architecture synthesis;
