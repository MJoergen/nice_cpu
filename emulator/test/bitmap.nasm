; The bitmap mode of the screen (doc/DEVICES.md §1.12). The mode word
; keeps a write of 2: R1 = 2, and the dump of the mode word is 2. The
; palette at 0xFFFD2000 keeps bits 23..0 of a write: R2 = 0x00FF0000,
; and the dump of entries 0 to 2 is 0, 0x00FF0000, and 0x0000FF00. In the
; mode, pixel x of row y is byte x mod 4 of the word at 0xFFFF0000 +
; 80*y + x/4, byte b being bits 8b+7..8b, in the color of its palette
; entry. --color prints two rows of pixels to a line, as upper half
; blocks, the top pixel in the foreground and the bottom one in the
; background. Line 0 has (0, 0) red over (0, 1) green, then (1, 0) green
; over black. Lines 1 to 126 are black, and so empty. Line 127 has 319
; blocks of black, then (319, 255), the last pixel, byte 3 of the last
; word, white under black. --screen prints only the size, and with -2004
; the 320x200 that cover the 25 rows of its text.
SCREEN          .EQU    0xFFFF0000
MODE            .EQU    0xFFFFFF87
                MOVE    @MODE, 2
                MOVE    R1, @MODE       ; 2
                MOVE    @0xFFFD2001, 0xAAFF0000  ; red
                MOVE    @0xFFFD2002, 0x0000FF00  ; green
                MOVE    @0xFFFD20FF, 0x00FFFFFF  ; white
                MOVE    R2, @0xFFFD2001  ; 0x00FF0000
                MOVE    @SCREEN, 0x00000201  ; (0, 0) red, (1, 0) green
                MOVE    @0xFFFF0050, 0x00000002  ; (0, 1) = 80 + 0, green
                MOVE    @0xFFFF4FFF, 0xFF000000  ; (319, 255) white
                HALT
