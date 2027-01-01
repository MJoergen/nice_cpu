; The columns of --sprites (doc/DEVICES.md §13.2): the most that the
; sprites with a width have on a row, and the first row and frame that
; have them, at each count of the frame counter. Run with --step-time
; --sprites, where frame N ends at step 16667 * (N + 1). The steps are:
;     0-4    sprites 0 and 1 at y = 226, with the widths 100 and 27
;     5      TIME_SKIP <- 16667: 6-16672 wait, over the end of frame 0,
;            which has 127 columns on row 226
; 16673-16674 sprite 0 at y = 100, to row 131, and sprite 1 at y = 131:
;            127 on row 131 alone, no more than before
; 16675      TIME_SKIP <- 16667: 16676-33342 wait, over the end of frame 1
; 33343-33344 sprite 2 at y = 131, with the width 1 and the height 127:
;            128 on row 131
; 33345      TIME_SKIP <- 33334: 33346-66679 wait, over the ends of the
;            frames 2, at 50001, and 3, at 66668
; 66680-66681 sprite 3 at y = 131, with the width 127, which no frame has
; 66682      HALT
; 66683 steps, PC = 14 * 3 + 1 = 0x2B, and the line has 128 columns on row
; 131 of frame 2. With --max-steps 100 (spritecols_none in the Makefile)
; the run ends in frame 0, and no frame has been counted.
MODE            .EQU    0xFFFFFF87
TIME_SKIP       .EQU    0xFFFFFF5F
SPRITES         .EQU    0xFFFD0000
                MOVE    @MODE, 0x100
                MOVE    @SPRITES, 0x00E20000
                MOVE    @SPRITES+1, 0x80190000
                MOVE    @SPRITES+2, 0x00E20064
                MOVE    @SPRITES+3, 0x8006C000
                MOVE    @TIME_SKIP, 16667
                MOVE    @SPRITES, 0x00640000
                MOVE    @SPRITES+2, 0x00830064
                MOVE    @TIME_SKIP, 16667
                MOVE    @SPRITES+4, 0x00830000
                MOVE    @SPRITES+5, 0x8FE04000
                MOVE    @TIME_SKIP, 33334
                MOVE    @SPRITES+6, 0x00830000
                MOVE    @SPRITES+7, 0x801FC000
                HALT
