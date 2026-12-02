; The keys held down (doc/DEVICES.md §14). The 9 words at 0xFFFC0000
; are read-only, so the two writes are ignored. Without the window no
; key is held: R1 = 0, the OR of the 8 words. The signature reads
; 0x4B455953: R2. The word after it is reserved, and memory in the
; emulator: R3 = 0xAAAAAAAA. The dump shows the same 10 words.
; With --no-keys the 9 words are memory, and keep what was written:
; R1 = 0xFFFFFFFF, from word 2, and R2 = 0.
;
; Words: 3 + 2 + 2 + 7 * 2 + 2 + 3 + 2 = 28, so HALT is at 0x1C, and PC
; is 0x1D after it, at step 14.
KEYS            .EQU    0xFFFC0000
                MOVE    @0xFFFC0002, 0xFFFFFFFF
                MOVE    @0xFFFC0008, R0
                MOVE    R1, @KEYS
                OR      R1, R1, @0xFFFC0001
                OR      R1, R1, @0xFFFC0002
                OR      R1, R1, @0xFFFC0003
                OR      R1, R1, @0xFFFC0004
                OR      R1, R1, @0xFFFC0005
                OR      R1, R1, @0xFFFC0006
                OR      R1, R1, @0xFFFC0007
                MOVE    R2, @0xFFFC0008  ; 0x4B455953
                MOVE    @0xFFFC0009, 0xAAAAAAAA
                MOVE    R3, @0xFFFC0009  ; 0xAAAAAAAA
                HALT
