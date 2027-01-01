; The NICE runtime library (ABI.md). It goes after the program's
; own files, followed by muldiv_mpu.nasm or muldiv_soft.nasm, which hold the
; multiply and divide routines, the bit counts __clz, __ctz, and __popcnt,
; and _nice_isqrt64. Every routine follows the C ABI of ABI.md.
; It holds no word that it writes: the two vectors it jumps through,
; ___wasm_trap_vector and ___putc_vector, are in the start-up code, so that
; a system whose code runs from a ROM can put them in its RAM (ABI.md).

; ___wasm_trap: the default trap handler. It is the reserved control word
; 0x0FE00000 (§5.3), which halts with R1 and R2 as the trap left them. The
; emulator reports a reserved control instruction and exits with status 2,
; so a trap does not look like the normal end of the program.
___wasm_trap
                .DAT    0x0FE00000

; __clz64, __ctz64, __popcnt64: R1:R2 = the same counts for the 64-bit
; number in R1:R2. The result is at most 64, so R2 = 0.
; __clz64 steps: 6 + __clz(R2) if R2 is not 0, else 6 + __clz(R1).
                .ALIGN  2
__clz64         TST     R2
        ?Z      JMP     __clz64.lo
                MOVE    R1, R2
                CALL    __clz
                MOVE    R2, 0
                RET
                .ALIGN  2
__clz64.lo
                CALL    __clz
                ADD     R1, R1, 32
                MOVE    R2, 0
                RET

; __ctz64 steps: 5 + __ctz(R1) if R1 is not 0, else 7 + __ctz(R2).
                .ALIGN  2
__ctz64         TST     R1
        ?Z      JMP     __ctz64.hi
                CALL    __ctz
                MOVE    R2, 0
                RET
                .ALIGN  2
__ctz64.hi
                MOVE    R1, R2
                CALL    __ctz
                ADD     R1, R1, 32
                MOVE    R2, 0
                RET

; __popcnt64 steps: 8 + __popcnt(R1) + __popcnt(R2). Uses R3 and R4.
                .ALIGN  2
__popcnt64
                MOVE    R4, R2
                CALL    __popcnt
                MOVE    R3, R1
                MOVE    R1, R4
                CALL    __popcnt
                ADD     R1, R1, R3
                MOVE    R2, 0
                RET

; The device routines of ABI.md: the console (DEVICES §1), the performance counters
; (DEVICES §3), the emulator's character screen, the frame counter, the bitmap
; mode, and the high-resolution mode (DEVICES §1), the sprites (DEVICES §13), and
; the keys held down (DEVICES §14). Unlike the routines above, programs call them
; by their C names. The console output goes through ___putc_vector, so that a
; monitor can direct it to its screen.
__nice.console  .EQU    0xFFFFFF00
__nice.cycle_lo .EQU    0xFFFFFF40
__nice.cycle_hi .EQU    0xFFFFFF41
__nice.instr_lo .EQU    0xFFFFFF42
__nice.instr_hi .EQU    0xFFFFFF43
__nice.screen   .EQU    0xFFFF0000      ; 80 columns, 32 rows
__nice.blank    .EQU    0x000FFE20      ; a blank in white on black (DEVICES.md §1.1, §1.4)
__nice.frames   .EQU    0xFFFFFF10      ; the frame counter (DEVICES.md §1.11)
__nice.palette  .EQU    0xFFFD2000      ; the palette (DEVICES.md §1.12, §1.13)
__nice.rows     .EQU    0xFFFD3000      ; the palettes of the rows (DEVICES.md §1.13)
__nice.mode     .EQU    0xFFFFFF87      ; the screen's mode word (DEVICES.md §1.10)
__nice.sprites  .EQU    0xFFFD0000      ; the sprites' positions (DEVICES.md §13)
__nice.controls .EQU    0xFFFD0001      ; and their control words
__nice.colors   .EQU    0xFFFD1000      ; their palettes
__nice.bitmaps  .EQU    0xFFFD4000      ; their bitmaps
__nice.keys     .EQU    0xFFFC0000      ; the keys held down (DEVICES.md §14)
__nice.keysig   .EQU    0xFFFC0008      ; and their signature
__nice.joys     .EQU    0xFFFC0010      ; the joysticks (DEVICES.md §14)
__nice.joysig   .EQU    0xFFFC0012      ; and their signature

; nice_putc: writes bits 7..0 of R1 through ___putc_vector, the word of the
; start-up code that holds the routine that writes one character. The
; routine follows the C ABI: it writes bits 7..0 of R1, and may change
; R1-R6 and the flags (ABI.md, Device routines). 1 step and the
; routine's: 3 with ___console_putc, which changes nothing.
                .ALIGN  2
_nice_putc
                JMP     @___putc_vector

; ___console_putc: writes bits 7..0 of R1 to the console. 2 steps.
                .ALIGN  2
___console_putc
                MOVE    @__nice.console, R1
                RET

; nice_getc: R1 = the next input byte, waiting until there is one, or -1
; once the line's input has ended (DEVICES §1); a keyboard's bytes may still
; come after that. A console read returns the byte with bit 8 set,
; 0 if none is waiting, or 0x200 at the end. Steps: 4 for a byte, 8 at the
; end, and 6 more for each read that finds no byte. Skipped instructions
; count as steps.
                .ALIGN  2
_nice_getc
                MOVE    R1, @__nice.console
                AND[M]  R0, R1, 0x100
        ?!Z     AND     R1, R1, 0xFF
        ?!Z     RET
                AND[M]  R0, R1, 0x200
        ?Z      JMPR    _nice_getc
                MOVE    R1, -1
                RET

; nice_pollc: as nice_getc, but with one read: R1 = -2 if no byte is
; waiting. Steps: 4 for a byte, 8 otherwise.
                .ALIGN  2
_nice_pollc
                MOVE    R1, @__nice.console
                AND[M]  R0, R1, 0x100
        ?!Z     AND     R1, R1, 0xFF
        ?!Z     RET
                AND[M]  R0, R1, 0x200
                MOVE    R1, -2
        ?!Z     MOVE    R1, -1
                RET

; nice_print: writes the string at R1, one character per word, up to its
; first 0 word, with one call through ___putc_vector per character. The
; pointer is kept in R7, which the routine behind the vector preserves,
; and which is saved and restored here. Steps: 6 + 6n for n characters
; with ___console_putc. Uses R1, and R7 across the calls.
                .ALIGN  2
_nice_print
                PUSH    R7
                MOVE    R7, R1
                MOVE[M] R1, @R7++
        ?Z      JMP     _nice_print.end
                .ALIGN  2
:               CALL    @___putc_vector
                MOVE[M] R1, @R7++
        ?!Z     JMPR    :-
_nice_print.end
                POP     R7
                RET

; nice_cycles, nice_instructions: R1:R2 = the counter, low word first.
; The read of the low word takes the snapshot that the read of the high
; word returns (DEVICES §3). 3 steps.
                .ALIGN  2
_nice_cycles
                MOVE    R1, @__nice.cycle_lo
                MOVE    R2, @__nice.cycle_hi
                RET

                .ALIGN  2
_nice_instructions
                MOVE    R1, @__nice.instr_lo
                MOVE    R2, @__nice.instr_hi
                RET

; nice_screen_put: writes R3 to the screen at column R1 and row R2, the
; word 80 * R2 + R1. 80 * R2 = 64 * R2 + 16 * R2. 6 steps. Uses R2 and R4.
                .ALIGN  2
_nice_screen_put
                SHL     R4, R2, 6
                SHL     R2, R2, 4
                ADD     R2, R2, R4
                ADD     R2, R2, R1
                MOVE    @__nice.screen[R2], R3
                RET

; nice_screen_clear: writes a blank in white on black, 0x000FFE20, to the
; 2560 words of the screen, from the last down to the first. The colors
; are a board's monitor's, so that a cursor, which swaps the colors of its
; cell, shows on the blank; on one of color 0 it is black on black too
; (DEVICES.md §1.4). The foreground's blue is 0xE, so that the blank has
; no underline with the attributes on, and shows as white with them
; (§1.1). 7682 steps. Uses R1.
                .ALIGN  2
_nice_screen_clear
                MOVE[L] R1, 2560        ; [L]: so that no padding runs
                .ALIGN  2
:               DEC[M]  R1, R1
                MOVE    @__nice.screen[R1], __nice.blank
        ?!Z     JMPR    :-
                RET

; nice_frame_wait: waits for the frame counter (DEVICES.md §1.11) to
; change, and returns its new count in R1. 2 + 3 * N steps, for N reads
; in the loop. Uses R2 and the flags.
                .ALIGN  2
_nice_frame_wait
                MOVE[L] R2, @__nice.frames  ; [L]: so that no padding runs
                .ALIGN  2
:               MOVE    R1, @__nice.frames
                SUB[M]  R0, R1, R2
        ?Z      JMPR    :-
                RET

; nice_bitmap_copy: copies the 20480 words from R1 to the screen of the
; bitmap mode (DEVICES.md §1.12), 16 to a pass. A program that shows a
; frame without tearing calls nice_frame_wait first, and then this at
; once, so that the copy stays ahead of the display. 3 + 1280 * 18 =
; 23043 steps. Uses R1-R3 and the flags.
                .ALIGN  2
_nice_bitmap_copy
                MOVE    R2, __nice.screen
                MOVE    R3, 1280
                .ALIGN  2
_nice_bitmap_copy.loop
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                MOVE    @R2++, @R1++
                DEC[M]  R3, R3
        ?!Z     JMPR    _nice_bitmap_copy.loop
                RET

; nice_hires_copy: copies the 40960 words from R1 to the screen of the
; high-resolution mode (DEVICES.md §1.13), as nice_bitmap_copy does and
; with its loop. 4 + 2560 * 18 = 46084 steps. Uses R1-R3 and the flags.
                .ALIGN  2
_nice_hires_copy
                MOVE    R2, __nice.screen
                MOVE    R3, 2560
                JMPR    _nice_bitmap_copy.loop

; nice_row_palettes_copy: copies the 512 words from R1, the palette of
; each row, 0 to 15, to the table of the high-resolution mode (DEVICES.md
; §1.13), with the loop of nice_bitmap_copy. 4 + 32 * 18 = 580 steps.
; Uses R1-R3 and the flags.
                .ALIGN  2
_nice_row_palettes_copy
                MOVE    R2, __nice.rows
                MOVE    R3, 32
                JMPR    _nice_bitmap_copy.loop

; nice_palette_default: loads the palette of the bitmap mode (DEVICES.md
; §1.12) with the colors of RGB 3-3-2: entry v has the red of bits 7..5,
; the green of bits 4..2, and the blue of bits 1..0, each made a byte by
; __nice.level3 and __nice.level2, n * 255 / 7 rounded and n * 85. From
; the last entry down to the first. 2 + 256 * 14 = 3586 steps. Uses R1-R4
; and the flags.
                .ALIGN  2
_nice_palette_default
                MOVE[L] R1, 256         ; [L]: so that no padding runs
                .ALIGN  2
_nice_palette_default.loop
                DEC     R1, R1
                SHR     R2, R1, 5
                MOVE    R3, @__nice.level3[R2]
                SHL     R3, R3, 16
                SHR     R2, R1, 2
                AND     R2, R2, 7
                MOVE    R4, @__nice.level3[R2]
                SHL     R4, R4, 8
                OR      R3, R3, R4
                AND     R2, R1, 3
                OR      R3, R3, @__nice.level2[R2]
                MOVE    @__nice.palette[R1], R3
                TST     R1
        ?!Z     JMPR    _nice_palette_default.loop
                RET
__nice.level3
                .DAT    0, 36, 73, 109, 146, 182, 219, 255
__nice.level2
                .DAT    0, 85, 170, 255

; nice_palette_hires: loads the first 16 colors of the palette, those of
; the high-resolution mode (DEVICES.md §1.13): the 15 of colors.nasm in
; their order, from black, and orange. The other colors stay as they are.
; From the last down to the first. 2 + 16 * 3 = 50 steps. Uses R1 and the
; flags.
                .ALIGN  2
_nice_palette_hires
                MOVE[L] R1, 16          ; [L]: so that no padding runs
                .ALIGN  2
:               DEC[M]  R1, R1
                MOVE    @__nice.palette[R1], @__nice.colors16[R1]
        ?!Z     JMPR    :-
                RET
__nice.colors16
                .DAT    0x000000, 0xFF0000, 0x00FF00, 0xFFFF00  ; black, red, green, yellow
                .DAT    0x0000FF, 0xFF00FF, 0x00FFFF, 0xFFFFFF  ; blue, magenta, cyan, white
                .DAT    0x888888, 0xCCCCCC, 0xFF6666, 0x88EE88  ; gray, light gray, light red, light green
                .DAT    0x00DDFF, 0x0000AA, 0x003366, 0xFF8800  ; light blue, navy, dark blue, orange

; nice_sprites_on: shows the screen in mode R1 with the sprites (DEVICES.md
; §13), if the system has them, and returns 1 in R1; or else in mode R1
; alone, and returns 0. It writes R1 with bit 8 set to the mode word and
; reads it back, which a system without the sprites reads as 0. 6 steps
; with the sprites, and 7 without. Uses R2 and the flags. R1 must be a mode
; that the system has: with bit 9 on a system without the attributes, both
; writes write 0, and it returns 0 whether the system has the sprites or
; not. So a program finds the attributes first (DEVICES.md §1.10).
                .ALIGN  2
_nice_sprites_on
                OR      R2, R1, 0x100
                MOVE    @__nice.mode, R2
                SUB[M]  R0, R2, @__nice.mode
        ?Z      JMPR    :+
                MOVE    @__nice.mode, R1
                MOVE    R1, 0
                RET
                .ALIGN  2
:               MOVE    R1, 1
                RET

; nice_sprite_move: moves sprite R1 to x = R2 and y = R3, on the grid of
; 640x512 (DEVICES.md §13.2), with one store. Bits 15..0 of each count.
; 6 steps. Uses R1-R3.
                .ALIGN  2
_nice_sprite_move
                SHL     R3, R3, 16
                AND     R2, R2, 0xFFFF
                OR      R3, R3, R2
                ADD     R1, R1, R1
                MOVE    @__nice.sprites[R1], R3
                RET

; nice_sprite_show: shows sprite R1 with bitmap R2, 0 to 127, ORed with
; the height, the width, and the bits 13..8 of the control word (DEVICES.md
; §13.1), which the system keeps if it has them. 4 steps. Uses R1 and R2.
                .ALIGN  2
_nice_sprite_show
                OR      R2, R2, 0x80000000
                ADD     R1, R1, R1
                MOVE    @__nice.controls[R1], R2
                RET

; nice_sprite_hide: hides sprite R1. 3 steps. Uses R1.
                .ALIGN  2
_nice_sprite_hide
                ADD     R1, R1, R1
                MOVE    @__nice.controls[R1], 0
                RET

; nice_sprite_bitmap: copies the 128 words from R2 to bitmap R1, 0 to
; 127: its 32 rows of 4 words, the leftmost pixel of a word in bits
; 31..28 (DEVICES.md §13.1). 3 + 16 * 10 + 1 = 164 steps. Uses R1-R3 and
; the flags.
                .ALIGN  2
_nice_sprite_bitmap
                SHL     R1, R1, 7
                ADD     R1, R1, __nice.bitmaps
                MOVE    R3, 16
                .ALIGN  2
:               MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                DEC[M]  R3, R3
        ?!Z     JMPR    :-
                RET

; nice_sprite_palette: copies the 16 colors from R2, 0x00RRGGBB, to the
; palette of sprite R1, 0 to 127. Color 0 is copied too, though index 0
; is transparent (DEVICES.md §13.1). 3 + 4 * 6 + 1 = 28 steps. Uses
; R1-R3 and the flags.
                .ALIGN  2
_nice_sprite_palette
                SHL     R1, R1, 4
                ADD     R1, R1, __nice.colors
                MOVE    R3, 4
                .ALIGN  2
:               MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                MOVE    @R1++, @R2++
                DEC[M]  R3, R3
        ?!Z     JMPR    :-
                RET

; nice_keys_present: returns 1 in R1 if the system has the keys held down
; (DEVICES.md §14.3), or else 0. It writes 0 to their signature and reads
; it back, which a system without them reads as 0. 5 steps. Uses the
; flags.
                .ALIGN  2
_nice_keys_present
                MOVE    @__nice.keysig, R0
                SUB[M]  R0, @__nice.keysig, 0x4B455953
                MOVE    R1, 0
        ?Z      MOVE    R1, 1
                RET

; nice_key_down: returns 1 in R1 while the key with the USB HID usage ID
; R1, 0 to 255, is held (DEVICES.md §14.1), or else 0: bit R1 mod 32 of
; word R1 / 32. 5 steps. Uses R2.
                .ALIGN  2
_nice_key_down
                SHR     R2, R1, 5
                AND     R1, R1, 31
                SHR     R1, @__nice.keys[R2], R1
                AND     R1, R1, 1
                RET

; nice_joys_present: returns 1 in R1 if the system has the joysticks
; (DEVICES.md §14.3), or else 0, as nice_keys_present does for the keys. 5
; steps. Uses the flags.
                .ALIGN  2
_nice_joys_present
                MOVE    @__nice.joysig, R0
                SUB[M]  R0, @__nice.joysig, 0x4A4F5953
                MOVE    R1, 0
        ?Z      MOVE    R1, 1
                RET

; nice_joy: returns the word of joystick R1, 1 or 2, in R1, with a bit for
; each switch that is held (DEVICES.md §14.1), or 0 for another R1. 5
; steps. Uses the flags.
                .ALIGN  2
_nice_joy
                DEC     R1, R1
                SUB[M]  R0, R1, 2       ; a borrow for 0 and 1 alone
        ?C      MOVE    R1, @__nice.joys[R1]
        ?!C     MOVE    R1, 0
                RET
