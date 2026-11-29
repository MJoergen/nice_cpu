-- A test of the trace writer and the memory model, before there is a core.
--
-- THEORY OF OPERATION
-- The process p_core stands in for the core and runs test/trace.nasm. For
-- each step it fetches the instruction word through
-- the instruction bus, makes the step's data accesses on the data bus, and
-- reports the step to sim/trace.vhd. A store goes on the bus before its
-- step is reported, as in the multi-cycle core, but for the last store to
-- the console, which goes on the bus after the report of the step behind
-- it, the halt, as a store of the pipelined core may (src/trace_pkg.vhd,
-- contract d). The register values and memory writes
-- of each step are written out by hand below, from the comments in
-- trace.nasm. The Makefile compares the output with that of niceemu on
-- the same program, with and without -t, and with the step limits that
-- G_MAX_STEPS sets.
--
-- So the instruction words and the console bytes come from the memory
-- model, and the format comes from the trace writer. Only the effects
-- of each instruction are given here.

library ieee;
   use ieee.std_logic_1164.all;

   use std.env.all;

   use work.trace_pkg.all;

entity tb_trace is
   generic (
      G_BIN_FILE   : string;
      G_TRACE_FILE : string;
      G_TRACE      : boolean  := true;
      G_MAX_STEPS  : positive := 100_000_000
   );
end entity tb_trace;

architecture simulation of tb_trace is

   signal clk : std_logic;
   signal rst : std_logic;

   signal ibus_cyc   : std_logic := '0';
   signal ibus_stb   : std_logic := '0';
   signal ibus_stall : std_logic;
   signal ibus_ack   : std_logic;
   signal ibus_addr  : std_logic_vector(30 downto 0) := (others => '0');
   signal ibus_data  : std_logic_vector(63 downto 0);

   signal dbus_cyc      : std_logic := '0';
   signal dbus_stb      : std_logic := '0';
   signal dbus_stall    : std_logic;
   signal dbus_ack      : std_logic;
   signal dbus_we       : std_logic := '0';
   signal dbus_addr     : std_logic_vector(31 downto 0) := (others => '0');
   signal dbus_data_out : std_logic_vector(31 downto 0);
   signal dbus_data_in  : std_logic_vector(31 downto 0);

   signal console_valid : std_logic;
   signal console_data  : std_logic_vector(7 downto 0);

   signal retire : t_retire := C_RETIRE_NONE;
   signal done   : std_logic;
   signal status : natural;

begin

   p_clk : process
   begin
      clk <= '1', '0' after 5 ns;
      wait for 10 ns;
   end process p_clk;


   p_rst : process
   begin
      rst <= '1';
      wait for 100 ns;
      wait until rising_edge(clk);
      rst <= '0';
      wait;
   end process p_rst;


   i_wb_mem : entity work.wb_mem
      generic map (
         G_INIT_FILE => G_BIN_FILE
      )
      port map (
         clk_i           => clk,
         rst_i           => rst,
         ibus_cyc_i      => ibus_cyc,
         ibus_stb_i      => ibus_stb,
         ibus_stall_o    => ibus_stall,
         ibus_ack_o      => ibus_ack,
         ibus_addr_i     => ibus_addr,
         ibus_data_o     => ibus_data,
         dbus_cyc_i      => dbus_cyc,
         dbus_stb_i      => dbus_stb,
         dbus_stall_o    => dbus_stall,
         dbus_ack_o      => dbus_ack,
         dbus_we_i       => dbus_we,
         dbus_addr_i     => dbus_addr,
         dbus_data_i     => dbus_data_out,
         dbus_data_o     => dbus_data_in,
         console_valid_o => console_valid,
         console_data_o  => console_data
      ); -- i_wb_mem


   i_trace : entity work.trace
      generic map (
         G_FILE_NAME => G_TRACE_FILE,
         G_TRACE     => G_TRACE,
         G_MAX_STEPS => G_MAX_STEPS
      )
      port map (
         clk_i           => clk,
         rst_i           => rst,
         retire_i        => retire,
         console_valid_i => console_valid,
         console_data_i  => console_data,
         done_o          => done,
         status_o        => status
      ); -- i_trace


   p_core : process
      variable regs_v : t_regs := C_REGS_RESET;
      variable iw_v   : std_logic_vector(31 downto 0);
      variable step_v : t_retire;
      -- A store that is reported and not yet on the bus
      variable late_we_v   : std_logic := '0';
      variable late_addr_v : std_logic_vector(31 downto 0);
      variable late_data_v : std_logic_vector(31 downto 0);

      -- One Wishbone read on the instruction bus, of the pair that holds the
      -- word at addr. It keeps that word.
      procedure fetch(addr : std_logic_vector(31 downto 0)) is
      begin
         ibus_cyc  <= '1';
         ibus_stb  <= '1';
         ibus_addr <= addr(31 downto 1);
         wait until rising_edge(clk) and ibus_stall = '0';
         ibus_stb  <= '0';
         wait until rising_edge(clk) and ibus_ack = '1';
         ibus_cyc  <= '0';
         if addr(0) = '1' then
            iw_v := ibus_data(63 downto 32);
         else
            iw_v := ibus_data(31 downto 0);
         end if;
      end procedure fetch;

      -- One Wishbone access on the data bus.
      procedure access_data(we   : std_logic;
                            addr : std_logic_vector(31 downto 0);
                            data : std_logic_vector(31 downto 0)) is
      begin
         dbus_cyc      <= '1';
         dbus_stb      <= '1';
         dbus_we       <= we;
         dbus_addr     <= addr;
         dbus_data_out <= data;
         wait until rising_edge(clk) and dbus_stall = '0';
         dbus_stb      <= '0';
         wait until rising_edge(clk) and dbus_ack = '1';
         dbus_cyc      <= '0';
      end procedure access_data;

      -- Report a step for one cycle.
      procedure report_step(step : t_retire) is
      begin
         retire       <= step;
         retire.valid <= '1';
         wait until rising_edge(clk);
         retire.valid <= '0';
      end procedure report_step;

      -- An instruction at addr, leaving the registers at regs_v. A store,
      -- if any, goes on the data bus before the step is reported, or with
      -- late after the report of the next step.
      procedure instruction(addr     : std_logic_vector(31 downto 0);
                            skipped  : std_logic                     := '0';
                            mem_we   : std_logic                     := '0';
                            mem_addr : std_logic_vector(31 downto 0) := X"00000000";
                            mem_data : std_logic_vector(31 downto 0) := X"00000000";
                            halt     : t_halt                        := HALT_NONE;
                            late     : boolean                       := false) is
      begin
         fetch(addr);
         if mem_we = '1' and not late then
            access_data('1', mem_addr, mem_data);
         end if;
         step_v          := C_RETIRE_NONE;
         step_v.addr     := addr;
         step_v.iw       := iw_v;
         step_v.skipped  := skipped;
         step_v.regs     := regs_v;
         step_v.mem_we   := mem_we;
         step_v.mem_addr := mem_addr;
         step_v.mem_data := mem_data;
         step_v.halt     := halt;
         report_step(step_v);
         if late_we_v = '1' then
            access_data('1', late_addr_v, late_data_v);
         end if;
         late_we_v   := mem_we when late else '0';
         late_addr_v := mem_addr;
         late_data_v := mem_data;
      end procedure instruction;

   begin
      wait until rising_edge(clk) and rst = '0';

      -- 0: MOVE @0x50, 7
      regs_v(15) := X"00000003";
      instruction(X"00000000", mem_we => '1', mem_addr => X"00000050", mem_data => X"00000007");

      -- 1: MOVE @CONSOLE, 0x48
      regs_v(15) := X"00000006";
      instruction(X"00000003", mem_we => '1', mem_addr => X"FFFFFF00", mem_data => X"00000048");

      -- 2: JMP skip, the jump of one word
      regs_v(15) := X"00000008";
      instruction(X"00000006");

      -- 3: ?Z MOVE R1, 1, skipped. Only R15 changes.
      regs_v(15) := X"0000000A";
      instruction(X"00000008", skipped => '1');

      -- 4: DEC[M] R2, R2: 0 - 1 sets X, C, and N.
      regs_v(2)  := X"FFFFFFFF";
      regs_v(14) := X"17000000";
      regs_v(15) := X"0000000B";
      instruction(X"0000000A");

      -- 5: MOVE @CONSOLE, 10. The store goes on the bus after the halt is
      -- reported, and the writer holds both lines and the end of the run
      -- for its byte.
      regs_v(15) := X"0000000E";
      instruction(X"0000000B",
                  mem_we   => '1',
                  mem_addr => X"FFFFFF00",
                  mem_data => X"0000000A",
                  late     => true);

      -- 6: control command 31, reserved
      regs_v(15) := X"0000000F";
      instruction(X"0000000E", halt => HALT_RESERVED);
      wait;
   end process p_core;


   -- The trace writer may stop the run before p_core has finished, at
   -- G_MAX_STEPS.
   p_finish : process
   begin
      wait until done = '1';
      stop(status);
   end process p_finish;


   p_watchdog : process
   begin
      wait for 100 us;
      report "tb_trace: the trace writer did not finish"
         severity failure;
   end process p_watchdog;

end architecture simulation;
