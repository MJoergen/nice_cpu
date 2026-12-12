; The bus decoder of test/tb_core.vhd and the word of random numbers,
; src/random.vhd (DEVICES.md §15). The emulator reads the host's words,
; and the core its generator's, so no word goes to a register as it is.
; Each is the count of a shift of 1 to the right, which leaves 1 for the
; count 0 and 0 for every other count (ISA.md §5.2), and a word of the
; generator is never 0. So R1, R2, and R3 are 0 where the decoder selects
; the generator, and 1 where the read reaches src/perf.vhd, which reads
; 0 there. The two writes are ignored. JUMP_HI, the word before RANDOM,
; and 0xFFFFFF53, the word after it, read 0 from src/perf.vhd, and
; READ_LO counts the reads: R6 = 7, the data reads before it.
;
; With G_CYCLE_COUNTER false, as with --no-cycle-counter, the word is
; memory: R1 = 1, as it holds 0, R2 = 0 after the write of 5, and R3 = 1
; after the write of 0. The other words are as before.
RANDOM          .EQU    0xFFFFFF52
JUMP_HI         .EQU    0xFFFFFF51
READ_LO         .EQU    0xFFFFFF4A
                SHR     R1, 1, @RANDOM
                MOVE    @RANDOM, 5
                SHR     R2, 1, @RANDOM
                MOVE    @RANDOM, 0
                SHR     R3, 1, @RANDOM
                XOR     R0, @RANDOM, @RANDOM
                MOVE    R4, @JUMP_HI
                MOVE    R5, @0xFFFFFF53
                MOVE    R6, @READ_LO
                HALT
