; Run after start.nasm. Calls the routines of lib.nasm for the joysticks
; (DEVICES.md §14).
;
; nice_joys_present writes 0 to the signature at 0xFFFC0012, reads it
; back, and returns 1 if it reads 0x4A4F5953. main then writes 5, up and
; left, to joystick 1, and 0x10, fire, to joystick 2, and calls nice_joy
; for 1, 2, 0, and 3. The results go to results, and main returns them in
; R1 to R5.
;
; In the emulator the words are read-only and no switch is held, so the
; writes are ignored: R1 = 1, and R2 to R5 are 0. The dump shows the two
; words 0 and the signature. With --no-keys (joys_mem.expected) the 3
; words are memory: the signature keeps the 0, so R1 = 0, and the
; joysticks keep what main wrote, so R2 = 5 and R3 = 0x10, and R4 and R5
; are 0, as there is no joystick 0 or 3. So the cores of hdl/, whose
; memory has no joysticks, run it as the emulator does with --no-keys,
; which make programs gives it.
;
; Steps, from the comments in lib.nasm. The start-up code is 4 steps, and
; main runs 24 instructions. nice_joys_present runs 5, and nice_joy 5
; each, 20 for the four calls: 25. HALT is one more: 4 + 24 + 25 + 1 = 54
; steps. R14 has the flags of the last SUB[M] of nice_joy, for 3: 2 - 2 =
; 0 gives Z, 0x09000000.

_main           MOVE    R5, results
                CALL    _nice_joys_present
                MOVE    @R5++, R1
                MOVE    @0xFFFC0010, 5
                MOVE    @0xFFFC0011, 0x10
                MOVE    R1, 1
                CALL    _nice_joy
                MOVE    @R5++, R1
                MOVE    R1, 2
                CALL    _nice_joy
                MOVE    @R5++, R1
                MOVE    R1, 0
                CALL    _nice_joy
                MOVE    @R5++, R1
                MOVE    R1, 3
                CALL    _nice_joy
                MOVE    @R5++, R1
                MOVE    R5, results
                MOVE    R1, @R5++
                MOVE    R2, @R5++
                MOVE    R3, @R5++
                MOVE    R4, @R5++
                MOVE    R5, @R5
                RET
results         .DAT    0, 0, 0, 0, 0
