-- A self-checking test of src/eth_regs.vhd, without G_HOLD_ACK, as on a
-- board, where the station's frames come while the program runs.
--
-- THEORY OF OPERATION
-- p_test plays the program on the bus, and the station on the frame
-- ports. The checks:
-- * After reset, every word reads 0, and enabled_o is 0.
-- * While not enabled, a frame is not taken and not counted, and a write
--   of ETH_TX_LEN sends nothing.
-- * Once enabled, frames enter the queue only when whole: ETH_RX_LEN
--   reads 0 while the first is being written. Bits 31..16 of word 0 read
--   0.
-- * The window reads the head's frame by chunk, chunk 48 and up reads 0,
--   and a write to the queue's buffer changes nothing.
-- * The queue in chunks: 5 frames of 1514 bytes, a sixth that does not
--   fit dropped and counted, a frame of 16 chunks after it that fits,
--   around the end of the RAM, and one of 1 chunk that then does not.
--   Every word of each frame is read back.
-- * A release while a frame is being written lets that frame in at the
--   tail, and a release of an empty queue is ignored.
-- * A frame whose chunks are not free writes no word into the frames that
--   wait, and is dropped, also when a release while it is written frees
--   enough, as the port notes the free chunks at rx_start_i.
-- * A release in the cycle of rx_start_i counts for the next frame only.
-- * C_RANDOM steps of frames of random lengths, a frame or a release
--   each, some releases while a frame is written, against a model of the
--   queue: the lengths, a word of each frame at random, and ETH_DROPPED.
-- * A write of ETH_CSR with bit 0 at 0 while a frame is being written
--   empties the queue, sets ETH_DROPPED to 0, and drops the frame.
-- * "No broadcasts", bit 3 of ETH_CSR: read back, a frame whose words 0
--   and 1 are all ones in bits 15..0 and 31..0 kept out and not counted,
--   with room and at a full queue, one with a 0 in either word taken, a
--   frame that waits kept, and the bit cleared by a write of 1. Reset
--   clears it.
-- * A send: tx_start_o with the length, busy in ETH_CSR until tx_done_i,
--   the buffer on tx_data_o, writes to it and a second send ignored while
--   busy, lengths 13 and 1515 ignored, and none after a reset that came
--   while it was being sent, which lets it finish.
-- * Reset keeps the send buffer.
-- The run stops with status 0 when every check passes, and 1 at the first
-- that fails.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;
   use ieee.math_real.all;

   use std.env.all;

entity tb_eth_regs is
end entity tb_eth_regs;

architecture simulation of tb_eth_regs is

   constant C_CSR     : natural := 0;
   constant C_RX_LEN  : natural := 1;
   constant C_TX_LEN  : natural := 2;
   constant C_CHUNK   : natural := 3;
   constant C_DROPPED : natural := 4;
   constant C_BUF0    : natural := 8;

   -- The steps of the random part, each a frame or a release
   constant C_RANDOM : natural := 3000;

   signal clk : std_logic;
   signal rst : std_logic := '1';

   signal cyc       : std_logic                     := '0';
   signal stb       : std_logic                     := '0';
   signal stall     : std_logic;
   signal ack       : std_logic;
   signal we        : std_logic                     := '0';
   signal addr      : std_logic_vector(3 downto 0)  := (others => '0');
   signal data_out  : std_logic_vector(31 downto 0) := (others => '0');
   signal data_in   : std_logic_vector(31 downto 0);
   signal enabled   : std_logic;
   signal enable    : std_logic;
   signal rx_start  : std_logic                     := '0';
   signal rx_we     : std_logic                     := '0';
   signal rx_addr   : std_logic_vector(8 downto 0)  := (others => '0');
   signal rx_data   : std_logic_vector(31 downto 0) := (others => '0');
   signal rx_done   : std_logic                     := '0';
   signal rx_len    : std_logic_vector(10 downto 0) := (others => '0');
   signal tx_start  : std_logic;
   signal tx_len    : std_logic_vector(10 downto 0);
   signal tx_addr   : std_logic_vector(8 downto 0)  := (others => '0');
   signal tx_data   : std_logic_vector(31 downto 0);
   signal tx_done   : std_logic                     := '0';
   signal tx_starts : natural                       := 0;

begin

   p_clk : process
   begin
      clk <= '1', '0' after 5 ns;
      wait for 10 ns;
   end process p_clk;


   i_eth_regs : entity work.eth_regs
      port map (
         clk_i         => clk,
         rst_i         => rst,
         wb_cyc_i      => cyc,
         wb_stb_i      => stb,
         wb_stall_o    => stall,
         wb_ack_o      => ack,
         wb_we_i       => we,
         wb_addr_i     => addr,
         wb_data_i     => data_out,
         wb_data_o     => data_in,
         enabled_o     => enabled,
         enable_o      => enable,
         enable_done_i => '0',
         rx_start_i    => rx_start,
         rx_we_i       => rx_we,
         rx_addr_i     => rx_addr,
         rx_data_i     => rx_data,
         rx_done_i     => rx_done,
         rx_len_i      => rx_len,
         tx_start_o    => tx_start,
         busy_o        => open,
         tx_len_o      => tx_len,
         tx_addr_i     => tx_addr,
         tx_data_o     => tx_data,
         tx_done_i     => tx_done
      ); -- i_eth_regs


   -- Counts the cycles with tx_start_o high.
   p_tx_starts : process (clk)
   begin
      if rising_edge(clk) then
         if tx_start = '1' then
            tx_starts <= tx_starts + 1;
         end if;
      end if;
   end process p_tx_starts;


   p_test : process

      procedure fail(msg : string) is
      begin
         report "tb_eth_regs: " & msg
            severity error;
         stop(1);
      end procedure fail;

      -- A request, accepted at the next clock edge. Right after that edge,
      -- ACK is high and the data holds the word as it was before the edge.
      procedure access_word(w : std_logic; a : natural; d : std_logic_vector(31 downto 0);
                            q : out std_logic_vector(31 downto 0)) is
      begin
         cyc      <= '1';
         stb      <= '1';
         we       <= w;
         addr     <= to_slv(a, 4);
         data_out <= d;
         wait until rising_edge(clk);
         if stall /= '0' then
            fail("STALL is high");
         end if;
         stb <= '0';
         cyc <= '0';
         wait for 1 ns;
         if ack /= '1' then
            fail("no ACK in the cycle after the request");
         end if;
         q := data_in;
      end procedure access_word;

      procedure write_word(a : natural; d : std_logic_vector(31 downto 0)) is
         variable q_v : std_logic_vector(31 downto 0);
      begin
         access_word('1', a, d, q_v);
      end procedure write_word;

      procedure write_word(a : natural; d : natural) is
      begin
         write_word(a, to_slv(d, 32));
      end procedure write_word;

      procedure check_word(a : natural; want : std_logic_vector(31 downto 0); what : string) is
         variable q_v : std_logic_vector(31 downto 0);
      begin
         access_word('0', a, X"00000000", q_v);
         if q_v /= want then
            fail(what & ": read " & to_hstring(q_v) & ", want " & to_hstring(want));
         end if;
      end procedure check_word;

      procedure check_word(a : natural; want : natural; what : string) is
      begin
         check_word(a, to_slv(want, 32), what);
      end procedure check_word;

      -- The station begins a frame, and writes its words: word w is
      -- tag * 0x1000000 + w, but word 0, which is w0, and word 1, which
      -- is w1 when given. Without start, rx_start_i has come already.
      procedure frame_begin(tag : natural; words : natural;
                            w0 : std_logic_vector(31 downto 0) := X"FFFFFFFF";
                            w1 : std_logic_vector(31 downto 0) := X"00000000";
                            bc : boolean                       := false;
                            start : boolean                    := true) is
      begin
         if start then
            rx_start <= '1';
            wait until rising_edge(clk);
            rx_start <= '0';
         end if;
         for w in 0 to words - 1 loop
            rx_we   <= '1';
            rx_addr <= to_slv(w, 9);
            rx_data <= w0 when w = 0 else
                       w1 when w = 1 and bc else
                       to_slv(tag, 8) & to_slv(w, 24);
            wait until rising_edge(clk);
         end loop;
         rx_we <= '0';
      end procedure frame_begin;

      procedure frame_end(len : natural) is
      begin
         rx_done <= '1';
         rx_len  <= to_slv(len, 11);
         wait until rising_edge(clk);
         rx_done <= '0';
      end procedure frame_end;

      procedure frame(tag : natural; words : natural; len : natural) is
      begin
         frame_begin(tag, words);
         frame_end(len);
      end procedure frame;

      -- A frame whose words 0 and 1 are w0 and w1.
      procedure frame_to(tag : natural; len : natural;
                         w0 : std_logic_vector(31 downto 0);
                         w1 : std_logic_vector(31 downto 0)) is
      begin
         frame_begin(tag, 4, w0, w1, true);
         frame_end(len);
      end procedure frame_to;

      -- A frame to everyone.
      procedure frame_bc(tag : natural; len : natural) is
      begin
         frame_to(tag, len, X"0000FFFF", X"FFFFFFFF");
      end procedure frame_bc;

      -- The word w of a frame of tag as frame_begin writes it, as the
      -- window reads it.
      function frame_word(tag : natural; w : natural) return std_logic_vector is
      begin
         if w = 0 then
            return X"0000FFFF";
         end if;
         return to_slv(tag, 8) & to_slv(w, 24);
      end function frame_word;

      -- The frame at the head is tag's, of len bytes: its length, and every
      -- word of its chunks that holds a byte of it.
      procedure check_frame(tag : natural; len : natural) is
      begin
         check_word(C_RX_LEN, len, "the length of frame " & integer'image(tag));
         for w in 0 to (len + 5) / 4 - 1 loop
            if w mod 8 = 0 then
               write_word(C_CHUNK, w / 8);
            end if;
            check_word(C_BUF0 + w mod 8, frame_word(tag, w),
                       "word " & integer'image(w) & " of frame " & integer'image(tag));
         end loop;
         write_word(C_CHUNK, 0);
      end procedure check_frame;

      -- The same, for one word of the frame, at random.
      procedure check_frame_word(tag : natural; len : natural;
                                 s1 : inout positive; s2 : inout positive) is
         variable r_v : real;
         variable w_v : natural;
      begin
         check_word(C_RX_LEN, len, "the length of frame " & integer'image(tag));
         uniform(s1, s2, r_v);
         w_v := integer(trunc(r_v * real((len + 5) / 4)));
         write_word(C_CHUNK, w_v / 8);
         check_word(C_BUF0 + w_v mod 8, frame_word(tag, w_v),
                    "word " & integer'image(w_v) & " of frame " & integer'image(tag));
         write_word(C_CHUNK, 0);
      end procedure check_frame_word;

      type t_model is array (0 to 255) of natural;

      -- The model of the queue: the frames' lengths and tags, from the head
      variable m_len     : t_model;
      variable m_tag     : t_model;
      variable m_head    : natural;
      variable m_frames  : natural;
      variable m_used    : natural;
      variable m_dropped : natural;

      variable seed1_v  : positive := 1;
      variable seed2_v  : positive := 2;
      variable r_v      : real;
      variable len_v    : natural;
      variable tag_v    : natural;
      variable free_v   : natural;
      variable starts_v : natural;

   begin
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);

      for a in 0 to 15 loop
         check_word(a, 0, "after reset, word " & integer'image(a));
      end loop;
      if enabled /= '0' then
         fail("enabled_o after reset");
      end if;

      -- Not enabled: nothing taken, nothing counted, nothing sent.
      frame(1, 4, 14);
      check_word(C_RX_LEN, 0, "a frame while not enabled");
      check_word(C_DROPPED, 0, "a frame while not enabled is not counted");
      write_word(C_TX_LEN, 14);
      wait until rising_edge(clk);
      wait for 1 ns;
      if tx_starts /= 0 then
         fail("a send while not enabled");
      end if;

      -- Enabled: a frame enters only when whole.
      write_word(C_CSR, 1);
      if enabled /= '1' then
         fail("enabled_o after a write of 1");
      end if;
      frame_begin(1, 16);
      check_word(C_RX_LEN, 0, "a frame half written");
      check_word(C_CSR, 1, "ETH_CSR with a frame half written");
      frame_end(60);
      check_word(C_CSR, 3, "ETH_CSR with a frame waiting");
      check_word(C_RX_LEN, 60, "the first frame");
      check_word(C_BUF0, X"0000FFFF", "word 0's bits 31..16");
      check_word(C_BUF0 + 7, X"01000007", "word 7");
      write_word(C_CHUNK, 1);
      check_word(C_BUF0 + 2, X"0100000A", "word 10");
      write_word(C_CHUNK, 48);
      check_word(C_BUF0, 0, "chunk 48");
      write_word(C_CHUNK, 16#1FF#);
      check_word(C_CHUNK, 16#13F#, "ETH_CHUNK's bits");
      write_word(C_CHUNK, 0);
      write_word(C_BUF0 + 7, X"12345678");
      check_word(C_BUF0 + 7, X"01000007", "a write to the queue's buffer");

      -- The queue in chunks. Frame 1 is released, and 5 of the longest
      -- take 240 chunks. A sixth does not fit and is counted, one of 16
      -- chunks after it fits, around the end of the RAM, and one of 1
      -- chunk then does not.
      write_word(C_RX_LEN, 0);
      for t in 2 to 7 loop
         frame(t, 379, 1514);
      end loop;
      check_word(C_DROPPED, 1, "a long frame that does not fit");
      frame(8, 124, 494);
      frame(9, 4, 14);
      check_word(C_DROPPED, 2, "a short frame at a full queue");
      check_word(C_CSR, 3, "ETH_CSR at a full queue");
      for t in 2 to 3 loop
         check_frame(t, 1514);
         write_word(C_RX_LEN, 0);
      end loop;
      -- A frame written during a release goes in at the tail.
      frame_begin(10, 379);
      write_word(C_RX_LEN, 0);
      frame_end(1514);
      for t in 5 to 6 loop
         check_frame(t, 1514);
         write_word(C_RX_LEN, 0);
      end loop;
      check_frame(8, 494);
      write_word(C_RX_LEN, 0);
      check_frame(10, 1514);
      write_word(C_RX_LEN, 0);
      check_word(C_RX_LEN, 0, "the queue emptied");
      write_word(C_RX_LEN, 0);
      check_word(C_CSR, 1, "a release of an empty queue");

      -- A frame whose chunks are not free writes none of the chunks of the
      -- frames that wait, and is dropped, also when a release while it is
      -- written frees enough.
      for t in 11 to 15 loop
         frame(t, 379, 1514);
      end loop;
      frame(16, 379, 1514);
      check_frame(11, 1514);
      frame_begin(17, 379);
      write_word(C_RX_LEN, 0);
      frame_end(1514);
      check_word(C_DROPPED, 4, "frames 16 and 17");
      frame(18, 124, 494);
      for t in 12 to 15 loop
         check_frame(t, 1514);
         write_word(C_RX_LEN, 0);
      end loop;
      check_frame(18, 494);
      write_word(C_RX_LEN, 0);

      -- Frames of random lengths, with random releases, against a model.
      m_head := 0;
      m_frames := 0;
      m_used := 0;
      m_dropped := 4;
      for i in 1 to C_RANDOM loop
         uniform(seed1_v, seed2_v, r_v);
         if r_v < 0.55 then
            uniform(seed1_v, seed2_v, r_v);
            if r_v < 0.6 then
               uniform(seed1_v, seed2_v, r_v);
               len_v := 14 + integer(trunc(r_v * 120.0));
            else
               uniform(seed1_v, seed2_v, r_v);
               len_v := 14 + integer(trunc(r_v * 1501.0));
            end if;
            tag_v  := i mod 256;
            free_v := 256 - m_used;
            frame_begin(tag_v, (len_v + 5) / 4);
            -- Now and then, a release while the frame is written.
            uniform(seed1_v, seed2_v, r_v);
            if r_v < 0.2 and m_frames > 0 then
               write_word(C_RX_LEN, 0);
               m_used   := m_used - (m_len(m_head) + 33) / 32;
               m_head   := (m_head + 1) mod 256;
               m_frames := m_frames - 1;
            end if;
            frame_end(len_v);
            if (len_v + 33) / 32 <= free_v then
               m_len((m_head + m_frames) mod 256) := len_v;
               m_tag((m_head + m_frames) mod 256) := tag_v;
               m_frames := m_frames + 1;
               m_used   := m_used + (len_v + 33) / 32;
            else
               m_dropped := m_dropped + 1;
            end if;
         elsif m_frames > 0 then
            check_frame_word(m_tag(m_head), m_len(m_head), seed1_v, seed2_v);
            write_word(C_RX_LEN, 0);
            m_used   := m_used - (m_len(m_head) + 33) / 32;
            m_head   := (m_head + 1) mod 256;
            m_frames := m_frames - 1;
         else
            check_word(C_RX_LEN, 0, "the model's empty queue");
         end if;
         check_word(C_DROPPED, m_dropped, "ETH_DROPPED against the model");
      end loop;
      while m_frames > 0 loop
         check_frame(m_tag(m_head), m_len(m_head));
         write_word(C_RX_LEN, 0);
         m_used   := m_used - (m_len(m_head) + 33) / 32;
         m_head   := (m_head + 1) mod 256;
         m_frames := m_frames - 1;
      end loop;
      check_word(C_CSR, 1, "the queue emptied after the random frames");

      -- A release in the cycle of rx_start_i counts for the next frame
      -- only: the frame that it would make room for is dropped.
      for t in 30 to 34 loop
         frame(t, 4, 1514);
      end loop;
      frame(35, 4, 494);
      check_word(C_CSR, 3, "the queue full again");
      cyc      <= '1';
      stb      <= '1';
      we       <= '1';
      addr     <= to_slv(C_RX_LEN, 4);
      rx_start <= '1';
      wait until rising_edge(clk);
      cyc      <= '0';
      stb      <= '0';
      rx_start <= '0';
      frame_begin(36, 4, start => false);
      frame_end(1514);
      check_word(C_DROPPED, m_dropped + 1, "a frame that a release in its first cycle made room for");
      frame(37, 4, 1514);
      check_word(C_DROPPED, m_dropped + 1, "the frame after it");
      for t in 31 to 35 loop
         write_word(C_RX_LEN, 0);
      end loop;
      check_word(C_RX_LEN, 1514, "frame 37");
      check_word(C_BUF0 + 3, X"25000003", "word 3 of frame 37");
      write_word(C_RX_LEN, 0);
      check_word(C_CSR, 1, "the queue emptied");

      -- A disable while a frame is being written drops it.
      frame(7, 4, 14);
      frame_begin(8, 4);
      write_word(C_CSR, 0);
      frame_end(14);
      check_word(C_CSR, 0, "after a disable");
      check_word(C_RX_LEN, 0, "the queue after a disable");
      check_word(C_DROPPED, 0, "ETH_DROPPED after a disable");
      write_word(C_CSR, 1);
      check_word(C_RX_LEN, 0, "the frame written across a disable");

      -- No broadcasts. Bits 31..16 of word 0 do not count.
      write_word(C_CSR, 9);
      check_word(C_CSR, 9, "ETH_CSR with no broadcasts");
      frame_bc(9, 60);
      frame_to(9, 61, X"FFFFFFFF", X"FFFFFFFF");
      check_word(C_RX_LEN, 0, "a broadcast kept out");
      check_word(C_DROPPED, 0, "a broadcast kept out is not counted");
      frame_to(10, 62, X"0000FFFE", X"FFFFFFFF");
      frame_to(11, 63, X"0000FFFF", X"FFFFFFFE");
      frame_to(12, 64, X"0000FFFF", X"7FFFFFFF");
      frame(13, 4, 65);
      check_word(C_CSR, 16#B#, "ETH_CSR with a frame waiting and no broadcasts");
      -- 11 chunks, and 240 more: 5 free.
      for t in 20 to 24 loop
         frame(t, 4, 1514);
      end loop;
      frame_bc(14, 1514);
      check_word(C_DROPPED, 0, "a broadcast that does not fit is not counted");
      frame(15, 4, 1514);
      check_word(C_DROPPED, 1, "a frame to the station that does not fit");
      for t in 10 to 13 loop
         check_word(C_RX_LEN, 52 + t, "frame " & integer'image(t) & " not to everyone");
         write_word(C_RX_LEN, 0);
      end loop;
      for t in 20 to 24 loop
         write_word(C_RX_LEN, 0);
      end loop;
      write_word(C_CSR, 1);
      check_word(C_CSR, 1, "a write of 1 clears no broadcasts");
      frame_bc(16, 68);
      write_word(C_CSR, 9);
      check_word(C_RX_LEN, 68, "a broadcast that entered stays");
      check_word(C_BUF0 + 1, X"FFFFFFFF", "word 1 of the broadcast");
      write_word(C_RX_LEN, 0);
      write_word(C_CSR, 0);
      write_word(C_CSR, 1);

      -- A send.
      write_word(C_CHUNK, 16#100#);
      write_word(C_BUF0, X"0000AAAA");
      write_word(C_BUF0 + 1, X"BBBBBBBB");
      check_word(C_BUF0 + 1, X"BBBBBBBB", "the send buffer");
      write_word(C_TX_LEN, 13);
      write_word(C_TX_LEN, 1515);
      wait until rising_edge(clk);
      wait for 1 ns;
      if tx_starts /= 0 then
         fail("a send of 13 or 1515 bytes");
      end if;
      write_word(C_TX_LEN, 14);
      wait until rising_edge(clk);
      wait for 1 ns;
      if tx_starts /= 1 or tx_len /= 14 then
         fail("no send of 14 bytes");
      end if;
      check_word(C_CSR, 5, "ETH_CSR while busy");
      write_word(C_BUF0 + 1, X"CCCCCCCC");
      write_word(C_TX_LEN, 20);
      tx_addr <= to_slv(1, 9);
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      if tx_data /= X"BBBBBBBB" or tx_starts /= 1 or tx_len /= 14 then
         fail("a write or a send while busy");
      end if;
      tx_done <= '1';
      wait until rising_edge(clk);
      tx_done <= '0';
      check_word(C_CSR, 1, "ETH_CSR after the send");

      -- A reset while a frame is sent lets it finish, keeps the buffer,
      -- and clears no broadcasts.
      write_word(C_CSR, 9);
      write_word(C_TX_LEN, 14);
      rst <= '1';
      wait until rising_edge(clk);
      rst <= '0';
      wait for 1 ns;
      starts_v := tx_starts;
      check_word(C_CSR, 4, "busy after a reset during a send");
      tx_done <= '1';
      wait until rising_edge(clk);
      tx_done <= '0';
      check_word(C_CSR, 0, "after the send that a reset let finish");
      if tx_starts /= starts_v then
         fail("a send after the reset");
      end if;
      write_word(C_CHUNK, 16#100#);
      check_word(C_BUF0 + 1, X"BBBBBBBB", "a reset keeps the send buffer");

      report "tb_eth_regs: all checks passed";
      stop(0);
   end process p_test;

end architecture simulation;
