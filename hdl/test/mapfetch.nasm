; Stores that change the memory map (ISA.md §8.2), on the map register of
; sim/wb_mem.vhd at 0xFFFFFF02, which tb_core has with G_MAP. While it is
; 0, the words 0x1000-0x10FF reach those at 0x2000-0x20FF, the ROM, and
; while it is 1, they reach their own, the RAM. The code in the RAM sets
; R1 to 1, and the same code in the ROM sets it to 2. Each case writes the
; register and reaches the words at once: by a call and a jump that
; DECODE redirects early, by a data read, and by running straight on into
; them. The address of the store comes from a register written long
; before, then from one that the instruction before wrote, and then from
; SR, as WRITE of the pipelined core compares each of the three with the
; map register by itself (MICROARCH.md §5.5). The program checks itself:
; R12 counts the cases that ran the wrong words, and is 0 at the end if
; all passed. The emulator has no map register, so the program runs on
; the cores only.
MAP             .EQU    0xFFFFFF02
FALL            .EQU    0x1000          ; the words reached by running on
ROUTINE         .EQU    0x1010          ; a routine
TARGET          .EQU    0x1020          ; the target of a long jump
DATA            .EQU    0x1030          ; a word of data
FALL2           .EQU    0x1040          ; more words reached by running on
                MOVE    R12, 0
                MOVE    R13, 0x8000
                MOVE    R2, MAP
                MOVE    R3, 1
; the RAM, and a call of one word at once
                MOVE    @R2, 1
                CALL    ROUTINE
                CMP     R1, 1
        ?!Z     ADD     R12, R12, 1
; the ROM, and a call of one word at once
                MOVE    @R2, 0
                CALL    ROUTINE
                CMP     R1, 2
        ?!Z     ADD     R12, R12, 1
; the RAM, and a long jump at once, MOVE R15, label
                MOVE    @R2, 1
                MOVE    R15, TARGET
back1           CMP     R1, 1
        ?!Z     ADD     R12, R12, 1
; the ROM, and a data read at once
                MOVE    @R2, 0
                MOVE    R1, @DATA
                CMP     R1, 2
        ?!Z     ADD     R12, R12, 1
; the RAM, and straight on into it from the word before
                JMP     edge
back2           CMP     R1, 1
        ?!Z     ADD     R12, R12, 1
; the ROM, by a register that the instruction before wrote, and a call
; at once
                MOVE    R4, MAP
                MOVE    @R4, 0
                CALL    ROUTINE
                CMP     R1, 2
        ?!Z     ADD     R12, R12, 1
; the RAM, the same, with a store of one word
                MOVE    R5, MAP
                MOVE    @R5, R3
                CALL    ROUTINE
                CMP     R1, 1
        ?!Z     ADD     R12, R12, 1
; the ROM, the same, and straight on into it from the word before
                JMP     edge2
back3           CMP     R1, 2
        ?!Z     ADD     R12, R12, 1
; the RAM, by SR as the pointer, and a call at once
                MOVE    R14, MAP
                MOVE    @R14, R3
                CALL    ROUTINE
                CMP     R1, 1
        ?!Z     ADD     R12, R12, 1
; the ROM, the same, with a store of two words. The CMP changed SR.
                MOVE    R14, MAP
                MOVE    @R14, 0
                CALL    ROUTINE
                CMP     R1, 2
        ?!Z     ADD     R12, R12, 1
                HALT

                .ORG    FALL - 1
edge            MOVE    @R2, R3

; the RAM
                .ORG    FALL
                MOVE    R1, 1
                MOVE    R15, back2
                .ORG    ROUTINE
                MOVE    R1, 1
                RET
                .ORG    TARGET
                MOVE    R1, 1
                MOVE    R15, back1
                .ORG    DATA
                .DAT    1
; the store is in the RAM and in the ROM, and the words after it differ
                .ORG    FALL2 - 3
edge2           MOVE    R4, MAP
                MOVE    @R4, R0
                MOVE    R1, 1
                MOVE    R15, back3

; the ROM, at the same offsets, with no relative jump, as it runs at
; the addresses of the RAM
                .ORG    FALL + 0x1000
                MOVE    R1, 2
                MOVE    R15, back2
                .ORG    ROUTINE + 0x1000
                MOVE    R1, 2
                RET
                .ORG    TARGET + 0x1000
                MOVE    R1, 2
                MOVE    R15, back1
                .ORG    DATA + 0x1000
                .DAT    2
                .ORG    FALL2 - 3 + 0x1000
                MOVE    R4, MAP
                MOVE    @R4, R0
                MOVE    R1, 2
                MOVE    R15, back3
