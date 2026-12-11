; The attributes of the text (doc/DEVICES.md §1.1, §1.10). The mode word
; keeps bit 9 with a mode and the sprites, and writes 0 for a value that is
; no mode: R1 = 0x200, R2 = 0 for 0x203, R3 = 0x302, R4 = 0 for 0x400, and
; R5 = 0x300. The last write, 0x200, turns the attributes on, and --color
; prints each escape with a reset, then 4 for bit 8 and 5 for bit 20, and
; the blue of each color as its top 3 bits b made 4 bits, b<<1 | b>>2:
; "A" white on black, underlined, "B" blinking, with blue 0xE shown as
; 0xFF, "C" both, "D" neither, so the escapes change at each, and "E" with
; the background's blue 3 (b = 1) shown as 0x22, blinking, and the
; foreground's blue 0xA (b = 5) shown as 0xBB. "F" has the word of "E",
; and so no escape of its own.
SCREEN          .EQU    0xFFFF0000
MODE            .EQU    0xFFFFFF87
                MOVE    @MODE, 0x200
                MOVE    R1, @MODE       ; 0x200
                MOVE    @MODE, 0x203
                MOVE    R2, @MODE       ; 0
                MOVE    @MODE, 0x302
                MOVE    R3, @MODE       ; 0x302
                MOVE    @MODE, 0x400
                MOVE    R4, @MODE       ; 0
                MOVE    @MODE, 0x300
                MOVE    R5, @MODE       ; 0x300
                MOVE    @MODE, 0x200
                MOVE    @SCREEN, 0x000FFF41  ; "A" underlined
                MOVE    @SCREEN+1, 0x001FFE42  ; "B" blinking
                MOVE    @SCREEN+2, 0x001FFF43  ; "C" both
                MOVE    @SCREEN+3, 0x000FFE44  ; "D" neither
                MOVE    @SCREEN+4, 0x00300A45  ; "E" blue 3 and 0xA
                MOVE    @SCREEN+5, 0x00300A46  ; "F" the same colors
                HALT
