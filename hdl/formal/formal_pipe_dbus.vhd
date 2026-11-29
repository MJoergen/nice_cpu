-- DBUS of the pipelined core, for SymbiYosys. Every input is free, so the
-- solver plays every slave on the data bus, and every PREPARE and WRITE
-- that keep to the interface contracts of src/pipe_dbus.vhd.
--
-- THEORY OF OPERATION
-- The properties are in pipe_dbus itself, under G_FORMAL, because their
-- invariants name its registers. They say that each ACK is taken for a
-- read exactly when its request was one, and that the read data reach
-- WRITE in the order of their ACKs, none lost. A wb_master_check watches
-- the bus port. Its count of requests in flight must be the tag count of
-- pipe_dbus, which ties the two together for k-induction.
--
-- It also proves PREPARE's assumptions about DBUS (src/pipe_prepare.vhd):
-- that the count of requests in flight grows by at most the one the bus
-- accepts, PREPARE's read or else the store that waits in st_r, when there
-- is room, with the same model as PREPARE's; that the count stays in its
-- range; when the bus accepts the store that waits; and that a store
-- waits only if WRITE queued one, or one waited that the bus did not
-- accept.
--
-- The covers show four requests in flight, the FIFO of read data full,
-- and a store that waits in st_r while four are in flight.
--
-- RESET
-- The first cycle is a reset.

library ieee;
   use ieee.std_logic_1164.all;

   use work.nice_pkg.all;
   use work.pipe_pkg.all;

entity formal_pipe_dbus is
   port (
      clk_i        : in  std_logic;
      rst_i        : in  std_logic;
      rd_stb_i     : in  std_logic;
      rd_addr_i    : in  std_logic_vector(31 downto 0);
      w_pop_i      : in  natural range 0 to 2;
      st_i         : in  std_logic;
      st_addr_i    : in  std_logic_vector(31 downto 0);
      st_data_i    : in  std_logic_vector(31 downto 0);
      dbus_stall_i : in  std_logic;
      dbus_ack_i   : in  std_logic;
      dbus_data_i  : in  std_logic_vector(31 downto 0)
   );
end entity formal_pipe_dbus;

architecture synthesis of formal_pipe_dbus is

   signal rq         : t_words(0 to C_MAX_OUT - 1);
   signal rq_cnt     : natural range 0 to C_MAX_OUT;
   signal ack_read   : std_logic;
   signal tag_cnt    : natural range 0 to C_MAX_OUT;
   signal reads_owed : natural range 0 to C_MAX_OUT;
   signal st_valid   : std_logic;
   signal st_acc     : std_logic;
   signal dbus_cyc   : std_logic;
   signal dbus_stb   : std_logic;
   signal dbus_we    : std_logic;
   signal dbus_addr  : std_logic_vector(31 downto 0);
   signal dbus_data  : std_logic_vector(31 downto 0);
   signal pending    : natural range 0 to C_MAX_OUT + 1;

   -- PREPARE's model of the count in flight (src/pipe_prepare.vhd, p_model)
   signal f_first : std_logic := '1';
   signal f_tag   : natural range 0 to C_MAX_OUT + 1;

begin

   -- psl default clock is rising_edge(clk_i);
   -- psl f_initial_reset : assume rst_i;
   -- The range of the port, which synthesis does not keep
   -- psl f_pop_range : assume always w_pop_i <= 2;

   -- psl f_pending : assert always rst_i = '0' -> pending = tag_cnt;

   -- PREPARE's assumptions about DBUS
   -- psl f_tags : assert always rst_i = '0' -> tag_cnt <= C_MAX_OUT;
   -- psl f_tag_grow : assert always f_first = '0' -> tag_cnt <= f_tag;
   -- psl f_st_acc : assert always
   --    st_acc = (st_valid and to_sl(tag_cnt < C_MAX_OUT) and not dbus_stall_i);
   -- DBUS's half of PREPARE's f_st_queue: a store waits only if WRITE
   -- queued one a cycle ago, or one waited then that the bus did not
   -- accept, and none waits after a reset. formal_pipe_write.vhd has the
   -- other half.
   -- psl f_st_src : assert always (st_valid = '1' and rst_i = '0') ->
   --    (prev(rst_i) = '0' and
   --     (prev(st_i) = '1' or (prev(st_valid) = '1' and prev(st_acc) = '0')));

   -- psl c_four : cover {tag_cnt = C_MAX_OUT and rst_i = '0'};
   -- psl c_full : cover {rq_cnt = C_MAX_OUT and rst_i = '0'};
   -- psl c_st_wait : cover {st_valid = '1' and tag_cnt = C_MAX_OUT and rst_i = '0'; st_acc = '1'};


   i_pipe_dbus : entity work.pipe_dbus
      generic map (
         G_FORMAL => true
      )
      port map (
         clk_i        => clk_i,
         rst_i        => rst_i,
         rd_stb_i     => rd_stb_i,
         rd_addr_i    => rd_addr_i,
         w_pop_i      => w_pop_i,
         st_i         => st_i,
         st_addr_i    => st_addr_i,
         st_data_i    => st_data_i,
         st_valid_o   => st_valid,
         st_acc_o     => st_acc,
         rq_o         => rq,
         rq_cnt_o     => rq_cnt,
         ack_read_o   => ack_read,
         tag_cnt_o    => tag_cnt,
         reads_owed_o => reads_owed,
         dbus_cyc_o   => dbus_cyc,
         dbus_stb_o   => dbus_stb,
         dbus_stall_i => dbus_stall_i,
         dbus_ack_i   => dbus_ack_i,
         dbus_we_o    => dbus_we,
         dbus_addr_o  => dbus_addr,
         dbus_data_o  => dbus_data,
         dbus_data_i  => dbus_data_i
      ); -- i_pipe_dbus


   i_wb_master_check : entity work.wb_master_check
      generic map (
         G_MAX_PENDING => C_MAX_OUT
      )
      port map (
         clk_i     => clk_i,
         rst_i     => rst_i,
         cyc_i     => dbus_cyc,
         stb_i     => dbus_stb,
         stall_i   => dbus_stall_i,
         ack_i     => dbus_ack_i,
         we_i      => dbus_we,
         addr_i    => dbus_addr,
         data_i    => dbus_data,
         pending_o => pending
      ); -- i_wb_master_check


   p_model : process (clk_i)
   begin
      if rising_edge(clk_i) then
         f_first <= '0';
         f_tag   <= tag_cnt + to_nat((rd_stb_i = '1' and dbus_stall_i = '0') or
                                     (rd_stb_i = '0' and tag_cnt < C_MAX_OUT and st_valid = '1'));
      end if;
   end process p_model;

end architecture synthesis;
