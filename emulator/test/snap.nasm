; A screen for test/snap.py, which draws its frame from the memory that
; this program leaves, by doc/DEVICES.md, and compares it with the PNG of
; --snap. Three bytes of the console choose what it shows: the mode, '0'
; to '3' (§1.10), then '1' to show the sprites (§13.2), '2' to turn on
; the attributes (§1.1), or '3' for both, and 4 more, '4' to '7', for
; the palettes of the rows (§1.13), and then the cursor's state (§1.4),
; such as '`', 0x60, shown and blinking, or 'p', 0x70, small too.
;
; Word i of the screen is i * 0x9E3779B1, with the character in bits 7..0
; replaced by entry i mod 8 of CHARS, codes whose glyphs §1.8 defines:
; blanks, and the blocks 0x80, 0x84, 0x88, and 0x8C. All 40960 words are
; written, at 0x400 for -2004 and at 0xFFFF0000, so that both runs show
; them; the program runs from 0xB000, after them. Entry v of the palette
; (§1.12) is v * 0x00A3C5E7, word y of the palettes of the rows (§1.13)
; y * 0x9E3779B7, whose bits 3..0 alone stay, word j of the sprites' palettes j *
; 0x01B7D3F5, and word k of their bitmaps k * 0x2F1E3D4D (§13.1). The
; cursor is at column 79, row 24, the last row of -2004.
;
; The sprites, as (x, y) of the grid: 0 at (-8, -5) with bitmap 0, off
; the top left; 1 at (-4, -3) with bitmap 1, behind 0; 2 at (620, 500)
; with bitmap 127, off the bottom right; 3 at (300, 390) with bitmap 2,
; partly below the 400 rows of -2004; 4 at (100, 100), not shown; and
; 127 at (600, 10) with bitmap 5. Those with the bits of the control word
; (§13.1): 5 at (200, 200) with bitmap 3, mirrored in x, magnified in y,
; and behind; 6 at (220, 230) with bitmap 4, mirrored in y and magnified
; in x, behind 5; 7 at (610, 380) with bitmap 6 and all five bits, off
; the right edge, partly below the 400 rows of -2004, and over the
; cursor; and 8 at (-20, 300) with bitmap 7, magnified and behind, off
; the left edge. And those of 8 bits a pixel, in the colors of PALETTE: 9
; at (40, 40) with bitmap 8; 10 at (60, 50) with bitmap 11, which shows
; the image of bitmaps 10 and 11, mirrored in x, magnified in y, and
; behind, under 9; and 11 at (590, 360) with bitmap 127 and all six bits,
; off the right edge, partly below the 400 rows of -2004, and under 7.
CONSOLE         .EQU    0xFFFFFF00
CURSOR          .EQU    0xFFFFFF80
MODE            .EQU    0xFFFFFF87
SPRITES         .EQU    0xFFFD0000
SPR_PAL         .EQU    0xFFFD1000
PALETTE         .EQU    0xFFFD2000
ROW_PAL         .EQU    0xFFFD3000
SPR_BMP         .EQU    0xFFFD4000
                JMP     start

                .ORG    0xB000
start           MOVE    R1, 0x400
                MOVE    R6, 2           ; the two screens
fill            MOVE    R2, 0           ; i * 0x9E3779B1
                MOVE    R3, 0           ; i
                MOVE    R5, 40960
:               AND     R4, R3, 7
                MOVE    R4, @CHARS[R4]
                AND     R7, R2, 0xFFFFFF00
                OR      @R1++, R7, R4
                ADD     R2, R2, 0x9E3779B1
                ADD     R3, R3, 1
                SUB[M]  R5, R5, 1
        ?!Z     JMP     :-
                MOVE    R1, 0xFFFF0000
                SUB[M]  R6, R6, 1
        ?!Z     JMP     fill

                MOVE    R1, PALETTE
                MOVE    R2, 0
                MOVE    R5, 256
:               MOVE    @R1++, R2
                ADD     R2, R2, 0x00A3C5E7
                SUB[M]  R5, R5, 1
        ?!Z     JMP     :-
                MOVE    R1, ROW_PAL
                MOVE    R2, 0
                MOVE    R5, 512
:               MOVE    @R1++, R2
                ADD     R2, R2, 0x9E3779B7
                SUB[M]  R5, R5, 1
        ?!Z     JMP     :-
                MOVE    R1, SPR_PAL
                MOVE    R2, 0
                MOVE    R5, 2048
:               MOVE    @R1++, R2
                ADD     R2, R2, 0x01B7D3F5
                SUB[M]  R5, R5, 1
        ?!Z     JMP     :-
                MOVE    R1, SPR_BMP
                MOVE    R2, 0
                MOVE    R5, 16384
:               MOVE    @R1++, R2
                ADD     R2, R2, 0x2F1E3D4D
                SUB[M]  R5, R5, 1
        ?!Z     JMP     :-

                MOVE    @SPRITES, 0xFFFBFFF8  ; 0 at (-8, -5)
                MOVE    @SPRITES+1, 0x80000000
                MOVE    @SPRITES+2, 0xFFFDFFFC  ; 1 at (-4, -3)
                MOVE    @SPRITES+3, 0x80000001
                MOVE    @SPRITES+4, 0x01F4026C  ; 2 at (620, 500)
                MOVE    @SPRITES+5, 0x8000007F
                MOVE    @SPRITES+6, 0x0186012C  ; 3 at (300, 390)
                MOVE    @SPRITES+7, 0x80000002
                MOVE    @SPRITES+8, 0x00640064  ; 4 at (100, 100)
                MOVE    @SPRITES+9, 3   ; not shown
                MOVE    @SPRITES+254, 0x000A0258  ; 127 at (600, 10)
                MOVE    @SPRITES+255, 0x80000005
                MOVE    @SPRITES+10, 0x00C800C8  ; 5 at (200, 200)
                MOVE    @SPRITES+11, 0x80001903
                MOVE    @SPRITES+12, 0x00E600DC  ; 6 at (220, 230)
                MOVE    @SPRITES+13, 0x80000604
                MOVE    @SPRITES+14, 0x017C0262  ; 7 at (610, 380)
                MOVE    @SPRITES+15, 0x80001F06
                MOVE    @SPRITES+16, 0x012CFFEC  ; 8 at (-20, 300)
                MOVE    @SPRITES+17, 0x80001C07
                MOVE    @SPRITES+18, 0x00280028  ; 9 at (40, 40)
                MOVE    @SPRITES+19, 0x80002008
                MOVE    @SPRITES+20, 0x0032003C  ; 10 at (60, 50)
                MOVE    @SPRITES+21, 0x8000390B
                MOVE    @SPRITES+22, 0x0168024E  ; 11 at (590, 360)
                MOVE    @SPRITES+23, 0x80003F7F

                MOVE    @CURSOR+1, 79
                MOVE    @CURSOR+2, 24
                MOVE    R1, @CONSOLE
                SUB     R1, R1, 0x130   ; the mode
                MOVE    R2, @CONSOLE
                SUB     R2, R2, 0x130   ; bits 0 to 2, as above
                SHL     R2, R2, 8
                OR      R1, R1, R2
                MOVE    @MODE, R1
                MOVE    R2, @CONSOLE
                AND     @CURSOR, R2, 0xFF
                HALT

CHARS           .DAT    0x00, 0x80, 0x88, 0x84, 0x8C, 0x7F, 0x88, 0x9A
