; A self-checking test of the quick instructions (ISA.md §5.4), as cputest
; is of the others. Each check sets R12 to its number, and halts where a
; result is not the one that ISA.md gives, with R11 = 0. When every check
; passes, the program halts with R11 = 0x600D and R12 = 24, the number of
; checks.
;
; The assembler writes the quick form by itself (§10.1), so a constant that
; fits is in the instruction word. The results are compared by the long
; CMP, SUB[ML] R0, so that a wrong quick CMP does not hide an error. R14
; has bit 24 set, 0x01000000, and the flags V = 0x20000000, N = 0x10000000,
; Z = 0x08000000, C = 0x04000000, and X = 0x02000000. The words that the
; assembler does not write, those that jump, are .DAT.
;
; Run make bins after changing this file.

                .ORG    0
                MOVE    R11, 0
; ---- MOVE Rx, c: the ends of 17 bits, and no change of the flags --------
                MOVE    R12, 1
                MOVE    R14, 0x3E000000
                MOVE    R1, 0xFFFF
                MOVE    R2, -0x10000
                MOVE    R3, -1
                MOVE    R10, R14
                SUB[ML] R0, R1, 0x0000FFFF
        ?!Z     HALT
                SUB[ML] R0, R2, 0xFFFF0000
        ?!Z     HALT
                SUB[ML] R0, R3, 0xFFFFFFFF
        ?!Z     HALT
                SUB[ML] R0, R10, 0x3F000000
        ?!Z     HALT
; ---- CMP Rx, c ----------------------------------------------------------
                MOVE    R12, 2          ; 5 - 5: Z
                MOVE    R1, 5
                CMP     R1, 5
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x09000000
        ?!Z     HALT
                MOVE    R12, 3          ; 5 - 6 = ffffffff: X, C, and N
                CMP     R1, 6
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x17000000
        ?!Z     HALT
                MOVE    R12, 4          ; 80000000 - 1: V
                MOVE    R2, 0x80000000
                CMP     R2, 1
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x21000000
        ?!Z     HALT
                MOVE    R12, 5          ; 5 - ffffffff = 6: C
                CMP     R1, -1
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x05000000
        ?!Z     HALT
                SUB[ML] R0, R1, 5       ; R1 is not changed
        ?!Z     HALT
                MOVE    R2, 0x10000     ; the ends of 17 bits: 10000 - ffff = 1
                CMP     R2, 0xFFFF
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x01000000
        ?!Z     HALT
                CMP     R2, -0x10000    ; 10000 - ffff0000 = 20000: C
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x05000000
        ?!Z     HALT
; ---- MOVE @c, Rx; MOVE Rx, @c; and MOVE[M] Rx, @c -----------------------
                MOVE    R12, 6          ; below 2^16, and in the top 2^16 words
                MOVE    R1, 0x12345678
                MOVE    @0x2000, R1
                MOVE    @0xFFFF1234, R1
                MOVE    R2, 0x2000
                MOVE    R3, 0xFFFF1234
                SUB[ML] R0, @R2, 0x12345678
        ?!Z     HALT
                SUB[ML] R0, @R3, 0x12345678
        ?!Z     HALT
                MOVE    R12, 7
                MOVE    @R3, 0x9ABCDEF0
                MOVE    R14, 0x3E000000
                MOVE    R4, @0x2000
                MOVE    R5, @0xFFFF1234
                MOVE    R10, R14
                SUB[ML] R0, R4, 0x12345678
        ?!Z     HALT
                SUB[ML] R0, R5, 0x9ABCDEF0
        ?!Z     HALT
                SUB[ML] R0, R10, 0x3F000000
        ?!Z     HALT
                MOVE    @0xFFFF, R4     ; the ends of 17 bits
                MOVE    @0xFFFF0000, R5
                MOVE    R2, 0xFFFF
                MOVE    R3, 0xFFFF0000
                SUB[ML] R0, @R2, 0x12345678
        ?!Z     HALT
                SUB[ML] R0, @R3, 0x9ABCDEF0
        ?!Z     HALT
                MOVE    R4, @0xFFFF0000
                MOVE    R5, @0xFFFF
                SUB[ML] R0, R4, 0x9ABCDEF0
        ?!Z     HALT
                SUB[ML] R0, R5, 0x12345678
        ?!Z     HALT
                MOVE[M] R4, @0xFFFF     ; no flag
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x01000000
        ?!Z     HALT
                SUB[ML] R0, R4, 0x12345678
        ?!Z     HALT
                MOVE[M] R5, @0xFFFF0000  ; N
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x11000000
        ?!Z     HALT
                SUB[ML] R0, R5, 0x9ABCDEF0
        ?!Z     HALT
                MOVE    R12, 8          ; N, and the other flags cleared
                MOVE    R14, 0x2E000000
                MOVE[M] R6, @0xFFFF1234
                MOVE    R10, R14
                SUB[ML] R0, R6, 0x9ABCDEF0
        ?!Z     HALT
                SUB[ML] R0, R10, 0x11000000
        ?!Z     HALT
                MOVE    R12, 9          ; TST @c of a 0: Z
                CLR     @0x2000
                TST     @0x2000
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x09000000
        ?!Z     HALT
; ---- AND[M] R0, Rx, c ---------------------------------------------------
                MOVE    R12, 10         ; 9abcdef0 and fffffff0: N, not C or V
                MOVE    R14, 0x2C000000
                AND[M]  R0, R6, 0xFFFFFFF0
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x11000000
        ?!Z     HALT
                AND[M]  R0, R6, 0xF     ; 0: Z
        ?!Z     HALT
                AND[M]  R0, R6, 0xFFFF  ; the ends of 17 bits: def0
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x01000000
        ?!Z     HALT
                AND[M]  R0, R6, -0x10000  ; 9abc0000: N
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x11000000
        ?!Z     HALT
; ---- ADD Rx, Ry, c, and SUB as one --------------------------------------
                MOVE    R12, 11         ; the ends of 13 bits, and no flags
                MOVE    R1, 0x10000000
                MOVE    R14, 0x3E000000
                ADD     R2, R1, 0xFFF
                ADD     R3, R1, -0x1000
                SUB     R4, R1, 0x1000
                SUB     R1, R1, 1
                MOVE    R10, R14
                SUB[ML] R0, R2, 0x10000FFF
        ?!Z     HALT
                SUB[ML] R0, R3, 0x0FFFF000
        ?!Z     HALT
                SUB[ML] R0, R4, 0x0FFFF000
        ?!Z     HALT
                SUB[ML] R0, R1, 0x0FFFFFFF
        ?!Z     HALT
                SUB[ML] R0, R10, 0x3F000000
        ?!Z     HALT
; ---- AND Rx, Ry, c ------------------------------------------------------
                MOVE    R12, 12
                AND     R2, R6, 0xFF    ; 9abcdef0
                AND     R3, R6, -0x1000
                SUB[ML] R0, R2, 0xF0
        ?!Z     HALT
                SUB[ML] R0, R3, 0x9ABCD000
        ?!Z     HALT
                AND     R2, R6, 0xFFF   ; the other end of 13 bits
                SUB[ML] R0, R2, 0xEF0
        ?!Z     HALT
; ---- MOVE @c[Ry], Rx and MOVE Rx, @c[Ry] --------------------------------
                MOVE    R12, 13
                MOVE    R1, 0x3000
                MOVE    R2, 0x11111111
                MOVE    R3, 0x22222222
                MOVE    @0xFFF[R1], R2  ; 3fff
                MOVE    @-0x1000[R1], R3  ; 2000
                SUB[ML] R0, @0x3FFF, 0x11111111
        ?!Z     HALT
                SUB[ML] R0, @0x2000, 0x22222222
        ?!Z     HALT
                MOVE    R4, @0xFFF[R1]
                MOVE    R1, @-0x1000[R1]  ; Rx = Ry
                SUB[ML] R0, R4, 0x11111111
        ?!Z     HALT
                SUB[ML] R0, R1, 0x22222222
        ?!Z     HALT
; ---- The shifts ---------------------------------------------------------
                MOVE    R12, 14         ; to the left by 4, 80000001 with C = 1
                MOVE    R1, 0x80000001
                MOVE    R14, 0x04000000
                0<0     R2, R1, 4       ; 10
                0<1     R3, R1, 4       ; 1f
                0<C     R4, R1, 4       ; 1f
                C<C     R5, R1, 4       ; 1, 1 and c in, three 0: 1c
                <<<     R6, R1, 4       ; 18
                SUB[ML] R0, R2, 0x10
        ?!Z     HALT
                SUB[ML] R0, R3, 0x1F
        ?!Z     HALT
                SUB[ML] R0, R4, 0x1F
        ?!Z     HALT
                SUB[ML] R0, R5, 0x1C
        ?!Z     HALT
                SUB[ML] R0, R6, 0x18
        ?!Z     HALT
                MOVE    R12, 15         ; to the right by 4, C = 1
                MOVE    R14, 0x04000000
                0>0     R2, R1, 4       ; 08000000
                1>0     R3, R1, 4       ; f8000000
                C>0     R4, R1, 4       ; f8000000
                C>C     R5, R1, 4       ; 1, 1 and c in, three 0: 38000000
                >>>     R6, R1, 4       ; 18000000
                MOVE    R10, R14
                SUB[ML] R0, R2, 0x08000000
        ?!Z     HALT
                SUB[ML] R0, R3, 0xF8000000
        ?!Z     HALT
                SUB[ML] R0, R4, 0xF8000000
        ?!Z     HALT
                SUB[ML] R0, R5, 0x38000000
        ?!Z     HALT
                SUB[ML] R0, R6, 0x18000000
        ?!Z     HALT
                SUB[ML] R0, R10, 0x05000000  ; without [M], C stays
        ?!Z     HALT
                MOVE    R12, 16         ; with [M], the bit shifted out is C
                MOVE    R14, 0
                C<0[M]  R2, R1, 1       ; 2, C
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x05000000
        ?!Z     HALT
                SUB[ML] R0, R2, 2
        ?!Z     HALT
                MOVE    R14, 0
                C<1[M]  R2, R1, 1       ; 3, C
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x05000000
        ?!Z     HALT
                SUB[ML] R0, R2, 3
        ?!Z     HALT
                MOVE    R14, 0
                C<<[M]  R2, R1, 1       ; 3, C: the bit goes round
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x05000000
        ?!Z     HALT
                SUB[ML] R0, R2, 3
        ?!Z     HALT
                MOVE    R14, 0
                0>C[M]  R2, R1, 1       ; 40000000, C
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x05000000
        ?!Z     HALT
                SUB[ML] R0, R2, 0x40000000
        ?!Z     HALT
                MOVE    R14, 0
                1>C[M]  R2, R1, 1       ; c0000000, N and C
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x15000000
        ?!Z     HALT
                SUB[ML] R0, R2, 0xC0000000
        ?!Z     HALT
                MOVE    R14, 0
                >>C[M]  R2, R1, 1       ; c0000000, N and C
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x15000000
        ?!Z     HALT
                SUB[ML] R0, R2, 0xC0000000
        ?!Z     HALT
                MOVE    R12, 17         ; and 0 for the others: 0>0 gives Z
                MOVE    R14, 0x04000000
                0>0[M]  R2, R1, 32
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x09000000
        ?!Z     HALT
                MOVE    R12, 18         ; the whole count: 255 is 24 mod 33,
                MOVE    R14, 0          ; and 31 mod 32
                C<C     R2, R1, 255     ; bit 0 goes to bit 24, bit 31 to bit 22
                <<<     R3, R1, 255     ; a rotation right by 1
                0<1     R4, R1, 255     ; all ones
                SUB[ML] R0, R2, 0x01400000
        ?!Z     HALT
                SUB[ML] R0, R3, 0xC0000000
        ?!Z     HALT
                SUB[ML] R0, R4, 0xFFFFFFFF
        ?!Z     HALT
                SHL     R2, R1, 0       ; and a count of 0
                SUB[ML] R0, R2, 0x80000001
        ?!Z     HALT
; ---- The special registers (§4.3) ---------------------------------------
                MOVE    R12, 19         ; R0 stays 0, and R14's bit 24 is 1
                MOVE    R0, 5
                MOVE    R1, R0
                ADD     R2, R0, 5
                SUB[ML] R0, R1, 0
        ?!Z     HALT
                SUB[ML] R0, R2, 5
        ?!Z     HALT
                MOVE    R14, 0
                AND     R14, R14, 0xFF
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x01000000
        ?!Z     HALT
                MOVE    R12, 20         ; a written R14 wins over the flags
                MOVE    @0x2000, R0
                MOVE[M] R14, @0x2000
                MOVE    R10, R14
                SUB[ML] R0, R10, 0x01000000
        ?!Z     HALT
                MOVE    R12, 21         ; R15 is the address after the word
                ADD     R1, R15, 0
next            SUB[M]  R0, R1, next
        ?!Z     HALT
                MOVE    @0x2000, R15
here            SUB[M]  R0, @0x2000, here
        ?!Z     HALT
; ---- Conditions ---------------------------------------------------------
                MOVE    R12, 22         ; a skipped one does nothing
                MOVE    R1, 1
                MOVE    R14, 0
                MOVE    @0x2000, R1
        ?Z      MOVE    R1, 2
        ?Z      MOVE    @0x2000, R15
        ?Z      CMP     R1, 1
        ?Z      ADD     R1, R1, 1
        ?Z      SHR[M]  R1, R1, 1
        ?!Z     ADD     R2, R1, 1       ; and one whose condition is true runs
                SUB[ML] R0, @0x2000, 1
        ?!Z     HALT
                SUB[ML] R0, R1, 1
        ?!Z     HALT
                SUB[ML] R0, R2, 2
        ?!Z     HALT
; ---- Jumps: ADD R15, R15, 1 and MOVE R15, c, as words -------------------
                MOVE    R12, 23
                .DAT    0x0E1FE001      ; ADD R15, R15, 1: over the HALT
                HALT                    ; never runs
                MOVE    @hop, 0x0D1E0000  ; MOVE R15, 0, quick, plus there
                ADD     @hop, @hop, there
hop             .BLK    1               ; jumps to there
                HALT                    ; never runs
; ---- A store changes the constant of the next instruction (§8.2) --------
there           MOVE    R12, 24
                MOVE    R1, 0x0D040077  ; MOVE R2, 0x77, quick
                MOVE    @patch, R1
patch           MOVE    R2, 0x11
                SUB[ML] R0, R2, 0x77
        ?!Z     HALT

                MOVE    R11, 0x600D
                HALT
