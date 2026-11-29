; Breakpoints for tb_core's G_BREAK_AT, at "2 3 6 8".
; test/break_stops.py gets the stops of the emulator (doc/DEBUG.md §6). The
; steps and the stops are:
;    0      set R1
;           stop at 2: the loop, an instruction with a data read
;    1,2    MOVE, SUB, and stop at 6: the ?Z, whose condition is false
;    3,4    ?Z, the jump to the loop, and stop at 2
;    5,6    MOVE, SUB, and stop at 6
;    7,8    ?Z, the jump, and stop at 2
;    9,10   MOVE, SUB, and stop at 6
;   11      ?Z, taken this time, and stop at 8: the HALT, a jump's target
;   12      HALT
; The word at 3 is the constant of the MOVE at 2, and never a stop.
                MOVE    R1, 3           ; words 0,1
:               MOVE    R2, @data       ; words 2,3
                SUB[M]  R1, R1, 1       ; words 4,5
        ?Z      JMP     :+              ; word 6
                JMP     :-              ; word 7
:               HALT                    ; word 8
data            .DAT    7               ; word 9
