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
; The palettes of the rows. main writes the first two words of a table at
; 0x1A000, its last at 0x1A1FF, and the word after it, and
; nice_row_palettes_copy copies its 512 words to 0xFFFD3000-0xFFFD31FF:
; the dumps show 15 and 7, and 10 and the word after the table, which
; stays 0.
;
; Steps. The start-up code is steps 0-3, and main's writes of entries 0
; and 16 are 4 and 5. The call of nice_palette_hires is 6, which runs 50
; steps, 7-56. The four writes are 57-60, the load of R1 61, and the call
; of nice_hires_copy 62, which runs 46084 steps, 63-46146. Then
; come four writes, 46147-46150, the load of R1, 46151, and the call of
; nice_row_palettes_copy, 46152, which runs 580 steps, 46153-46732. main
; clears R1, 46733, and returns, 46734, and HALT is 46735: 46736 steps.
; R1 = 0, R2 = 0xFFFD3200 and R3 = 0, from the last copy. R14 =
; 0x09000000: Z from the last DEC[M] of the copy.
_main           MOVE    @0xFFFD2000, 0x00ABCDEF
                MOVE    @0xFFFD2010, 0x00123456
                CALL    _nice_palette_hires
                MOVE    @0x10000, 0x76543210
                MOVE    @0x10001, 0xFEDCBA98
                MOVE    @0x19FFF, 0xDDCCBBAA
                MOVE    @0x1A000, 0x11111111
                MOVE    R1, 0x10000
                CALL    _nice_hires_copy
                MOVE    @0x1A000, 15
                MOVE    @0x1A001, 7
                MOVE    @0x1A1FF, 10
                MOVE    @0x1A200, 5
                MOVE    R1, 0x1A000
                CALL    _nice_row_palettes_copy
                MOVE    R1, 0
                RET
