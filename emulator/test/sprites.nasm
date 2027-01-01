; The sprites (doc/DEVICES.md §13). Bit 8 of the mode word shows them, in
; each mode: R1 = 0x101, and the dump of the mode word is 0x101. A
; position keeps all 32 bits, a control word bits 31, 27..8, and 6..0, a
; palette word bits 23..0, and a bitmap word all 32 bits. So the dump of
; sprite 0's position and control word is 0xFFF08001 and 0x8FFFFF7F, and
; of sprite 127's 0x00100020 and 0x06A06105, for the 0x76A06185 written:
; the height 0x35, the width 1, and bits 13, 8 bits a pixel, and 8, mirror
; x, are kept, and bits 30..28 and 7 are not.
; Color 1 of sprite 0's palette is 0x00123456, and color 15 of sprite
; 127's 0x00FFFFFF. The first and the last word of the bitmaps are
; 0xFEDCBA98 and 0x76543210. A read returns what the write kept:
; R2 = 0x8FFFFF7F and R3 = 0x00123456. The words after the positions,
; at 0xFFFD0100, and after the palettes, at 0xFFFD1800, are memory, and
; keep 0xAAAAAAAA. With --no-screen-mode all these words are memory, and
; keep what was written: R2 = 0xFFFFFFFF and R3 = 0xAB123456.
MODE            .EQU    0xFFFFFF87
                MOVE    @MODE, 0x101
                MOVE    R1, @MODE       ; 0x101
                MOVE    @0xFFFD0000, 0xFFF08001  ; sprite 0's position
                MOVE    @0xFFFD0001, 0xFFFFFFFF  ; and control word
                MOVE    @0xFFFD00FE, 0x00100020  ; sprite 127's position
                MOVE    @0xFFFD00FF, 0x76A06185  ; and control word
                MOVE    @0xFFFD1001, 0xAB123456  ; sprite 0's color 1
                MOVE    @0xFFFD17FF, 0xFFFFFFFF  ; sprite 127's color 15
                MOVE    @0xFFFD4000, 0xFEDCBA98  ; bitmap 0, row 0, word 0
                MOVE    @0xFFFD7FFF, 0x76543210  ; bitmap 127, row 31, word 3
                MOVE    @0xFFFD0100, 0xAAAAAAAA
                MOVE    @0xFFFD1800, 0xAAAAAAAA
                MOVE    R2, @0xFFFD0001  ; 0x8FFFFF7F
                MOVE    R3, @0xFFFD1001  ; 0x00123456
                HALT
