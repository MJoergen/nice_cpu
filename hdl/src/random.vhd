-- The word of random numbers of DEVICES.md §15, RANDOM: one word of I/O
-- with 32 bits that cannot be predicted, never 0.
--
-- THEORY OF OPERATION
-- The generator is Trivium, the stream cipher of eSTREAM's hardware
-- portfolio (De Cannière and Preneel), with its 288 bits of state s1 to
-- s288 as the paper numbers them. One step of the cipher computes a bit
-- of the key stream, z = s66 + s93 + s162 + s177 + s243 + s288, and
-- three new bits, which it shifts into its three registers, s1-s93,
-- s94-s177, and s178-s288. The generator takes 32 steps in every cycle,
-- and the word of the cycle is the 32 bits of the key stream of its
-- steps, the first in bit 0.
--
-- No step uses a bit of the state until 66 steps after the bit changed.
-- So in 32 steps at once, each new bit, and each bit of the word, is a
-- function of a few bits of the state before the cycle: the loop of
-- p_steps unrolls into logic of one or two LUTs a bit. The longest path
-- is one LUT more, the test of the word for 0.
--
-- Each bit of entropy_i is XORed into one of the 96 new bits of the
-- state in every cycle: bit i into the new bit i / 3 of the register
-- i mod 3. The generator steps in every cycle, so a pulse of one cycle
-- marks its own time, and a source of noise gives its sampled bit.
--
-- The state has no reset. It starts from Trivium's initial state for the
-- key 0 and the IV 0 at the load of the FPGA, s286 to s288 set and the
-- others clear, and runs from then on. So a reset of the system keeps
-- what the generator has gathered. With entropy_i at 0, the words of the
-- cycles 36 to 39 after the load are the first 16 bytes of eSTREAM's key
-- stream for that key and IV, and the word of cycle 1 is 32 zeros.
--
-- A read returns the word of the cycle in which it is accepted, or 1 for
-- a word of 0. Two reads are accepted in two cycles, and so get two words
-- that share no bits of the key stream. A read has no side effect, and a
-- write is ignored.
--
-- The port is a pipelined Wishbone slave. It never stalls, and it
-- acknowledges each request in the cycle after it accepts it.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) STB is high only for requests to RANDOM, 0xFFFFFF52.
-- b) entropy_i is synchronous to clk_i.
--
-- RESET
-- Synchronous. It drops any ACK owed, and leaves the generator.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;

entity random is
   generic (
      -- The bits of entropy_i, one for each source of the system
      G_ENTROPY_BITS : natural range 1 to 96 := 1
   );
   port (
      clk_i      : in  std_logic;
      rst_i      : in  std_logic;

      -- A pulse of one cycle for an event, or a sampled bit of noise
      entropy_i  : in  std_logic_vector(G_ENTROPY_BITS - 1 downto 0);

      wb_cyc_i   : in  std_logic;
      wb_stb_i   : in  std_logic;
      wb_stall_o : out std_logic;
      wb_ack_o   : out std_logic                     := '0';
      wb_we_i    : in  std_logic;
      wb_data_o  : out std_logic_vector(31 downto 0) := (others => '0')
   );
end entity random;

architecture synthesis of random is

   -- The initial state of Trivium for the key 0 and the IV 0
   constant C_INIT : std_logic_vector(1 to 288) := (286 to 288 => '1', others => '0');

   -- The first new bit of each register after a cycle
   type     t_firsts is array (0 to 2) of natural;
   constant C_FIRST : t_firsts := (1, 94, 178);

   signal state_r : std_logic_vector(1 to 288) := C_INIT;
   signal state   : std_logic_vector(1 to 288);
   signal word    : std_logic_vector(31 downto 0);

   signal accept : std_logic;

begin

   accept     <= wb_cyc_i and wb_stb_i;
   wb_stall_o <= '0';

   -- The 32 steps of a cycle, the word of their key stream, and the input
   p_steps : process (all)
      variable s_v  : std_logic_vector(1 to 288);
      variable t1_v : std_logic;
      variable t2_v : std_logic;
      variable t3_v : std_logic;
   begin
      s_v := state_r;

      for j in 0 to 31 loop
         t1_v    := s_v(66) xor s_v(93);
         t2_v    := s_v(162) xor s_v(177);
         t3_v    := s_v(243) xor s_v(288);
         word(j) <= t1_v xor t2_v xor t3_v;
         t1_v    := t1_v xor (s_v(91) and s_v(92)) xor s_v(171);
         t2_v    := t2_v xor (s_v(175) and s_v(176)) xor s_v(264);
         t3_v    := t3_v xor (s_v(286) and s_v(287)) xor s_v(69);
         s_v     := t3_v & s_v(1 to 92) & t1_v & s_v(94 to 176) & t2_v & s_v(178 to 287);
      end loop;

      for i in 0 to G_ENTROPY_BITS - 1 loop
         s_v(C_FIRST(i mod 3) + i / 3) := s_v(C_FIRST(i mod 3) + i / 3) xor entropy_i(i);
      end loop;

      state <= s_v;
   end process p_steps;


   p_random : process (clk_i)
   begin
      if rising_edge(clk_i) then
         state_r  <= state;
         wb_ack_o <= accept;

         if accept = '1' and wb_we_i = '0' then
            if word = 0 then
               wb_data_o <= X"00000001";
            else
               wb_data_o <= word;
            end if;
         end if;

         if rst_i = '1' then
            wb_ack_o <= '0';
         end if;
      end if;
   end process p_random;

end architecture synthesis;
