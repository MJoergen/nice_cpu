-- The sample player with checks of its bus port and its FIFO, for
-- SymbiYosys. Every input is free, so the solver tries every bus master
-- that holds a stalled request.
--
-- THEORY OF OPERATION
-- The properties are in pcm itself, under G_FORMAL, because they name
-- its registers; the assumptions here are those of the master: it holds
-- a stalled request. The proof does not depend on the sample clock, so
-- it runs with the player's own. G_FIFO_BITS and G_CLK_HZ set the size
-- of the FIFO and the clock: 4096 samples at 100 MHz for the proof, and 4
-- at 1 MHz for the covers, so that a sample comes at most 21 cycles
-- after a write of the rate 48000. The covers show a held write that
-- goes in at a sample and ends with its ACK, a write to a full FIFO that
-- the rate 0 drops, and a write after a reset by a program.
--
-- RESET
-- The first cycle is a reset.

library ieee;
   use ieee.std_logic_1164.all;

entity formal_pcm is
   generic (
      G_CLK_HZ    : natural := 100000000;
      G_FIFO_BITS : natural := 12
   );
   port (
      clk_i     : in  std_logic;
      rst_i     : in  std_logic;
      wb_cyc_i  : in  std_logic;
      wb_stb_i  : in  std_logic;
      wb_we_i   : in  std_logic;
      wb_addr_i : in  std_logic_vector(2 downto 0);
      wb_data_i : in  std_logic_vector(31 downto 0)
   );
end entity formal_pcm;

architecture synthesis of formal_pcm is

   signal wb_stall     : std_logic;
   signal wb_ack       : std_logic;
   signal wb_data      : std_logic_vector(31 downto 0);
   signal sample_valid : std_logic;
   signal sample_left  : std_logic_vector(15 downto 0);
   signal sample_right : std_logic_vector(15 downto 0);

begin

   -- psl default clock is rising_edge(clk_i);
   -- psl f_initial_reset : assume rst_i;
   -- psl f_hold : assume always
   --    {wb_cyc_i and wb_stb_i and wb_stall and not rst_i} |=>
   --    {wb_cyc_i = '1' and wb_stb_i = '1' and stable(wb_we_i) and stable(wb_addr_i) and
   --     stable(wb_data_i)};

   i_pcm : entity work.pcm
      generic map (
         G_CLK_HZ    => G_CLK_HZ,
         G_FIFO_BITS => G_FIFO_BITS,
         G_FORMAL    => true
      )
      port map (
         clk_i          => clk_i,
         rst_i          => rst_i,
         wb_cyc_i       => wb_cyc_i,
         wb_stb_i       => wb_stb_i,
         wb_stall_o     => wb_stall,
         wb_ack_o       => wb_ack,
         wb_we_i        => wb_we_i,
         wb_addr_i      => wb_addr_i,
         wb_data_i      => wb_data_i,
         wb_data_o      => wb_data,
         sample_valid_o => sample_valid,
         sample_left_o  => sample_left,
         sample_right_o => sample_right
      ); -- i_pcm

end architecture synthesis;
