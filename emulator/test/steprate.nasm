; The microsecond counter at a rate of --step-rate N (DEVICES.md §3): after
; C steps it reads C * 1000000 / N, rounded down, and a write of M to
; TIME_SKIP skips M * N / 1000000 wait steps, rounded up. Run at N =
; 1500000 (steprate) and 3000000 (steprate3), with the dumps of 0x200, of
; TIME_LO, of the frame counter, and of CLOCK_USEC, the clock of the time
; of day, which counts the same microseconds from 0.
;
;   step    N = 1500000              N = 3000000
;    0      [0x200] = 0              0
;    1      [0x201] = 0              0
;    2      [0x202] = 1              0
;    3      TIME_SKIP <- 16667: S = 25001 wait steps, or 50001
;    4+S    [0x203] = 16670          16668
;    5+S    [0x204] = FRAMES = 1     1
;    6+S    TIME_SKIP <- 10: T = 15 wait steps, or 30
;    7+S+T  HALT
;
; At 1500000: S = 16667 * 1.5 = 25000.5, so 25001, and the reads at 25005
; and 25006 steps give 16670 and 16670.67, so 16670, frame 16670 / 16667
; = 1. 25024 steps in all, and the dump reads 25024 / 1.5 = 16682.67,
; so 16682. At 3000000: S = 50001, and the reads at 50005 and 50006
; steps give 16668.33 and 16668.67, so 16668, and frame 1. 50039 steps,
; and the dump reads 16679.67, so 16679. Both halt with PC = 0x16, after
; seven instructions of 3 words and the HALT.
FRAMES          .EQU    0xFFFFFF10
TIME_LO         .EQU    0xFFFFFF44
TIME_SKIP       .EQU    0xFFFFFF5F
                MOVE    @0x200, @TIME_LO
                MOVE    @0x201, @TIME_LO
                MOVE    @0x202, @TIME_LO
                MOVE    @TIME_SKIP, 16667
                MOVE    @0x203, @TIME_LO
                MOVE    @0x204, @FRAMES
                MOVE    @TIME_SKIP, 10
                HALT
