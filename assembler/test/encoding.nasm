; Encoding test: covers every mode, condition, class and directive.
; The expected output in encoding.bin was checked by hand against doc/ISA.md.
SP              .EQU    R13
PC              .EQU    R15
TEN             .EQU    10

                .ORG    0
                MOVE    R0, R0          ; canonical NOP, all zero
        ?!Z     ADD[M]  @R3++, --R2, @0x12345678[R1]  ; ISA.md section 11
                ADD     @0x40, R1, 7    ; ISA.md section 2.3
; source modes
                MOVE    R1, R2
                MOVE    R1, --R2
                MOVE    R1, R2++
                MOVE    R1, 5[R2]
                MOVE    R1, @R2
                MOVE    R1, @--R2
                MOVE    R1, @R2++
                MOVE    R1, @-1[R2]
; destination modes
                MOVE    R3, R1
                MOVE    R3--, R1
                MOVE    R3++, R1
                MOVE    TEN[R3], R1
                MOVE    @R3, R1
                MOVE    @--R3, R1
                MOVE    @R3++, R1
                MOVE    @data, R1
; all ALU opcodes, modifiers, register spellings and aliases
                sub[c]  r1, r2, r3
                MDBL[MC] R1, R2, R3
                DBL[CM] R1, R2
                DEC     R1, R2
                NOT     R1, R2
                NOR     R1, R2, R3
                IAND    R1, R2, R3
                NAND    R1, R2, R3
                XOR     R1, R2, R3
                IOR     R1, R2, R3
                XNOR    R1, R2, R3
                AND     R1, R2, R3
                ONE     R01
                OR      R1, R2, R3
                MOVE    PC, SP
; shifts
                0<0     R1, R2, 1
                0<1     R1, R2, R3
                0<C     R1, R2, R3
                C<0[M]  R1, R2, R3
                C<1     R1, R2, R3
                C<C     R1, R2, R3
                <<<     R1, R2, R3
                C<<     R1, R2, R3
                0>0     R1, R2, R3
                1>0     R1, R2, R3
                C>0     R1, R2, R3
                0>C     R1, R2, R3
                1>C     R1, R2, R3
                C>C     R1, R2, R3
                >>>     R1, R2, R3
                >>C     R1, R2, R3
                SHL     R1, R2, R3
                ROR     R1, R2, R3
; conditions
        ?1      MOVE    R1, R2
        ?X      MOVE    R1, R2
        ?C      MOVE    R1, R2
        ?Z      MOVE    R1, R2
        ?N      MOVE    R1, R2
        ?V      MOVE    R1, R2
        ?E      MOVE    R1, R2          ; the old name of ?F0
        ?I      MOVE    R1, R2          ; the old name of ?F1
        ?!1     MOVE    R1, R2
        ?!M     MOVE    R1, R2
; control
                HALT
        ?F0     HALT                    ; NEG 0, SEL 110: 6c000000
        ?F1     HALT                    ; NEG 0, SEL 111: 7c000000
        ?Z      HALT
; data and expressions
data:           .DAT    0b101, 0x10+TEN-1, -1, data
                .ASCII_L "Hi"
                .ASCII_B 'ABCDE'
                .ASCII_B 'ABCD'
                .ORG    0x100
                .BLK    2
                MOVE    R1, end-data
end
; aliases, conditions, modes and spellings not covered above
                .ORG    0x200
                ROL     R1, R2, R3
                BPL     R1, R2, R3
                SHR     R1, R2, R3
                BPR     R1, R2, R3
        ?!X     MOVE    R1, R2
        ?!C     MOVE    R1, R2
        ?!N     MOVE    R1, R2
        ?!V     MOVE    R1, R2
        ?!E     MOVE    R1, R2
        ?!I     MOVE    R1, R2
                MOVE    @3[R2], R1
                MOVE    R1, --R0
                MOVE    R00, R09
                AND     R10, R11, R12
                .ASCII_L ""
                .ASCII_B ''
                .ASCII_L "a;b"          ; a string containing ';'
* a comment starting with '*'
                .BLK    0
; .EQU chains, .EQU naming a label, .EQU standing for a whole operand
CHAIN_A         .EQU    CHAIN_B
CHAIN_B         .EQU    R1
LBL_EQU         .EQU    here
IND             .EQU    @R2
PINC            .EQU    R3++
IDX             .EQU    5[R4]
                MOVE    CHAIN_A, R2
here            MOVE    R1, LBL_EQU
                MOVE    IND, PINC
                MOVE    @IDX, R1
lbl             .ORG    0x300           ; the label names the new address
                .DAT    lbl
; .RES reserves words that are not in the .bin
                .RES    3               ; 0x301-0x303
res_end         .DAT    res_end         ; 0x304
                .RES    0
; Added by the coverage audit. Each comment gives the address and the words,
; derived by hand from ISA.md section 2: a field is mode<<4 | register, dest
; is bits 20..14, s0 13..7, s1 6..0, ADD is opcode 3 (0x00600000), and the
; constant words follow in field order dest, s0, s1.
                .ORG    0x400
; s1 in the modes not used there above (dest R1 = 0x4000, s0 R2 = 0x100)
                ADD     R1, R2, --R3    ; 400: s1 0x13: 00604113
                ADD     R1, R2, R3++    ; 401: s1 0x23: 00604123
                ADD     R1, R2, 6[R3]   ; 402: s1 0x33: 00604133, 403: 6
                ADD     R1, R2, @R3     ; 404: s1 0x43: 00604143
                ADD     R1, R2, @--R3   ; 405: s1 0x53: 00604153
                ADD     R1, R2, @R3++   ; 406: s1 0x63: 00604163
                ADD     R1, R2, @6[R3]  ; 407: s1 0x73: 00604173, 408: 6
                ADD     R1, R2, @6      ; 409: s1 0x70: 00604170, 40a: 6
; three constant words: 0x70<<14 | 0x30<<7 | 0x30
                ADD     @1, 2, 3        ; 40b: 007c1830, 40c-40e: 1, 2, 3
; c alone as a destination is mode 011 with R0: 0x30<<14 | 0x01<<7
                MOVE    5, R1           ; 40f: 000c0080, 410: 5
; R15++ in every field: 0x2f<<14 | 0x2f<<7 | 0x2f
                ADD     R15++, R15++, R15++  ; 411: 006bd7af
; tabs as separators: 0x0e<<14 | 0x04<<7
                MOVE    R14,    R4      ; 412: 00038200
; a leading 0 is decimal, upper case prefixes, signs, chains, and wrap
                .dat    08, 0XAB, 0B11, +5, 1-2-3, 0xFFFFFFFF+2, -0xFFFFFFFF
                ; 413-419: 8, ab, 3, 5, fffffffc, 1, 1
; .ASCII_B with 1 to 3 characters, the first in the low byte, padded with 0
                .ASCII_B 'A'            ; 41a: 00000041
                .ASCII_B "AB"           ; 41b: 00004241
                .ascii_b 'ABC'          ; 41c: 00434241
; a quote of the other kind, no escapes, and ',' and '*' in a string
                .ASCII_L "it's"         ; 41d-421: 69 74 27 73 0
                .ASCII_L '"\n*,'        ; 422-427: 22 5c 6e 2a 2c 0
; lower case conditions and modifier
        ?!e     HALT                    ; 428: NEG 1, SEL 110: ec000000
                SHL[m]  R1, R2, R3      ; 429: 08000000 | M 02000000: 0a004103
        ?!f1    HALT                    ; 42a: NEG 1, SEL 111: fc000000
        ?!F0    halt                    ; 42b: NEG 1, SEL 110: ec000000
; an .EQU standing for a whole operand, in both fields, and after @
OPW             .EQU    @4[R1]
PDEC            .EQU    --R2
RG              .EQU    R5
                MOVE    OPW, OPW        ; 42c: 0x71<<14 | 0x71<<7: 001c7880, 42d-42e: 4, 4
                MOVE    R1, @PDEC       ; 42f: 0x01<<14 | 0x52<<7: 00006900
                MOVE    @PINC, R1       ; 430: 0x63<<14 | 0x01<<7: 0018c080
                MOVE    RG--, @7[RG]    ; 431: 0x15<<14 | 0x75<<7: 00057a80, 432: 7
; an .EQU used twice in one value, used before its definition, naming a later label
DA              .EQU    3
DB              .EQU    DA+DA-1
                .DAT    DB              ; 433: 5
                .DAT    FWD             ; 434: 9
FWD             .EQU    9
FL              .EQU    flab
                .DAT    FL              ; 435: 436
flab            .DAT    0x55            ; 436: 55
; a label alone on a line, a label before a condition, a '*' comment after an operand
alone:
                .DAT    alone           ; 437: 437
clab    ?Z      HALT                    ; 438: 3c000000
                .DAT    clab            ; 439: 438
                MOVE    R1 ,R2 * comment  ; 43a: 00004100
; CALL and RET (ISA.md 10.1): with an address, CALL is one word, command 6,
; with the distance from the next instruction: 0cc00000 | 436-43c = -6 =
; 1ffffa. Otherwise the constant is the size of the MOVE, a label is the
; ADD's address, and a condition is on both words. The .BLK keeps the
; addresses below.
cl              CALL    flab            ; 43b: 0cdffffa
                .BLK    3               ; 43c-43e: 0
                CALL    R2              ; 43f: 0077580f, 440: 1, 441: 0003c100
                CALL    @R2             ; 442: 0077580f, 443: 1, 444: 0003e100
                CALL    5[R2]           ; 445: 0077580f, 446: 2, 447: 0003d900, 448: 5
                CALL    @flab           ; 449: 0077580f, 44a: 2, 44b: 0003f800, 44c: 436
        ?Z      CALL    RG              ; 44d: 3077580f, 44e: 1, 44f: 3003c280
        ?!Z     RET                     ; 450: b003f680
                ret                     ; 451: 0003f680
                .DAT    cl              ; 452: 43b
; JMP, CMP, TST, PUSH, POP, CLR, and NOP (ISA.md 10.1): each is the one
; instruction of its idiom, with the condition on it. JMP with an address
; is command 4: 0c800000 | 436-454 = -1e = 1fffe2.
jl              JMP     flab            ; 453: 0c9fffe2
                .BLK    1               ; 454: 0
        ?!C     JMP     @R2++           ; 455: a003f100
                CMP     R1, 5           ; 456: 022000b0, 457: 5
                CMP     @R2, R3         ; 458: 02202103
                TST     @R2             ; 459: 02002100
        ?N      TST     3[R4]           ; 45a: 42001a00, 45b: 3
                PUSH    R3              ; 45c: 00174180
                PUSH    flab            ; 45d: 00175800, 45e: 436
                POP     R4              ; 45f: 00013680
                POP     @R5++           ; 460: 00197680
                CLR     R6              ; 461: 00018000
                CLR     @flab           ; 462: 001c0000, 463: 436
        ?Z      NOP                     ; 464: 30000000
                nop                     ; 465: 00000000
                .DAT    jl              ; 466: 453
; products (ISA.md 10.2): '*' binds tighter than '+' and '-', a leading sign
; is on the first product, and an .EQU name is its value as a whole
PR              .EQU    2+3
pl              .DAT    4*pl, 2+3*4, 2*3-1, -2*3, 3*PR, PR*PR-1, 0xFFFFFFFF*2
                ; 467-46d: 4*0x467 = 119c, e, 5, -6 = fffffffa, 3*5 = f,
                ; 5*5-1 = 18, 1fffffffe wraps to fffffffe
                MOVE    R1, 4*pl[R2]    ; 46e: 0x01<<14 | 0x32<<7: 00005900, 46f: 119c
                .DAT    3*0x55          ; 470: 255: 000000ff
                .DAT    pl*0+2*2*2      ; 471: 8
; the old names of ?F1 and ?!F0 in lower case
        ?i      HALT                    ; 472: 7c000000
        ?!m     HALT                    ; 473: ec000000
; anonymous labels (ISA.md 10.1): ':-' is the nearest above, a label on the
; line of the reference included, and ':+' the nearest below, each more sign
; one more. They count in source order, so a .ORG does not change them. The
; six here are A1 to A6, at 474, 476, 47a, 490, 488, and 489.
:               MOVE    R1, 3           ; A1, 474: 00005800, 475: 3
:               SUB[M]  R1, R1, 1       ; A2, 476: 022040b0, 477: 1
        ?!Z     JMP     :-              ; 478: bc800000 | A2-479 = -3: bc9ffffd
                .BLK    1               ; 479: 0
:               JMP     :-              ; A3, 47a: A3-47b = -1: 0c9fffff, its own line
                .BLK    1               ; 47b: 0
                .DAT    :--, :---, 2+:-, 4*:+, :-+1, :+-1, -:-
                ; 47c-482: A2 = 476, A1 = 474, 2+A3 = 47c, 4*A4 = 1240,
                ; A3+1 = 47b, A4-1 = 48f, -A3 = fffffb86
:               .ORG    0x490           ; A4 = 490, the new address
                .DAT    :-, :+, :++     ; 490-492: A4 = 490, A5 = 488, A6 = 489
                .ORG    0x488
:               .DAT    :--             ; A5, 488: A4 = 490, above in source order
:               MOVE    R1, @:-[R2]     ; A6, 489: 1<<14 | 0x72<<7 = 00007900, 48a: A6 = 489
; JMPR (ISA.md 10.1): command 5, 0ca00000, with the distance target-next
; in bits 20..0, where next is the address of the next word. ?!Z is b, ?C is
; 2 in the top nibble. A7 and A8 are anonymous labels at 4a0 and 4a6.
                .ORG    0x4a0
:               SUB[M]  R1, R1, 1       ; A7, 4a0: 022040b0, 4a1: 1
        ?!Z     JMPR    :-              ; 4a2: 4a0-4a3 = -3: bcbffffd
                JMPR    jr              ; 4a3: 4a5-4a4 = 1: 0ca00001
        ?C      jmpr    :+              ; 4a4: A8-4a5 = 1: 2ca00001
jr              JMPR    jr              ; 4a5: 4a5-4a6 = -1: 0cbfffff
:               JMPR    0               ; A8, 4a6: 0-4a7 = -4a7 = 1ffb59: 0cbffb59
; spaces in an operand (ISA.md 10.1): on a line with a comma, an operand
; runs to the next comma, and an instruction or directive that takes one
; operand takes all of its words. Without a comma, each word is an operand,
; so .DAT 1 +5 is two words. sa is at 4b0, se at 4b2, and A9 at 4b6.
                .ORG    0x4b0
sa              .DAT    1, 2            ; 4b0: 1, 4b1: 2
se              MOVE    R1, se - sa     ; 4b2: 00005800, 4b3: 4b2-4b0 = 2
                MOVE    R1, TEN + se    ; 4b4: 00005800, 4b5: 10+4b2 = 4bc
:               MOVE    R2, 2 + :-      ; A9, 4b6: 00009800, 4b7: 2+4b6 = 4b8
                MOVE    R3, TEN + 1[R2]  ; 4b8: 3<<14 | 0x32<<7 = 0000d900, 4b9: b
                .DAT    1 +5            ; 4ba: 1, 4bb: 5
                .DAT    1 + 5, - 2      ; 4bc: 6, 4bd: fffffffe
                JMP     se + 2          ; 4be: 4b4-4bf = -b: 0c9ffff5
                .BLK    TEN - 9         ; 4bf: 0
SPACED          .EQU    2 + 3
                .DAT    4*SPACED        ; 4c0: 4*5 = 14
                .DAT    SPACED+1        ; 4c1: 6
; the one-word forms (ISA.md 5.3): a condition, and the ends of the reach,
; 0xfffff forward and 0x100000 back from the next instruction
        ?Z      CALL    flab            ; 4c2: 3cc00000 | 436-4c3 = -8d: 3cdfff73
far             JMP     far + 1 + 0xFFFFF  ; 4c3: 0c800000 | fffff: 0c8fffff
                JMPR    far + 2 - 0x100000  ; 4c4: 0ca00000 | -100000: 0cb00000
; .ALIGN (ISA.md 10.3): words of 0 up to the next multiple of the count,
; and none at a multiple. A label on the line names the address after the
; padding: al1 is at 4c6, and al2 at 4c8.
                .ALIGN  2               ; 4c5: 0
al1             .ALIGN  2               ; none
                .DAT    al1             ; 4c6: 4c6
                .ALIGN  1               ; none
al2             .ALIGN  TEN - 2         ; 4c7: 0
                .DAT    al2             ; 4c8: 4c8
