-- The word of random numbers with checks of its port, for SymbiYosys.
-- Every input is free, so the solver tries every bus master and every
-- input of entropy at any time.
--
-- THEORY OF OPERATION
-- wb_slave_check watches the bus port, which acknowledges each request in
-- the next cycle, and nothing else. The data of the ACK of each read is
-- never 0, whatever the state of the generator: k-induction starts from
-- any state, so the proof holds for every state that an input leads to.
-- The cover reaches the read of cycle 1, whose key stream is 32 zeros
-- and reads as 1, and a read of another word.
--
-- RESET
-- The first cycle is a reset of the bus port. The generator starts from
-- its initial state, as at the load of the FPGA.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;

entity formal_random is
   port (
      clk_i     : in  std_logic;
      rst_i     : in  std_logic;
      entropy_i : in  std_logic_vector(2 downto 0);
      wb_cyc_i  : in  std_logic;
      wb_stb_i  : in  std_logic;
      wb_we_i   : in  std_logic
   );
end entity formal_random;

architecture synthesis of formal_random is

   signal wb_stall : std_logic;
   signal wb_ack   : std_logic;
   signal wb_data  : std_logic_vector(31 downto 0);

   -- The read accepted in the cycle before, if any
   signal read_r : std_logic := '0';

begin

   p_read : process (clk_i)
   begin
      if rising_edge(clk_i) then
         read_r <= wb_cyc_i and wb_stb_i and not wb_we_i and not rst_i;
      end if;
   end process p_read;

   -- psl default clock is rising_edge(clk_i);
   -- psl f_initial_reset : assume rst_i;

   -- psl f_never_0 : assert always
   --    read_r = '1' -> wb_data /= 0;

   -- psl c_one : cover {read_r = '1' and wb_data = 1};
   -- psl c_other : cover {read_r = '1' and wb_data /= 1};


   i_random : entity work.random
      generic map (
         G_ENTROPY_BITS => 3
      )
      port map (
         clk_i      => clk_i,
         rst_i      => rst_i,
         entropy_i  => entropy_i,
         wb_cyc_i   => wb_cyc_i,
         wb_stb_i   => wb_stb_i,
         wb_stall_o => wb_stall,
         wb_ack_o   => wb_ack,
         wb_we_i    => wb_we_i,
         wb_data_o  => wb_data
      ); -- i_random


   i_wb_slave_check : entity work.wb_slave_check
      port map (
         clk_i   => clk_i,
         rst_i   => rst_i,
         cyc_i   => wb_cyc_i,
         stb_i   => wb_stb_i,
         stall_i => wb_stall,
         ack_i   => wb_ack
      ); -- i_wb_slave_check

end architecture synthesis;
