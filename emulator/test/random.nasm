; RANDOM (DEVICES.md §15), run with --step-time, where the word is a
; function of the steps since the emulator started and of the data reads
; of the step before the read, k: W(s, k) of test/randomword.py, which
; checks the words of random.expected. Run with
;   --step-time -d 0x100:6 -d 0xffffff52:1
; The steps are:
;    0    [0x100] = W(0, 0)
;    1    [0x101] = W(1, 0): the next step, another word
;    2    [0x102] = W(2, 0) xor W(2, 1): two reads of one instruction
;    3    [0x103] = [0x100] + W(3, 1): s0 is read first, so k = 1
;    4    RANDOM <- 5, ignored
;    5    [0x104] = W(5, 0), not 5
;    6    TIME_SKIP <- 3
;    7-9  3 wait steps, which count as steps
;   10    [0x105] = W(10, 0)
;   11    HALT
; 12 steps, PC = 0x1b. The dump reads W(12, 0), with no side effect.
; Also run with --step-time --no-cycle-counter (random_mem in the
; Makefile), where the word is memory: 0x100-0x103 read 0, and 0x104,
; 0x105, and the dump 5.
RANDOM          .EQU    0xFFFFFF52
TIME_SKIP       .EQU    0xFFFFFF5F
                MOVE    @0x100, @RANDOM
                MOVE    @0x101, @RANDOM
                XOR     @0x102, @RANDOM, @RANDOM
                ADD     @0x103, @0x100, @RANDOM
                MOVE    @RANDOM, 5
                MOVE    @0x104, @RANDOM
                MOVE    @TIME_SKIP, 3
                MOVE    @0x105, @RANDOM
                HALT
