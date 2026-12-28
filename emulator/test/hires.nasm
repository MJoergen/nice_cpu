; The high-resolution mode of the screen (doc/DEVICES.md §1.13). The mode
; word keeps a write of 3, and of 0x303 with the sprites and the
; attributes: R1 = 0x303, R2 = 3, and the dump of the mode word is 3. The
; palette at 0xFFFD2000 is the bitmap mode's: the dump of entries 0 to 2
; is 0, 0x00FF0000, and 0x0000FF00. In the mode, pixel x of row y is
; pixel x mod 8 of the word at 0xFFFF0000 + 80*y + x/8, pixel k being bits
; 4k+3..4k, in the color of its palette entry. --color prints two rows of
; pixels to a line, as upper half blocks, the top pixel in the foreground
; and the bottom one in the background. Line 0 has (0, 0) red over (0, 1)
; green, (1, 0) green over black, 5 blocks of black, (7, 0) white over
; black, and then (8, 1) red under black. Lines 1 to 254 are black, and so
; empty. Line 255 has 639 blocks of black, then (639, 511), the last
; pixel, bits 31..28 of the last word, white under black. The word after
; it, at 0xFFFFA000, is not the screen's: the dump of the last word and
; this one is 0xF0000000 and 0x11111111. --screen prints only the size,
; and with -2004 the 640x400 that cover the 25 rows of its text.
SCREEN          .EQU    0xFFFF0000
MODE            .EQU    0xFFFFFF87
                MOVE    @MODE, 0x303
                MOVE    R1, @MODE       ; 0x303
                MOVE    @MODE, 3
                MOVE    R2, @MODE       ; 3
                MOVE    @0xFFFD2001, 0x00FF0000  ; red
                MOVE    @0xFFFD2002, 0x0000FF00  ; green
                MOVE    @0xFFFD200F, 0x00FFFFFF  ; white
                MOVE    @SCREEN, 0xF0000021  ; (0, 0) red, (1, 0) green, (7, 0) white
                MOVE    @0xFFFF0050, 0x00000002  ; (0, 1) = 80 + 0, green
                MOVE    @0xFFFF0051, 0x00000001  ; (8, 1) = 80 + 1, red
                MOVE    @0xFFFF9FFF, 0xF0000000  ; (639, 511) white
                MOVE    @0xFFFFA000, 0x11111111  ; after the screen
                HALT
