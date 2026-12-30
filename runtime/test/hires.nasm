; Run after start.nasm. Calls the routines of lib.nasm for the
; high-resolution mode (DEVICES.md §1.13).
;
; The palette. nice_palette_hires writes entries 0-15: the 15 colors of
; colors.nasm in their order, each component n as the byte n * 0x11, so
; that light red, F66, is 0xFF6666, light green, 8E8, 0x88EE88, light
; blue, 0DF, 0x00DDFF, navy, 00A, 0x0000AA, and dark blue, 036, 0x003366,
; and then orange, 0xFF8800. main writes entries 0 and 16 before: entry 0
; is black after the call, and entry 16 stays.
;
; The frame. main writes the first two words of a frame at 0x10000 and its
; last at 0x19FFF, and nice_hires_copy copies its 40960 words to
; 0xFFFF0000-0xFFFF9FFF: the dumps show the three words, and the word after
; the screen, which it leaves 0, though main writes the word after the
; frame, 0x1A000, too.
;
; Steps. The start-up code is steps 0-3, and main's writes of entries 0
; and 16 are 4 and 5. The call of nice_palette_hires is 6, which runs 50
; steps, 7-56. The four writes are 57-60, the load of R1 61, and the call
; of nice_hires_copy 62, which runs 46084 steps, 63-46146. Then main
; clears R1, 46147, and returns, 46148, and HALT is 46149: 46150 steps.
; R1 = 0, R2 = 0xFFFFA000 and R3 = 0, from the copy. R14 = 0x09000000: Z
; from the last DEC[M] of the copy.
_main           MOVE    @0xFFFD2000, 0x00ABCDEF
                MOVE    @0xFFFD2010, 0x00123456
                CALL    _nice_palette_hires
                MOVE    @0x10000, 0x76543210
                MOVE    @0x10001, 0xFEDCBA98
                MOVE    @0x19FFF, 0xDDCCBBAA
                MOVE    @0x1A000, 0x11111111
                MOVE    R1, 0x10000
                CALL    _nice_hires_copy
                MOVE    R1, 0
                RET
