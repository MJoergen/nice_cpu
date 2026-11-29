-- The sound with checks of its bus port and its FIFO, for SymbiYosys.
-- Every input is free, so the solver tries every bus master that holds a
-- stalled request.
--
-- THEORY OF OPERATION
-- The sound runs with G_FORMAL, which puts free stand-ins in place of
-- its sample clock and its engine: a sample is due in any cycle, and the
-- engine ends in any cycle after a start or a reset. The proofs are of
-- the bus and the FIFO only; tb_opm checks the samples against the
-- model. The assumptions here are those of the master: it holds a
-- stalled request. The properties are in opm itself, under G_FORMAL,
-- because they name its registers. G_FIFO_BITS sets the size of the
-- FIFO: 64 writes for the proof, and 4 for the covers, which show a held
-- write that goes in at a sample and ends with its ACK, a write after a
-- reset by a program, and a sample.
--
-- RESET
-- The first cycle is a reset.

library ieee;
   use ieee.std_logic_1164.all;

entity formal_opm is
   generic (
      G_FIFO_BITS : natural := 6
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
end entity formal_opm;

architecture synthesis of formal_opm is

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

   i_opm : entity work.opm
      generic map (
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
      ); -- i_opm

end architecture synthesis;
