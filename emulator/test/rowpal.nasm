; A palette for each row of the high-resolution mode (doc/DEVICES.md
; §1.13). The mode word keeps bit 10 with each mode, the sprites, and the
; attributes: R1 = 0x703, and R2 = 0x401, where the bit does nothing. Bit
; 11 is none, so a write of 0x803 writes 0: R3 = 0, and 0x803 with
; --no-screen-mode. Word y of the table at 0xFFFD3000 is the palette p of
; row y, and a write keeps bits 3..0: R4 = 15, and the dumps of rows 0 to
; 2 and of row 511 are 0, 2, 0, and 0xF. The word after the table is
; memory, and keeps 0xAAAAAAAA. In the mode 0x403, a pixel of value v in
; row y has the color of word 16p + v of the palette. --color prints two
; rows of pixels to a line, the top pixel in the foreground and the
; bottom one in the background. Line 0 has (0, 0), value 1 of palette 0,
; red, over (0, 1), value 1 of palette 2, green. Lines 1 to 254 are
; black, and so empty. Line 255 has row 510, black, over row 511 in
; palette 15, whose color 0 is blue: 639 blocks of black over blue, and
; then black over the white of (639, 511), value 1. With
; --no-screen-mode the words are memory, which keeps what was written,
; and the picture is the same, as it takes bits 3..0 alone.
SCREEN          .EQU    0xFFFF0000
MODE            .EQU    0xFFFFFF87
PALETTE         .EQU    0xFFFD2000
ROWS            .EQU    0xFFFD3000
                MOVE    @MODE, 0x703
                MOVE    R1, @MODE       ; 0x703
                MOVE    @MODE, 0x401
                MOVE    R2, @MODE       ; 0x401
                MOVE    @MODE, 0x803
                MOVE    R3, @MODE       ; 0
                MOVE    @PALETTE+0x01, 0x00FF0000  ; red
                MOVE    @PALETTE+0x21, 0x0000FF00  ; green
                MOVE    @PALETTE+0xF0, 0x000000FF  ; blue
                MOVE    @PALETTE+0xF1, 0x00FFFFFF  ; white
                MOVE    @ROWS+1, 0xFFFFFFF2  ; row 1: palette 2
                MOVE    @ROWS+511, 0xFFFFFFFF  ; row 511: palette 15
                MOVE    @ROWS+512, 0xAAAAAAAA  ; after the table
                MOVE    R4, @ROWS+511   ; 15
                MOVE    @SCREEN, 1      ; (0, 0)
                MOVE    @SCREEN+80, 1   ; (0, 1)
                MOVE    @0xFFFF9FFF, 0x10000000  ; (639, 511)
                MOVE    @MODE, 0x403
                HALT
