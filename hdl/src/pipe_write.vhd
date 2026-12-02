-- WRITE of the pipelined core (MICROARCH.md §3, §5, §6, §7).
--
-- THEORY OF OPERATION
-- WRITE holds the architectural state: the registers, SR, PC, and the
-- halt of ISA.md §1.4. It runs the micro-operation in w_r.uop when
-- its read data has come: it computes the result, writes the registers,
-- puts a store into DBUS's register, and updates the flags. A store
-- retires as it goes into the register, whatever its address
-- (MICROARCH.md §5.3). WRITE pauses before an instruction (MICROARCH.md
-- §6.1), also at a breakpoint and after a step that hit a watchpoint, runs
-- the control instructions, and flushes the pipeline (see
-- src/pipeline.vhd). Its
-- state is the record w_r (t_write), which PREPARE reads too.
--
-- The registers are w_r. The other outputs depend combinationally on w_r
-- and on the inputs of the same cycle: the store goes into DBUS's
-- register, a flush reaches every stage at once, and the
-- report of a step comes in the cycle it retires, with the
-- registers it leaves (retire_o), as the trace writer's contract asks
-- (src/trace_pkg.vhd). why_o and fwhy_o say what WRITE does in the cycle,
-- and why it flushes, for the fetch statistics, src/fetch_stats.vhd.
-- Nothing in the core uses them. why_o leaves out what depends on the ACK
-- of a read in the same cycle, so that the statistics add no load to the
-- paths from dbus_ack_i (#141): it is W_READ while the read data is not
-- in DBUS's FIFO, and it does not say W_RETIRE or W_EMPTY. late_o says
-- that an ACK now completes the read data through the FIFO. The pipeline
-- derives W_RETIRE, W_EMPTY, and W_LATE from these, done_o, flush_o,
-- and the ACK, a cycle later.
--
-- INTERFACE CONTRACTS -- these are requirements on the environment:
-- a) uop_i is PREPARE's micro-operation, which WRITE takes in a cycle
--    with valid_i and ready_o both high. valid_i does not depend on
--    ready_o.
-- b) rq_i, rq_cnt_i, and ack_read_i give the read data that has come, in
--    order.
-- c) st_valid_i is '1' while a store waits in DBUS's register, and
--    st_acc_i when the bus accepts it.
-- d) pause_i comes from a flip-flop, and does not depend combinationally on
--    WRITE's outputs.
-- e) reg_we_i, reg_idx_i, and reg_data_i come from flip-flops. WRITE takes
--    a write only in PAUSED_ST with pause_i at '1'.
-- f) wch_addr_i and wch_en_i come from flip-flops. While a bit of wch_en_i
--    is set, PREPARE issues no first data read of an instruction while an
--    older one is in WRITE, nor while w_r.wch_any is set, so that WRITE
--    reaches the step boundary after a hit (MICROARCH.md §6.1).
--
-- RESET
-- Synchronous. It sets the state of ISA.md §8.1. G_PAUSED, for a formal
-- check alone, leaves the reset in PAUSED_ST, as after a pause on
-- pause_i, so that the check reaches a go on early.

library ieee;
   use ieee.std_logic_1164.all;
   use ieee.numeric_std_unsigned.all;

   use work.nice_pkg.all;
   use work.pipe_pkg.all;
   use work.trace_pkg.all;

entity pipe_write is
   generic (
      -- The reset leaves the core paused, for a formal check.
      G_PAUSED   : boolean                       := false;
      -- The words whose write changes the memory map (ISA.md §8.2): an
      -- address A with (A and G_MAP_MASK) = G_MAP_BASE. A mask of 0
      -- names none.
      G_MAP_BASE : std_logic_vector(31 downto 0) := (others => '0');
      G_MAP_MASK : std_logic_vector(31 downto 0) := (others => '0')
   );
   port (
      clk_i        : in  std_logic;
      rst_i        : in  std_logic;

      -- From PREPARE
      valid_i      : in  std_logic;
      uop_i        : in  t_uop;
      first_read_i : in  std_logic;
      rd_stb_i     : in  std_logic;
      ready_o      : out std_logic;   -- WRITE is free for PREPARE's micro-operation

      -- The words fetched but not retired (MICROARCH.md §5.5)
      f_addr_i     : in  std_logic_vector(31 downto 0);
      f_blk_i      : in  std_logic_vector(31 downto 5);   -- Lags f_addr_i by a cycle
      dec_i        : in  t_inst;
      dec2_i       : in  t_inst;
      skid_i       : in  t_inst;
      prep_i       : in  t_uop;

      -- The data bus (src/pipe_dbus.vhd)
      rq_i         : in  t_words(0 to C_MAX_OUT - 1);
      rq_cnt_i     : in  natural range 0 to C_MAX_OUT;
      ack_read_i   : in  std_logic;
      dbus_data_i  : in  std_logic_vector(31 downto 0);
      pop_o        : out natural range 0 to 2;

      -- The store, into DBUS's register (src/pipe_dbus.vhd)
      st_valid_i   : in  std_logic;
      st_acc_i     : in  std_logic;
      st_o         : out std_logic;
      st_addr_o    : out std_logic_vector(31 downto 0);
      st_data_o    : out std_logic_vector(31 downto 0);

      -- A pause before the next step (MICROARCH.md §6.1)
      pause_i      : in  std_logic;

      -- A write of a register while paused (doc/DEBUG.md §6)
      reg_we_i     : in  std_logic;
      reg_idx_i    : in  std_logic_vector(3 downto 0);
      reg_data_i   : in  std_logic_vector(31 downto 0);

      -- The watchpoints (doc/DEBUG.md §6): addresses, and two enable bits
      -- each, of the reads and the writes
      wch_addr_i   : in  t_wch_addrs;
      wch_en_i     : in  std_logic_vector(2 * C_WATCHES_MAX - 1 downto 0);

      -- WRITE's state, and its decisions in this cycle
      state_o      : out t_write;
      done_o       : out std_logic;   -- The micro-operation in WRITE retires
      flush_o      : out std_logic;   -- Empties the pipeline
      target_o     : out std_logic_vector(31 downto 0);
      instret_o    : out std_logic;
      retire_o     : out t_retire;

      -- For the fetch statistics (MICROARCH.md §8.1): what WRITE does in
      -- this cycle, and the cause of a flush
      why_o        : out t_wwhy;
      fwhy_o       : out natural range 0 to C_FLUSHES - 1;
      -- An ACK of a read in this cycle completes the read data, through
      -- DBUS's FIFO, of a micro-operation that waits for it in W_READ
      late_o       : out std_logic
   );
end entity pipe_write;

architecture synthesis of pipe_write is

   signal w_r : t_write;
   signal w_n : t_write;

   -- The watchpoints that a data access to a hits: of the reads for k = 0,
   -- and of the writes for k = 1
   function watch_hits(a     : std_logic_vector(31 downto 0);
                       k     : natural range 0 to 1;
                       addrs : t_wch_addrs;
                       en    : std_logic_vector(2 * C_WATCHES_MAX - 1 downto 0))
   return std_logic_vector is
      variable res_v : std_logic_vector(C_WATCHES_MAX - 1 downto 0);
   begin
      res_v := (others => '0');
      for i in 0 to C_WATCHES_MAX - 1 loop
         if en(2 * i + k) = '1' and addrs(i) = a then
            res_v(i) := '1';
         end if;
      end loop;
      return res_v;
   end function watch_hits;


   -- Whether a store to addr changes the memory map (G_MAP_BASE and
   -- G_MAP_MASK). A mask of 0 names no word.
   pure function is_map (
      addr : std_logic_vector(31 downto 0)
   ) return boolean is
   begin
      return G_MAP_MASK /= X"00000000" and (addr and G_MAP_MASK) = G_MAP_BASE;
   end function is_map;

begin

   state_o <= w_r;


   p_write : process (all)
      variable n_v      : t_write;
      variable u_v      : t_uop;
      variable iw_v     : std_logic_vector(31 downto 0);
      variable cond_v   : std_logic;
      variable byp_v    : boolean;   -- The micro-operation may take its read data from the bus
      variable bdata_v  : t_words(0 to 1);
      variable bavail_v : natural range 0 to C_MAX_OUT + 1;
      variable b0_v     : std_logic_vector(31 downto 0);
      variable b1_v     : std_logic_vector(31 downto 0);
      variable fres_v   : t_result;  -- The result for the flags
      variable rd_v     : std_logic_vector(1 to 2);
      variable nr_v     : natural range 0 to 2;
      variable k_v      : natural range 0 to 2;
      variable base_v   : t_fields;
      variable x_v      : natural range 0 to 15;
      variable m_v      : std_logic_vector(2 downto 0);
      variable v0_v     : std_logic_vector(31 downto 0);
      variable v1_v     : std_logic_vector(31 downto 0);
      variable cnt_v    : t_shift_prep;
      variable res_v    : t_result;
      variable a_v      : std_logic_vector(31 downto 0);
      variable wreg_v   : natural range 0 to 15;
      variable wval_v   : std_logic_vector(31 downto 0);
      variable target_v : std_logic_vector(31 downto 0);
      variable store_v  : boolean;
      variable adjust_v : boolean;   -- The destination is adjusted by one after the result
      variable hit_v    : boolean;   -- The store lies in fetched code
      variable map_v    : boolean;   -- The store changes the memory map
      variable two_v    : boolean;   -- The micro-operation needs a second cycle after this
      variable done_v   : boolean;
      variable flush_v  : boolean;
      variable halt_v   : t_halt;
      variable pbound_v : boolean;   -- A step boundary, where the core may pause
      variable rpause_v : boolean;   -- A pause on pause_i, or after a hit
      variable brk_v    : boolean;   -- The next instruction is at a breakpoint
      variable bpause_v : boolean;   -- A pause at a breakpoint
      variable hpause_v : boolean;   -- A pause after a step that hit a watchpoint
      variable whit_v   : std_logic_vector(C_WATCHES_MAX - 1 downto 0);
      variable pause_v  : boolean;
      variable room_v   : boolean;
      variable accept_v : std_logic;
      variable why_v    : t_wwhy;
      variable fwhy_v   : natural range 0 to C_FLUSHES - 1;
   begin
      n_v         := w_r;
      n_v.rep     := C_RETIRE_NONE;
      u_v         := w_r.uop;
      iw_v        := u_v.inst.iw;
      pop_o       <= 0;
      st_o        <= '0';
      instret_o   <= '0';
      flush_o     <= '0';
      done_v      := false;
      flush_v     := false;
      why_v       := W_OTHER;
      fwhy_v      := C_FLUSH_OTHER;
      halt_v      := HALT_NONE;
      store_v     := false;
      adjust_v    := false;
      two_v       := false;
      res_v       := (r => (others => '0'), c => '0', v => '0');
      fres_v      := res_v;
      a_v         := (others => '0');
      v0_v        := (others => '0');
      v1_v        := (others => '0');
      x_v         := 0;
      m_v         := "000";
      k_v         := 0;
      rd_v        := "00";
      nr_v        := 0;
      wreg_v      := 0;
      wval_v      := (others => '0');
      -- The redirect target: R15 if an earlier micro-operation of the
      -- instruction wrote it, else the next instruction, for the refetch
      -- after a store into fetched code. A jump by this micro-operation
      -- sets it below.
      target_v    := w_r.regs(15) when w_r.jump = '1' else u_v.inst.next_pc;

      -- The read data is rq_i and rq_cnt_i, DBUS's FIFO, so that no path runs
      -- from the bus through the ALU, the shifter, the store, or a jump.
      -- bdata_v and bavail_v below are the exception, for a register only.

      -- A micro-operation whose read data only goes into a register may take
      -- it straight from the bus, in the cycle its ACK comes: s0 and s1 with
      -- a side effect, and a MOVE into a register other than R15
      -- (MICROARCH.md §5.3).
      byp_v      := u_v.kind = UOP_S0 or u_v.kind = UOP_S1 or
                    (u_v.kind = UOP_OP and u_v.inst.op = "0000" and u_v.inst.shift = '0' and
                      u_v.inst.m(0) = "000" and u_v.inst.x(0) /= 15);
      bavail_v   := rq_cnt_i + to_nat(ack_read_i) when byp_v else rq_cnt_i;
      bdata_v(0) := rq_i(0) when rq_cnt_i >= 1 else dbus_data_i;
      bdata_v(1) := rq_i(1) when rq_cnt_i >= 2 else dbus_data_i;

      -- Room in DBUS's register for the store: no read
      -- of PREPARE's is on the bus (src/pipe_dbus.vhd, contract a), and the
      -- register is free or frees itself now
      room_v := rd_stb_i = '0' and (st_valid_i = '0' or st_acc_i = '1');

      -- The condition (ISA.md §3). A micro-operation in a later cycle of
      -- its own keeps the condition of its first, since it may have
      -- changed the flags itself.
      if u_v.cond_known = '1' then
         cond_v := u_v.cond_val;
      elsif u_v.first = '1' and w_r.exec_done = '0' and w_r.cnt_step = 0 then
         cond_v := condition(iw_v, w_r.regs(14));
      else
         cond_v := w_r.cond;
      end if;

      -- The value or address of each field, as PREPARE formed it, or the
      -- value written last, or SR (MICROARCH.md §7.4)
      for i in 0 to 2 loop
         case u_v.src(i) is
            when SRC_LAST => base_v(i) := w_r.last;
            when SRC_SR   => base_v(i) := w_r.regs(14);
            when others   => base_v(i) := u_v.val(i);
         end case;
      end loop;

      -- The value written last, for the next micro-operation: the register
      -- this one writes, as it is, unless this one writes it below.
      n_v.last := w_r.regs(u_v.wreg);

      -- The destination address of a store, and whether it lies in a word
      -- fetched but not retired (MICROARCH.md §5.5): FETCH holds at most
      -- 16 words from f_addr_i on, and an instruction at most 4. Decided
      -- here, from the operand alone, so that the flush depends on as
      -- little as possible. A store to a word that changes the memory map
      -- counts as a hit, whatever FETCH holds. That compare is made on each
      -- register the address may come from, and the source picks one
      -- result, so that it does not wait for the address's mux.
      case u_v.src(0) is
         when SRC_LAST => map_v := is_map(w_r.last);
         when SRC_SR   => map_v := is_map(w_r.regs(14));
         when others   => map_v := is_map(u_v.val(0));
      end case;
      a_v   := base_v(0);
      hit_v := near(a_v, f_addr_i, f_blk_i, 5) or a_v(31 downto 5) = f_blk_i + 1 or
               (dec_i.valid = '1' and near(a_v, dec_i.addr, dec_i.blk, 2)) or
               (dec2_i.valid = '1' and near(a_v, dec2_i.addr, dec2_i.blk, 2)) or
               (skid_i.valid = '1' and near(a_v, skid_i.addr, skid_i.blk, 2)) or
               (prep_i.valid = '1' and near(a_v, prep_i.inst.addr, prep_i.inst.blk, 2)) or
               map_v;

      -- A step boundary where no data access of the next instruction has
      -- begun. The core pauses there, but not before the first step after a
      -- pause (MICROARCH.md §6.1).
      pbound_v := w_r.mode = RUN_ST and rst_i = '0' and w_r.commits = 0 and w_r.mid = '0' and
                  w_r.cnt_step = 0 and w_r.exec_done = '0' and
                  (u_v.valid = '0' or u_v.first = '1');
      -- A step that hit a watchpoint (doc/DEBUG.md §6) is followed by a
      -- pause of the core's own, as if pause_i were
      -- '1', so that it adds no term to the paths through the pause. The
      -- first step after a go on is not exempt: after_go is '1' only until
      -- that step is reported, before the boundary after it.
      rpause_v := pbound_v and w_r.after_go = '0' and (pause_i = '1' or w_r.wch_any = '1');
      hpause_v := rpause_v and w_r.wch_any = '1';

      -- A breakpoint (doc/DEBUG.md §6) is a pause of the core's own, with
      -- the same exemption as the pause. Its flag
      -- is that of the next instruction: the one in WRITE, or, while WRITE
      -- is empty, the one in PREPARE, which holds back its data read and
      -- so never reaches WRITE.
      if u_v.valid = '1' then
         brk_v := u_v.inst.brk = '1';
      else
         brk_v := prep_i.valid = '1' and prep_i.first = '1' and prep_i.inst.brk = '1';
      end if;
      bpause_v := pbound_v and not rpause_v and w_r.after_go = '0' and brk_v;
      pause_v  := rpause_v or bpause_v;

      if pause_v then
         -- The micro-operation in WRITE has not begun, so it goes with the
         -- rest of the pipeline, and FETCH stops at R15.
         -- At a breakpoint or after a watchpoint's hit, brk_wait holds
         -- the core paused until pause_i has been '1', so that the system
         -- has time to see it.
         n_v.mode      := PAUSED_ST;
         n_v.brk_wait  := to_sl(bpause_v or hpause_v);
         n_v.uop.valid := '0';
         target_v      := w_r.regs(15);
         flush_v       := true;
      elsif w_r.mode = PAUSED_ST then
         -- The pipeline is empty. When pause_i falls, FETCH starts again at
         -- R15, so that it sees what a system wrote to memory meanwhile, and
         -- the core runs one step, whatever pause_i is then. A register
         -- write of the system goes in while pause_i is '1', with the rules
         -- of ISA.md §4.3, so the go on fetches from the new R15.
         if pause_i = '1' then
            n_v.brk_wait := '0';
            if reg_we_i = '1' then
               n_v.regs(to_integer(reg_idx_i)) := regval(to_integer(reg_idx_i), reg_data_i);
            end if;
         elsif w_r.brk_wait = '0' then
            -- The go on forgets the hits of the step before the pause.
            n_v.mode     := RUN_ST;
            n_v.after_go := '1';
            n_v.wch      := (others => '0');
            n_v.wch_any  := '0';
            target_v     := w_r.regs(15);
            flush_v      := true;
         end if;
      elsif w_r.mode = RUN_ST and u_v.valid = '1' then
         if cond_v = '0' then
            done_v := true;
         elsif u_v.kind = UOP_CTRL then
            -- ISA.md §5.3: HALT is command 0 with bits 20..0 at 0, and
            -- every other control word is reserved and halts too.
            done_v := true;
            if iw_v(25 downto 0) = 0 then
               halt_v := HALT_HALT;
            else
               halt_v := HALT_RESERVED;
            end if;
         else
            rd_v := u_v.reads;
            nr_v := popcount(rd_v);
            if w_r.exec_done = '1' then
               -- The second cycle of a register destination adjusted by
               -- one, or of a jump to a computed target: the result is
               -- in the register and in w_r.last.
               done_v := true;
               x_v    := u_v.inst.x(0);
               m_v    := u_v.inst.m(0);
               if m_v = "001" then
                  wreg_v := x_v;
                  wval_v := w_r.last - 1;
               elsif m_v = "010" then
                  wreg_v := x_v;
                  wval_v := w_r.last + 1;
               end if;
               target_v := regval(15, wval_v) when wreg_v = 15 else w_r.regs(15);
               if wreg_v /= 0 then
                  n_v.regs(wreg_v) := regval(wreg_v, wval_v);
                  n_v.last         := regval(wreg_v, wval_v);
               end if;
            -- A store begins when its read data has come and DBUS's
            -- register has room for it, but for the first cycles of a
            -- shift count, which store nothing. Until then it changes
            -- nothing, and checks no watchpoint, so that a pause after a
            -- hit never comes before a store that has not happened
            -- (MICROARCH.md §5.3).
            elsif bavail_v >= nr_v and (u_v.store = '0' or room_v or
                                        (u_v.cnt_late = '1' and w_r.cnt_step /= 2)) then
               -- The sources (ISA.md §4.1): from memory, from S0 and S1 for
               -- the operation, or as PREPARE formed them
               if rd_v(1) = '1' then
                  v0_v := rq_i(0);
                  k_v  := 1;
               elsif u_v.kind = UOP_OP and (u_v.inst.side(1) = '1' or u_v.inst.side(2) = '1') then
                  v0_v := w_r.s0val;
               else
                  v0_v := base_v(1);
               end if;
               if rd_v(2) = '1' then
                  v1_v := rq_i(k_v);
               elsif u_v.kind = UOP_OP and u_v.inst.side(2) = '1' then
                  v1_v := w_r.s1val;
               else
                  v1_v := base_v(2);
               end if;
               -- The same, for a micro-operation that may take them from the bus
               b0_v := bdata_v(0) when rd_v(1) = '1' else v0_v;
               b1_v := bdata_v(k_v) when rd_v(2) = '1' else v1_v;

               if u_v.cnt_late = '1' and w_r.cnt_step /= 2 then
                  -- The first cycle of a shift whose count PREPARE could not
                  -- reduce: reduce it from the count as it is now, and
                  -- leave the read data for the next cycle. A rotation
                  -- through C takes a second cycle for the count mod 33.
                  if w_r.cnt_step = 0 then
                     n_v.cnt      := shift_prep(u_v.inst.op, v1_v, false);
                     n_v.m33sum   := mod33_sum(v1_v);
                     n_v.cnt_step := 1 when u_v.inst.op(2 downto 0) = "101" else 2;
                     n_v.cond     := cond_v;
                  else
                     n_v.cnt.k    := rot33_k(u_v.inst.op, mod33_of_sum(w_r.m33sum));
                     n_v.cnt_step := 2;
                  end if;
                  why_v := W_SHIFT;
               else
                  done_v := true;
                  pop_o  <= nr_v;
                  cnt_v  := w_r.cnt when u_v.cnt_late = '1' else u_v.cnt;

                  -- The data accesses of the micro-operation, against the
                  -- watchpoints: its reads, at the addresses that PREPARE
                  -- formed, and its store.
                  whit_v := (others => '0');
                  if rd_v(1) = '1' then
                     whit_v := whit_v or watch_hits(base_v(1), 0, wch_addr_i, wch_en_i);
                  end if;
                  if rd_v(2) = '1' then
                     whit_v := whit_v or watch_hits(base_v(2), 0, wch_addr_i, wch_en_i);
                  end if;
                  if u_v.store = '1' then
                     whit_v := whit_v or watch_hits(a_v, 1, wch_addr_i, wch_en_i);
                  end if;
                  n_v.wch     := w_r.wch or whit_v;
                  n_v.wch_any := w_r.wch_any or (or whit_v);
                  if w_r.wch_any = '0' then
                     n_v.wch_pc := u_v.inst.addr;
                  end if;

                  case u_v.kind is
                     when UOP_S0 =>
                        -- s0 with its side effect
                        x_v       := u_v.inst.x(1);
                        m_v       := u_v.inst.m(1);
                        n_v.s0val := b0_v;
                        wreg_v    := x_v;
                        wval_v    := base_v(1) when m_v(0) = '1' else base_v(1) + 1;

                     when UOP_S1 =>
                        -- s0, unless S0 had it, then s1 with its side effect
                        if u_v.inst.side(1) = '0' then
                           n_v.s0val := b0_v;
                        end if;
                        x_v       := u_v.inst.x(2);
                        m_v       := u_v.inst.m(2);
                        n_v.s1val := b1_v;
                        wreg_v    := x_v;
                        wval_v    := base_v(2) when m_v(0) = '1' else base_v(2) + 1;

                     when others =>
                        -- ISA.md §5, steps 5 to 8
                        if u_v.inst.shift = '1' then
                           res_v := shift_fast(v0_v, w_r.regs(14)(C_SR_C), cnt_v);
                        else
                           res_v := alu(u_v.inst.op, v0_v, v1_v, u_v.inst.cbit and w_r.regs(14)(C_SR_C));
                        end if;

                        -- The destination (ISA.md §4.2)
                        x_v := u_v.inst.x(0);
                        m_v := u_v.inst.m(0);
                        case m_v is
                           when "000" =>
                              wreg_v := x_v;
                              wval_v := res_v.r;
                              -- A jump: a MOVE's target is its source, ready
                              -- now; any other is ready a cycle later. MOVE
                              -- is opcode 0000 of the ALU class only: the
                              -- shift 0<0 has the same opcode.
                              if x_v = 15 then
                                 target_v := v0_v;
                                 two_v    := u_v.inst.op /= "0000" or u_v.inst.shift = '1';
                              end if;
                           when "001" | "010" =>
                              wreg_v   := x_v;
                              wval_v   := res_v.r;
                              adjust_v := x_v /= 0;
                              two_v    := adjust_v;
                           when "101" =>
                              wreg_v := x_v;
                              wval_v := a_v;
                           when "110" =>
                              wreg_v := x_v;
                              wval_v := a_v + 1;
                           when others =>
                              null;
                        end case;
                        -- A side effect on R15 is the jump's target; else a
                        -- flush after this store refetches the next instruction.
                        if (m_v = "101" or m_v = "110") and x_v = 15 then
                           target_v := regval(15, wval_v);
                        end if;
                        -- A call of one word jumps to its s1.
                        if u_v.inst.call = '1' then
                           target_v := v1_v;
                        end if;
                        store_v := u_v.store = '1';

                        -- A MOVE into a register writes its source as it
                        -- comes from the bus; the store and the jump above
                        -- never take it.
                        fres_v := res_v;
                        if byp_v then
                           fres_v := (r => b0_v, c => '0', v => '0');
                           wval_v := b0_v;
                        end if;
                  end case;

                  -- The register write. Whether it is R15, which starts a
                  -- flush, comes from the decoded field, so that the flush
                  -- does not wait for the write mux.
                  if wreg_v /= 0 then
                     n_v.regs(wreg_v) := regval(wreg_v, wval_v);
                     n_v.last         := regval(wreg_v, wval_v);
                  end if;
                  if u_v.wreg = 15 then
                     n_v.jump := '1';
                  end if;
                  if u_v.kind = UOP_OP and u_v.inst.call = '1' then
                     n_v.regs(15) := v1_v;
                     n_v.jump     := '1';
                  end if;

                  -- The flags (ISA.md §6), after the destination
                  if u_v.kind = UOP_OP and u_v.inst.mbit = '1' and
                     not (u_v.inst.x(0) = 14 and u_v.inst.m(0)(2) = '0' and u_v.inst.m(0) /= "011") then
                     n_v.regs(14) := flags(n_v.regs(14), fres_v);
                  end if;

                  -- The store, into DBUS's register, which is free or
                  -- frees itself now. It retires then, into memory or
                  -- into the I/O range, and the bus takes it later
                  -- (MICROARCH.md §5.3).
                  if store_v then
                     st_o <= '1';

                     -- A store into a word fetched but not retired, or
                     -- to a word that changes the memory map
                     if hit_v then
                        flush_v := true;
                        fwhy_v  := C_FLUSH_STORE;
                     end if;
                     n_v.rep.mem_we   := '1';
                     n_v.rep.mem_addr := a_v;
                     n_v.rep.mem_data := res_v.r;
                  end if;

                  if two_v then
                     -- The result is written now; the micro-operation
                     -- retires in the next cycle.
                     done_v         := false;
                     n_v.exec_done  := '1';
                     n_v.cond       := cond_v;
                     why_v          := W_ADJUST;
                  end if;
               end if;
            elsif bavail_v < nr_v then
               -- The read data has not come, or comes now but goes
               -- through DBUS's FIFO, a cycle later: W_LATE, which the
               -- pipeline tells from late_o and the ACK
               why_v := W_READ;
            else
               -- A store waits for room in DBUS's register.
               why_v := W_STORE;
            end if;
         end if;

         if done_v then
            n_v.uop.valid := '0';
            n_v.cnt_step  := 0;
            n_v.exec_done := '0';
            if u_v.first = '1' then
               n_v.cond := cond_v;
            end if;
            if u_v.last = '0' then
               n_v.mid := '1';
            else
               -- The instruction retires.
               n_v.rep.valid   := '1';
               n_v.rep.addr    := u_v.inst.addr;
               n_v.rep.iw      := iw_v;
               n_v.rep.skipped := not cond_v;
               n_v.rep.halt    := halt_v;
               if cond_v = '0' then
                  n_v.rep.mem_we := '0';
               end if;
               instret_o <= not u_v.counted;

               if n_v.jump = '0' then
                  n_v.regs(15) := u_v.inst.next_pc;
               end if;
               -- A jump that DECODE did not redirect FETCH for, or one it
               -- predicted taken that is skipped (MICROARCH.md §5.4), whose
               -- target is the next instruction.
               if n_v.jump = '1' and u_v.inst.early = '0' then
                  flush_v := true;
                  fwhy_v  := C_FLUSH_JUMP;
               elsif u_v.inst.early = '1' and cond_v = '0' then
                  flush_v := true;
                  fwhy_v  := C_FLUSH_SKIP;
               end if;
               if halt_v /= HALT_NONE then
                  n_v.halt := halt_v;
                  n_v.mode := HALTED_ST;
                  flush_v  := true;
                  fwhy_v   := C_FLUSH_OTHER;
               end if;
               n_v.after_go  := '0';
               n_v.mid       := '0';
               n_v.jump      := '0';
               if u_v.committed = '1' then
                  n_v.commits := n_v.commits - 1;
               end if;
            end if;
         else
            -- Nothing changes until the micro-operation retires, but the
            -- bus state and the result of a first cycle.
            if not two_v then
               n_v.regs  := w_r.regs;
               n_v.last  := w_r.last;
               n_v.jump  := w_r.jump;
            end if;
            n_v.rep := C_RETIRE_NONE;
         end if;
      end if;

      -- A first data read of an instruction commits it.
      if first_read_i = '1' then
         n_v.commits := n_v.commits + 1;
      end if;

      -- WRITE takes the next micro-operation when it is free.
      if (w_r.uop.valid = '0' or done_v) and not flush_v and n_v.mode = RUN_ST then
         accept_v := '1';
      else
         accept_v := '0';
      end if;
      ready_o <= accept_v;
      if valid_i = '1' and accept_v = '1' then
         n_v.uop := uop_i;
      end if;

      -- The address and data of the store, which DBUS
      -- takes when st_o is '1'
      st_addr_o <= a_v;
      st_data_o <= res_v.r;

      -- Without the ACK of this cycle: the pipeline adds W_RETIRE, W_EMPTY,
      -- and W_LATE a cycle later
      why_o    <= why_v;
      fwhy_o   <= fwhy_v;
      late_o   <= to_sl(not byp_v and rq_cnt_i + 1 >= popcount(u_v.reads));
      done_o   <= to_sl(done_v);
      flush_o  <= to_sl(flush_v);
      target_o <= target_v;
      w_n      <= n_v;
   end process p_write;


   p_write_reg : process (clk_i)
   begin
      if rising_edge(clk_i) then
         w_r <= w_n;

         if rst_i = '1' then
            w_r.uop        <= C_UOP_NONE;
            w_r.mode       <= PAUSED_ST when G_PAUSED else RUN_ST;
            w_r.regs       <= C_REGS_RESET;
            w_r.after_go   <= '0';
            w_r.brk_wait   <= '0';
            w_r.halt       <= HALT_NONE;
            w_r.cond       <= '0';
            w_r.mid        <= '0';
            w_r.jump       <= '0';
            w_r.cnt_step   <= 0;
            w_r.exec_done  <= '0';
            w_r.commits    <= 0;
            w_r.wch        <= (others => '0');
            w_r.wch_any    <= '0';
            w_r.wch_pc     <= (others => '0');
            w_r.rep        <= C_RETIRE_NONE;
         end if;
      end if;
   end process p_write_reg;


   -- The report of the step, in the cycle it retires, with the registers it
   -- leaves. So the performance counters see each step as soon as they can.
   p_retire : process (all)
   begin
      retire_o      <= w_n.rep;
      retire_o.regs <= w_n.regs;
   end process p_retire;

end architecture synthesis;
