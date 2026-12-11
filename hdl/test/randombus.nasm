; The bus decoder of test/tb_core.vhd and the word of random numbers,
; src/random.vhd (DEVICES.md §15). The emulator reads the host's words,
; and the core its generator's, so the words go to R0, which drops them.
; The program reads only what is the same on both: the write of RANDOM,
; which is ignored, the word after it, 0xFFFFFF53, which reads 0 from
; src/perf.vhd, and READ_LO, which counts the reads of RANDOM. R1 = 0,
; and R5 = 5, the data reads before it.
RANDOM          .EQU    0xFFFFFF52
READ_LO         .EQU    0xFFFFFF4A
                MOVE    R0, @RANDOM
                XOR     R0, @RANDOM, @RANDOM
                MOVE    @RANDOM, 5
                MOVE    R0, @RANDOM
                MOVE    R1, @0xFFFFFF53
                MOVE    R5, @READ_LO
                HALT
