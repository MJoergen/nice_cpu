; Watchpoints for tb_core's G_WATCH_AT, at "1Erw 1Fw FFFFFF20w 1Dr".
; test/break_stops.py gets the stops of the emulator (doc/DEBUG.md §6).
; Each pass of the loop hits watchpoint 0 at DATA five times: a write, two
; reads in one step, a read with @R1++, a write with @--R1, and a read
; with @c[R7]. The skipped read hits nothing. The read of OTHER after the
; last hits nothing, as watchpoint 1 watches its writes only, and has no
; reason to wait for the read before it, so the stop must come before it,
; with R9 still 0 in the first pass. A store to SPARE hits nothing, and
; the store to OTHER right after it hits watchpoint 1: it may wait for
; the bus while the one before is not taken, and the stop must come after
; it, not before it. SPARE is far from the code, so that its store
; flushes nothing and the next comes right after it. Then a store into the math unit hits watchpoint 2,
; an I/O store, and a jump through TAB hits watchpoint 3, after which R15
; is BACK. The steps are:
;    0-2    set R1, R7, and R3
;    3-15   the first pass, eight stops
;   16-28   the second pass, eight stops
;   29      HALT
                MOVE    R1, DATA        ; words 0,1
                MOVE    R7, DATA-1      ; words 2,3
                MOVE    R3, 2           ; words 4,5
LOOP            MOVE    @R1, R3         ; word 6: a write
                ADD     R2, @R1, @R1    ; word 7: two reads
        ?Z      MOVE    R4, @R1         ; word 8: skipped, Z is 0
                MOVE    R5, @R1++       ; word 9: a read, R1 = DATA + 1
                MOVE    @--R1, R5       ; word 10: a write, R1 = DATA
                MOVE    R6, @1[R7]      ; words 11,12: a read
                MOVE    R9, @OTHER      ; words 13,14: a read of no watchpoint
                MOVE    @SPARE, R3      ; words 15,16: a write of no watchpoint
                MOVE    @OTHER, R3      ; words 17,18: a write
                MOVE    @0xFFFFFF20, R3  ; words 19,20: an I/O store
                MOVE    R15, @TAB       ; words 21,22: a jump through TAB
                HALT                    ; word 23: never reached
BACK            SUB[M]  R3, R3, 1       ; words 24,25
        ?!Z     MOVE    R15, LOOP       ; words 26,27
                HALT                    ; word 28
TAB             .DAT    BACK            ; word 29
DATA            .DAT    7               ; word 30
OTHER           .DAT    5               ; word 31
SPARE           .EQU    0x1000
