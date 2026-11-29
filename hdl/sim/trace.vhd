-- Simulation-only trace writer. It prints the core's steps in the format of
-- "niceemu --trace" (emulator/README.md, Trace format), so that the two
-- outputs can be compared with diff.
--
-- THEORY OF OPERATION
-- Everything goes to one file. A console byte is added to the current
-- line, and a newline byte ends it, so console output is mixed in with the
-- trace lines exactly as the emulator mixes them. The emulator writes the
-- byte while it runs the storing instruction, and its trace line after.
--
-- A core may report a step before the bus has accepted its store, or
-- after (src/trace_pkg.vhd, contract d). So the trace line of a step that
-- stored to the console waits for its byte, unless the byte came first,
-- and the lines of the steps after it wait behind it. The end of the run
-- waits for them too. Within a cycle the console byte goes before the
-- step.
--
-- The writer keeps the register values of the step before, and a trace line
-- lists R0-R14 where they differ. R15 is listed only when it is not the
-- address after the instruction's constant words. The writer works that address out from the
-- instruction word itself, as the emulator does, rather than trusting the
-- core's.
--
-- A skipped instruction prints "skipped". The writer still compares the
-- core's registers with the values it expects, those of the step before
-- with R15 at the next instruction, and prints any that differ, and any
-- memory write or halt. The emulator never prints these after "skipped",
-- so a core that changes anything on a skipped instruction fails the
-- comparison. The registers printed at the end of the run are therefore
-- always the core's own.
--
-- When a step halts the processor, or the step count reaches G_MAX_STEPS,
-- the writer prints the "Halted" or "Stopped" line and the registers, as the
-- emulator does at the end of a run. Then it closes the file, raises done_o,
-- and sets status_o to the emulator's exit status: 0 after HALT, 2 after the
-- other halts, and 3 at the step limit.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) retire_i follows the contracts in src/trace_pkg.vhd.
-- b) console_valid_i is '1' for one cycle per byte, in the cycle the data
--    bus accepts the store (sim/wb_mem.vhd).
--
-- RESET
-- Nothing is written while rst_i is '1'. Reset does not clear the step count
-- or the register values: the trace covers one run from the first reset.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;
   use std.textio.all;

   use work.trace_pkg.all;

entity trace is
   generic (
      G_FILE_NAME : string;
      -- False prints only the console output and the end of the run, as
      -- niceemu does without --trace.
      G_TRACE     : boolean  := true;
      -- The step limit of a run. The emulator has none unless -n gives one.
      G_MAX_STEPS : positive := 100_000_000
   );
   port (
      clk_i           : in  std_logic;
      rst_i           : in  std_logic;
      retire_i        : in  t_retire;
      console_valid_i : in  std_logic;
      console_data_i  : in  std_logic_vector(7 downto 0);
      done_o          : out std_logic := '0';
      status_o        : out natural   := 0
   );
end entity trace;

architecture simulation of trace is

   constant C_CONSOLE : std_logic_vector(31 downto 0) := X"FFFFFF00";

   -- Lower-case hex, as the emulator prints it.
   function hex(v : std_logic_vector) return string is
      constant C_DIGITS : string(1 to 16) := "0123456789abcdef";
      constant C_LEN    : natural         := (v'length + 3) / 4;
      variable padded_v : std_logic_vector(C_LEN * 4 - 1 downto 0);
      variable res_v    : string(1 to C_LEN);
   begin
      padded_v := (others => '0');
      padded_v(v'length - 1 downto 0) := v;

      for i in 0 to C_LEN - 1 loop
         res_v(C_LEN - i) := C_DIGITS(to_integer(padded_v(i * 4 + 3 downto i * 4)) + 1);
      end loop;

      return res_v;
   end function hex;

   -- The address after the instruction iw at addr and its constant words
   -- (ISA.md §2.3). Control instructions (bits 27..26 = 11) have none.
   function next_pc(addr : std_logic_vector(31 downto 0);
                    iw   : std_logic_vector(31 downto 0)) return std_logic_vector is
      variable len_v : natural range 1 to 4 := 1;
   begin
      if iw(27 downto 26) /= "11" then
         for i in 0 to 2 loop
            if iw(i * 7 + 5 downto i * 7 + 4) = "11" then
               len_v := len_v + 1;
            end if;
         end loop;
      end if;

      return addr + len_v;
   end function next_pc;

begin

   p_trace : process
      -- A step whose trace line waits: for the console byte of its own
      -- store, or behind a step that does. text is null without G_TRACE.
      type t_held;
      type t_held_ptr is access t_held;
      type t_held is record
         text  : line;
         await : boolean;                       -- Its console byte has not come
         nxt   : t_held_ptr;
      end record t_held;

      file     tf       : text;
      variable l        : line;                 -- Console output and the trace
      variable step_l   : line;                 -- The trace line of one step
      variable end_l    : line;                 -- The line "Halted" or "Stopped"
      variable before_v : t_regs  := C_REGS_RESET;
      variable steps_v  : natural := 0;
      variable status_v : natural;
      variable halt_v   : t_halt;
      variable head_v   : t_held_ptr;           -- The steps that wait, the oldest first
      variable tail_v   : t_held_ptr;
      variable held_v   : t_held_ptr;
      variable early_v  : natural := 0;         -- Console bytes whose steps are not reported yet
      variable await_v  : boolean;
      variable ended_v  : boolean := false;     -- The last step is reported

      -- Print the trace line of a step, if there is one.
      procedure print(variable text : inout line) is
      begin
         if text /= null then
            write(l, text.all);
            writeline(tf, l);
            deallocate(text);
         end if;
      end procedure print;

   begin
      file_open(tf, G_FILE_NAME, write_mode);

      main_loop : loop
         wait until rising_edge(clk_i);

         if rst_i = '0' and console_valid_i = '1' then
            if console_data_i = X"0A" then
               writeline(tf, l);
            else
               write(l, character'val(to_integer(console_data_i)));
            end if;

            if head_v = null then
               -- The step of this byte is not reported yet.
               early_v := early_v + 1;
            else
               -- The byte of the oldest step that waits. Its line follows,
               -- and those behind it, up to the next that waits for a byte.
               head_v.await := false;
               while head_v /= null loop
                  exit when head_v.await;
                  print(head_v.text);
                  held_v := head_v;
                  head_v := head_v.nxt;
                  deallocate(held_v);
               end loop;
            end if;
         end if;

         if rst_i = '0' and retire_i.valid = '1' and not ended_v then
            steps_v := steps_v + 1;
            halt_v  := HALT_NONE;

            write(step_l, hex(retire_i.addr) & " " & hex(retire_i.iw));

            if retire_i.skipped = '1' then
               -- A skipped instruction changes nothing but R15 (ISA.md §3).
               -- Any other change is printed after "skipped", where the
               -- emulator prints nothing, so that the comparison fails.
               write(step_l, string'(" skipped"));
               before_v(15) := next_pc(retire_i.addr, retire_i.iw);
               for i in 0 to 15 loop
                  if retire_i.regs(i) /= before_v(i) then
                     write(step_l, " R" & integer'image(i) & "=" & hex(retire_i.regs(i)));
                  end if;
               end loop;

               if retire_i.mem_we = '1' then
                  write(step_l, " [" & hex(retire_i.mem_addr) & "]=" & hex(retire_i.mem_data));
               end if;

               halt_v := retire_i.halt;
               if halt_v /= HALT_NONE then
                  write(step_l, " " & halt_text(halt_v));
               end if;

               before_v := retire_i.regs;
            else
               for i in 0 to 14 loop
                  if retire_i.regs(i) /= before_v(i) then
                     write(step_l, " R" & integer'image(i) & "=" & hex(retire_i.regs(i)));
                  end if;
               end loop;

               if retire_i.regs(15) /= next_pc(retire_i.addr, retire_i.iw) then
                  write(step_l, " R15=" & hex(retire_i.regs(15)));
               end if;

               if retire_i.mem_we = '1' then
                  write(step_l, " [" & hex(retire_i.mem_addr) & "]=" & hex(retire_i.mem_data));
               end if;

               halt_v := retire_i.halt;
               if halt_v /= HALT_NONE then
                  write(step_l, " " & halt_text(halt_v));
               end if;

               before_v := retire_i.regs;
            end if;

            -- Without G_TRACE, only the console output stays in l.
            if not G_TRACE then
               deallocate(step_l);
            end if;

            -- A step that stored to the console waits for its byte, unless
            -- the byte came before the report.
            await_v := retire_i.skipped = '0' and retire_i.mem_we = '1' and
                       retire_i.mem_addr = C_CONSOLE;
            if await_v and early_v > 0 then
               early_v := early_v - 1;
               await_v := false;
            end if;

            if head_v = null and not await_v then
               print(step_l);
            else
               held_v := new t_held'(text => step_l, await => await_v, nxt => null);
               if head_v = null then
                  head_v := held_v;
               else
                  tail_v.nxt := held_v;
               end if;
               tail_v := held_v;
               step_l := null;
            end if;

            if halt_v /= HALT_NONE then
               write(end_l, "Halted (" & halt_text(halt_v) & ") after " &
                            integer'image(steps_v) & " steps, PC=" & hex(before_v(15)));
               status_v := 0 when halt_v = HALT_HALT else 2;
               ended_v  := true;
            elsif steps_v = G_MAX_STEPS then
               write(end_l, "Stopped at the step limit after " & integer'image(steps_v) &
                            " steps, PC=" & hex(before_v(15)));
               status_v := 3;
               ended_v  := true;
            end if;
         end if;

         -- The run ends once no line waits for a console byte.
         exit main_loop when ended_v and head_v = null;
      end loop main_loop;

      write(l, end_l.all);
      writeline(tf, l);

      for i in 0 to 15 loop
         write(l, "R" & integer'image(i));
         if i < 10 then
            write(l, string'(" "));
         end if;
         write(l, " " & hex(before_v(i)));
         if i mod 4 = 3 then
            writeline(tf, l);
         else
            write(l, string'(" "));
         end if;
      end loop;

      file_close(tf);
      status_o <= status_v;
      done_o   <= '1';
      wait;
   end process p_trace;

end architecture simulation;
