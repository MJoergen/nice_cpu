; Run after start.nasm with --step-time, so that the frame counter counts
; once each 16667 steps. Calls the routines of lib.nasm for the bitmap
; mode and the frame counter (DEVICES.md §1.11, §1.12).
;
; The palette. nice_palette_default writes the colors of RGB 3-3-2:
; entries 0-7 are 0, 0x55, 0xAA, 0xFF, 0x2400, 0x2455, 0x24AA, 0x24FF;
; 0x6D, 011 011 01, is 0x6D6D55; and 0xF8-0xFF are 0xFFDB00, 0xFFDB55,
; 0xFFDBAA, 0xFFDBFF, 0xFFFF00, 0xFFFF55, 0xFFFFAA, 0xFFFFFF.
;
; The frame. main writes the first and the last word of a frame at
; 0x10000, and nice_bitmap_copy copies its 20480 words to 0xFFFF0000-
; 0xFFFF4FFF: the dumps show the two words, and the word after the
; screen, which it leaves 0.
;
; Steps. The start-up code is steps 0-3, and main's call of
; nice_palette_default is 4, which runs 3586 steps, 5-3590. The two
; writes are 3591 and 3592, and the call of nice_frame_wait 3593. Its
; first read, at 3594, is 3594 / 16667 = 0, and the reads of its loop
; are at 3595 + 3j, of which the first at or after 16667 is at 16669,
; j = 4358, which returns 1, so N = 4359 and the wait is 2 + 3 * 4359 =
; 13079 steps, 3594-16672. main stores the count, 16673, and calls
; nice_bitmap_copy at 16675, which runs 23043 steps, 16676-39718. Then
; main loads the count, 39719, and returns, 39720, and HALT is 39721:
; 39722 steps. R1 = 1, the count. R2 = 0xFFFF5000 and R3 = 0, from the
; copy, and R4 = 0, from the last entry of the palette. R14 = 0x09000000:
; Z from the last DEC[M] of the copy.
;
; It waits for the frame counter, which is memory with --no-cycle-counter
; and on the cores of hdl/, so it is not kept for them (Makefile).

_main           CALL    _nice_palette_default
                MOVE    @0x10000, 0x04030201
                MOVE    @0x14FFF, 0xDDCCBBAA
                CALL    _nice_frame_wait
                MOVE    @results, R1
                MOVE    R1, 0x10000
                CALL    _nice_bitmap_copy
                MOVE    R1, @results
                RET
results         .DAT    0
