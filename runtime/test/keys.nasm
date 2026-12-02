; Run after start.nasm. Calls the routines of lib.nasm for the keys held
; down (DEVICES.md §14).
;
; nice_keys_present writes 0 to the signature at 0xFFFC0008, reads it
; back, and returns 1 if it reads 0x4B455953. main then writes 0x10000,
; the bit of Left, 0x50, to word 2, and 0x80000001, the bits of Left
; Ctrl, 0xE0, and of 0xFF, to word 7, and calls nice_key_down for 0x50,
; 0x4F, 0xE0, and 0xFF. The five results go to results, and main
; returns them in R1 to R5.
;
; In the emulator the words are read-only and no key is held, so the
; writes are ignored: R1 = 1, and R2 to R5 are 0. The dump shows the 8
; words 0 and the signature. With --no-keys (keys_mem.expected) the 9
; words are memory: the signature keeps the 0, so R1 = 0, and the keys
; keep what main wrote, so R2 = 1, R3 = 0, R4 = 1, and R5 = 1, and the
; dump shows the two words and the 0. So the cores of hdl/, whose
; memory has no keys, run it as the emulator does with --no-keys, which
; make programs gives it.
;
; Steps, from the comments in lib.nasm. The start-up code is 4 steps,
; and main runs 24 instructions. nice_keys_present runs 5, with or
; without the signature, and nice_key_down 5 each, 20 for the four
; calls: 25. HALT is one more: 4 + 24 + 25 + 1 = 54 steps. R14 has the
; flags of the SUB[M] of nice_keys_present, which no later instruction
; sets: 0x4B455953 - 0x4B455953 = 0 gives Z, 0x09000000; and with
; --no-keys, 0 - 0x4B455953 = 0xB4BAA6AD gives N and C, a borrow,
; 0x15000000.

_main           MOVE    R5, results
                CALL    _nice_keys_present
                MOVE    @R5++, R1
                MOVE    @0xFFFC0002, 0x00010000
                MOVE    @0xFFFC0007, 0x80000001
                MOVE    R1, 0x50
                CALL    _nice_key_down
                MOVE    @R5++, R1
                MOVE    R1, 0x4F
                CALL    _nice_key_down
                MOVE    @R5++, R1
                MOVE    R1, 0xE0
                CALL    _nice_key_down
                MOVE    @R5++, R1
                MOVE    R1, 0xFF
                CALL    _nice_key_down
                MOVE    @R5++, R1
                MOVE    R5, results
                MOVE    R1, @R5++
                MOVE    R2, @R5++
                MOVE    R3, @R5++
                MOVE    R4, @R5++
                MOVE    R5, @R5
                RET
results         .DAT    0, 0, 0, 0, 0
