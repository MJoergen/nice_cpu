-- The interface between the core and the trace writer, sim/trace.vhd.
--
-- THEORY OF OPERATION
-- The core reports each step as it retires it, in a t_retire. A step is one
-- instruction, skipped or not, as in the emulator. The report carries the
-- register values after the step, not the register writes. The trace
-- writer keeps the values of the step before and prints the registers whose
-- values differ, which is what "niceemu --trace" prints. So the core need
-- not count or order its register writes, and a write of an unchanged value
-- prints nothing, as in the emulator.
--
-- A step makes at most one memory write: the destination of an instruction.
--
-- INTERFACE CONTRACTS -- these are requirements on the core:
-- a) valid is '1' for one cycle per step, in program order.
-- b) regs holds R0-R15 as getReg would read them: R0 is 0, and bit 24 of R14
--    is 1 (ISA.md §4.3).
-- c) For a skipped instruction, regs holds the values before the step, with
--    R15 at the address after the instruction's constant words. mem_we is
--    '0' and halt is HALT_NONE. The trace writer prints any departure, so
--    that the comparison with the emulator fails.
-- d) A store to the console is accepted on the data bus once, before its
--    step is reported, in that cycle, or later, and the stores of the
--    steps reach the bus in program order. The trace writer holds the
--    line of the step until its byte has come, so that the byte comes
--    before the line, as in the emulator.
--
-- The report is for the trace writer, in simulation. The event counters
-- (src/perf.vhd) read valid, skipped, and iw of it, on an FPGA too. The
-- pipelined core forms it from WRITE's next state, before the register,
-- so the paths of regs are among the longest of the core. A design on an
-- FPGA reads the registers from regs_o instead, and the halt reason from
-- halt_reason_o. So t_halt is a port type of both cores too, and t_regs
-- the type of regs_o.

library ieee;
   use ieee.std_logic_1164.all;

package trace_pkg is

   -- The reasons for a halt, as in emulator/src/cpu.zig.
   type t_halt is (
      HALT_NONE,
      HALT_HALT,
      HALT_RESERVED
   );

   type t_regs is array (0 to 15) of std_logic_vector(31 downto 0);

   -- The most breakpoints a core has (doc/DEBUG.md §6)
   constant C_BREAKS_MAX : natural := 8;

   -- Their addresses. A core with G_BREAKS = N uses 0 to N - 1.
   type t_brk_addrs is array (0 to C_BREAKS_MAX - 1) of std_logic_vector(31 downto 0);

   -- The most watchpoints a core has (doc/DEBUG.md §6)
   constant C_WATCHES_MAX : natural := 4;

   -- Their addresses. A core with G_WATCHES = N uses 0 to N - 1. Their
   -- enable bits are two each: bit 2i for the reads of watchpoint i, and
   -- bit 2i + 1 for its writes.
   type t_wch_addrs is array (0 to C_WATCHES_MAX - 1) of std_logic_vector(31 downto 0);

   type t_retire is record
      valid    : std_logic;
      addr     : std_logic_vector(31 downto 0);   -- Address of the instruction word
      iw       : std_logic_vector(31 downto 0);   -- The instruction word
      skipped  : std_logic;                       -- The condition was false
      regs     : t_regs;                          -- R0-R15 after the step
      mem_we   : std_logic;                       -- The step wrote memory
      mem_addr : std_logic_vector(31 downto 0);
      mem_data : std_logic_vector(31 downto 0);
      halt     : t_halt;                          -- The step halted the processor
   end record t_retire;

   -- The register values after reset (ISA.md §8.1).
   constant C_REGS_RESET : t_regs := (14 => X"01000000", others => (others => '0'));

   constant C_RETIRE_NONE : t_retire := (
      valid    => '0',
      addr     => (others => '0'),
      iw       => (others => '0'),
      skipped  => '0',
      regs     => C_REGS_RESET,
      mem_we   => '0',
      mem_addr => (others => '0'),
      mem_data => (others => '0'),
      halt     => HALT_NONE
   );

   -- The text the emulator prints for each reason.
   function halt_text(halt : t_halt) return string;

   -- The code of each reason in the halt reason register of DEBUG.md §6,
   -- 0 for HALT_NONE. Code 5, the emulator's step limit, has no value here,
   -- and no reason has the codes 3 and 4.
   function halt_code(halt : t_halt) return std_logic_vector;

end package trace_pkg;

package body trace_pkg is

   function halt_text(halt : t_halt) return string is
   begin
      case halt is
         when HALT_NONE     => return "running";
         when HALT_HALT     => return "HALT";
         when HALT_RESERVED => return "reserved control instruction";
      end case;
   end function halt_text;

   function halt_code(halt : t_halt) return std_logic_vector is
   begin
      case halt is
         when HALT_NONE     => return "000";
         when HALT_HALT     => return "001";
         when HALT_RESERVED => return "010";
      end case;
   end function halt_code;

end package body trace_pkg;
