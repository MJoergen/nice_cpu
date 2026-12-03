; hand.nasm with two phases, vm and strings, written the way a simple C
; compiler would emit them from bench.c with CHAR_BIT = 32 (ABI.md). It
; measures what such a compiler would gain over nicewasm, and what it would
; still leave to hand.nasm (doc/review/c-compiler-plan.md). The other four
; phases, main, and the printing are those of hand.nasm.
;
; The rules for the two phases:
; - Locals in registers, and local arrays in the frame. A load is folded
;   into the one instruction that uses it, and a store is a memory
;   destination. The math unit is used inline.
; - The C library routines are separate functions, called by the ABI, and
;   written from runtime/libc/src/string.c by the same rules.
; - No @R++ or --R, no conditional instruction but a jump, and no flags
;   reused from an earlier operation. Signed compares of int take the V
;   trick of ISA.md §9.2. Loops are tested at the top. The switch checks
;   its range and jumps through a table, and each case jumps back to the
;   top of the loop.
; - A loop tested at the bottom, in the library routines, closes with
;   JMPR label, as in hand.nasm, which DECODE predicts taken
;   (MICROARCH.md §5.4). The other jumps back are JMP label.
; - The byte buffer is unpacked to one byte per word before the strings
;   phase, outside its timing, as unsigned char buf[] is with CHAR_BIT = 32.
;
; Joined with runtime/start.nasm, which calls _main (ABI.md), and
; runtime/lib.nasm, which holds the routines that its vectors name. The
; phases may use R1-R12; main keeps nothing in registers across them.

PC              .EQU    R15
SP              .EQU    R13

CONSOLE         .EQU    0xFFFFFF00
CYC_LO          .EQU    0xFFFFFF40
CYC_HI          .EQU    0xFFFFFF41
INS_LO          .EQU    0xFFFFFF42
INS_HI          .EQU    0xFFFFFF43
MPU_A           .EQU    0xFFFFFF20
MPU_B           .EQU    0xFFFFFF21
UMUL_LO         .EQU    0xFFFFFF24
UMUL_HI         .EQU    0xFFFFFF25
UDIV_R          .EQU    0xFFFFFF29
SDIV_R          .EQU    0xFFFFFF27
MPU_C_LO        .EQU    0xFFFFFF30
MPU_C_HI        .EQU    0xFFFFFF31
MPU_D_LO        .EQU    0xFFFFFF32
MPU_D_HI        .EQU    0xFFFFFF33
UDIV64_Q_LO     .EQU    0xFFFFFF38
UDIV64_Q_HI     .EQU    0xFFFFFF39
UDIV64_R_LO     .EQU    0xFFFFFF3A

; The sizes, as in bench.c.
BUF_WORDS       .EQU    1024            ; 4096 bytes, four to a word
ARR_WORDS       .EQU    1024
VM_LOOPS        .EQU    2000
STR_COUNT       .EQU    64
STR_MAXLEN      .EQU    12

; From expected.py, as in bench.c.
EXPECT_RNG64    .EQU    0x0E18CD0A
EXPECT_CRC32    .EQU    0x2DF3B109
EXPECT_BST      .EQU    0x55A72225
EXPECT_HEAPSORT .EQU    0xBDB22882
EXPECT_VM       .EQU    0x04156880
EXPECT_STRINGS  .EQU    0xD9867CF6

FNV_BASIS       .EQU    0x811C9DC5
FNV_PRIME       .EQU    16777619
SIGN_N          .EQU    0x10000000      ; the N flag in R14 (ISA.md §9.2)

; ---------------------------------------------------------------------------
; main: prints the header, runs each phase through run, prints the total,
; and returns the number of phases with a wrong result.

                .ALIGN  2
_main           PUSH    R7
                PUSH    R8
                PUSH    R9
                PUSH    R10
                PUSH    R11
                PUSH    R12
                MOVE    R1, header
                CALL    puts
                MOVE    @CONSOLE, 10

                MOVE    R1, name.rng64
                MOVE    R2, rng64
                MOVE    R3, EXPECT_RNG64
                CALL    run
                MOVE    R1, name.crc32
                MOVE    R2, crc32
                MOVE    R3, EXPECT_CRC32
                CALL    run
                MOVE    R1, name.bst
                MOVE    R2, bst
                MOVE    R3, EXPECT_BST
                CALL    run
                MOVE    R1, name.heapsort
                MOVE    R2, heapsort
                MOVE    R3, EXPECT_HEAPSORT
                CALL    run
                MOVE    R1, name.vm
                MOVE    R2, vm
                MOVE    R3, EXPECT_VM
                CALL    run
                CALL    unpack          ; outside the timing
                MOVE    R1, name.strings
                MOVE    R2, strings
                MOVE    R3, EXPECT_STRINGS
                CALL    run

                MOVE    R1, name.total
                CALL    puts
                MOVE    R1, @total.ins_lo
                MOVE    R2, @total.ins_hi
                CALL    print_u64
                MOVE    @CONSOLE, 32
                MOVE    R1, @total.cyc_lo
                MOVE    R2, @total.cyc_hi
                CALL    print_u64
                MOVE    @CONSOLE, 10

                MOVE    R1, @failures
                POP     R12
                POP     R11
                POP     R10
                POP     R9
                POP     R8
                POP     R7
                RET

; run: R1 = the name, R2 = the phase, R3 = the expected result. Reads the
; counters, calls the phase, and prints the row. The instructions counted
; are those between the two reads of INS_LO: the read of INS_HI, the two of
; the call, and the phase with its return.

                .ALIGN  2
run             MOVE    @run.name, R1
                MOVE    @run.expect, R3
                MOVE    @run.cyc_lo, @CYC_LO
                MOVE    @run.cyc_hi, @CYC_HI
                MOVE    @run.ins_lo, @INS_LO
                MOVE    @run.ins_hi, @INS_HI
                CALL    R2
                MOVE    R10, @INS_LO
                MOVE    R11, @INS_HI
                MOVE    R8, @CYC_LO
                MOVE    R9, @CYC_HI
                MOVE    R7, R1          ; the result
                SUB[M]  R10, R10, @run.ins_lo
                SUB[C]  R11, R11, @run.ins_hi
                SUB[M]  R8, R8, @run.cyc_lo
                SUB[C]  R9, R9, @run.cyc_hi
                ADD[M]  @total.ins_lo, @total.ins_lo, R10
                ADD[C]  @total.ins_hi, @total.ins_hi, R11
                ADD[M]  @total.cyc_lo, @total.cyc_lo, R8
                ADD[C]  @total.cyc_hi, @total.cyc_hi, R9
                MOVE    R1, @run.name
                CALL    puts
                MOVE    R1, R10
                MOVE    R2, R11
                CALL    print_u64
                MOVE    @CONSOLE, 32
                MOVE    R1, R8
                MOVE    R2, R9
                CALL    print_u64
                MOVE    @CONSOLE, 32
                MOVE    @CONSOLE, 32
                MOVE    R1, R7
                CALL    print_hex
                MOVE    R1, str.ok
                CMP     R7, @run.expect
        ?!Z     MOVE    R1, str.fail
        ?!Z     ADD     @failures, @failures, 1
                CALL    puts
                MOVE    @CONSOLE, 10
                RET

; puts: prints the string at R1, one character per word, up to its 0.
; Uses R1 and R2.

                .ALIGN  2
puts            MOVE[M] R2, @R1++
        ?Z      RET
                MOVE    @CONSOLE, R2
                JMP     puts

; print_u64: prints R2:R1 in decimal, right-aligned in 12 characters. Uses
; the 64-bit division of the math unit, and R1-R4.

                .ALIGN  2
print_u64
                MOVE    R3, digits.end
                MOVE    @MPU_D_LO, 10
                MOVE    @MPU_D_HI, 0
                .ALIGN  2
pu.loop         MOVE    @MPU_C_LO, R1
                MOVE    @MPU_C_HI, R2
                ADD     @--R3, @UDIV64_R_LO, 48
                MOVE    R1, @UDIV64_Q_LO
                MOVE[M] R2, @UDIV64_Q_HI
        ?!Z     JMP     pu.loop
                TST     R1
        ?!Z     JMPR    pu.loop
                SUB     R4, digits.end, R3  ; the digits
                SUB[M]  R4, 12, R4      ; the spaces before them
        ?C      JMP     pu.out          ; more than 12 digits
        ?Z      JMP     pu.out
                .ALIGN  2
pu.pad          MOVE    @CONSOLE, 32
                DEC[M]  R4, R4
        ?!Z     JMPR    pu.pad
pu.out          MOVE    R1, R3
                JMP     puts

; print_hex: prints R1 as 8 hex digits. Uses R1-R3.

                .ALIGN  2
print_hex
                MOVE    R3, 8
                .ALIGN  2
ph.loop         ROL     R1, R1, 4
                AND     R2, R1, 15
                ADD     R2, R2, 48
                CMP     R2, 58
        ?!C     ADD     R2, R2, 39      ; 58 + 39 = 97 = 'a'
                MOVE    @CONSOLE, R2
                DEC[M]  R3, R3
        ?!Z     JMPR    ph.loop
                RET

; ---------------------------------------------------------------------------
; rng64: xorshift64*, with the state in R2:R1. Each value takes three
; shift-and-xor steps of six instructions on the two words, then the 64-bit
; product in seven instructions through the math unit, which keeps one
; operand from the step before. The multiplier's words alternate in B, so
; the loops are unrolled by two. The buffer gets both words of 512 values
; and the array the high word of 1024 more.

                .ALIGN  2
rng64           MOVE    R1, 0x7F4A7C15  ; the seed
                MOVE    R2, 0x9E3779B9
                MOVE    R7, buf
                MOVE    R8, 256         ; pairs of values
                MOVE    @MPU_B, 0x4F6CDD1D  ; the multiplier's low word
                .ALIGN  2
rng.buf
                ; x ^= x >> 12
                SHR     R3, R1, 12
                SHL     R4, R2, 20
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 12
                XOR     R2, R2, R3
                ; x ^= x << 25
                SHL     R3, R2, 25
                SHR     R4, R1, 7
                OR      R3, R3, R4
                XOR     R2, R2, R3
                SHL     R3, R1, 25
                XOR     R1, R1, R3
                ; x ^= x >> 27
                SHR     R3, R1, 27
                SHL     R4, R2, 5
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 27
                XOR     R2, R2, R3
                ; v = x * M, with B = the low word of M
                MOVE    @MPU_A, R2
                MOVE    R6, @UMUL_LO    ; hi * Mlo
                MOVE    @MPU_A, R1
                MOVE    R5, @UMUL_LO    ; lo * Mlo
                ADD     R6, R6, @UMUL_HI
                MOVE    @MPU_B, 0x2545F491
                ADD     R6, R6, @UMUL_LO  ; lo * Mhi
                MOVE    @R7++, R5
                MOVE    @R7++, R6
                ; the same again, with B = the high word of M
                SHR     R3, R1, 12
                SHL     R4, R2, 20
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 12
                XOR     R2, R2, R3
                SHL     R3, R2, 25
                SHR     R4, R1, 7
                OR      R3, R3, R4
                XOR     R2, R2, R3
                SHL     R3, R1, 25
                XOR     R1, R1, R3
                SHR     R3, R1, 27
                SHL     R4, R2, 5
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 27
                XOR     R2, R2, R3
                MOVE    @MPU_A, R1
                MOVE    R6, @UMUL_LO    ; lo * Mhi
                MOVE    @MPU_B, 0x4F6CDD1D
                MOVE    R5, @UMUL_LO    ; lo * Mlo
                ADD     R6, R6, @UMUL_HI
                MOVE    @MPU_A, R2
                ADD     R6, R6, @UMUL_LO  ; hi * Mlo
                MOVE    @R7++, R5
                MOVE    @R7++, R6
                DEC[M]  R8, R8
        ?!Z     JMPR    rng.buf

                MOVE    R7, arr
                MOVE    R8, 512
                .ALIGN  2
rng.arr
                SHR     R3, R1, 12
                SHL     R4, R2, 20
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 12
                XOR     R2, R2, R3
                SHL     R3, R2, 25
                SHR     R4, R1, 7
                OR      R3, R3, R4
                XOR     R2, R2, R3
                SHL     R3, R1, 25
                XOR     R1, R1, R3
                SHR     R3, R1, 27
                SHL     R4, R2, 5
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 27
                XOR     R2, R2, R3
                MOVE    @MPU_A, R2
                MOVE    R6, @UMUL_LO
                MOVE    @MPU_A, R1
                ADD     R6, R6, @UMUL_HI
                MOVE    @MPU_B, 0x2545F491
                ADD     @R7++, R6, @UMUL_LO  ; the high word only
                SHR     R3, R1, 12
                SHL     R4, R2, 20
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 12
                XOR     R2, R2, R3
                SHL     R3, R2, 25
                SHR     R4, R1, 7
                OR      R3, R3, R4
                XOR     R2, R2, R3
                SHL     R3, R1, 25
                XOR     R1, R1, R3
                SHR     R3, R1, 27
                SHL     R4, R2, 5
                OR      R3, R3, R4
                XOR     R1, R1, R3
                SHR     R3, R2, 27
                XOR     R2, R2, R3
                MOVE    @MPU_A, R1
                MOVE    R6, @UMUL_LO
                MOVE    @MPU_B, 0x4F6CDD1D
                ADD     R6, R6, @UMUL_HI
                MOVE    @MPU_A, R2
                ADD     @R7++, R6, @UMUL_LO
                DEC[M]  R8, R8
        ?!Z     JMPR    rng.arr
                XOR     R1, R1, R2      ; the two words of the state
                RET

; ---------------------------------------------------------------------------
; crc32: the table first, with the bit shifted out going to C and the
; polynomial applied under ?C, then the sum, four bytes from each word.

                .ALIGN  2
crc32           MOVE    R3, table
                .ALIGN  2
crc.tab         SUB     R2, R3, table   ; the index
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                0>C[M]  R2, R2, 1
        ?C      XOR     R2, R2, 0xEDB88320
                MOVE    @R3++, R2
                CMP     R3, table+256
        ?!Z     JMPR    crc.tab

                MOVE    R1, 0xFFFFFFFF  ; the crc
                MOVE    R3, buf
                MOVE    R5, BUF_WORDS
                .ALIGN  2
crc.sum         MOVE    R2, @R3++
                XOR     R4, R1, R2
                AND     R4, R4, 255
                SHR     R1, R1, 8
                XOR     R1, R1, @table[R4]
                SHR     R2, R2, 8
                XOR     R4, R1, R2
                AND     R4, R4, 255
                SHR     R1, R1, 8
                XOR     R1, R1, @table[R4]
                SHR     R2, R2, 8
                XOR     R4, R1, R2
                AND     R4, R4, 255
                SHR     R1, R1, 8
                XOR     R1, R1, @table[R4]
                SHR     R2, R2, 8
                XOR     R4, R1, R2
                AND     R4, R4, 255
                SHR     R1, R1, 8
                XOR     R1, R1, @table[R4]
                DEC[M]  R5, R5
        ?!Z     JMPR    crc.sum
                NOT     R1, R1
                RET

; ---------------------------------------------------------------------------
; bst: a node is four words: key, count, left, right. A null pointer is 0.
; The insertion keeps the address of the link to follow in R2, and picks
; left or right with one conditional instruction. The walk is recursive,
; with the hash in R3, and the call for the right child is a tail call.

                .ALIGN  2
bst             MOVE    R9, arr
                MOVE    R10, arr+ARR_WORDS
                MOVE    R11, nodes      ; the next free node
                MOVE    @root, 0
                .ALIGN  2
bst.ins         MOVE    R1, @R9++       ; the key
                MOVE    R2, root        ; the link
                MOVE[M] R3, @R2         ; the node it points to
        ?Z      JMP     bst.new
                .ALIGN  2
bst.walk
                CMP     R1, @R3         ; key - node's key
        ?Z      JMP     bst.dup
        ?V      XOR     R14, R14, SIGN_N
                ADD     R2, R3, 3       ; the right link
        ?N      SUB     R2, R2, 1       ; or the left one if key is less
                MOVE[M] R3, @R2
        ?!Z     JMPR    bst.walk
bst.new         MOVE    @R2, R11
                MOVE    @R11++, R1
                MOVE    @R11++, 1
                MOVE    @R11++, 0
                MOVE    @R11++, 0
bst.next
                CMP     R9, R10
        ?!Z     JMPR    bst.ins

                MOVE    R2, 1           ; the depth
                MOVE    R3, FNV_BASIS   ; the hash
                MOVE[M] R1, @root
        ?!Z     CALL    bst.walkf
                MOVE    R1, R3
                RET

                .ALIGN  2
bst.dup         ADD     @1[R3], @1[R3], 1  ; the key is there: count it
                JMP     bst.next

; bst.walkf: R1 = a node that is not null, R2 = its depth, R3 = the hash,
; which it returns in R3. Uses R1 and R2. The call for a child is two
; conditional instructions, skipped for a null child, and the one for the
; right child is a tail call.
                .ALIGN  2
bst.walkf
                PUSH    R1
                PUSH    R2
                ADD     R2, R2, 1
                MOVE[M] R1, @2[R1]      ; left
        ?!Z     CALL    bst.walkf
                POP     R2
                POP     R1
                XOR     @MPU_A, R3, @R1  ; h ^ key
                MOVE    @MPU_B, FNV_PRIME
                MOVE    R3, @UMUL_LO
                MOVE    @MPU_A, R2      ; depth
                MOVE    @MPU_B, @1[R1]  ; count
                ADD     R3, R3, @UMUL_LO
                ADD     R2, R2, 1
                MOVE[M] R1, @3[R1]      ; right
        ?!Z     JMP     bst.walkf
                RET

; ---------------------------------------------------------------------------
; heapsort: the array is addressed as @arr[Rx] with the index in Rx. The
; larger child is chosen with conditional moves, and the signed comparisons
; use the N-after-V trick of ISA.md §9.2.

                .ALIGN  2
heapsort
                MOVE    R2, ARR_WORDS   ; n
                MOVE    R8, 511         ; i = n / 2 - 1
                .ALIGN  2
hs.build
                MOVE    R1, R8
                CALL    hs.sift
                DEC[M]  R8, R8
        ?!C     JMPR    hs.build        ; until i was 0

                MOVE    R2, ARR_WORDS-1  ; end
                .ALIGN  2
hs.ext          MOVE    R3, @arr
                MOVE    @arr, @arr[R2]
                MOVE    @arr[R2], R3
                MOVE    R1, 0
                CALL    hs.sift         ; sift(0, end)
                DEC[M]  R2, R2
        ?!Z     JMPR    hs.ext

                MOVE    @MPU_B, FNV_PRIME
                MOVE    R5, FNV_BASIS
                MOVE    R2, arr
                MOVE    R4, @arr        ; the previous element
                MOVE    R6, ARR_WORDS
                .ALIGN  2
hs.chk          MOVE    R3, @R2++
                CMP     R3, R4
        ?V      XOR     R14, R14, SIGN_N
        ?N      JMP     hs.bad          ; smaller than the one before
                MOVE    R4, R3
                XOR     @MPU_A, R5, R3
                MOVE    R5, @UMUL_LO
                DEC[M]  R6, R6
        ?!Z     JMPR    hs.chk
                MOVE    R1, R5
hs.ret          RET
                .ALIGN  2
hs.bad          MOVE    R1, 0
                RET

; hs.sift: R1 = i, R2 = n. Uses R1 and R3-R7, and keeps R2. The value
; a[i] is loaded once, in R6: after a swap it is the value at the new i.
; The loop is unrolled by two, with i in R1 and then in R5, so that the
; new i needs no move. l = 2i + 1 is one instruction, with 1[R1] = i + 1.
                .ALIGN  2
hs.sift         MOVE    R6, @arr[R1]    ; a[i]
hs.loop         ADD     R3, R1, 1[R1]   ; l
                CMP     R3, R2
        ?!C     JMP     hs.ret          ; l >= n
                MOVE    R4, @arr[R3]    ; a[m], with m = l
                MOVE    R5, R3
                ADD     R7, R3, 1
                CMP     R7, R2
        ?!C     JMP     hs.cmp          ; l + 1 >= n
                CMP     R4, @arr[R7]    ; a[l] - a[l + 1]
        ?V      XOR     R14, R14, SIGN_N
        ?N      MOVE    R5, R7          ; a[l + 1] is larger: m = l + 1
        ?N      MOVE    R4, @arr[R7]
hs.cmp          CMP     R6, R4          ; a[i] - a[m]
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     hs.ret          ; a[m] <= a[i]
                MOVE    @arr[R1], R4
                MOVE    @arr[R5], R6    ; now i = m, in R5
                ADD     R3, R5, 1[R5]   ; l
                CMP     R3, R2
        ?!C     JMP     hs.ret
                MOVE    R4, @arr[R3]
                MOVE    R1, R3
                ADD     R7, R3, 1
                CMP     R7, R2
        ?!C     JMP     hs.cmp2
                CMP     R4, @arr[R7]
        ?V      XOR     R14, R14, SIGN_N
        ?N      MOVE    R1, R7
        ?N      MOVE    R4, @arr[R7]
hs.cmp2         CMP     R6, R4
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     hs.ret
                MOVE    @arr[R5], R4
                MOVE    @arr[R1], R6    ; now i = m, in R1
                JMP     hs.loop

; ---------------------------------------------------------------------------
; phase_vm: cells[4] at @0[SP], stack[16] at @4[SP]. R2 = sp, R3 = pc.
                .ALIGN  2
vm              SUB     SP, SP, 20
                MOVE    @0[SP], 0
                MOVE    @1[SP], 0
                MOVE    @2[SP], VM_LOOPS
                MOVE    @3[SP], 0
                MOVE    R2, 0
                MOVE    R3, 0
vm.top          MOVE    R1, @vm.prog[R3]
                ADD     R3, R3, 1
                CMP     R1, 10
        ?!C     JMP     vm.default
                JMP     @vm.disp[R1]
                .ALIGN  2
vm.halt         MOVE    R1, @1[SP]
                ADD     SP, SP, 20
                RET
                .ALIGN  2
vm.default
                MOVE    R1, 0
                ADD     SP, SP, 20
                RET
                .ALIGN  2
vm.push         ADD     R5, SP, R2
                MOVE    @4[R5], @vm.prog[R3]
                ADD     R3, R3, 1
                ADD     R2, R2, 1
                JMP     vm.top
                .ALIGN  2
vm.load         MOVE    R4, @vm.prog[R3]
                ADD     R3, R3, 1
                ADD     R4, SP, R4
                ADD     R5, SP, R2
                MOVE    @4[R5], @R4
                ADD     R2, R2, 1
                JMP     vm.top
                .ALIGN  2
vm.store
                MOVE    R4, @vm.prog[R3]
                ADD     R3, R3, 1
                ADD     R4, SP, R4
                SUB     R2, R2, 1
                ADD     R5, SP, R2
                MOVE    @R4, @4[R5]
                JMP     vm.top
                .ALIGN  2
vm.add          SUB     R2, R2, 1
                ADD     R5, SP, R2
                ADD     @3[R5], @3[R5], @4[R5]
                JMP     vm.top
                .ALIGN  2
vm.mul          SUB     R2, R2, 1
                ADD     R5, SP, R2
                MOVE    @MPU_A, @3[R5]
                MOVE    @MPU_B, @4[R5]
                MOVE    @3[R5], @UMUL_LO
                JMP     vm.top
                .ALIGN  2
vm.xor          SUB     R2, R2, 1
                ADD     R5, SP, R2
                XOR     @3[R5], @3[R5], @4[R5]
                JMP     vm.top
                .ALIGN  2
vm.dup          ADD     R5, SP, R2
                MOVE    @4[R5], @3[R5]
                ADD     R2, R2, 1
                JMP     vm.top
                .ALIGN  2
vm.jnz          MOVE    R4, @vm.prog[R3]
                ADD     R3, R3, 1
                SUB     R2, R2, 1
                ADD     R5, SP, R2
                TST     @4[R5]
        ?Z      JMP     vm.top
                MOVE    R3, R4
                JMP     vm.top
                .ALIGN  2
vm.lt           SUB     R2, R2, 1
                ADD     R5, SP, R2
                MOVE    R4, 0
                CMP     @3[R5], @4[R5]
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     vm.lt1
                MOVE    R4, 1
vm.lt1          MOVE    @3[R5], R4
                JMP     vm.top

vm.disp         .DAT    vm.halt, vm.push, vm.load, vm.store, vm.add
                .DAT    vm.mul, vm.xor, vm.dup, vm.jnz, vm.lt
vm.prog         .DAT    2, 1, 1, 31, 5, 2, 0, 6, 3, 1
                .DAT    2, 0, 1, 1, 4, 7, 3, 0
                .DAT    2, 2, 9, 8, 0
                .DAT    0

; unpack: buf, four bytes to a word, to bufw, one per word, as a C
; unsigned char array is with CHAR_BIT = 32. Run before strings, untimed.
                .ALIGN  2
unpack          MOVE    R1, buf
                MOVE    R2, bufw
                MOVE    R3, BUF_WORDS
                .ALIGN  2
up.l            MOVE    R4, @R1++
                AND     @R2++, R4, 255
                SHR     R4, R4, 8
                AND     @R2++, R4, 255
                SHR     R4, R4, 8
                AND     @R2++, R4, 255
                SHR     R4, R4, 8
                MOVE    @R2++, R4
                DEC[M]  R3, R3
        ?!Z     JMPR    up.l
                RET

; phase_strings.
                .ALIGN  2
strings         PUSH    R7
                PUSH    R8
                PUSH    R9
                PUSH    R10
                PUSH    R11
                PUSH    R12
                ; make: R7 = p, R8 = j, R9 = b, R10 = len, R11 = k
                MOVE    R7, pool
                MOVE    R8, 0
sm.j            CMP     R8, STR_COUNT
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     sm.done
                SHL     R9, R8, 4
                MOVE    @MPU_A, @bufw[R9]
                MOVE    @MPU_B, STR_MAXLEN-3
                ADD     R10, @SDIV_R, 4
                MOVE    @strs[R8], R7
                MOVE    R11, 0
:               CMP     R11, R10
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     :+
                ADD     R1, R9, R11
                MOVE    @MPU_A, @bufw+1[R1]
                MOVE    @MPU_B, 26
                ADD     R2, R7, R11
                ADD     @R2, @SDIV_R, 97
                ADD     R11, R11, 1
                JMP     :-
                .ALIGN  2
:               ADD     R2, R7, R10
                MOVE    @R2, 0
                ADD     R1, R10, 1
                ADD     R7, R7, R1
                ADD     R8, R8, 1
                JMP     sm.j
                .ALIGN  2
sm.done
                ; sort: R8 = j, R9 = s, R10 = k
                MOVE    R8, 1
so.j            CMP     R8, STR_COUNT
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     so.done
                MOVE    R9, @strs[R8]
                MOVE    R10, R8
so.k            CMP     R10, 0
        ?V      XOR     R14, R14, SIGN_N
        ?N      JMP     so.kd
        ?Z      JMP     so.kd
                MOVE    R1, @strs-1[R10]
                MOVE    R2, R9
                CALL    _strcmp
                CMP     R1, 0
        ?V      XOR     R14, R14, SIGN_N
        ?N      JMP     so.kd
        ?Z      JMP     so.kd
                MOVE    @strs[R10], @strs-1[R10]
                SUB     R10, R10, 1
                JMP     so.k
                .ALIGN  2
so.kd           MOVE    @strs[R10], R9
                ADD     R8, R8, 1
                JMP     so.j
                .ALIGN  2
so.done
                ; join: R7 = q, R8 = j, R11 = total
                MOVE    R7, joined
                MOVE    R11, 0
                MOVE    R8, 0
sj.j            CMP     R8, STR_COUNT
        ?V      XOR     R14, R14, SIGN_N
        ?!N     JMP     sj.done
                MOVE    R1, R7
                MOVE    R2, @strs[R8]
                CALL    _strcpy
                MOVE    R1, R7
                CALL    _strlen
                ADD     R11, R11, R1
                ADD     R7, R7, R1
                ADD     R8, R8, 1
                JMP     sj.j
                .ALIGN  2
sj.done
                ; search: R7 = m, R12 = matches
                MOVE    R12, 0
                MOVE    R7, joined
:               MOVE    R1, R7
                MOVE    R2, str.ab
                CALL    _strstr
                MOVE    R7, R1
                CMP     R7, 0
        ?Z      JMP     :+
                ADD     R12, R12, 1
                ADD     R7, R7, 1
                JMP     :-
                .ALIGN  2
:
                ; hash: R7 = c, R9 = h
                MOVE    R9, FNV_BASIS
                MOVE    R7, joined
:               CMP     @R7, 0
        ?Z      JMP     :+
                XOR     R1, R9, @R7
                MOVE    @MPU_A, R1
                MOVE    @MPU_B, FNV_PRIME
                MOVE    R9, @UMUL_LO
                ADD     R7, R7, 1
                JMP     :-
                .ALIGN  2
:               MOVE    @MPU_A, R11
                MOVE    @MPU_B, 65599
                ADD     R1, R9, @UMUL_LO
                ADD     R1, R1, R12
                POP     R12
                POP     R11
                POP     R10
                POP     R9
                POP     R8
                POP     R7
                RET

str.ab          .DAT    97, 98, 0

; The C library of runtime/libc/src/string.c, compiled the same way.

                .ALIGN  2
_strlen         MOVE    R2, R1
:               CMP     @R2, 0
        ?Z      JMP     :+
                ADD     R2, R2, 1
                JMP     :-
                .ALIGN  2
:               SUB     R1, R2, R1
                RET

                .ALIGN  2
_strcmp         MOVE    R3, @R1
                CMP     R3, 0
        ?Z      JMP     :+
                CMP     R3, @R2
        ?!Z     JMP     :+
                ADD     R1, R1, 1
                ADD     R2, R2, 1
                JMP     _strcmp
                .ALIGN  2
:               SUB     R1, @R1, @R2
                RET

                .ALIGN  2
_strcpy         MOVE    R3, R1
                .ALIGN  2
scp.l           MOVE    R4, @R2
                MOVE    @R3, R4
                ADD     R3, R3, 1
                ADD     R2, R2, 1
                CMP     R4, 0
        ?!Z     JMPR    scp.l
                RET

                .ALIGN  2
_strncmp
                CMP     R3, 0
        ?Z      JMP     sn.z
                MOVE    R4, @R1
                CMP     R4, @R2
        ?!Z     JMP     :+
                CMP     R4, 0
        ?Z      JMP     :+
                SUB     R3, R3, 1
                ADD     R1, R1, 1
                ADD     R2, R2, 1
                JMP     _strncmp
                .ALIGN  2
:               SUB     R1, @R1, @R2
                RET
                .ALIGN  2
sn.z            MOVE    R1, 0
                RET

                .ALIGN  2
_strstr         PUSH    R7
                PUSH    R8
                PUSH    R9
                MOVE    R7, R1
                MOVE    R8, R2
                MOVE    R1, R8
                CALL    _strlen
                MOVE    R9, R1
:               CMP     @R7, 0
        ?Z      JMP     :+
                MOVE    R1, R7
                MOVE    R2, R8
                MOVE    R3, R9
                CALL    _strncmp
                CMP     R1, 0
        ?Z      JMP     st.f
                ADD     R7, R7, 1
                JMP     :-
                .ALIGN  2
:               CMP     R9, 0
        ?Z      JMP     st.f
                MOVE    R1, 0
                JMP     st.r
                .ALIGN  2
st.f            MOVE    R1, R7
st.r            POP     R9
                POP     R8
                POP     R7
                RET


; ---------------------------------------------------------------------------
; Data.

header          .ASCII_L 'phase      instructions       cycles  result'
name.rng64
                .ASCII_L 'rng64     '
name.crc32
                .ASCII_L 'crc32     '
name.bst
                .ASCII_L 'bst       '
name.heapsort
                .ASCII_L 'heapsort  '
name.vm         .ASCII_L 'vm        '
name.strings
                .ASCII_L 'strings   '
name.total
                .ASCII_L 'total     '
str.ok          .ASCII_L '  ok'
str.fail
                .ASCII_L '  FAIL'

failures
                .DAT    0
total.ins_lo
                .DAT    0
total.ins_hi
                .DAT    0
total.cyc_lo
                .DAT    0
total.cyc_hi
                .DAT    0
run.name
                .DAT    0
run.expect
                .DAT    0
run.ins_lo
                .DAT    0
run.ins_hi
                .DAT    0
run.cyc_lo
                .DAT    0
run.cyc_hi
                .DAT    0
digits          .BLK    20
digits.end
                .DAT    0

; Everything below is written before it is read.
buf             .RES    BUF_WORDS
arr             .RES    ARR_WORDS
table           .RES    256
root            .RES    1
nodes           .RES    4096            ; ARR_WORDS nodes of four words
pool            .RES    832             ; STR_COUNT strings of up to STR_MAXLEN + 1 words
strs            .RES    STR_COUNT
joined          .RES    833

bufw            .RES    4096
