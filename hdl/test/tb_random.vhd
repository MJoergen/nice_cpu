-- A self-checking test of src/random.vhd, the word of random numbers.
--
-- THEORY OF OPERATION
-- Four generators run from the load: i_zero and i_ref with their input
-- at 0, i_one with one bit of input, and i_wide with 96, the most. All four read in
-- every cycle from the first, so the read accepted at the clock edge k
-- returns the word of cycle k - 1, the cycles counted from 0 at the load.
-- The checks:
-- * The words of i_zero of cycles 36 to 39 are the first 16 bytes of
--   eSTREAM's key stream of Trivium for the key 0 and the IV 0,
--   FBE0BF26 5859051B 517A2E4E 239FC97F, bit 0 of each byte first. Those
--   of cycles 0 and 2 are 0x00000007 and 0xC0000018.
-- * The key stream of cycle 1 is 32 zeros, which reads as 1.
-- * A pulse of one cycle on an input bit, in cycle 10, leaves the words
--   up to cycle 11 as they were, and changes every word from cycle 15
--   on, of 105 checked. i_one takes the pulse on its bit 0, the first
--   new bit of s1-s93, and i_wide on its bit 95, the last new bit of
--   s178-s288. A model of the cipher in Python gave the cycles.
-- * The first word that each pulse changes is the one that the model
--   gives: that of cycle 13 for i_one, and of cycle 12 for i_wide. With
--   the pulse in the bit of the state beside it, both are other words.
-- * STALL is low, and every request is acknowledged in the next cycle.
-- * A write to i_zero is ignored: it keeps the data of the last read,
--   and the words after it are those of i_ref, which gets no write.
-- * A reset of i_zero drops the ACK owed, and leaves the generator: the
--   words after it are those of i_ref, which gets no reset.
-- The run stops with status 0 when every check passes, and 1 at the first
-- that fails.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;

   use std.env.all;

entity tb_random is
end entity tb_random;

architecture simulation of tb_random is

   constant C_CYCLES : natural := 120;

   type     t_words is array (natural range <>) of std_logic_vector(31 downto 0);
   constant C_STREAM : t_words(36 to 39) :=
   (
      X"26BFE0FB",
      X"1B055958",
      X"4E2E7A51",
      X"7FC99F23"
   );

   signal clk : std_logic;
   signal rst : std_logic := '0';

   signal cyc       : std_logic := '1';
   signal stb       : std_logic := '1';
   signal we        : std_logic := '0';
   signal pulse     : std_logic := '0';
   signal pulse_one : std_logic_vector(0 downto 0);
   signal pulse_96  : std_logic_vector(95 downto 0);

   signal stall_zero : std_logic;
   signal ack_zero   : std_logic;
   signal data_zero  : std_logic_vector(31 downto 0);
   signal stall_one  : std_logic;
   signal ack_one    : std_logic;
   signal data_one   : std_logic_vector(31 downto 0);
   signal stall_wide : std_logic;
   signal ack_wide   : std_logic;
   signal data_wide  : std_logic_vector(31 downto 0);
   signal stall_ref  : std_logic;
   signal ack_ref    : std_logic;
   signal data_ref   : std_logic_vector(31 downto 0);

begin

   p_clk : process
   begin
      clk <= '1', '0' after 5 ns;
      wait for 10 ns;
   end process p_clk;

   pulse_one <= (0 => pulse);
   pulse_96  <= (95 => pulse, others => '0');


   i_zero : entity work.random
      port map (
         clk_i      => clk,
         rst_i      => rst,
         entropy_i  => "0",
         wb_cyc_i   => cyc,
         wb_stb_i   => stb,
         wb_stall_o => stall_zero,
         wb_ack_o   => ack_zero,
         wb_we_i    => we,
         wb_data_o  => data_zero
      ); -- i_zero


   i_one : entity work.random
      port map (
         clk_i      => clk,
         rst_i      => '0',
         entropy_i  => pulse_one,
         wb_cyc_i   => cyc,
         wb_stb_i   => stb,
         wb_stall_o => stall_one,
         wb_ack_o   => ack_one,
         wb_we_i    => '0',
         wb_data_o  => data_one
      ); -- i_one


   i_wide : entity work.random
      generic map (
         G_ENTROPY_BITS => 96
      )
      port map (
         clk_i      => clk,
         rst_i      => '0',
         entropy_i  => pulse_96,
         wb_cyc_i   => cyc,
         wb_stb_i   => stb,
         wb_stall_o => stall_wide,
         wb_ack_o   => ack_wide,
         wb_we_i    => '0',
         wb_data_o  => data_wide
      ); -- i_wide


   i_ref : entity work.random
      port map (
         clk_i      => clk,
         rst_i      => '0',
         entropy_i  => "0",
         wb_cyc_i   => cyc,
         wb_stb_i   => stb,
         wb_stall_o => stall_ref,
         wb_ack_o   => ack_ref,
         wb_we_i    => '0',
         wb_data_o  => data_ref
      ); -- i_ref


   p_test : process

      variable zero_v : t_words(0 to C_CYCLES - 1);
      variable one_v  : t_words(0 to C_CYCLES - 1);
      variable wide_v : t_words(0 to C_CYCLES - 1);

      procedure fail(msg : string) is
      begin
         report "tb_random: " & msg
            severity error;
         stop(1);
      end procedure fail;

      procedure check(got : std_logic_vector(31 downto 0); want : std_logic_vector(31 downto 0);
                      what : string) is
      begin
         if got /= want then
            fail(what & ": got " & to_hstring(got) & ", want " & to_hstring(want));
         end if;
      end procedure check;

   begin
      -- Read in every cycle. The pulse is high in cycle 10, between the
      -- edges 10 and 11.
      for k in 1 to C_CYCLES loop
         wait until rising_edge(clk);
         pulse <= '1' when k = 10 else '0';
         wait for 1 ns;
         if stall_zero /= '0' or stall_one /= '0' or stall_wide /= '0' then
            fail("STALL is high");
         end if;
         if ack_zero /= '1' or ack_one /= '1' or ack_wide /= '1' then
            fail("no ACK in the cycle after the request");
         end if;
         zero_v(k - 1) := data_zero;
         one_v(k - 1)  := data_one;
         wide_v(k - 1) := data_wide;
      end loop;

      check(zero_v(0), X"00000007", "the word of cycle 0");
      check(zero_v(1), X"00000001", "the word of cycle 1, 32 zeros, read as 1");
      check(zero_v(2), X"C0000018", "the word of cycle 2");

      for c in C_STREAM'range loop
         check(zero_v(c), C_STREAM(c), "eSTREAM's key stream, cycle " & to_string(c));
      end loop;

      for c in 0 to 11 loop
         check(one_v(c), zero_v(c), "the word of i_one before the pulse, cycle " & to_string(c));
         check(wide_v(c), zero_v(c), "the word of i_wide before the pulse, cycle " & to_string(c));
      end loop;

      -- The first word that each pulse changes, which holds the bit of the
      -- state that takes it.
      check(one_v(12), zero_v(12), "the word of i_one, cycle 12");
      check(one_v(13), X"A3BDD998", "the first word that the pulse of i_one changes, cycle 13");
      check(wide_v(12), X"84ABFC37", "the first word that the pulse of i_wide changes, cycle 12");

      for c in 15 to C_CYCLES - 1 loop
         if one_v(c) = zero_v(c) then
            fail("the pulse of i_one left the word of cycle " & to_string(c));
         end if;
         if wide_v(c) = zero_v(c) then
            fail("the pulse of i_wide left the word of cycle " & to_string(c));
         end if;
      end loop;

      -- A write is ignored, while i_ref reads.
      we <= '1';
      wait until rising_edge(clk);
      we <= '0';
      wait for 1 ns;
      if ack_zero /= '1' then
         fail("no ACK of the write");
      end if;
      check(data_zero, zero_v(C_CYCLES - 1), "the data after a write");

      -- A reset in the cycle of a request drops its ACK.
      rst <= '1';
      wait until rising_edge(clk);
      rst <= '0';
      wait for 1 ns;
      if ack_zero /= '0' then
         fail("an ACK after a reset");
      end if;

      for k in 1 to 20 loop
         wait until rising_edge(clk);
         wait for 1 ns;
         if ack_zero /= '1' or ack_ref /= '1' then
            fail("no ACK after the reset");
         end if;
         check(data_zero, data_ref, "the word after a write and a reset");
      end loop;

      report "tb_random: all checks passed";
      stop(0);
   end process p_test;

end architecture simulation;
