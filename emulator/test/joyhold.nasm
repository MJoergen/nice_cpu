; The joysticks of --keys (doc/DEVICES.md §14.2), run with --step-time and
; test/joyhold.keys. Before each step, the events whose frame the frame
; counter has reached are applied. Frame 1 starts at step 16667, and frame
; 2 at 33334. The steps are:
;     0      R1 = joystick 1 = 0x10: fire, from frame 0
;     1      R2 = joystick 2 = 0
;     2      TIME_SKIP <- 16667: 3-16669 wait, into frame 1
; 16670      R3 = joystick 1 = 0x11: up, and fire still
; 16671      R4 = joystick 2 = 0x04: left
; 16672      TIME_SKIP <- 16667: 16673-33339 wait, into frame 2
; 33340      R5 = joystick 1 = 0x01: fire is released
; 33341      R6 = joystick 2 = 0x0C: right too, as left is not released
; 33342      R7 = word 2 of the keys = 0x8000: RIGHT, and no joystick
; 33343      HALT
; 33344 steps, PC = 7 * 2 + 2 * 3 + 1 = 0x15.
TIME_SKIP       .EQU    0xFFFFFF5F
KEYS            .EQU    0xFFFC0000
JOYS            .EQU    0xFFFC0010
                MOVE    R1, @JOYS
                MOVE    R2, @JOYS+1
                MOVE    @TIME_SKIP, 16667
                MOVE    R3, @JOYS
                MOVE    R4, @JOYS+1
                MOVE    @TIME_SKIP, 16667
                MOVE    R5, @JOYS
                MOVE    R6, @JOYS+1
                MOVE    R7, @KEYS+2
                HALT
