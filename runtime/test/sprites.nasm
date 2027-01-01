; Run after start.nasm. Calls the routines of lib.nasm for the sprites
; (DEVICES.md §13).
;
; The mode word. nice_sprites_on(4) writes 0x104, which has no mode and
; writes 0, reads 0, writes 3, which writes 0 too, and returns 0. Then
; nice_sprites_on(2) writes 0x102, reads it back, and returns 1: the
; dump of the mode word is 0x102. The two results go to results, and
; main returns them in R1 and R2: R1 = 0, R2 = 1.
;
; The sprites. nice_sprite_bitmap copies the 128 words of bitmap to
; bitmap 5, 0xFFFD4000 + 128 * 5 = 0xFFFD4280: the dumps show its first
; word, 0x12345678, and its last, 0x9ABCDEF0 at 0xFFFD42FF, and the
; first word of bitmap 6 after it, 0. nice_sprite_palette copies the 16
; words of colors, i * 0x110000, to the palette of sprite 127, at
; 0xFFFD1000 + 16 * 127 = 0xFFFD17F0. nice_sprite_move puts sprite 127
; at x = -8 and y = 511: its position, 0xFFFD00FE, is 0x01FFFFF8.
; nice_sprite_show shows it with 0x06A07F85, bitmap 5 with the height
; 0x35 in bits 27..21, the width 1 in bits 20..14, the six bits 13..8 of
; the control word, and bit 7, which the control word does not keep: it is
; 0x86A07F05 at 0xFFFD00FF. Sprite 0 is shown with
; bitmap 1 and then hidden: its words are 0 at the end.
;
; Steps, from the comments in lib.nasm. The start-up code is 4 steps,
; and main runs 27 instructions. The routines run 7 (sprites_on without
; the sprites), 6 (with them), 164 (bitmap), 28 (palette), 6 (move), 4
; twice (show), and 3 (hide): 222. HALT is one more: 4 + 27 + 222 + 1 =
; 254 steps. R3 = 0x01FFFFF8, from the move. R14 = 0x09000000: Z from
; the last DEC[M] of the palette's copy, as no later instruction sets
; the flags.
;
; nice_sprites_on(4) returns 1 on the cores of hdl/, where the mode word
; is memory and keeps 0x104, so the test is not kept for them (Makefile).

_main           MOVE    R1, 4
                CALL    _nice_sprites_on
                MOVE    @results, R1
                MOVE    R1, 2
                CALL    _nice_sprites_on
                MOVE    @results+1, R1
                MOVE    R1, 5
                MOVE    R2, bitmap
                CALL    _nice_sprite_bitmap
                MOVE    R1, 127
                MOVE    R2, colors
                CALL    _nice_sprite_palette
                MOVE    R1, 127
                MOVE    R2, -8
                MOVE    R3, 511
                CALL    _nice_sprite_move
                MOVE    R1, 127
                MOVE    R2, 0x06A07F85
                CALL    _nice_sprite_show
                MOVE    R1, 0
                MOVE    R2, 1
                CALL    _nice_sprite_show
                MOVE    R1, 0
                CALL    _nice_sprite_hide
                MOVE    R1, @results
                MOVE    R2, @results+1
                RET
results         .DAT    0, 0
colors          .DAT    0x000000, 0x110000, 0x220000, 0x330000
                .DAT    0x440000, 0x550000, 0x660000, 0x770000
                .DAT    0x880000, 0x990000, 0xAA0000, 0xBB0000
                .DAT    0xCC0000, 0xDD0000, 0xEE0000, 0xFF0000
bitmap          .DAT    0x12345678
                .BLK    126
                .DAT    0x9ABCDEF0
