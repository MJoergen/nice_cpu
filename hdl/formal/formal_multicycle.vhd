-- The multi-cycle core with the checkers of its bus ports, for
-- SymbiYosys. Every input is free, so the solver tries every slave, every
-- pause, and every instruction stream that keeps to the checkers'
-- assumptions.
--
-- THEORY OF OPERATION
-- core_check holds the checkers and the rules of a stopped core: the core
-- goes quiet when it halts or pauses, and stays quiet until reset or until
-- it goes on; regs_o does not change while paused, but for a register
-- write on its free port, with ISA.md §4.3 applied; and once the core goes
-- on, it reports a step on retire_o before it pauses again (MICROARCH.md
-- §6.1). The last holds as the core does not pause while after_go is '1',
-- and only a report clears that. Two breakpoints and two watchpoints,
-- with free addresses and enable bits: the core pauses without pause_i
-- only when R15 was an enabled breakpoint or after a step that hit a
-- watchpoint, and then stays paused until pause_i has been '1', right
-- after the step that hit. Two assertions here tie the checkers' counts
-- to the core's buses, and two tie a hit to the address of its step, for
-- the k-induction. The cover shows a go on from a breakpoint.
--
-- RESET
-- The first cycle is a reset, so the core starts from the state of
-- ISA.md §8.1.

library ieee;
   use ieee.std_logic_1164.all;

   use work.trace_pkg.all;

entity formal_multicycle is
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
end entity formal_multicycle;

architecture synthesis of formal_multicycle is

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
   signal ibus_wait : natural range 0 to 2;
   signal dbus_wait : natural range 0 to 2;
   signal own       : boolean;

   constant C_BREAKS  : natural := 2;
   constant C_WATCHES : natural := 2;

   signal wch_hit : std_logic_vector(C_WATCHES_MAX - 1 downto 0);
   signal wch_pc  : std_logic_vector(31 downto 0);
   -- The address of the last step reported, from core_check, and the
   -- step reported in the cycle before
   signal last     : std_logic_vector(31 downto 0);
   signal retire_d : std_logic := '0';

begin

   -- psl default clock is rising_edge(clk_i);
   -- psl f_initial_reset : assume rst_i;

   -- The core makes one request at a time, and holds CYC until its ACK. So
   -- a request waits for its ACK exactly while CYC is high and STB low.
   -- psl f_ibus_wait : assert always rst_i = '0' ->
   --    (ibus_wait = 1) = (ibus_cyc = '1' and ibus_stb = '0');
   -- psl f_dbus_wait : assert always rst_i = '0' ->
   --    (dbus_wait = 1) = (dbus_cyc = '1' and dbus_stb = '0');

   -- A hit is of the step at retire.addr, which the core reports at its
   -- end, until it pauses after it, and the cycle after a report the
   -- address is still that of the step reported. So f_wch_last of
   -- core_check is inductive.
   -- psl f_wch_step : assert always
   --    (rst_i = '0' and wch_hit /= (wch_hit'range => '0') and paused = '0') ->
   --    wch_pc = retire.addr;
   -- psl f_last_step : assert always (rst_i = '0' and retire_d = '1') -> last = retire.addr;

   -- psl c_brk_go : cover {own; (paused = '1')[*]; paused = '0' and rst_i = '0'};


   i_multicycle : entity work.multicycle
      generic map (
         G_FORMAL  => true,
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
         reg_we_i      => reg_we_i,
         reg_idx_i     => reg_idx_i,
         reg_data_i    => reg_data_i,
         halted_o      => halted,
         halt_reason_o => reason,
         instret_o     => instret,
         regs_o        => regs,
         retire_o      => retire
      ); -- i_multicycle


   i_core_check : entity work.core_check
      generic map (
         G_IBUS_PENDING => 1,
         G_DBUS_PENDING => 1,
         G_BREAKS       => C_BREAKS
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
         reg_we_i     => reg_we_i,
         reg_idx_i    => reg_idx_i,
         reg_data_i   => reg_data_i,
         ibus_wait_o  => ibus_wait,
         dbus_wait_o  => dbus_wait,
         own_o        => own,
         last_o       => last
      ); -- i_core_check

   p_retire_d : process (clk_i)
   begin
      if rising_edge(clk_i) then
         retire_d <= retire.valid and not rst_i;
      end if;
   end process p_retire_d;

end architecture synthesis;
