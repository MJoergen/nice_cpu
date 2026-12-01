; The frame counter (DEVICES.md §1.11), run with --step-time, so that it
; counts once each 16667 steps: a read at step k returns k / 16667, as
; TIME_LO returns k there. A skip of TIME_SKIP moves it, a write to it is
; ignored, and the word after it is memory. Run with
;   --step-time -d 0x200:5 -d 0xffffff10:2
; The steps are:
;      0    [0x200] = FRAMES = 0
;      1    FRAMES <- 0x55, ignored
;      2    [0xFFFFFF11] <- 0x66, memory
;      3    TIME_SKIP <- 16662
;      4-16665 16662 wait steps
;  16666    [0x201] = FRAMES = 0, the last step of frame 0
;  16667    [0x202] = FRAMES = 1
;  16668    TIME_SKIP <- 16664
;  16669-33332 16664 wait steps
;  33333    [0x203] = FRAMES = 1, the last step of frame 1
;  33334    [0x204] = FRAMES = 2
;  33335    HALT
; 33336 steps. The dump reads FRAMES after them, 33336 / 16667 = 2, and
; the 0x66 at 0xFFFFFF11.
; Also run with --no-cycle-counter (frames_mem in the Makefile), where
; FRAMES is memory: [0x200] = 0, the four reads after the write 0x55,
; and the dump 0x55 and 0x66, in the same 33336 steps, as TIME_SKIP stays
; a device.
FRAMES          .EQU    0xFFFFFF10
TIME_SKIP       .EQU    0xFFFFFF5F
                MOVE    @0x200, @FRAMES
                MOVE    @FRAMES, 0x55
                MOVE    @0xFFFFFF11, 0x66
                MOVE    @TIME_SKIP, 16662
                MOVE    @0x201, @FRAMES
                MOVE    @0x202, @FRAMES
                MOVE    @TIME_SKIP, 16664
                MOVE    @0x203, @FRAMES
                MOVE    @0x204, @FRAMES
                HALT
