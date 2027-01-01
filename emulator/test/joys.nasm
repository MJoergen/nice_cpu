; The joysticks (doc/DEVICES.md §14). The words at 0xFFFC0010 to
; 0xFFFC0012 are read-only, so the three writes are ignored. Without a
; controller, a host, and a file of --keys no switch is held: R1 = 0 and
; R2 = 0. The signature reads 0x4A4F5953: R3. The words beside them are
; reserved, and memory in the emulator: R4 = 0xAAAAAAAA, from 0xFFFC0013,
; and R5 = 0xBBBBBBBB, from 0xFFFC000F. The dump shows the same 5 words.
; With --no-keys the 3 words are memory, and keep what was written:
; R1 = R2 = 0xFFFFFFFF, and R3 = 0.
;
; Words: 3 + 3 + 2 + 3 * 2 + 3 + 2 + 3 + 2 = 24, so HALT is at 0x18, and
; PC is 0x19 after it, at step 11.
JOYS            .EQU    0xFFFC0010
                MOVE    @JOYS, 0xFFFFFFFF
                MOVE    @JOYS+1, 0xFFFFFFFF
                MOVE    @JOYS+2, R0
                MOVE    R1, @JOYS
                MOVE    R2, @JOYS+1
                MOVE    R3, @JOYS+2     ; 0x4A4F5953
                MOVE    @JOYS+3, 0xAAAAAAAA
                MOVE    R4, @JOYS+3
                MOVE    @0xFFFC000F, 0xBBBBBBBB
                MOVE    R5, @0xFFFC000F
                HALT
