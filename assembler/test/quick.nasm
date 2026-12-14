; The quick instructions (ISA.md 5.4), and which instructions are written as
; one (10.1). Each comment gives the address and the words, derived by hand
; from ISA.md. A quick word is the command << 21 | 0c000000 | Rx << 17, and
; with two registers | Ry << 13, so Rx is 2 << 16 for R1, and Ry 2 << 12.
; The commands 8 to 13 are 0d000000, 0d200000, 0d400000, 0d600000, 0d800000,
; and 0da00000, and 16 to 20 are 0e000000, 0e200000, 0e400000, 0e600000, and
; 0e800000. A long word is as in encoding.nasm.
N               .EQU    5
IO              .EQU    0xFFFFFF00
LAB             .EQU    lab
                .ORG    0
; each command
                MOVE    R1, 5           ; 0: 0d020005
                CMP     R1, 5           ; 1: 0d220005
                MOVE    @5, R1          ; 2: 0d420005
                MOVE    R1, @5          ; 3: 0d620005
                MOVE[M] R1, @5          ; 4: 0d820005
                AND[M]  R0, R1, 5       ; 5: 0da20005
                ADD     R1, R2, 5       ; 6: 0e024005
                AND     R1, R2, 5       ; 7: 0e224005
                MOVE    @5[R2], R1      ; 8: 0e424005
                MOVE    R1, @5[R2]      ; 9: 0e624005
                SHL     R1, R2, 5       ; a: 0e824005
; the forms of the same instructions
                SUB     R1, R2, 5       ; b: ADD of -5, 1ffb: 0e025ffb
                SUB[M]  R0, R1, 5       ; c: CMP: 0d220005
                TST     @5              ; d: MOVE[M] R0: 0d800005
                CLR     @5              ; e: MOVE @5, R0: 0d400005
                POP     R1              ; f: 1<<14 | 6d<<7: 00007680
                MOVE    R1, 0           ; 10: 0d020000
                ADD     R1, R0, 5       ; 11: 0e020005
                MOVE    @5[R0], R1      ; 12: command 10: 0d420005
                MOVE    R1, @5[R0]      ; 13: command 11: 0d620005
; every register: e<<17 is 1c0000, f<<13 is 1e000
                MOVE    R14, 5          ; 14: 0d1c0005
                CMP     R15, 5          ; 15: 0d3e0005
                ADD     R14, R15, 5     ; 16: 0e1de005 = 0e000000+1c0000+1e000+5
                MOVE    @5[R15], R14    ; 17: 0e5de005
; conditions: ?Z is 3 in the top nibble, ?!C is a
        ?Z      MOVE    R1, 5           ; 18: 3d020005
        ?!C     SHR     R1, R2, 1       ; 19: opcode 8 << 9 = 1000: ae825001
; the shifts: the opcode << 9, M 100, and n
                >>C[M]  R1, R2, 255     ; 1a: f<<9 = 1e00, 100, ff: 0e825fff
                C<0[M]  R0, R2, 1       ; 1b: 3<<9 = 600, 100, 1: 0e804701
                ROR     R1, R2, 0       ; 1c: e<<9 = 1c00: 0e825c00
                SHL     R1, R2, 256     ; 1d: 08004130, 1e: 100
                SHL     R1, R2, -1      ; 1f: 08004130, 20: ffffffff
; the ends of 17 bits
                MOVE    R1, 0xFFFF      ; 21: 0d02ffff
                MOVE    R1, 0x10000     ; 22: 00005800, 23: 10000
                MOVE    R1, -0x10000    ; 24: 0d030000
                MOVE    R1, -0x10001    ; 25: 00005800, 26: fffeffff
                MOVE    R1, @0xFFFF0000  ; 27: 0d630000
                MOVE    R1, @0xFFFEFFFF  ; 28: 00007800, 29: fffeffff
; the ends of 13 bits, which SUB has at 1001 and -fff
                ADD     R1, R2, 0xFFF   ; 2a: 0e024fff
                ADD     R1, R2, 0x1000  ; 2b: 00604130, 2c: 1000
                ADD     R1, R2, -0x1000  ; 2d: 0e025000
                ADD     R1, R2, -0x1001  ; 2e: 00604130, 2f: ffffefff
                SUB     R1, R2, 0x1000  ; 30: 0e025000
                SUB     R1, R2, 0x1001  ; 31: 00204130, 32: 1001
                SUB     R1, R2, -0xFFF  ; 33: 0e024fff
                SUB     R1, R2, -0x1000  ; 34: 00204130, 35: fffff000
                MOVE    R1, @0x1000[R2]  ; 36: 00007900, 37: 1000
                MOVE    @0x1000[R2], R1  ; 38: 001c8080, 39: 1000
; the modifiers and modes that no quick instruction has
                MOVE[M] R1, 5           ; 3a: 02005800, 3b: 5
                MOVE[C] R1, 5           ; 3c: 04005800, 3d: 5
                ADD[M]  R1, R2, 5       ; 3e: 02604130, 3f: 5
                ADD[C]  R1, R2, 5       ; 40: 04604130, 41: 5
                CMP     @R1, 5          ; 42: 02200000 | 41<<7 | 30: 022020b0, 43: 5
                ADD     R1, 5, R2       ; 44: 00605802, 45: 5
                ADD     R1++, R1, 5     ; 46: 21<<14 | 1<<7 | 30: 006840b0, 47: 5
                MOVE    R1, 5[R2]       ; 48: 00005900, 49: 5
                MOVE    5, R1           ; 4a: mode 011: 000c0080, 4b: 5
                MOVE[M] @5, R1          ; 4c: 021c0080, 4d: 5
                MOVE[M] R1, @5[R2]      ; 4e: 02007900, 4f: 5
                SUB[M]  R1, R1, 5       ; 50: 022040b0, 51: 5
                OR      R1, R1, 5       ; 52: 01e040b0, 53: 5
                MOVE    @5, 6           ; 54: 001c1800, 55-56: 5, 6
; a destination R15 stays long
                MOVE    R15, 5          ; 57: 0003d800, 58: 5
                ADD     R15, R15, 5     ; 59: 0063c7b0, 5a: 5
                CALL    @5              ; 5b: 0077580f, 5c: 2, 5d: 0003f800, 5e: 5
; [L] alone, with the other modifiers, and where there is no quick form
                MOVE[L] R1, 5           ; 5f: 00005800, 60: 5
                SUB[ML] R0, R1, 5       ; 61: 022000b0, 62: 5
                shl[lm] R1, R2, 5       ; 63: 0a004130, 64: 5
                ADD[CLM] R1, R2, R3     ; 65: 06604103
; a constant with a label, named or not, above or below, stays long, and
; one with .EQU names of numbers, defined above or below, does not
lab             MOVE    R1, lab         ; 66: 00005800, 67: 66
                MOVE    R1, below - lab  ; 68: 00005800, 69: 71-66 = b
                MOVE    R1, LAB         ; 6a: 00005800, 6b: 66
:               MOVE    R1, @:-         ; 6c: 00007800, 6d: 6c
                MOVE    R1, N*LATER+1   ; 6e: 5*3+1 = 10: 0d020010
                MOVE    R1, @IO+2       ; 6f: 1ff02: 0d63ff02
                MOVE    @IO, R1         ; 70: 1ff00: 0d43ff00
LATER           .EQU    3
below           HALT                    ; 71: 0c000000
