; A watchpoint on the second of two stores in a row, for tb_core's
; G_WATCH_AT at "1001w", on a stalling memory. The first store may still
; wait in DBUS's register when the second comes to WRITE, which waits
; for room before it begins. The core must stop after the second store
; has happened, once for each, as the emulator does: 40 stops. The data
; lies far from the code, so that the stores flush nothing and come
; close together (MICROARCH.md §5.3, §5.5, and §6.1).
                MOVE    R1, 0x1000
                MOVE    R2, 0x1001
                MOVE    R3, 20
:               MOVE    @R1, R3         ; no watchpoint
                MOVE    @R2, R3         ; a hit
                MOVE    @R1, R3
                MOVE    @R2, R3         ; a hit
                SUB[M]  R3, R3, 1
        ?!Z     MOVE    R15, :-
                HALT
