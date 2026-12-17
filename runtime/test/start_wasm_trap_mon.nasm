; Run after test/monitor.nasm and start_wasm_trap_mon.nasm, with
; trapmsg.nasm joined after lib.nasm. As test/trapreport.nasm, under the
; stand-in: a trap with R1 = 2 and R2 = main's address, 0x40012. The report
; goes through mon.putc, the routine the stand-in passed, so its 48 bytes,
; "trap 2: memory access out of bounds at 00040012" and a newline, are
; counted in mon.count (0x15), and the processor halts at ___wasm_trap with
; exit status 2, not in the stand-in: a trap does not return to the
; monitor. R1 and R2 are as the trap left them, R3 = 0x16, the argv the
; stand-in passed, R9 = 0 from the report's digit loop, R10 = 2, and
; R11 = 0x40012. Z is clear: mon.putc's last ADD[M] made 48.
;
; The stand-in's call pushes 9 at 0xFFFFFEFF. The start-up code is
; 0x40000-0x40010, with its vectors at 0x4000F-0x40010: it pushes argc at
; 0xFFFFFEFE, pops it again, and jumps to main, so SP stays at 0xFFFFFEFF:
; the handler is entered by a jump too. ___wasm_start is 0x40011, main
; 0x40012-0x40018, and lib.nasm follows, with ___wasm_trap at 0x40019, so
; PC = 0x4001A. The report's calls push at 0xFFFFFEFE, and the last one, of
; nice_putc for the newline, leaves 0x401E3 there, the address after it.
;
; Steps: 5 in the stand-in, 6 to the call of ___wasm_start, 1 in it, 2 for
; the pops, the jump to main, and 3 in main = 18 up to the jump to the
; report. In the report, with mon.putc at 5 steps, a call of nice_putc is
; 7 steps and nice_print 6 + 9n for n characters: 2 to save R1 and R2,
; 2 + 51 for "trap ", 3 + 7 for the digit, 2 + 24 for ": ", 5 + 249 for
; the name, 2 + 42 for " at ", 1 + 8 * 12 for the 8 digits, 1 + 7 for the
; newline, 3 to restore and jump, and the reserved word = 498. In all 516.

___wasm_start
                RET
_main           MOVE    R1, 2
                MOVE    R2, _main
                JMP     @___wasm_trap_vector
                HALT                    ; not reached
