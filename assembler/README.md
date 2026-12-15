# niceasm

A simple assembler for the NICE processor: one Python 3 script with no
dependencies beyond the standard library. It implements the assembler syntax in
[doc/ISA.md §10](../doc/ISA.md#10-assembler-syntax). Next to it are
`nicefmt`, which checks the layout of the sources, and `nicedis`, the
[disassembler](#disassembler).

## Usage

    ./niceasm.py [--long] [-o output.bin] [--symbols output.sym] input.nasm

Without `-o`, the output goes to `input.bin`. If that is the input file
itself, the assembler refuses with a message, as it does if `--symbols`
names the input or the output. With `--symbols`, it also writes every label but the anonymous ones to the given file, one line per label: the 8-digit
hex address, a space, and the name, sorted by address and then by name. The
emulator reads this file (`niceemu --symbols`). Errors in the program are
printed as `file:line: error: message`, followed by a count of them, and
warnings as `file:line: warning: message`. No output is written if there
is an error; a warning does not stop the output. The exit status is 0 on success, 1
after any error, and 2 for a bad command line, which also prints the usage.
`-h` prints the usage.

An instruction with a small constant is written as the quick instruction
of one word, where there is one ([ISA.md §5.4](../doc/ISA.md#54-quick-instructions),
§10.1). `--long` writes none, so that every constant is a word of its own,
as if each instruction had an `[L]`. The 2004 examples need it for their
original words.

## Output format

The output is the `.bin` text format of [ISA.md §10.4](../doc/ISA.md#104-object-format):
one line per assembled word, an 8-digit hex address, a space, and the 8-digit
hex word, in address order. This is the format the 2004 `NICE.pm` assembler
writes, so its example binaries can be compared directly, with `--long`. Addresses skipped
by `.ORG` and words reserved by `.RES` are not listed.

## Source layout

The assembler accepts any spacing. The sources in this repository use
spaces only, in columns: the label in column 0, the condition in column 8,
the mnemonic in column 16, the operands in column 24, and the comment in
column 40. A label of 8 or more characters stands on a line of its own.

`nicefmt.py FILE...` reports the first line of each file that is not in this
layout and exits with status 1. `nicefmt.py --write FILE...` rewrites the
files, keeping every word and comment. A string that holds a `;` is kept
whole.

## Disassembler

    ./nicedis.py [--symbols FILE] [--start ADDR] [--end ADDR] input.bin

`nicedis.py` writes the program of a `.bin` file to stdout in the syntax
of [ISA.md §10](../doc/ISA.md#10-assembler-syntax) and the layout above.
`niceasm` assembles the output back to the same words. `--start` and
`--end` list only the words from `ADDR` up to, but not including, the end
address. An address is decimal, or hex with `0x`; `010` is 10. `--start`
must be below `--end`. A range with no words in it prints nothing.

It reads the `.bin` file as `niceemu` does: 1 to 8 hex digits, blank lines
allowed, and the lines in any order. A bad line, an address given twice,
or a file with no words is an error, printed as `file:line: error:
message`. The exit status is 0 on success, 1 after an error, and 2 for a
bad command line.

The rules of the output:

- An instruction takes its constant words with it. The output shows them
  as operands, in hex: `MOVE R1, 0x1000`.
- Mnemonics are the ones of ISA.md, with the alias for a SHIFT
  instruction where one exists (`SHL`, `ROL`, `BPL`, `SHR`, `ROR`, `BPR`).
  "Always" is no condition, and "never" is `?!1`. The conditions of SR
  bits 30 and 31 are `?F0` and `?F1`. Registers are `R0` to
  `R15`, never `SP` or `PC`, which are names that programs define.
- A quick instruction (ISA.md §5.4) is written as the instruction that it
  stands for, since `niceasm` makes it a quick one again: `CMP R1, 5` as
  `SUB[M] R0, R1, 0x5`. An instruction of two words that has a quick form
  gets an `[L]`, unless its constant is shown as a label of the output,
  which keeps it long too: `MOVE[L] R1, 0x5`.
- The one-word `JMP`, `JMPR`, and `CALL` (ISA.md §5.3) are written with
  their target, the address after them plus the distance, so that the
  target can be a label. The other pseudo-instructions are not written,
  since their words are those of the instructions written by hand
  (ISA.md §10.1): a jump of two words is `MOVE R15, label`, and
  `ADD R15, R15, c` stays an `ADD`.
- Words that no instruction of the syntax gives are `.DAT`, with what they
  would do as a comment. These are the quick instructions that `niceasm`
  writes as another word, with the destination R15 or with Ry = R0, the reserved control words (ISA.md
  §5.3), and `MOVE`, `DBL`, `DEC`, `NOT`, and `ONE` with an unused field
  that is not R0 (§4.4), constant words included:
  `.DAT 0x00004130, 0x00000005 ; MOVE R1, R2 (s1: 0x5)`.
- An instruction whose constant words fall in a gap, after the end of the
  file or of the range, or past address `0xFFFFFFFF` is cut off. Its words
  up to there are a `.DAT`, with `?` for the missing constants in the
  comment. A gap is a `.ORG` line.
- The words are read one instruction after the other. Data is shown as
  instructions, or as `.DAT`, since nothing tells it from code.

With `--symbols FILE`, the labels of `niceasm --symbols` or
`nicebuild.py --symbols`, read as `niceemu` reads them: a line is 1 to 8
hex digits and a name, with spaces or tabs between, and blank lines are
skipped:

- Each label is shown at its address. A label of 8 or more characters
  stands on a line of its own, and so does each label but the last at one
  address.
- An instruction never spans a label, since each label starts a
  statement. If it would, its words before the label are a `.DAT`, and the
  next line starts at the label. So the code after a string comes out
  right when it has a label.
- A constant of 16 or more that is the address of a label is shown as the
  label, with the value in the comment: `MOVE R15, loop ; loop =
  0x00000123`. Smaller constants, such as
  the 2 of a call, stay numbers, and so does the count of a SHIFT
  instruction. In a quick instruction the constant stays a number, with
  the label in the comment, as a label would make it a long one. The target of a one-word jump or call is always an
  address, so it is shown as its label wherever it lies, also below 16. Of several labels at one
  address, the first one in the file that `niceasm` accepts is shown.
- A name that `niceasm` does not accept as a label, such as the `::` or `$`
  names of Rust and Zig functions that `nicebuild.py` writes, a mnemonic,
  a register name, or a name that occurs twice, is shown only in
  comments. At its address, if a word is there, it is a comment line of
  its own. A constant that is its address stays a number, with the name
  in the comment.
- A label that the output uses but does not define, because no word is at
  its address or it is outside the range, is defined with `.EQU` at the
  top.

Other tools import `nicedis.disassemble(addr, read, symbols)`. It
disassembles the instruction at `addr`, where `read(a)` returns the word
at `a` or `None`, and returns the text and the number of words it used.
`symbols` maps addresses to names, which are shown as above but without
the comment, and may be any names, since nothing reassembles the text.
There a quick instruction looks like the long one, without an `[L]` on
either: the number of words tells them apart.

## Editor support

`nice.vim` is a Vim syntax file for `.nasm` files. Copy it to
`~/.vim/syntax/nice.vim` and add `autocmd BufRead,BufNewFile *.nasm set
filetype=nice` to `~/.vimrc`, because Vim takes `*.nasm` for another
assembler.

## Details beyond ISA.md

The syntax is the one of [ISA.md §10](../doc/ISA.md#10-assembler-syntax).
This section lists what the assembler does beyond it.

**Syntax.**

- Operands are separated by commas, or on a line without a comma between
  its operands by whitespace (ISA.md §10.1). With commas, an operand may
  hold spaces, as in `end - data`; two of its words with no `+`, `-`, or
  `*` between them are an error, which says that a line with commas
  separates its operands with commas only. An instruction or directive
  that takes one operand takes all of its words, as in `JMP end + 2`, or
  if they are not one expression, reports the count of them. A comma
  anywhere else, such as after the mnemonic or two in a row, is an error.
- `;` starts a comment anywhere outside a string. `*` starts one only at
  the start of a word, so `R2 *note` is `R2` and a comment, but `R2*note`
  is a product, and an error, as a register is not a number. A `*`
  comment after a constant, as in `4 * x`, gives a warning, since a
  product has no space before its `*`: `4*x`. A sum or difference may
  have spaces on both sides of its sign.
- A line with one word that is not a mnemonic or a directive is a label,
  even when it is indented. When it is indented and has no `:`, as a
  misspelled `HALT` alone on a line would be, the assembler prints
  `file:line: warning: message` and assembles the program.
- A label or `.EQU` name cannot be a mnemonic or look like a register (`R`
  followed by digits, so `R16` is rejected too).
- `RTI`, `INT`, and `WAIT` are errors, as NICE has no interrupts (ISA.md
  §7). They stay reserved words, which cannot be a label or an `.EQU`
  name, so an old program with a `WAIT` alone on a line does not
  assemble it as a label.
- `?E`, `?I`, and `?M`, the old names of `?F0` and `?F1`, and their `!`
  forms, are accepted, so old source assembles.
- An anonymous label is `:` alone as the label. `::` and `:-` are not
  labels, and `:` cannot be an `.EQU` name. A reference with more signs
  than there are anonymous labels above or below it is an error, which
  says how many there are. An anonymous label reference in an `.EQU`
  value is an error, since the values are checked before any label is
  known. A reference followed by a term, as in `:++2`, is an error too:
  its signs are all part of it, so the offset goes first, `2+:++`.
- The operands of a pseudo-instruction are checked as those of the
  instruction it assembles as: the target of `CALL` or `JMP` as the
  source of a `MOVE`, so `CALL R2--` is an error, and the operand of `POP`
  or `CLR` as a destination. A modifier on a pseudo-instruction is an
  error too, so `CMP[C]` is not a compare with borrow. The target of
  `JMPR` is an address expression, since the assembler subtracts the
  address after the jump, so `JMPR R3` and `JMPR @x` are errors.
- `JMP`, `JMPR`, and `CALL` with an address are always one word, with the
  distance from the next instruction in bits 20..0 (ISA.md §5.3). A
  target more than 1048576 words back, or more than 1048575 forward, is an
  error. The size of a statement depends on no label's value, so
  the assembler never falls back to a longer form: a far target is
  written `MOVE R15, label`, or for a call `ADD @--R13, 2, R15` and
  `MOVE R15, label`.
- The quick form is chosen by the value of the constant, which is known
  before any label, also where an `.EQU` name is defined further down. A
  constant with a label in it, also by an `.EQU` name, as in `end-data`,
  takes the long form, whatever its value is.
- `[L]` is accepted on any ALU or SHIFT instruction, with `[M]` and `[C]`
  in the same bracket, such as `SUB[ML]`. A pseudo-instruction takes no
  modifier, so the long form of `CMP R1, 5` is `SUB[ML] R0, R1, 5`.
- An `.EQU` value is a number, an expression, a register, or a complete
  operand such as `@R2`, `R3++`, or `5[R4]`. The name is replaced by its value
  when it is a whole operand, the part after `@`, the register in `--Rx`,
  `Rx++`, `Rx--`, or `c[Rx]`, or a term in an expression. In an expression
  the value must be a number or an expression. Each value is checked where it
  is defined, also when the name is never used, and an error in it is
  reported there and not where the name is used.
- Numbers are digits only: no `_` separators.
- Strings have no escape sequences. The source is read byte by byte, as
  Latin-1, so each byte of a string is one character: a UTF-8 `é` gives two.

**Directives.**

- `.ORG`, `.BLK`, `.RES`, and `.ALIGN` arguments must not refer to labels
  defined later, nor to an anonymous label below with `:+`.
- A `.BLK` or `.RES` count must not be negative, and an `.ALIGN` count must
  be 1 or more. The block or the padding must end at or before address
  `0xFFFFFFFF`. Other statements wrap from `0xFFFFFFFF` to 0.
- Writing two words to the same address is an error. So is any overlap of
  a `.BLK`, `.RES`, or `.ALIGN` with another of them or a word, `.RES`
  against `.RES` included. Blocks that only touch are fine.
- `.ALIGN` takes no condition, and a label on its line names the address
  after the padding. The disassembler shows each word of padding as
  `MOVE R0, R0`.
- `.BLK n` writes n lines of output, with no upper limit: `.BLK 0xFFFFFFFF`
  writes about 38 GB. Use `.RES` for a large reservation, which writes
  nothing.
- `.ASCII_B ''` emits nothing, and `.ASCII_L ''` emits one 0 word.

**Edge cases.**

- The output is sorted by address, not by source order. With a wrap, the
  words at 0 come before those at `0xFFFFFFFE` (`test/wrap.nasm`).
- Whitespace is what Python's `str.isspace()` says, so a form feed and
  the Latin-1 character `0xA0` separate words too.
- Warnings print before errors. A run that fails leaves an existing output
  file as it was. `-o -` writes a file named `-`, not stdout.
- A UTF-8 byte order mark at the start of the file is ignored.

## Tests

    make test

This assembles every program in `test/` and compares the result with
the expected `.bin` file. It then runs `test/errors.py`, which assembles a
list of short faulty programs and checks the error message, the exit
status, and that no output file is written. It also checks short good
programs, the format of several errors, and the command line. Then it
runs the tests of `nicefmt` and `nicedis`, and checks the layout of every
`.nasm` file.

| File | What it checks |
|---|---|
| `count`, `replicate`, `print` | The 2004 example programs by B. Ulmann ([examples.zip](http://www.vaxman.de/projects/nice/examples.zip)). The `.bin` files are the original `NICE.pm` output and match byte for byte, with `--long`. |
| `encoding` | Every addressing mode in every field, opcode, alias, condition, control instruction, pseudo-instruction, and directive; three constant words; number spellings and expressions; anonymous labels; register spellings; and `.EQU` chains and operands. The expected output was checked by hand against ISA.md, including the worked example in §11. The comments of the later lines give the derivation. It is assembled with `--long`. |
| `quick` | The quick instructions: each command, the ends of each constant, the registers, the conditions, every reason to stay long, and `[L]`. The comments give the words, derived by hand. |
| `wrap` | Address wrap from `0xFFFFFFFF` to 0, also inside an instruction, with `--long`. |
| `crlf` | CRLF line endings and a program with no `.ORG`. |
| `dis.py` | `nicedis`: every `.bin` file of the repository disassembled and reassembled to the same words, without symbols and with them where its `.nasm` file or `.sym` file gives them, and each listing in the layout; the hand-checked listings `count.lst` and `disedge.lst`; `disassemble()`; `--start` and `--end`; and the errors. `disedge.bin` and `disedge.sym` hold the cases no assembled program has: the `.DAT` words, cut-off instructions, a gap, a label inside an instruction, and the names that are not labels. |
| `errors.py` | One case per error message, including every bug fixed after [the review](../doc/review/assembler-review.md); generated programs such as `.EQU` chains of 1200 names; an empty file and one with no final newline; the exact output for two errors, and for warnings; and the command line: `-o`, a missing file, a directory in place of a file, and bad arguments. |

The scripts are fully type-annotated. `make typecheck` checks them with
`mypy --strict` (install mypy first).
