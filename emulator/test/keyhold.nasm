; The keys of --keys (doc/DEVICES.md §14.2), run with --step-time and
; test/keyhold.keys, which holds LSHIFT from frame 0, holds LEFT at frame
; 3 and releases it at frame 5, and holds key 0x2D at frame 5. Before
; each step, the events whose frame the frame counter has reached are
; applied, so a read of the counter at step k, which returns k / 16667,
; and a read of the keys in a later step see the events of that frame.
; The program polls the counter, and after each change reads LEFT, bit 16
; of word 2. It halts after the change where it sees LEFT released, once
; it has seen it held: R3 = 3, the frame where it saw LEFT held, R4 = 5,
; the frame where it saw it released, R5 = 0x2000, word 1 then, with bit
; 13 of 0x2D, and R6 = 2, word 7 at step 1, with bit 1 of LSHIFT.
;
; The steps: 0 and 1, then POLL at 2 + 3j until it reads the next frame.
; Frame f is read first at the first such step that is 16667f or more:
; 16667 for frame 1. From POLL there, 8 steps to POLL again while LEFT
; is not held, and 9 while it is held. So POLL runs at 16675 + 3j and
; reads frame 2 at 33334, then at 33342 + 3j, and reads frame 3 at
; 50001. There LEFT is held, so POLL runs at 50010 + 3j and reads frame
; 4 at 66669, then at 66678 + 3j, and reads frame 5 at 83337. There LEFT
; is up and R3 is set: 6 steps to RELEASED, and 5 more to the HALT, step
; 83347. 83348 steps, and PC 0x16 after the HALT.
FRAMES          .EQU    0xFFFFFF10
KEYS            .EQU    0xFFFC0000
                MOVE    R2, @FRAMES     ; 0
                MOVE    R6, @KEYS+7     ; LSHIFT: 2
poll            MOVE    R1, @FRAMES
                CMP     R1, R2
        ?Z      JMP     poll
                MOVE    R2, R1
                AND[M]  R0, @KEYS+2, 0x10000  ; LEFT
        ?Z      JMP     released
                TST     R3
        ?Z      MOVE    R3, R1          ; held first here
                JMP     poll
released
                TST     R3
        ?Z      JMP     poll            ; not yet held
                MOVE    R4, R1
                MOVE    R5, @KEYS+1
                HALT
