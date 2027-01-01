# Release notes

The releases of nice_cpu, newest first: the versions from `V1.0` on, and
the release candidates `RC01` to `RC06` before them. Each section lists the
changes since the one before that a user of the tools or the cores can see.
[doc/HISTORY.md](doc/HISTORY.md) has the full story.

The board repository [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65)
pins one of these. From `V1.0` on, its tag that moves the submodule, if
the tag meets timing on the MEGA65, has the same name, and its releases
that leave the submodule alone add a third number: `V1.2.1` pins `V1.2`
([release/RELEASE.md](release/RELEASE.md#version-names)). Its tags that
pin each are:

| nice_cpu | NiceMonMEGA65 |
|---|---|
| `V4.2` | none yet |
| `V4.1` | `V4.1` |
| `V4.0` | `V4.0`, `V4.0.1`, `V4.0.2` |
| `V3.5` | `V3.5` |
| `V3.4` | `V3.4` |
| `V3.3` | `V3.3`, `V3.3.1` |
| `V3.2` | `V3.2` |
| `V3.1` | `V3.1` |
| `V3.0` | `V3.0` |
| `V2.6` | `V2.6` |
| `V2.5` | `V2.5`, `V2.5.1` |
| `V2.4` | `V2.4`, `V2.4.1` |
| `V2.3` | `V2.3`, `V2.3.1`, `V2.3.2` |
| `V2.2` | `V2.2`, `V2.2.1` |
| `V2.1` | `V2.1` |
| `V2.0` | `V2.0`, `V2.0.1` |
| `V1.9` | `V1.9`, `V1.9.1` |
| `V1.8` | none |
| `V1.7` | `V1.7`, `V1.7.1`, `V1.7.2` |
| `V1.6` | `V1.6` |
| `V1.5` | `V1.5` |
| `V1.4` | `V1.4` |
| `V1.3` | `V1.3` |
| `V1.2` | `V1.2`, `V1.2.1` |
| `V1.1` | `V1.1` |
| `V1.0` | `V1.0` |
| `RC06` | `RC06` |
| `RC05` | `RC05` |
| `RC04` | `RC04` |
| `RC03` | none |
| `RC02` | `RC02` |
| `RC01` | none |

The board's `RC02` pins `4cd869e`, a commit before nice_cpu's `RC02`.
The others pin the tagged commit.

## V4.2 (2027-01-01)

The emulator makes about twice the steps a second, enough to run a
program in its window at the rate of a board, and the window says when
a host does not keep the rate of `--speed` (#263). Translated code with
`--byte-windows --no-bounds-checks` is smaller and faster (#264). For
games, each row of the high-resolution mode may have 16 colors of its
own (#266), a sprite may have any width and height up to 127 (#267), and
a program reads two joysticks (#268). The ISA, the cores, the assembler,
and the debug link, version `0x10`, are unchanged, and so are the
emulator's report and its trace. NiceMonMEGA65 does not have the new
devices yet.
The FPU leaves 0.969 ns on its own paths on 2027-01-01, as in `V4.1`,
where its budget is 1.0 ns, a miss by less than one run varies, and
still meets 100 MHz.

**Upgrade notes.**

- **Bit 10 of the screen's mode word is kept in every mode** (#266), with
  bits 8 and 9 or without, as `0x403`, where a write of such a word
  wrote 0 before.
- **Bits 27..14 of a sprite's control word are kept** (#267), and give
  it a width and a height, where they read 0 before. A program that
  wrote other bits there writes 0 instead.
- **`0xFFFC0010`–`0xFFFC0012` are read-only devices in niceemu** (#268),
  where they were ordinary memory. They were reserved for input. With
  `--no-keys` they are memory still.
- **`0xFFFD3000`–`0xFFFD31FF` keep bits 3..0 alone in niceemu** (#266),
  where they were ordinary memory, reserved for video.
- **A run with `--window` and `--speed` may print a line on stderr** at
  its end, after the report: `niceemu: the run kept P % of --speed`
  (#263). A script that takes any text on stderr for an error meets it
  on a host that is too slow for the speed, or busy.

**Specification and documents**

- ISA.md is unchanged.
- DEVICES.md §1.6 says that a host too slow for `--speed N` runs what
  it can, and that the window's title says how much of N that is.
- DEVICES.md §12.3 says that `--speed` runs the cycles that a write to
  a full FIFO waits with `--step-time` as it runs steps.
- DEVICES.md §1.13 has the palettes of the rows (#266). Bit 10 of the
  mode word turns them on, and a table of 512 words at `0xFFFD3000`
  gives each row one of 16 palettes of 16 colors, among the 256 of the
  bitmap mode.
- DEVICES.md §13 has the width and the height of a sprite (#267), bits
  20..14 and 27..21 of its control word, 1 to 127 columns and rows of
  the grid. The widths on a row may sum to 2048 columns.
- DEVICES.md §14 has the joysticks (#268): a word each at `0xFFFC0010`
  and `0xFFFC0011`, with a bit for up, down, left, right, and fire, and
  their signature `0x4A4F5953` at `0xFFFC0012`. DEBUG.md §3 lets a host
  hold them as it holds keys.
- DEVICES.md §8 follows NiceMonMEGA65 to its `V4.1` (#262): the MEGA65
  has the high-resolution mode, no register hides the ROM from a
  program, and the ROM has 64K words there.

**Emulator (`niceemu`)**

- niceemu is about twice as fast (#263). On one host, an i9-10850K, it
  makes 78 million steps a second of `hires` of
  [nice_car](https://github.com/MJoergen/nice_car), 300 frames with no
  wait, where 35 million, and 78 million of CoreMark and of Dhrystone,
  where 36 million. With `--step-rate 57142857`, the rate of that code
  on a board, it makes 73 million of `hires`, where 32 million, as a
  step no longer divides to count its microseconds at a rate above
  1000000. Over the debug link with a file of `--input`, it makes
  72 million, where 28 million, while no breakpoint or watchpoint is
  set, and the window with `--link` runs its steps the same way.
- So `--window --step-rate 57142857 --speed 57142857` runs `hires` in
  real time on that host: its 300 frames take 5.2 s, the 5.0 s of a
  board and the start of the window, where they took 9.1 s (#263).
- With `--speed`, the window's title says when the host does not keep
  the speed: once a second it becomes `niceemu: P % of --speed`, with
  the percent of the speed that the run kept in that second, if the run
  fell more than 100 ms behind in it. It stays so while the run keeps
  less than 99 % of the speed, and is `niceemu` again after that. At
  the end of a run that fell behind so, and made less than 99 % of the
  steps of its time, niceemu prints `niceemu: the run kept P % of
  --speed` on stderr (#263). A run whose writes wait in the host's time
  at a full FIFO of the sound or of its sample player is not behind for
  that.
- With `--step-time`, `--speed` runs the cycles that a write to a full
  FIFO of the sound or of its sample player waits at its rate, as it
  runs steps. They took no host time, so a program that writes samples
  faster than they play ran ahead of its microseconds, and of its sound,
  at `--step-rate N --speed N`.
- The window, `--snap`, `--frames`, and `--color` draw the palettes of
  the rows (#266) and the sprites with a width or a height (#267).
- `--sprites`, with `--step-time`, prints the most columns that the
  sprites with a width had on a row, and where, so that a test finds a
  frame that a board would not show (#267).
- With `--window`, the first two game controllers that SDL knows are the
  joysticks: the d-pad or the left stick, and the south button (#268).
  The file of `--keys` holds them by the names `JOY1_UP` to `JOY1_FIRE`
  and `JOY2_UP` to `JOY2_FIRE`, and a host on the debug link by a write.
- The report, the trace, the counters, and the steps of every run are
  as they were.

**Runtime (`runtime/`)**

- `nice_row_palettes_copy` copies the palettes of the rows (#266), and
  `nice_joys_present` and `nice_joy` read the joysticks (#268), for
  assembly, C, Zig, and Rust.
- New constants name the mode with the palettes of the rows, the width
  and the height of a sprite, which `nice_sprite_show` takes with its
  bitmap, and the joysticks.
- `runtime/devices.nasm` gives an assembly program the names of `nice.h`
  for the modes, the palettes, the sprites, the keys, and the joysticks.

**FPGA cores (`hdl/`)**

- `make timing` and `make timing-spread` build the core without a map
  register, as NiceMonMEGA65 has built it since its `V4.0`, and `MAP=1`
  puts `0xFFFFFF9D` back (#265). On the MEGA65 all 7 variants meet the
  budget in both flows. The cores are unchanged.

**Translator (`nicewasm`)**

- With `--byte-windows --no-bounds-checks`, a constant that an `i32.add`
  adds to the address of an access folds into its operand (#264). So
  `p[-9]` takes one instruction, as `p[9]` does, and `table[i]` of a
  global array has no `ADD`. With `--trust-alignment` too, `bench.c`
  takes 9% fewer instructions and 7.6% fewer cycles, by
  `pipecycles.py`, and 3% fewer words, `ray.c` 14% fewer instructions,
  and [nice_chess](https://github.com/MJoergen/nice_chess) 4.8% fewer.
  The code of the other options is the same as before.

## V4.1 (2026-12-30)

The screen has a third mode of pixels, the high-resolution mode of
640×512 pixels with 16 colors (#259), beside the chunky mode and the
bitmap mode. The ISA, the cores, the assembler, the translator, and the
debug link, version `0x10`, are unchanged.
The FPU leaves 0.969 ns on its own paths on 2026-12-30, as in `V4.0`,
where its budget is 1.0 ns, a miss by less than one run varies, and
still meets 100 MHz.

**Upgrade notes.**

- **A write of 3 to the screen's mode word keeps 3** (#259), and so do
  `0x103`, `0x203`, and `0x303`, where they wrote 0 before. A program
  that wrote one of them to get the text writes 0 instead.

**Specification and documents**

- ISA.md is unchanged.
- DEVICES.md §1.13 is new: mode 3 of the mode word at `0xFFFFFF87`,
  640×512 pixels of 4 bits, 8 to a word, the leftmost in bits 3..0, in
  the 40960 words from `0xFFFF0000` to `0xFFFF9FFF`, in the first 16
  colors of the palette at `0xFFFD2000` (#259). A pixel is one pixel of
  a sprite, and a sprite behind the foreground shows only where the
  pixel is 0. With `-2004` the mode is 640×400 pixels, from `0x400` to
  `0x80FF`.
- A program that shows the mode has 24320 words of stack above its
  picture, from `0xFFFFA000` to `0xFFFFFEFF`, and nothing detects a
  stack that grows into it (DEVICES.md §1.13).
- decisions.md has what #259 decided against, and why #258, a stand-in
  monitor with the file entries of NiceMonMEGA65, is not done.

**Emulator (`niceemu`)**

- The version is 4.1.0.
- The window, `--snap`, and `--frames` show the high-resolution mode,
  and `--screen` and `--color` print its size and its pixels, up to 640
  columns on 256 lines (#259).

**Runtime (`runtime/`)**

- `nice_hires_copy` copies a frame of 40960 words to the screen, and
  `nice_palette_hires` loads 16 colors for the mode: the 15 that the
  runtime names, in their order, and orange. Both are in `lib.nasm`, in
  the C library, and in `nice.zig` and `nice.rs`, with the constants of
  the mode, such as `NICE_MODE_HIRES` (#259).

## V4.0 (2026-12-17)

A program under a monitor is assembled at `0x40000`, where it was at
`0x8000` (#257). That is the RAM's first word on a system whose RAM
repeats through the address space, with up to 256K words, so the
monitor's ROM at 0 may have any size up to that, and the program has all
of the RAM, the words under the ROM too. The ISA, what the devices do,
the cores, the emulator's code, and the debug link, version `0x10`, are
unchanged.
The FPU leaves 0.969 ns on its own paths on 2026-12-17, as in `V3.5`,
where its budget is 1.0 ns, a miss by less than one run varies, and
still meets 100 MHz.

**Upgrade notes.**

- **Every program built for a monitor is built again** (#257), with the
  start-up files of `V4.0`, or with `nicebuild.py --monitor` of
  `V4.0`. A `.bin` file of `V3.5` or before for a monitor starts at
  `0x8000`, and a monitor of `V4.0` calls `0x40000`, so neither runs
  with the other. A program at 0, and the routines of
  `nicebuild.py --entries ADDR`, are as they were.
- **A program under a monitor may use the words from `0x40000`** up to
  the SP that the monitor calls it with, where on a system whose RAM
  repeats, the SP is an alias of the RAM word `0x40000` plus its low N
  bits: with 64K words, an SP of `0xFFFFEFxx` reaches `0x4EFxx`. It may
  use nothing below `0x40000`.
- **A monitor** calls the program with `CALL 0x40000`, still one word,
  as `CALL` reaches 2²⁰ words, and a program that ends below
  `0x100000` still calls the monitor's entries at 0 in one word. The
  program keeps its size, as no statement's length depends on its
  address.
- **The demo** is at `0x40000`, its variables at `0x42000`, and F11
  tests the RAM from `0x43000` to `0x44FFF`, where they were at
  `0x8000`, `0xA000`, and `0xB000` to `0xCFFF`. On a board whose RAM
  repeats, these are the RAM words from 0 to `0x4FFF`, under a ROM of
  any size.

**Specification and documents**

- ISA.md is unchanged.
- runtime/ABI.md, "Programs under a monitor", has the program at
  `0x40000`, the ROM at 0 with the size that the system gives it, why
  `0x40000`, and the SP's alias.
- DEVICES.md §8, **ROM**, says that a program under a monitor at
  `0x40000` has the RAM under the ROM too.
- DEVICES.md names `0xFFFFFF53` `NOISE`, the raw sample of a system's
  source of noise (#255). It reads 0 in the emulator and in `tb_core`,
  as before. §8 and §15 say what NiceMonMEGA65 has from its `V3.4`: the
  generator of §15, fed by its events and the FPGA's XADC, and the
  measurement of that source's min-entropy.
- DEVICES.md §8 says what NiceMonMEGA65 has from its `V3.4` (#256):
  the SD card's block, its monitor's use of "no broadcasts" and of the
  queue in chunks, the host's keys, the attributes of the text, the bits
  12..8 of a sprite, and a ROM that does not repeat with the RAM. It
  has bit 13 of a sprite and the quick instructions from its `V3.5`.
- doc/TOOLCHAIN.md, the READMEs of the runtime, the emulator, the
  translator, and the demo, and CLAUDE.md have the new address.

**Emulator (`niceemu`)**

- The version is 4.0.0.
- Unchanged but for a comment: `0x40000` is ordinary memory, so a
  monitor's image and a program's still join with `cat`.

**Runtime (`runtime/`)**

- `start_mon.nasm`, `start_wasm_mon.nasm`, and `start_wasm_trap_mon.nasm`
  are at `0x40000` (#257), and the stand-ins `test/monitor.nasm` and
  `test/monitor_console.nasm` call it there.

**Translator (`nicewasm`, `nicebuild.py`)**

- `nicebuild.py --monitor` builds a `.bin` file that starts at
  `0x40000` (#257).

## V3.5 (2026-12-15)

An instruction with a small constant takes one word (#252): `MOVE R1, 5`,
`ADD R2, R3, -1`, `CMP R1, 10`, `SHL R1, R2, 4`, and accesses such as
`MOVE R1, @3[R13]` are quick instructions, eleven commands of the control
class with the constant in the instruction word. The assembler writes
them by itself, so a translated program has 14% to 19% fewer words from
the same source. The speed of the pipelined core stays as it was, and the
multi-cycle core runs translated code in 10% to 12% fewer cycles. A
sprite may have 8 bits a pixel, 255 colors of the palette of the bitmap
mode (#248).

**Upgrade notes.**

- **The assembler writes a quick instruction wherever one fits** (#252),
  so most labels move down, and a program that counts on the size of an
  instruction with a constant must change: a table of `MOVE` and `JMP`
  pairs, code that skips a number of words, or code that reads or
  patches a constant word. `[L]` on the instruction, as in
  `MOVE[L] R1, 5`, keeps its two words, and `niceasm --long` those of
  the whole file. An instruction whose constant has a label in it, or an
  `.EQU` name made from a label, and one with the destination R15 stay
  as they were, so `ADD @--SP, 2, PC` before `MOVE PC, x` still pushes
  the right address.
- **Old and new binaries.** A `.bin` file of `V3.0` to `V3.4` runs
  unchanged, unless it runs one of the control commands 8 to 13 and 16
  to 20, which were reserved and halted the processor. A `.bin` file of
  `V3.5` halts on an emulator or a core of `V3.4` at the first quick
  instruction that it runs, with "reserved control instruction". So a
  board needs the core of `V3.5` for it, and for one without it,
  `niceasm --long` writes a `.bin` file that runs on both, and so does
  `nicebuild.py --long` from a C, Zig, or Rust source.
- **nicedis** prints a quick instruction as the instruction it stands
  for, and a long one that has a quick form with `[L]`, so that its
  output assembles to the same words. The output for an older `.bin`
  file therefore has many `[L]`.
- **Bit 13 of a sprite's control word** is kept, and gives the sprite 8
  bits a pixel (#248). It read 0 until `V3.4`, so a program that writes
  0 there sees no change. `nice_sprite_show` passes it on with its
  bitmap number.
- **The ports of the cores are unchanged**, and so are the FPU, the
  sound, the devices but for that bit, and the debug link, which stays version `0x10`.
  The estimate of the benchmark's cycles on the pipelined core is
  2310030, where it was 2315058.
- **Timing**, out of context on the MEGA65 on 2026-12-14, over the seven
  counts of breakpoints and watchpoints of `make timing-spread`. The
  pipelined core's medians in the default flow are 0.108 ns for the
  clock, 2.425 ns for the inputs, and 2.876 ns for the outputs, and in
  the timing flow 0.213, 2.184, and 2.960 ns, which differ from those of
  `V3.4` by less than one run varies. The budget is met in five of the
  seven, in either flow, where six and seven met it in `V3.4`, and every
  variant met the clock. Two variants miss the clock of 10 ns in the
  default flow, by 0.041 and 0.038 ns, and every variant meets it in the
  timing flow. The variant of the boards, 4 of each, meets the budget in
  both, with 0.354 and 0.290 ns on the clock. The FPU leaves 0.969 ns
  on its own paths on 2026-12-15, as in `V3.4`, where its budget is
  1.0 ns, a miss by less than one run varies, and still meets 100 MHz.
- Zig stays 0.17.0.

**Specification and documents**

- ISA.md §5.4 is new: the quick instructions, with their commands, their
  fields, and the rule that each runs as the instruction it stands for.
  §2.1, §3, §4, §5.3, §6, and §8 name them, §10.1 has the rule by which
  the assembler writes one, and `[L]`, and Appendix B the departure from
  the sources.
- MICROARCH.md §4 says how DECODE turns a quick instruction into the
  micro-operations of its long form, and §5.6 has the new shares of the
  benchmark.
- doc/review/decisions.md has what #252 decided against: a short constant
  in an operand field, more quick instructions, and one chosen by the
  value of a label.
- DEVICES.md §13 has bit 13 of a sprite's control word, 8 bits a pixel
  (#248). The image is 32×32 bytes in bitmaps 2k and 2k + 1, with the
  leftmost pixel of a word in bits 7..0, as in the bitmap mode. A pixel
  has the color of its value in the palette at `0xFFFD2000`, in every
  mode of the screen, and 0 is transparent. The sprite mirrors,
  magnifies, and goes behind the foreground as one of 4 bits does. A
  program finds the bit by writing a control word and reading it back.
  §8 says that a board may have the sprites without it.
- decisions.md has what #248 decided against, and why #247, collision
  detection of the sprites, and #253, `make test` without git, are not
  done.
- HISTORY.md has the sizes and the cycles before and after.
- The slides have "Quick instructions", and their listings and outputs
  are those of the tools now, and so is README.md's worked example.

**Assembler (`niceasm`, `nicedis`)**

- It writes the quick instructions, with the modifier `[L]` and the
  option `--long` to keep the long form (#252). `SUB Rx, Ry, c` without a
  modifier becomes the quick `ADD` of −c.
- nicedis decodes them.

**Emulator (`niceemu`)**

- The version is 3.5.0.
- It runs the quick instructions, with the probe `quick` (#252). A step
  takes some 11% longer than in `V3.4` on a loop in the long forms, and a
  C program that each release builds some 4% longer, for the test of the
  instruction word that finds a quick instruction. These are the least of
  8 to 10 runs each on one host, beside other work.
- A sprite's control word keeps bit 13, and the window, `--snap`, and
  `--frames` draw such a sprite with 8 bits a pixel (#248).

**Debugger (`nicedbg`)**

- `d` and the line after a step show the quick instructions.

**Runtime (`runtime/`)**

- The float library is 298 words, where it was 487, and `printf` with
  `%d` alone 4989, where it was 6100. The sources are unchanged. `make
  test` runs the programs of the runtime in their long and their quick
  form.
- `nice.h`, `nice.zig`, and `nice.rs` name the bit of a sprite of 8 bits
  a pixel, `NICE_SPRITE_8BIT`, `sprite_8bit`, and `SPRITE_8BIT` (#248).
  Two calls of `nice_sprite_bitmap` copy its image.

**Translator (`nicewasm`, `nicebuild.py`)**

- The output is unchanged, and the assembler makes it smaller: the module
  of `bench.c` is 7881 words, where it was 9690.
- `nicebuild.py --long` builds a program without the quick instructions,
  for a system from before `V3.5`.

**Benchmarks (`bench/`)**

- `hazards.py`, `pipecycles.py`, `cycprof.py`, and `words.py` know the
  quick instructions, and bench/README.md has every figure anew.

**FPGA cores (`hdl/`)**

- Both cores run the quick instructions (#252): `nice_pkg.vhd` has their
  long form as functions, which the formal checks compare with ISA.md
  §5.4 written out again. The random programs have them too.
- `make timing` takes `UNIT=random`, `eth_regs`, and `sd_regs`, the word
  of random numbers, the port for Ethernet frames, and the SD card
  controller, and hdl/README.md has their resources and slacks (#254).

## V3.4 (2026-12-13)

`nicebuild.py --entries ADDR` builds C, Zig, or Rust functions into
routines that a program which is already running loads beside itself
and calls (#246), as the BASIC of NiceMonMEGA65 calls machine code
with `USR`. A sprite may be mirrored, magnified, and drawn behind the
foreground of the screen (#232). Bit 9 of the screen's mode word
turns on an underline and a blink for each character of the text
(#245). A word at `0xFFFFFF52`, `RANDOM`, gives 32 bits that cannot
be predicted, from Trivium on the cores and from the host in the
emulator (#249). The queue of Ethernet frames holds chunks of 8 words
where it held 4 frames, so it holds 5 frames of the longest and 128
of the shortest, and bit 3 of `ETH_CSR` keeps out the broadcasts
(#250). On Linux, the tools on a UART set its low latency mode, so a
round trip takes about 4 ms where 17 on an FTDI chip (#243). The SD
card's buffer is also a block of 128 words at `0xFFFB0000`, which
`SD_BUFFER` names, so a host reads or writes a sector in 4 requests of
the debug link, where 35 (#244). A host on the debug link holds keys
down, so that a script can play a game (#240), and `niceemu --link`
takes `--input FILE`, so that a program that polls the console runs on
under it (#251). `niceemu --frames DIR` replaces the frames of an
earlier run in DIR (#242). The debug link stays version `0x10`.

**Upgrade notes.**

- **Words that get a meaning.** A program that used one of them as
  memory, or counted on its 0, sees a change. A write to
  `0xFFFB0000`–`0xFFFB007F` writes the SD card's buffer (#244), and a
  fetch from there reads 0 in the emulator. `SD_BUFFER`, `0xFFFFFFA7`,
  reads the block's address, and `RANDOM`, `0xFFFFFF52`, a random
  word (#249), where both read 0. The mode word keeps bit 9, so a
  write of `0x200` turns on the attributes of the text (#245), and a
  sprite's control word keeps bits 12..8 (#232). On a system without
  them, the two words and the bits still read 0.
- **The blank of the screen is `0x000FFE20`**, where `0x000FFF20`
  (#245), so a program that compares a cell with the blank of `V3.3`
  finds none after `nice_screen_clear`.
- **`nice_sprite_show` does not mask its bitmap number** to 7 bits
  (#232), so a number above 127 sets bits of the control word.
- **`niceemu --frames DIR` removes the frames in DIR** (#242). A run
  that must keep the frames of another names another DIR.
- **A host's write to the keys holds them** (#240), where it was
  ignored, and `--input FILE` with `--link` is no error (#251).
- **A station of `eth_regs.vhd`** writes the destination into words 0
  and 1 of every frame before its `rx_done_i`, and starts no frame in
  the cycle of another's `rx_done_i` (#250). `ETH_DROPPED` counts at
  `rx_done_i`, where at `rx_start_i`. The ports are unchanged.
- **`sd_regs.vhd` has two new inputs and a generic** (#244), whose
  defaults leave the unit without the block, so a system that does
  not name them builds it with `SD_BUFFER` at 0.
- **The cores, the FPU, and the sound are unchanged**, and so are
  their ports. The estimate of the benchmark's cycles on the pipelined
  core is 2315058, as in `V3.3`.
- **Timing**, out of context on the MEGA65 in the default flow, on
  2026-12-13, is that of `V3.3`, as the sources are. The pipelined core
  meets its budget. The FPU leaves 0.969 ns on its own paths, where its
  budget is 1.0 ns, a miss by less than one run varies, and still meets
  100 MHz.
- Zig stays 0.17.0.

**Specification and documents**

- ISA.md is unchanged.
- DEVICES.md §13 has five bits of a sprite's control word (#232):
  mirror x and y in bits 8 and 9, magnify x and y in bits 10 and 11,
  and behind in bit 12. A control word keeps bits 31, 12..8, and 6..0.
  A magnified sprite covers 64 columns or rows of the grid. A sprite
  behind is in front of the screen's backdrop and behind its
  foreground: a character's glyph, a chunky pixel of a color that is
  not 0, or a bitmap pixel that is not 0. At each pixel the sprite in
  front decides, so where the foreground hides it, the sprites behind
  it do not show either. A program finds the bits by writing a control
  word and reading it back. §8 says that a board may have the sprites
  without the bits, as NiceMonMEGA65 has (MJoergen/NiceMonMEGA65#205).
- doc/review/decisions.md has what #232 decided against.
- DEVICES.md §1.1 has the attributes of the text (#245). With bit 9
  of the mode word, in the text mode, bit 8 of a screen word, the
  lowest bit of the foreground's blue, underlines the character, in
  rows 28 and 29 of its cell, and bit 20, the lowest bit of the
  background's blue, makes it blink with the cursor, showing only its
  background in the off half. The blue of each color is then its top
  3 bits b, shown as the 4 bits `b<<1 | b>>2`, so that `0xE` and
  `0xF` are both full. §1.4 has the cursor on a blinking cell, §1.10
  the bit, which the word keeps with every mode and with the sprites,
  and §13.2 the underline as foreground that hides a sprite behind. A
  program finds the attributes by writing `0x200` and reading it back.
  §8 says that NiceMonMEGA65 has none yet
  (MJoergen/NiceMonMEGA65#202).
- DEVICES.md §15 has the word of random numbers (#249): `RANDOM` at
  `0xFFFFFF52`, 32 bits that cannot be predicted, never 0, with no
  side effect on a read. A write is ignored, and nothing resets the
  generator, not even a reset of the system. A system without it
  reads 0 there, so a program falls back to the clock. §3 and the
  memory map name the word, and `0xFFFFFF53`–`0xFFFFFF5E` read 0. §8
  says that a board's documents name what feeds its generator, and
  that NiceMonMEGA65 has none yet (MJoergen/NiceMonMEGA65#211).
  DEBUG.md §3 and §6 have
  the link's read of the word and a start.
- doc/review/decisions.md has what #249 decided against: a write that
  mixes into the generator, and a `rand()` that seeds itself.
- DEVICES.md §7 has "no broadcasts", bit 3 of `ETH_CSR` (#250): while
  it is 1, a frame to `FF:FF:FF:FF:FF:FF` does not enter the queue and
  is not counted, also when the queue has no room for it. The station
  still answers the ARP requests for `NET_IP`, a frame that waits
  stays, and a write of `ETH_CSR` sets the bit to its bit 3, so a
  write of 1 clears it. The section says what a program gives up: a
  DHCP NAK and the datagrams to everyone are broadcasts.
- DEVICES.md §7 has the queue in chunks (#250): the same 2048 words,
  as 256 chunks of 8, with the frames one after the other, around the
  end. A frame of N bytes takes (N + 33) / 32 chunks, and enters if
  they are free, else it is dropped and counted. The queue holds 5
  frames of 1514 bytes, 14 of 566, 85 of 66, and 128 of 60, where 4 of
  any length. A program written for 4 frames runs as it did, with
  fewer frames dropped. No register tells the size. The FPGA
  implementation counts the free chunks as a frame begins to arrive,
  so a release meanwhile makes room only for the frames after it.
  §8 says that a board has both with the core of `V3.4`, and that
  NiceMonMEGA65's monitor does not use them yet
  (MJoergen/NiceMonMEGA65#213).
- doc/review/decisions.md has what #250 decided against: a station
  that keeps out the ARP requests for others, the filter in the
  station, more slots, frames packed by the word, and room for the
  longest frame before any frame enters.
- runtime/ABI.md has "Routines for a host" (#246): the table of
  entries, one word for each function, the start of a wasm module at
  the first call after a load, and what `exit`, a trap, and the output
  do there. The start of a module that uses the FPU empties the FPU's
  stack, so a host keeps no value on it across a call. WASM.md,
  translator/README.md, runtime/README.md, and TOOLCHAIN.md follow.
- doc/review/decisions.md has what #246 decided against.
- doc/review/decisions.md has what #243 decided against: the UART's
  old latency put back at close, and an option that leaves it.
- DEVICES.md §5 has the block of the SD card's buffer (#244): its 128
  words at `0xFFFB0000`–`0xFFFB007F`, word n of the block being word
  n mod 8 of chunk n / 8, read and written through either. An access
  to the block neither uses nor changes `SD_CHUNK`, and a write while
  busy is ignored. `SD_BUFFER`, `0xFFFFFFA7`, which read 0, reads the
  block's address, or 0 on a system without the block, so a program
  or a host reads it once, and at 0 uses the chunks. A fetch from the
  block reads 0 in the emulator. A host reads a sector with one read
  of the block: 4 requests and 1184 bytes, where 35 and 2366, about
  55 ms a sector at 230400 baud where 135. The memory map and §4 have
  the block for storage, `0xFFFB0000`–`0xFFFB00FF`, and §8 says that a
  system may leave out the block, and that NiceMonMEGA65 has none yet.
- doc/review/decisions.md has what #244 decided against: requests in
  flight on the debug link, a signature in the block, and a block for
  the link alone.
- DEVICES.md §14 has keys from the host (#240): a link write to
  `0xFFFC0000`–`0xFFFC0007`, which was ignored, sets the keys that the
  host holds, and every read returns them ORed with the keyboard's. A
  hold, a start, and a clear keep them, and after every `b` there are
  none. A program's write is still ignored. §14.3 says how a host finds
  out, by reading back what it wrote, and how it plays a game in a
  closed loop. §8 says that a system may ignore the write, as
  NiceMonMEGA65 does. DEBUG.md §3, §6, and §7.1 follow.
- DEBUG.md §7.2 has `--input FILE` with `--link` (#251).
- doc/review/decisions.md has what #240 and #251 decided against.
- doc/review/decisions.md has what #242 decided against: a refusal of a
  DIR that holds frames, and their removal at the end of the run.

**Translator (`nicewasm`, `nicebuild.py`)**

- `nicebuild.py --entries ADDR --export NAME...` (#246) builds
  routines for a host, in place of a program with a `main`. The script
  writes the start-up code: a table of jumps at ADDR, where the
  function of the ith `--export`, counted from 0, is at ADDR + i. The
  host calls an entry as a function of ABI.md. Each entry starts the
  module at the first call after a load, with that call's arguments
  kept, so the host calls nothing first, and the constructors of C run
  once. After that an entry takes 4 steps. Only the start of the
  memory is reserved, as with `--memory-bytes auto`, `exit` and a trap
  halt the processor, and output goes to the console. With
  `--symbols`, the `.sym` file has `___entry.NAME` at each entry.
- `nicebuild.py --limit ADDR` (#246) fails, and writes no file, if the
  program has a word at ADDR or above, the words that it reserves
  included. It names the end of the room that a host or a monitor
  gives, and works in every mode but `--ram`.
- `nicebuild.py` writes its `.bin` file after the assembler has run,
  and its `.sym` file and the files of `--keep` after that. An output
  file that cannot be written is then its own error, "nicebuild: FILE:
  Permission denied", where it was the assembler's for the `.bin` and
  a traceback for the others. It is found before the build if the
  file is there.

**Emulator (`niceemu`)**

- The message for a file that loads no word at 0 names the routines
  of `nicebuild.py --entries` too, which run after their host (#246).
- A sprite's control word keeps bits 12..8, and the window, `--snap`,
  and `--frames` draw them: mirrored, magnified, and behind the
  foreground of each mode (#232). A program of `V3.3` that writes 0 in
  these bits sees no change.
- The mode word keeps bit 9, and the window, `--snap`, and `--frames`
  draw the attributes of the text (#245): `--snap` draws the blinking
  cells in the on half, as the cursor, and `--frames` blinks them with
  the cursor. With them on, `--color` starts each escape with a
  reset, and has SGR 4 for an underlined character and 5 for a
  blinking one. A program of `V3.3` that writes `0x200` to the mode
  word reads 0 there, and here `0x200`.
- `RANDOM`, `0xFFFFFF52`, reads a word of the host's random numbers
  (#249), where 0. With `--step-time` or `--step-rate`, the word is a
  function of the steps since niceemu started and of the reads of the
  step, so a run reads the same each time, and a start over the link
  does not repeat the numbers. `--no-cycle-counter` makes the word
  memory.
- The port for Ethernet frames has bit 3 of `ETH_CSR` and the queue in
  chunks (#250). A line of `--eth-in` is dropped and counted if it
  does not fit, and the lines that arrive at a write of `ETH_CSR` see
  the bit as that write leaves it.
- The SD card's buffer is the block at `0xFFFB0000`–`0xFFFB007F` too
  (#244), with any images or none, and `SD_BUFFER` reads `0xFFFB0000`
  where 0. No option makes the block memory, as the simulation of the
  cores has it too. A program that wrote memory there now writes the
  buffer.
- With `--link`, a host's write to the keys held down holds them (#240),
  where it was ignored. A new connection releases them. With `--no-keys`
  the words are memory, as before.
- `--input FILE` goes with `--link` (#251), where it was an error: each
  run that the host starts reads FILE from its first byte, and then the
  end, and the host's console bytes are dropped. No console read waits
  then. With `--step-time`, such a run repeats, whatever the host's
  timing. `--input -` with `--link`, and `--input` with `--link` and
  `--window` together, are errors.
- `--frames DIR` replaces the frames in DIR (#242): at the start it
  removes the files named as frames, six digits or more and then
  `.png`, and nothing else, where the frames of an earlier, longer run
  stayed after the new ones, and in a video made from DIR. A run that
  must keep the frames of another names another DIR. A DIR that cannot
  be read or written, and a directory in it with the name of a frame,
  are errors before the run, where the run ended at a frame. DIR is
  made before the files of `--wav`, `--pcm-wav`, and `--snap`, so they
  may lie in it.
- An access below the byte windows, `0x10000000`, is tested for that
  first, and goes to the memory without the tests for the devices and
  their blocks, of which this release adds one. On one host, 300
  million steps of a loop of four instructions with a store and a load
  take 5.7 s, where 7.4, and CoreMark with 600 iterations, 405 million
  steps, takes 10.2 s, where 11.1.
- The usage text names the random numbers among the devices, and the
  SD card's buffer below the I/O range.
- The version is 3.4.0.

**Debugger (`nicedbg`)**

- `nicelink.Serial` sets the UART's low latency mode on Linux, at every
  open (#243), so a USB serial chip of FTDI, as on the MEGA65 and the
  Nexys4DDR, hands an answer to the host after 1 ms, where 16 ms. A
  round trip takes about 4 ms where about 17, whatever the baud rate:
  a load of the demo saves about 0.3 s, and a board's tools that make
  many small requests save the most. No root is needed. The mode stays
  with the device after the port is closed, until the cable is plugged
  in again. Where it cannot be set, as on macOS, the port opens as
  before, with no message. `nicelink.low_latency(fd)` sets it.

**Runtime (`runtime/`)**

- `nice_sprite_show` ORs its bitmap number into the control word
  unmasked (#232), so a program passes the bits with it, such as
  `nice_sprite_show(3, 5 | NICE_SPRITE_MIRROR_X)`, and the system
  keeps those that it has. It takes 4 steps, one fewer. `nice.h`,
  `nice.zig`, and `nice.rs` name the bits: `NICE_SPRITE_MIRROR_X`,
  `NICE_SPRITE_MIRROR_Y`, `NICE_SPRITE_MAGNIFY_X`,
  `NICE_SPRITE_MAGNIFY_Y`, and `NICE_SPRITE_BEHIND`, in the style of
  each.
- `colors.nasm`, `nice.h`, `nice.zig`, and `nice.rs` name the
  attributes of DEVICES.md §1.1 (#245): `NICE_ATTR_UNDERLINE`,
  `NICE_ATTR_BLINK`, and `NICE_ATTR_MASK`, and the last three the bit
  of the mode word, `NICE_MODE_ATTRS`, in the style of each. The
  colors with a blue of `0xF` have the attributes' bits set.
- The blank of the screen, `NICE_SCREEN_BLANK`, which
  `nice_screen_clear` writes, is `0x000FFE20`, where `0x000FFF20`
  (#245): white on black without the underline. Its foreground shows
  only under a cursor, as blue `0xEE` where `0xFF`, and as `0xFF` with
  the attributes on.
- `nice.h` has `nice_random()`, and `nice.zig` and `nice.rs`
  `random()`, which read `RANDOM`, 0 on a system without it (#249).
  A new `unistd.h` has `getentropy()`, which fills up to 256 bytes,
  and fails with `EINVAL` for more, and with `ENOSYS`, new in
  `errno.h`, where the word reads 0. `rand()` still starts as
  `srand(1)`.

**Demo (`demo/`)**

- F5 shows the attributes of the text (#245): a word underlined, one
  blinking, and one with both, and whether they are on, `on`, `off`,
  or `none` on a system without them. The key A turns them on and
  off. Every demo starts with them off, and F12 turns them off.
- The whites of the bars, the menu, and the typed text have a blue of
  `0xE`, without the bits of the attributes, which shows as white with
  the attributes on, and as a faint tint with them off.

**FPGA cores (`hdl/`)**

- `src/random.vhd` is the word of random numbers (#249), built beside
  the core: Trivium at 32 steps a cycle from the load of the FPGA,
  with no reset of its state, and an input of up to 96 bits that a
  system feeds from its events and its noise. It takes 146 LUTs and
  303 flip-flops in one synthesis, a few levels of logic deep.
  `tb_random` checks it against eSTREAM's key stream, and
  `formal/random.sby` proves its bus port and that a read never
  returns 0. `tb_core` decodes it, and makes it memory with
  `G_CYCLE_COUNTER` false, and `test/randombus.nasm` checks both on
  each core.
- `src/eth_regs.vhd` has "no broadcasts" and the queue in chunks
  (#250), with no change of its ports. It reads the destination from
  words 0 and 1 of a frame as the station writes them, which a station
  now must do for every frame, and decides at `rx_done_i`, so
  `ETH_DROPPED` counts there, where at `rx_start_i`. It notes the free
  chunks at `rx_start_i`, and writes a frame's words into those alone.
  The lengths and the chunks of the frames are in a RAM of 256 words
  read without a clock. One run of the port alone in Vivado, placed
  and routed with no delays on its ports, on the
  MEGA65's part, gave 363 LUTs, 96 of them RAM, 128 flip-flops, and 3
  block RAM tiles, where 132, 8, 96, and 3, and 3.1 ns of slack at
  10 ns, where 5.8, on the path from the head through that RAM. A
  frame that starts in the cycle of another's `rx_done_i` is not
  taken, and a release in the cycle of `rx_start_i` counts for the
  next frame only.
  `tb_eth_regs` checks the queue against a model with frames of random
  lengths and random releases, and `formal/eth_regs.sby` proves that
  at most 256 chunks are used and that a word of the station never
  lands in a frame that waits, and its task `cover_nohold` shows a
  send that runs on through a reset.
- `src/sd_regs.vhd` has the block of the buffer (#244): the inputs
  `wb_buf_i` and `wb_word_i`, for a request for word `wb_word_i` of the
  block, and the generic `G_BUFFER`, which `SD_BUFFER` reads. Their
  defaults, `'0'`, 0, and 0, build the unit as before, with no block
  and `SD_BUFFER` 0. One run of the unit alone in Vivado, placed and
  routed with no delays on its ports, on the MEGA65's
  part, gave 148 LUTs with the block, where 141, the same 161
  flip-flops and 2 block RAM tiles, and 5.7 ns of slack at 10 ns,
  where 5.5. `tb_sd_regs` checks the block against the chunks, a block
  write while busy, and a unit without it, and `formal/sd_regs.sby`
  proves that a request for the block is acknowledged in the next
  cycle and starts no command. `tb_core` decodes the block.

## V3.3 (2026-12-10)

The functions of the FPU take fewer cycles on the cores (#164): `HYPOT`
53% fewer, `SIN`, `COS`, and `TAN` 41 to 43%, and the others 35 to 38%,
with the results and flags of `V3.2`. Their steps are fewer, the FPU
runs a step of `MUL` in 10 cycles, where 18, it takes two steps of
`DIV`, `SQRT`, and `FMOD` in a cycle, it shifts a value by any
distance in a cycle, where by 16, 4, or 1 bit, and it multiplies by
27 bits in a cycle, where by 17. Of the commands that a program
writes, `ADD` and `SUB` take some 14 cycles whatever the distance of
the exponents, where 17 to 26, `ITOF` 13 and `FTOI` 12, where 18 to
22, `MUL` some 15, where 21, `XMUL` 14 cycles less, and `DIV` and
`SQRT` 30 less, some 41 and 40, where 71 and 70. `FMOD` takes half
the cycles for operands whose exponents are far apart, 1066 at most,
where 2115. The debug link stays version `0x10`.

The entries of routines and the heads of loops are at even addresses
(#234), which the pipelined core never reaches later than odd ones,
and often a cycle sooner. The assembler has the directive `.ALIGN n`,
and the runtime, nicewasm, and the hand-written benchmarks put
`.ALIGN 2` before each label that
nothing falls into and each label that a `JMPR` jumps back to. The
eight benchmark programs take 0.2 to 1.6% fewer cycles on the
pipelined core by the cycle model, and their cycles no longer move
with a change of other code.

niceemu writes the frame that its window would show to a PNG file at
the end of a run with `--snap FILE`, also in the build without the
window, and every frame of a run with `--frames DIR`, which ffmpeg
joins with the sound of `--wav` into a video (#238). It holds keys at
chosen frames with `--keys FILE` (#239), so that a run that repeats
can drive a game and take its picture, and counts the time of the
steps at the rate of a board with `--step-rate N` (#241), so that a
game fits its frame as on the board.

**Upgrade notes.**

- **Programs are larger by the padding of `.ALIGN 2`** (#234). A
  program that joins the runtime gets 31 words more, and 110 with the
  float library, which is 487 words, where 409. Translated code grows
  by 0.5 to 0.8%, and the words of a translated program by 0.9 to 1.8%
  in all.
  The labels of the runtime's routines move. A word of padding is
  `MOVE R0, R0`, the `NOP`, so the disassembler shows it as such.
- **Some padding runs.** The padding before the head of a loop runs
  once each time the loop starts: 0.02 to 0.22% more instructions in
  the benchmarks, whose instruction counts move. The multi-cycle core
  gains nothing from the parity, and takes 0.16% more cycles in
  `bench.c` for those NOPs.
- **The FPU is faster** (#164), and its ports are unchanged, so a
  system builds it as before. It takes 8 DSP blocks, where 5, for its
  wider multiplier. A call with typical operands takes these cycles in
  the mean, from its command to the ACK of the read of
  `FPU_STATUS` after it: `HYPOT` 199, where 425, `SIN` 501, where 869,
  `TAN` 681, where 1152, `LN` 463, where 736, `EXP` 425, where 676,
  and `POW` 1627, where 2525. doc/HISTORY.md has each function.
- **The results and flags of a function are those of `V3.2`**, in the
  emulator and on the cores. A program runs the same on a system with
  the FPU of an earlier release, such as NiceMonMEGA65 until it
  follows, only slower.
- **`TAN` takes 13 values of the stack above its operand**, where 14
  (DEVICES.md §11.3), so only `POW` needs 15 values in all. Where
  fewer than the k values of a function are free, it may drop more of
  the deepest values than it did: `SIN` of 0 on a full stack drops
  three, where two. A program that leaves k values free sees no
  change.
- **A program that reads a counter between pieces of work runs at full
  speed in the window** (#236). Two reads of `TIME_LO` or the frame
  counter mean a wait loop only within 64 steps of each other, where
  1000, so such a program no longer waits up to 1 ms at each read: one
  that read `TIME_LO` every 204 steps ran some 600 times slower in the
  window than without it. A loop that waits on a counter with more than
  64 steps a pass no longer sleeps, and keeps a host core busy while it
  waits, as without the window. Console reads keep their 1000 steps.
- **The window's sound starts later by the device's buffer** (#237).
  The silence ahead of the samples is the device's buffer and 50 ms,
  where 50 ms, so that the samples may come 50 ms late without a gap.
  With 50 ms alone, they could come only some 13 ms late on a device
  that takes 2048 samples at a time.
- **A watchdog may wait less.** The FPU's longest command, `TAN` of a
  huge argument, takes 3694 cycles, where 6108, and `DIGITS` 2111,
  where 3182. A pause and a step of the debug link wait that long.
- **Timing**, out of context on the MEGA65, on 2026-12-09. The FPU
  leaves 0.969 ns on its own paths in the default flow, where its
  budget is 1.0 ns, and 0.874 ns in the timing flow, where it left
  0.460 and 0.811 ns. Over the seven orders of its functions of `make
  timing-spread UNIT=fpu`, the medians are 0.969 and 0.856 ns, where
  1.026 and 0.879, each moved by less than the range of its runs. The
  budget lies inside the range of the default flow, and 0.037 ns
  above that of the timing flow: 3 and 0 of the 7 runs meet it, where
  4 and 1. It still meets 100 MHz. The FPU takes 11029 LUTs, 2949
  registers, and 8 DSPs, where 10090, 2919, and 5, and its 5.5 block
  RAMs. The cores are unchanged.
- Zig stays 0.17.0.

**Specification and documents**

- ISA.md §10.3 has `.ALIGN n`, §10.1 the label on its line and the one
  statement whose size depends on its address, and Appendix B the
  departure from the 2004 assembler (#234).
- ABI.md states where `.ALIGN 2` goes in a routine, MICROARCH.md §3
  what an odd target costs FETCH, and translator/DESIGN.md which labels
  nicewasm pads. The figures of cycles, instructions, and words in
  bench/README.md, MICROARCH.md §5.6, DEVICES.md §11, runtime/README.md,
  and translator/README.md are measured again. HISTORY.md says how the
  parity of the targets moved the cycles.
- DEVICES.md §11.3 has the 13 values of `TAN`, and says where the
  steps of a function test at another place than its C code does: the
  arithmetic stays in the order of C, so a result has C's bits. It has
  the order of the tests of `HYPOT`. §11.5 has the times of the
  commands and the functions.
- MICROARCH.md, hdl/README.md, bench/README.md, runtime/README.md,
  and translator/README.md follow with the cycles.
- HISTORY.md has the steps of the functions, the cycles of a step,
  `DIV`, `SQRT`, and `FMOD` with one step in a cycle, the shifts
  of 16, 4, or 1 bit in a cycle, and the products of 17 bits, as they
  were in `V3.2`, function by function, with the FPU's timing.
- DEVICES.md §1.6 has the span of 64 steps for the reads of the
  counters (#236).
- DEVICES.md §8 and demo/README.md say that NiceMonMEGA65 shows all 32
  rows of the screen and all 160×128 pixels of the chunky mode from its
  `V3.2` (#235).
- DEVICES.md §3, §1.11, §10, §12.3, and §12.7 have the microseconds of
  `--step-rate`, and §3 a write of `TIME_SKIP` in microseconds (#241).
- DEVICES.md §1.3 and §13.2 name `--snap` and `--frames` (#238), and
  §14.2 has the
  keys of `--keys` (#239).
- DEVICES.md §8 says what NiceMonMEGA65 has from its `V3.1` and its
  `V3.2`, and on which board: the sound, the bitmap mode with its
  palette, the frame counter, the sprites, the keys held down, and the
  core built with the address of the map register.
- CONTRIBUTING.md has the rule of `.ALIGN 2` for a routine of the
  runtime or of the hand-written benchmarks, and ABI.md the files that
  have none, the start-up files and `trapmsg.nasm`.
- hdl/README.md names the FPU's worst paths, the subtraction of `ADD`
  and `SUB` first, and README.md and doc/TOOLCHAIN.md the PNG files and
  the keys of niceemu.
- `decisions.md` has what the issues of this release decided against:
  `.ALIGN 2` at more places or at fewer (#234), more work in a cycle
  of the FPU's arithmetic unit (#164), and other forms of `--snap`,
  `--frames`, `--keys`, and `--step-rate` (#238, #239, #241).
- The eighteenth review, `doc/review/eighteenth-repository-review.md`,
  read the documents of this release. Its findings are fixed, and one
  issue came of it: #242.

**Assembler (`niceasm`, `nicedis`)**

- `.ALIGN n` fills with words of 0 up to the next address that is a
  multiple of n, and with none at such an address (#234). A label on
  its line names the address after the padding. Its count is 1 or
  more, and takes only symbols defined on earlier lines. `nice.vim`
  knows it.

**Runtime (`runtime/`)**

- `lib.nasm`, `muldiv_mpu.nasm`, `muldiv_soft.nasm`, and
  `float_fpu.nasm` have `.ALIGN 2` before each label that nothing
  falls into and each head of a loop that a `JMPR` closes: 17, 14, and
  79 words in the first, second, and fourth (#234). No padding inside
  a routine runs, so the steps of each routine are those of `V3.2`.
- `make test` checks that rule in the four files, and that of `bench/`
  in `hand.nasm` and `simple.nasm`, with `test/alignrule.py`: a
  routine without its `.ALIGN 2` fails it, and so does one before a
  label that code falls into.

**Translator (`nicewasm`)**

- The output has `.ALIGN 2` before the label of each function, each
  routine of its own, and each case of a `br_table` that nothing falls
  into, and before each label that a `JMPR` jumps back to (#234).

**Emulator (`niceemu`)**

- The functions of the FPU run in fewer steps (#164): 7214 in all,
  where 7530, with 250 constants, where 252. `HYPOT` tests the range
  of the larger operand first, takes the two exponents only where the
  smaller operand times 2^64 is below the larger, exchanges its
  operands, where it took `MAX` and `MIN`, and multiplies by its scale
  only where it scaled. `SIN`, `COS`, and `TAN` take |X| once, and
  their reduction by π/2 nests its ranges as musl's `__rem_pio2.c`
  does.
- The compiler of the steps, `test/fpu_seq.py`, pushes the operands in
  the order of the source, tests a value against 0 with `JZ` on the
  value, makes a call at the end of a function a tail call, leaves the
  results of `XMUL` in place, and threads a jump to a jump.
- The new steps gave the bits and flags of the old ones on 94950
  calls, and the model's `HYPOT` those of musl's `hypot.c`, built for
  the host, on 99066 pairs. `fpu_model_test.py` runs each function on
  a stack with exactly k values free, and compares k with DEVICES.md.
  `fpu_vectors.py` has three directed lines for the limits of `HYPOT`,
  and `DEAD_WAYS`, the ways of a `JZ` that no operand takes. The probe
  `fpufunc` has the three values that `SIN` drops on a full stack.

- Under `--window`, two reads of `TIME_LO` or the frame counter are a
  wait loop only within 64 steps of each other, where 1000 (#236). The
  unit tests of `Idle` and `test/window.py` have a program that reads
  `TIME_LO` every 204 steps, which no longer sleeps.
- The window puts the device's buffer and 50 ms of silence ahead of the
  samples of the sound and of the sample player, where 50 ms, and drops
  those that wait when 200 ms more than that wait, where 250 ms (#237).
  The unit tests check the silence for a buffer of 2048 samples at
  55930 Hz. `test_sound` of `test/window.py` failed at times, when the
  first redraw held the samples back.
- `--snap FILE` writes the frame that the window would show, with the
  font, the cursor, and the sprites, to FILE as a PNG at the end of the
  run, the halt or the step limit, in the build without the window too
  (#238). `-n N` chooses the moment, as for `--screen`. It is an error
  with `--link` and `--window`. A frame takes some 25 ms to write.
  `src/png.zig` writes the PNG with Zig's deflate, and `frame.zig` now
  draws the screen from the memory for the window and the file alike.
  `test/snap.py` draws the frames of `test/snap.nasm` from its dumps by
  DEVICES.md, in the three modes, with sprites over the edges, the
  cursor, `-2004`, and `--invert-fg`, and compares every pixel.
- `--frames DIR` writes every frame of a run with `--step-time` to
  `DIR/NNNNNN.png`, file N at the step where the frame counter counts
  from N to N + 1, a blinking cursor on in the files whose number
  divided by 15 is even (#238). It makes DIR if it is missing, and is
  an error without `--step-time` and with `--link` and `--window`. The
  frames and the samples of `--wav` follow the same microseconds, and
  the README has the command of ffmpeg that joins them into a video. A
  frame whose screen changed takes some 20 ms to write. `test/snap.py`
  checks the number of files, the file where a write shows, and the
  blink.
- `--step-rate N` counts the time of the steps at N steps a second,
  as a board with a clock of N Hz on which every step takes one cycle
  (#241). N is from 1 to 4294967295. After C steps the microsecond
  counter reads C·10⁶ / N, rounded down, and the frame counter, the
  clock, and the samples of the sound and of the sample player follow
  it. A write of M to `TIME_SKIP` skips the wait steps of M
  microseconds, M·N / 10⁶ rounded up, and a wait at a full FIFO counts
  N / 10⁶ cycles a microsecond.
  `--step-time` alone is `--step-rate 1000000`, so every run with it
  counts as before. `--speed` stays apart. The README has the rates of
  `bench.bin` and of nice_tennis on the pipelined core at 100 MHz, 71
  and 36 million. The probe `steprate` runs at 1500000 and 3000000,
  `test/wav.py` checks the samples at 2500003, and unit tests check the
  count, the skip, and the wait.
- `--keys FILE` holds and releases keys of the bitmap of DEVICES.md §14
  at the frames that FILE names, one event a line: the frame, a key by
  name or by ID in hex, and down or up (#239). It needs `--step-time`,
  and is an error with `--no-keys` and `--link`. Before each step, the
  events of the frames that the counter has reached are applied. The
  file's keys are kept apart from the window's and ORed with them at a
  read. The probe `keyhold` holds keys at frames 0, 3, and 5, and
  `errors.py` has the errors of a file and of the option.
- `--frames DIR` removes nothing from a DIR that is there, so the
  files of an earlier, longer run stay after the new ones. The README
  says so, and to give each run a DIR of its own. Whether niceemu
  should refuse such a DIR is #242.
- The usage text names the frame counter, the clock, and the screen's
  mode word among the devices, and below the I/O range the screen, the
  font, the sprites, and the keys held down.
- The version is 3.3.0.

**Benchmarks**

- `float.c` takes 499748 cycles on the pipelined core, where 555477,
  and 262560 with `--inline-fpu`, where 315206, which now saves 47%.
  Of that, `.ALIGN` (#234) saves 8303 and 144 cycles, and the FPU
  (#164) the rest.
- The cycle model's averages for the FPU are `--fpu-op 11` and
  `--fpu-long 42`, where 16 and 72. `make cycles` gives 499447 and
  248440: `float.c` within 1% of the core, and within 6% with
  `--inline-fpu`, where 4%.
- With `.ALIGN 2` (#234), `bench.c` takes 2315385 cycles on the
  pipelined core, where 2333026, `hand.nasm` 1239255, where 1246245,
  Dhrystone 2249 a run, where 2251, and CoreMark 1053968 an iteration,
  where 1059426. The raycaster draws 46.9 frames a second, where 46.5,
  and 88.9 with `--trust-alignment --byte-windows`, where 88.6. On the
  multi-cycle core `bench.c` takes 17770110 cycles, where 17741994.
- `hand.nasm` and `simple.nasm` have `.ALIGN 2` by the rule of the
  runtime. `make words` counts the padding, and the words of 0 of a
  `.BLK`.

**FPGA cores (`hdl/`)**

- The FPU runs a step of a function in fewer cycles (#164). A step
  that is `ADD`, `SUB`, `MUL`, `DIV`, `XMUL`, `SQRT`, `TRUNC`,
  `NEAREST`, `ITOF`, `GETEXP`, or `GETMANT` pops its operands and
  starts the arithmetic unit in the cycle that reads the step. Two
  bits of the step word mark it, which `fpu_seq.py` sets. `NEG` and
  `ABS` push their result in the cycle that forms it, and so do `MIN`,
  `MAX`, and `CMP` of operands that are no NaN.
- The arithmetic unit, `fpu_unit.vhd`, gives DONE a cycle earlier,
  goes from unpacking straight to the operation if no operand is
  subnormal, and skips the state that shifts a subnormal result where
  there is nothing to shift. `XMUL` multiplies once: with the unit's
  new input `keep_i`, `MULERR` takes the product that `MUL` left.
- The unit takes two steps of `DIV` and `SQRT` in a cycle, two bits
  of the quotient or of the root (#164). It forms the results of the
  second step for both values of the first bit beside the first step,
  all from registers, so that no step waits for the one before it,
  and takes a step more first where the number of steps is odd, as
  that of `DIV` is in binary64.
- `FMOD` takes its steps, one for each bit of the difference of the
  exponents, as `DIV` does and with its logic, two in a cycle, and
  one alone where their number is odd. For a difference of d bits the
  unit takes some d / 2 + 8 cycles, where d + 8: 12 for 8 bits, where
  16, and 31 for 47, where 54. A call of C's `fmod` with operands
  within a few octaves gains 0 to 4 cycles.
- The unit shifts its accumulator by any distance in a cycle, where it
  shifted 16, 4, or 1 bit (#164). `ADD` and `SUB` keep the smaller
  operand there, so that one shifter to the right serves their
  alignment, the conversions to an integer, and a subnormal result. To
  the left, the unit normalizes by one bit at once, and by more in the
  cycle after, by the count of the zero bits above the top bit, which
  a register holds from the cycle before, so that the count and the
  shift do not wait for each other. Only the significand of a
  subnormal operand is still shifted 16, 4, or 1 bit in a cycle.
  `1000000 + 1` takes 14 cycles from the bus, where 18 before the
  shifter and 21 in `V3.2`, and the FPU is 20 LUTs smaller for it.
- The unit multiplies by 27 bits of an operand in a cycle, where 17
  (#164): two products for the 53 bits of a significand, where four,
  in 6 DSP blocks, where 3. It forms the product of the lowest 27
  bits in every cycle, from registers, so the first product is ready
  when the state that adds begins, where that state formed it in its
  first cycle. `MUL` takes 15 cycles from the bus, where 18 before
  and 21 in `V3.2`. Three products of 18 bits, in the 3 DSP blocks,
  took 16, and one of 53 bits 14, in 9 DSP blocks and with less
  slack.
- A step of `MUL` takes 10 cycles, where 18, of `ADD` or `SUB` 9, and
  11 where the result is shifted left by more than a bit, where 14 to
  21, of `XMUL` 23, where 39, and of `SQRT` 35, where 67. The most
  cycles of `tb_fpu` are 26 for `ADD` and `SUB` and 27 for `MUL`,
  where 32, 50 for `XMUL`, where 68, 51 and 47 for `DIV` and `SQRT`,
  where 82 and 79, 58 for `ISQRT`, where 99, 1066 for `FMOD`, where
  2115, 3694 for `TAN`, where 6108, 1716 for `POW`, where 2674, and
  321 for `HYPOT`, where 498. hdl/README.md has each command, and
  `tb_fpu` bounds `FMOD` and each function 20% above its most.
- `tb_fpu_unit` runs `MULERR` once more after `MUL` of the same
  operands, with `keep_i`: 752750 results, where 654062. A third run
  checks `DIV`, `FMOD`, and `SQRT` on every operand or pair of a
  format whose precision is odd, as that of binary64 is, which decides
  where `DIV` and `SQRT` take their step more, and the divisor of
  `FMOD`: 197376 results. The run of binary64 ends with every distance
  of each shift at that width, with the bit that decides the rounding
  at each place of an alignment, and with products at that width: each
  bit of one operand times each bit of the other, and each bit of a
  product alone below a tie, which the rounding of `MUL` and the
  error of `XMUL` then hang on. It has 127766 results, where 110187.
  The run of the small format multiplies 1 bit at a time, four steps
  for a product, where 3 bits and two steps.
- A run of a core in `make test` or `make programs` writes the
  simulator's messages to `sim.log` in its directory, where the script
  held them in memory, and is stopped once they pass 256 MB: it fails
  with their size and their start. A core that warns in every cycle
  wrote gigabytes in a long run. The longest program writes some 90 MB.

**Release**

- `release.py preflight` sees a sentence that waits for a closed issue
  of another repository at any distance between its "yet", "until", or
  "so far" and the issue, where up to 80 characters.
- `release.py tag` and `section` refuse a tag when the Download
  section of emulator/README.md names the files of another, and `make
  -C release test` compares those names with the version of
  `build.zig.zon`. RELEASE.md step 2.9 names the section.

## V3.2 (2026-12-03)

The character screen is 80×32, and its chunky mode 160×128 pixels,
which fill the 1280×1024 of NiceMonMEGA65's display (#229). The
emulator's window opens scaled down to fit a display that is too small
for it. A bitmap mode shows 320×256 pixels in 256 colors of a palette
of 24 bits, and a frame counter at `0xFFFFFF10` counts the frames of
the display, so that a program draws without tearing (#227). 128
sprites of 32×32 pixels in 16 colors each move over each mode (#226).
A bitmap at `0xFFFC0000` shows the keys held down, by their USB HID
usage IDs, so that a game reads several keys at once and how long each
is held (#233). A store to a register that changes the memory map,
such as one that hides a ROM, takes effect for the next instruction,
on a system that names the register, and the pipelined core has the
generics for that (#228). A translated program copies a frame of the
bitmap mode with the routine of `lib.nasm`, through a new import,
`nice.base`, the word address of its memory (#230). The debug link
stays version `0x10`.

**Upgrade notes.**

- **The screen has 32 rows** (#229), 2560 words from `0xFFFF0000` to
  `0xFFFF09FF`, where it had 28, to `0xFFFF08BF` (DEVICES.md §1.1).
  The cursor's row goes to 31. A program written for 28 rows runs
  unchanged, and leaves the last 4 blank. A program written for 32
  rows loses its last 4 on a system that shows 28, as NiceMonMEGA65
  does until MJoergen/NiceMonMEGA65#183, and no register tells the
  rows: a program takes `NICE_SCREEN_ROWS` when it is built.
- **The chunky mode is 160×128 pixels** (§1.10), 20480 words to
  `0xFFFF4FFF`, where it was 160×112, to `0xFFFF45FF`. The words
  `0xFFFF4600`–`0xFFFF4FFF` are no longer memory that the emulator's
  screen leaves free.
- **`-2004`** keeps its 25 rows and 160×100 pixels at `0x400`.
- **The window** is 1280×1024. On a display too small for it with its
  title bar, such as one of 1080 lines with a task bar, it opens
  scaled down, with the same aspect, and it stays resizable.
- **The runtime's constants** follow: `NICE_SCREEN_ROWS`,
  `screen_rows`, and `SCREEN_ROWS` are 32, and `NICE_PIXEL_ROWS`,
  `pixel_rows`, and `PIXEL_ROWS` 128. A C, Zig, or Rust program that
  uses them is built again. `nice_screen_clear` writes 2560 words, in
  7682 steps.
- **`0xFFFFFF10` is the frame counter** (#227, DEVICES.md §1.11), where
  it was a reserved word, ordinary memory in the emulator. It is
  read-only, and a write is ignored. `0xFFFFFF11`–`0xFFFFFF1F` stay
  reserved for video. With `--no-cycle-counter` the word is memory,
  as before. On NiceMonMEGA65 up to its `V3.1` the word is RAM, and a
  program that waits there for the count to change never ends.
- **Mode 2 of the mode word is the bitmap mode** (#227, DEVICES.md
  §1.12), where a write of 2 wrote 0: 320×256 pixels, a byte each, 4 to
  a word, in the words of the chunky mode. Its palette is at
  `0xFFFD2000`–`0xFFFD20FF`, where the words were ordinary memory: a
  write keeps bits 23..0. `--no-screen-mode` makes the palette memory
  too. The rest of `0xFFFD0000`–`0xFFFD7FFF` is reserved for video.
- **Bit 8 of the mode word shows the sprites** (#226, DEVICES.md §13),
  where a write with it wrote 0. Their positions and control words are
  at `0xFFFD0000`–`0xFFFD00FF`, their palettes at
  `0xFFFD1000`–`0xFFFD17FF`, and their bitmaps at
  `0xFFFD4000`–`0xFFFD7FFF`, where the words were ordinary memory: a
  control word keeps bits 31 and 6..0, and a palette word bits 23..0.
  `--no-screen-mode` makes them memory too.
- **`0xFFFC0000`–`0xFFFC0008` are the keys held down and their
  signature** (#233, DEVICES.md §14), where the words were ordinary
  memory in the emulator. All 9 are read-only, and a write is ignored.
  `0xFFFC0009`–`0xFFFC00FF` are reserved for input, and stay memory in
  the emulator. `--no-keys` makes the 9 words memory. On NiceMonMEGA65
  up to its `V3.1` they are RAM, so a program finds no signature
  there.
- **A store that changes the memory map** (#228, ISA.md §8.2) takes
  effect for the next instruction, its fetches included, if the system
  names the register; before, which words ran after it was undefined.
  A system with such a register sets the generics `G_MAP_BASE` and
  `G_MAP_MASK` of the core to it. Their defaults name no word, and
  leave the core as it was.
- **With `--window --step-time`**, a loop that polls `TIME_LO` or the
  frame counter no longer sleeps a millisecond at each poll, as their
  time passes only with the steps. A loop that waits for a key still
  sleeps.

**Specification and documents**

- ISA.md §8.2 has the rule for a store that changes the memory map
  (#228), and Appendix B follows. The **Memory map** note of
  DEVICES.md §8 says how a board names such a register, and
  MICROARCH.md §5.5 how the pipelined core keeps the rule.
- DEVICES.md §1.1, §1.3, §1.4, §1.10, the address map, and the
  **Screen** note of §8 have the 32 rows, the window, and what a board
  that shows fewer rows, or its debugger over 4 of them, means for a
  program.
- DEVICES.md §1.11 is new: the frame counter, on a board and in the
  emulator. §1.6, §4, the address map, and the reserved words of §8
  follow.
- DEVICES.md §1.12 is new: the bitmap mode, its palette, the block for
  video at `0xFFFD0000`, and how a program draws a frame without
  tearing. §1.1 has the colors of 24 bits, and §1.3, §1.4, §1.8,
  §1.10, the address map, and the **Screen** note of §8 follow.
- DEVICES.md §13 is new: the sprites, their memory, how they show, and
  how a program finds them. §1.3, §1.10, §1.12, the address map, and
  the **Screen** note of §8 follow.
- DEVICES.md §14 is new: the keys held down, by their USB HID usage
  IDs, the keys that a keyboard gives at least, the emulator's, and how
  a program finds them. §1.5, §4, the address map, and a **Keys** note
  of §8 follow.
- The **debug link** note of DEVICES.md §5 lets a host do an Init of
  the card of a paused program when the card is present and neither
  ready nor changed, if it then selects another slot and the
  program's again, which leaves the card as the program had it
  (#231). A host that has written the card can then read it again.
  The emulator's unit tests walk the sequence.
- WASM.md has the import `nice.base` (#230).
- HISTORY.md has the 28 rows and the window of 1280×896.
- `doc/window.png` is retaken at 1280×1024, and the introduction's
  slides have the 32 rows.

**Emulator (`niceemu`)**

- The screen of 80×32 and the chunky mode of 160×128 (#229), with the
  probes `scrbound` and `chunky` at the new last word.
- The window opens scaled down to fit the usable part of its display,
  with its borders. It scales with `SDL_SCALEMODE_PIXELART`, which
  keeps the strokes of the characters even at any scale, and draws
  pixel for pixel at a scale of 1, where `SDL_SCALEMODE_NEAREST`
  dropped whole lines and columns below 1. A unit test checks the size
  that it takes for displays of several sizes, and that the windows
  on SDL's dummy display of 1024×768 open at 960×768 and 1024×640.
- The frame counter (#227): with `--window`, it counts each redraw;
  without it, the time of the microsecond counter, once each 16667 µs;
  and with `--step-time`, once each 16667 steps. It is worked out at a
  read, with no work in each step. A read is an idle read. The probe
  `frames` checks it with `--step-time` and with `--no-cycle-counter`,
  and the window's test waits 30 frames with and without
  `--step-time`.
- The bitmap mode (#227), drawn in the window, which draws a word again
  when it changes and every word when the palette changes, and printed
  by `--screen` and `--color` as the chunky mode is. The probe `bitmap`
  checks the mode word, the palette, and the pixels with `--color`, and
  runs again with `--screen`, with `-2004`, and with
  `--no-screen-mode`. The chunky probe writes 3 for a mode that the
  emulator lacks, where it wrote 2.
- The sprites (#226), drawn in the window over each mode, over a copy
  of the frame, when the frame or the sprites' words change. Unit
  tests check their pixels, order, transparency, and edges, and the
  window's test a sprite over each mode. The probe `sprites` checks
  the bits that their words keep, with and without
  `--no-screen-mode`; `errors.py` checks bit 8 of the mode word, and
  `link.py` the words over a clear.
- The keys held down (#233), which the window keeps from SDL's key
  events, and clears when it loses the focus, and `--no-keys`. A unit
  test checks the bits of key events, another the words, their reads,
  writes, and fetches, and `--no-keys`. The probe `keys` checks the
  words with and without `--no-keys`, `link.py` a write over the link
  and a clear, and the window's test that no key is held.

**Runtime (`runtime/`)**

- `nice_screen_clear` and the constants of the screen's rows and of the
  chunky mode's (#229), with the tests `device`, `nice.c`, `nicezig`,
  and `nicers` at the new last word.
- The bitmap mode and the frame counter (#227): `nice_frame_wait`,
  which waits for the frame counter to change, `nice_bitmap_copy`, which
  copies a frame of 20480 words to the screen, 16 to a pass in
  assembly, and `nice_palette_default`, which loads the colors of RGB
  3-3-2, in `lib.nasm` and the C library, and `frameWait`,
  `bitmapCopy`, and `paletteDefault` in `nice.zig`, and `frame_wait`,
  `bitmap_copy`, and `palette_default` in `nice.rs`. The constants of the
  mode, the palette, and the frame counter in `nice.h`, `nice.zig`, and
  `nice.rs`, which `colors.py` checks. The test `bitmap`, with
  `--step-time`, and the C test `frames` wait for frames, and are not
  kept for the cores, whose frame counter is memory; `nice.c`,
  `nicezig`, and `nicers` load the palette and copy a frame from the
  heap, with `--memory-pages 3`. `start_wasm_trap_mon` follows the 69
  words that `lib.nasm` grew by.
- `nice_bitmap_copy` of the C library, `bitmapCopy` of `nice.zig`, and
  `bitmap_copy` of `nice.rs` call the routine of `lib.nasm`, with the
  frame's word address from `nice.base` (#230), in 23065 steps a frame.
  `nice_base` in `nice.h`, and `base` in `nice.zig` and `nice.rs`, give
  that word address to a program.
- The sprites (#226): `nice_sprites_on`, which shows a mode with the
  sprites if the system has them, `nice_sprite_move`,
  `nice_sprite_show`, `nice_sprite_hide`, `nice_sprite_bitmap`, and
  `nice_sprite_palette`, in `lib.nasm` and the C library, and the same
  in `nice.zig` and `nice.rs`, with the constants of the sprites in
  `nice.h`, `nice.zig`, and `nice.rs`, which `colors.py` checks. The
  test `sprites` calls each routine, and is not kept for the cores,
  where the mode word is memory; `nice.c`, `nicezig`, and `nicers` set
  the sprites' words too. `start_wasm_trap_mon` follows the 67 words
  that `lib.nasm` grew by.
- The keys held down (#233): `nice_keys_present`, which writes 0 to
  the signature and reads it back, and `nice_key_down`, in `lib.nasm`
  and the C library, and `keysPresent` and `keyDown` in `nice.zig`, and
  `keys_present` and `key_down` in `nice.rs`, with the addresses, the
  signature, and the IDs of the keys that a keyboard gives at least in
  `nice.h`, `nice.zig`, and `nice.rs`, which `colors.py` checks. The
  test `keys` calls both routines, and runs again as `keys_mem` with
  `--no-keys`, where the words are memory, as on the cores; `nice.c`,
  `nicezig`, and `nicers` read a key too, and run on the cores as on
  the emulator with `--no-keys`.
  `start_wasm_trap_mon` follows the 19 words that `lib.nasm` grew by.

**Translator (`nicewasm`)**

- The import `nice.base`, `() -> i32` (#230, WASM.md, The module
  `nice`), becomes `MOVE` of `___wasm_memory`, or of `WL.name.memory`
  in a library module: the word address of byte 0 of the memory, for a
  routine in assembly that takes a word address. The cases `nicebase`,
  `nicebase_rom`, and `nicebase_lib` of `test/run.py` use it in a
  program, in code in a ROM, and in a library module, and `errors.py`
  checks its type and that it needs a memory.

**Benchmarks**

- `ray.c`, a raycaster on the bitmap mode (#227), checked by
  `rayexpected.py`: `make ray` on the emulator, `make core-ray` on a
  core, and `make ray-window` in the window. On the pipelined core it
  draws 46.5 frames a second at 100 MHz as translated, and 88.6 with
  `--trust-alignment --byte-windows`, of which the copy of a frame
  takes 84542 cycles (#230).
- `float.c` takes 555477 cycles on the pipelined core, where 558644,
  with the same instructions: the routines that the runtime gained move
  the float library's code. `make cycles` gives 557512, where 560593.
  With `--inline-fpu` it still takes 315206, now 43% fewer.

**Demo (`demo/`)**

- The typewriter has 22 rows, and it and the key codes reach row 31.

**FPGA cores (`hdl/`)**

- The generics `G_MAP_BASE` and `G_MAP_MASK` of both cores (#228): the
  pipelined core counts a store to the words they name as a store into
  fetched code, and flushes and refetches from the next instruction.
  The multi-cycle core ignores them. `sim/wb_mem.vhd` has a map
  register with `G_MAP`, and `test/mapfetch.nasm` writes it and at
  once reaches the words it changes, on both cores, also on a stalling
  memory.
- `make timing` builds the core with NiceMonMEGA65's map register,
  `0xFFFFFF9D`, as the board builds it. The medians of `make
  timing-spread` on the MEGA65 are 0.210 ns for the core, 2.434 for the
  inputs, and 3.054 for the outputs in the `default` flow, where they
  were 0.312, 2.597, and 3.014, and 6 of 7 variants meet the budget,
  where 7 did. In the `timing` flow they are 0.151, 2.083, and 2.601,
  where they were 0.271, 2.154, and 2.453, and all 7 meet it, where 5
  did. The core's changes are inside the range of the spread.
- `make programs` and the random programs run the emulator with
  `--no-keys` (#233), as `tb_core` has no keyboard.
- The FPU's timing is that of V3.1, as nothing under `hdl/src/fpu*`
  changed: `make timing UNIT=fpu` leaves 0.460 ns on its own paths,
  which misses its budget of 1.0 ns by less than one run varies, and
  the medians of `make timing-spread UNIT=fpu` are 1.026 and 0.879 ns.

## V3.1 (2026-11-30)

The systems have sound: an FM synthesizer whose registers are those of
Yamaha's YM2151 (#209), and a sample player that plays what a program
writes into its FIFO (#216), at `0xFFFFFF08`–`0xFFFFFF0F`. The
emulator and the FPGA implementation give the same samples, bit for
bit. The FPU's `SIN`, `COS`, and `TAN` take any finite argument
(#185), and its steps are faster (#164). nicewasm multiplies two words
to 64 bits, `(int64_t)a * b`, with one product of the math unit
(#222). The pipelined core retires a store into the I/O range as it
retires one into memory, a cycle sooner. The debug link stays version
`0x10`.

**Upgrade notes.**

- **The sound** (#209) is an FM synthesizer with the registers of the
  YM2151: 8 channels of 4 operators, an LFO, and noise (DEVICES.md
  §12). A program writes a register's number and its data in one word
  to `OPM_WRITE`, `0xFFFFFF08`, and reads the status at `OPM_STATUS`,
  `0xFFFFFF09`. A FIFO holds 64 writes, and one takes effect in each
  sample, 55930 times a second. A write to a full FIFO waits, so a
  program never polls. The chip's timers and its CSM are not there,
  and its busy flag is the FIFO's (§12.6).
- **The sample player** (#216) has `PCM_DATA`, `PCM_RATE`, and
  `PCM_STATUS` at `0xFFFFFF0A`–`0xFFFFFF0C` (§12.7): a FIFO of 4096
  stereo samples of 16 bits, played at the rate that the program sets,
  1000 to 48000 Hz, or stopped with the rate 0. An empty FIFO plays 0
  and sets the underrun flag.
- **A program resets the sound** (#220): a write of `OPM_STATUS` or
  `PCM_STATUS` with bit 31 set resets the synthesizer or the sample
  player as a start does, so that a monitor that takes over from a
  program silences both and empties their FIFOs (§12.1, §12.7). A write
  of `PCM_STATUS` with bit 31 clear clears the underrun flag alone, so
  a program that writes back the status it read never resets.
- **`0xFFFFFF08`–`0xFFFFFF0F` are no longer memory** in the emulator,
  where they were reserved words. A program that kept data there runs
  with `--no-sound`, which makes them memory again.
- **A system may leave out the sound**, or its sample player alone,
  and a program finds out from `OPM_STATUS`, whose bits 31..16 read
  `0x2151` where the sound is (§8). A system that has it mixes the two
  streams and converts their rates. NiceMonMEGA65 follows in
  MJoergen/NiceMonMEGA65#176.
- **The model defines the samples.** `emulator/test/opm_model.py`
  follows ymfm by Aaron Giles, step by step, and three tables are
  ymfm's data, so what the emulator and `hdl/` have of it is under
  ymfm's BSD 3-Clause license (README.md, License). The archives of a
  release have its notice.
- **niceemu.** `--wav FILE` writes the sound's samples to a WAV file,
  16-bit stereo at 55930 Hz, and `--pcm-wav FILE` those of the sample
  player, at the rate of its first sample. `--no-sound` makes the
  eight words ordinary memory. With `--window`, both play on the
  host's audio device; where there is none, niceemu says `niceemu: no
  sound:` and runs without.
- **`SIN`, `COS`, and `TAN` of any finite X** (#185). They gave a NaN
  from 2²⁰·π/2 on, and now reduce the argument by 1176 bits of 2/π
  (DEVICES.md §11.3). The C library's `sin`, `cos`, and `tan`, and
  their float versions, are routines of the float library, as the
  other functions are: `sin` and `cos` take 19 steps a call on the
  emulator, where 43, and `tan` 20, where 45. A program that uses
  every math function gets 880 words of C, where 5723, as musl's
  `__rem_pio2`, `__rem_pio2_large`, and kernels are gone. A few
  results from 2²⁰·π/2 on are 1 ulp from musl's.
- **Programs that call `sin`, `cos`, or `tan` are built again.** The
  labels `_nice_sin`, `_nice_cos`, and `_nice_tan` are gone, so a
  `.wasm` file built with the C library of `V3.0` that calls one of
  the three does not join: "undefined symbol '_nice_cos'". `_sin`,
  `_cos`, `_tan`, `_sinf`, `_cosf`, and `_tanf` are labels of the
  float library now, so a module that exports a function of such a
  name and uses a float cannot be joined with it (runtime/README.md).
  On a system with the FPU of `V3.0`, such as NiceMonMEGA65 until it
  follows, the new `sin` gives a NaN from 2²⁰·π/2 on.
- **The FPU is faster** (#164). The steps `PUT` and `POLE`, and a `JZ`
  that does not jump, take one cycle, where two, and a command of the
  arithmetic unit two or three fewer. With the stores of the pipelined
  core below, `float.c` takes 558644 cycles on it, where 600538, and
  315206 with `--inline-fpu`, where 354930. The FPU's ports are
  unchanged.
- **The pipelined core reports a store into the I/O range sooner.** It
  retires every store as it goes into DBUS's store register, and the
  bus accepts the store a cycle later or more. So `retire_o` reports a
  store to a device before the device sees it, as it does a store into
  memory. A system that prints console bytes beside the reports, as the
  trace writer does, holds the line of such a step until its byte has
  come (`hdl/src/trace_pkg.vhd`, contract d). Programs run as before,
  in fewer cycles.
- **A watchdog waits longer.** The FPU's longest command is `TAN` of a
  huge argument, 6108 cycles, where `DIGITS` was the longest, with
  some 3400. A write to a full FIFO holds the bus for up to 1788
  cycles at 100 MHz in the sound, and for up to 100000 in the sample
  player, at 1000 Hz. A pause and a step of the debug link wait that
  long, and so must a watchdog of the system.
- **The debug link** stays version `0x10`. A start over the link
  resets the sound and the sample player too, and both run on while
  the processor is paused, held, or halted (DEBUG.md §6).
- **Timing**, out of context on the MEGA65, in the default flow. On
  2026-11-30, the pipelined core leaves a median of 0.312 ns over the
  seven variants of `make timing-spread`, where the core of `V3.0`
  left 0.255 ns, and all seven meet the budget, where four did. It is
  a little larger: 7179 LUTs and 3208 registers at the median, where
  7090 and 3212. On 2026-11-26, the FPU leaves
  0.460 ns on its own paths, where its budget is 1.0 ns, and 0.811 ns
  in the timing flow; over the seven orders of its functions of `make
  timing-spread UNIT=fpu`, the medians are 1.026 and 0.879 ns, and the
  budget lies inside the range of both flows. It still meets 100 MHz.
  On 2026-11-29, the sound leaves 2.552 ns, 5.039 ns at its inputs,
  and 7.958 ns at its outputs, and the sample player 4.133, 5.399, and
  5.138 ns: both meet the FPU's budget, which they share.
- Zig stays 0.17.0.

**Specification and documents**

- ISA.md is unchanged.
- DEVICES.md §12 is the sound: its two words, the chip's registers,
  the writes and the samples, a reset by a program, the formulas, an example program, and
  the differences from the YM2151. §12.7 is the sample player. §4 has
  the rule for a new device's words: the I/O range holds control and
  status words, and tables go in blocks of memory outside it. §8 says
  what a system may leave out. §1.3 says that the window plays the
  sound.
- DEVICES.md §11.3 has `SIN`, `COS`, and `TAN` for any finite X, with
  the step `KX` and the table of 2/π, and §11.5 names them among the
  longest commands.
- DEBUG.md §6 and §7.3 name the sound and its sample player among the
  devices that a start resets and that do not stop.
- MICROARCH.md §8 has the sound and the sample player, with the
  longest hold of each. §5.6 has six rows that it lacked, with their
  shares in the random programs, and `hdl/test/random_stats.py` reads
  all of the section's shares (#207).
- HISTORY.md says how `sin`, `cos`, and `tan` left the C library, what
  the cycle model got wrong at a read after an I/O store (#206), and
  how the FPU's timing came to its figures.
- `decisions.md` has what was decided against: one math unit (#171),
  `K` and `PICK` of the FPU in one cycle (#164), a register between
  the core and the counters, and what the
  sound's issues dropped, such as a busy flag that a program polls,
  the chip's timers, an MP3 decoder in RTL or a device for its
  filterbank (#217), and one WAV file for both streams.
- README.md's License section names ymfm, and says what the archives
  of a release have in `licenses/`.
- The sixteenth review, `doc/review/sixteenth-repository-review.md`,
  read the documents of this release. Its findings are fixed, and
  three issues came of them: #217, #218, and #219.
- The seventeenth review, `doc/review/seventeenth-repository-review.md`,
  read `hdl/` for what the removal of the interrupts left behind. Its
  findings are fixed, and three issues came of them: #223, #224, and
  #225.

**Emulator (`niceemu`)**

- The sound and its sample player, with `--wav`, `--pcm-wav`, and
  `--no-sound`, and the probes `sound` and `pcm` (#209, #216). The
  window plays both through SDL. Without `--step-time`, they run on
  the host's time; with it, on the steps, so that a run gives the same
  file each time.
- A run with `--wav` or `--pcm-wav` that SIGINT, SIGTERM, or SIGHUP
  ends leaves a whole WAV file, with the samples up to the signal.
- The unit test of `src/opm.zig` replays the vectors of the model,
  20000 samples, and `make test` checks that a wrong vector fails it.
  `test/opm_model_test.py` checks the model's formulas, and
  `test/wav.py` the two files.
- `make ymfmcheck` compares the model with ymfm, every sample of 20
  random logs of writes. It needs git and a C++ compiler, so `make
  test` leaves it out, and CI runs it.
- `SIN`, `COS`, and `TAN` take any finite X (#185), with the step `KX`
  in the FPU's sequences, and the worst errors of the three stay below
  0.75 ulp.
- The archives of a release have `licenses/` in both builds, with the
  notices of ymfm, of Spleen, and of the code that the FPU's sequences
  follow.
- The version is 3.1.0.

**Runtime (`runtime/`)**

- The float library has `_sin`, `_cos`, `_tan`, and their float
  versions, and is 409 words, where it was 400 (#185). The C library's
  `sin.c`, `cos.c`, and `tan.c` are gone, with musl's reduction and
  kernels.
- The README's sizes and steps of the C library come from two programs
  that are kept: `make -C bench words` and `make -C bench mathsteps`
  (#205).

**Translator (`nicewasm`, `nicebuild.py`)**

- `sin`, `cos`, and `tan`, and their float versions, are imports of
  the float library, as the other math functions, so a program that
  calls one looks for the FPU at its start. The imports `nice_sin`,
  `nice_cos`, and `nice_tan` are gone (#185).
- An `i64.mul` of two words that are both sign extended, or both zero
  extended, takes one product of the math unit, `SMUL` or `UMUL`, four
  instructions, where it called `__mul64` (#222). A word is extended by
  `i64.extend_i32_s` or `_u`, a load of 4 bytes or fewer, or is a
  constant, or an `i64` local that only ever holds such words. The Helix
  MP3 decoder of #217 takes 1.62 M cycles a frame of 128 kbit/s stereo
  at 44.1 kHz, where 3.14 M, and 1.34 M with `--trust-alignment
  --byte-windows --no-bounds-checks`, where 2.92 M: it now decodes in
  real time at 100 MHz, which allows 2.61 M. The benchmarks have no
  such product, and `test/safe.zig` is a word smaller, 4908.

**Benchmarks**

- Words: `float.c` goes from 8632 to 8641, Dhrystone from 16797 to
  16806, and CoreMark from 25235 to 25244, the 9 words of the float
  library. `bench.c` stays 9869.
- Cycles on the pipelined core: `float.c` goes from 600538 to 558644,
  and from 354930 to 315206 with `--inline-fpu`, which now saves 44%.
  `bench.c` goes from 2341190 to 2333026, `hand.nasm` from 1247655 to
  1246245, Dhrystone from 2253 to 2251 a run, and CoreMark from
  1068822 to 1059426 an iteration, 0.943 CoreMark/MHz, where 0.935.
- The cycle model follows the core's stores: `hand.nasm` is 1246166
  cycles in the model, 79 fewer than the core's, where 334 (#206).
  Its averages for the FPU are `--fpu-op 16` and `--fpu-long 72`,
  where 18 and 75. They give `float.c` within 1% of the core, and
  within 4% with `--inline-fpu`.
- `make mathsteps` prints the steps of a call of each math function,
  and `make words` the sizes of the C library's parts (#205).
  `words.py` counts a `.nasm` file as it is, so `make words` prints
  the float library's own 409 words.

**FPGA cores (`hdl/`)**

- `src/opm.vhd`, with `opm_engine.vhd` and `opm_tables_pkg.vhd`, is
  the sound, and `src/pcm.vhd` its sample player (#209, #216). Each is
  a slave of the data bus, as the FPU is, with a strobe for its
  samples, which a system mixes. The generic `G_CLK_HZ` gives the
  clock: 24 to 268 MHz for the sound, and 1 to 268 MHz for the player.
  The sound takes 1451 LUTs, 774 registers, 3 block RAMs of 18 Kb, and
  1 DSP, and the player 184 LUTs, 137 registers, and 4 block RAMs of
  36 Kb.
- `tb_opm` replays the model's vectors on the sound, each of 20000
  samples with two resets by a program, and `tb_pcm` checks the player.
  `formal/opm.sby` and `formal/pcm.sby` prove the ports and the FIFOs of
  both (#219): each request gets one ACK, in order, and a held write
  ends at the next sample. The sound's engine and sample clock are free
  stand-ins in the proof, under the new generic `G_FORMAL`, and
  `G_FIFO_BITS` makes the FIFOs short for the covers.
- The pipelined core retires every store as it goes into DBUS's store
  register, where one into the I/O range waited in WRITE until the bus
  accepted it, so such a store costs no cycle more than one into
  memory, and a read loads right behind it. No device needs the wait
  since the timer went. The trace writer holds the line of a step that
  stored to the console until its byte has come, and the end of the
  run likewise.
- A store that finds DBUS's store register full waits in WRITE before
  it begins (#225). It checked its watchpoints while it waited, so the
  pipelined core could stop before a store that hit one, and again
  after it, since `V2.0`. `test/storewatch.nasm` stops after two
  stores in a row on a stalling memory. The change also takes back
  most of the LUTs that the core gained with the stores' retire.
- A data read behind a skipped control word does not wait a cycle for
  SR on the pipelined core: a control word halts or changes nothing.
- The FPU keeps the start of a function, and X and Y, in registers
  (#194, #211), runs its steps faster (#164), and reduces a huge
  argument of `SIN`, `COS`, and `TAN` (#185). It takes 10090 LUTs and
  2919 registers, where 10045 and 2760. `formal_fpu` proves that the
  two registers hold the top of the stack.
- `make timing` takes `UNIT=opm` and `UNIT=pcm`, with a budget for
  each, and `make timing-spread` takes `UNIT=fpu`, which builds the
  FPU with its functions in seven orders in the ROM.
- The random runs give niceemu `--no-sound`, as `tb_core` has no
  sound.
- hdl/README.md has the timing of this release, the cycles of each
  command of the FPU, and what each unit takes.

**Release**

- `release.py check` runs `make timing` for four units: the core, the
  FPU, the sound, and the sample player. `release.py figures` checks
  the cycles of the two float runs too.
- CI has a job `ymfm`, which runs `make ymfmcheck`, and `release.py
  ci` waits for it as for the others.
- RELEASE.md step 2.4 names the two checks that no gate runs, `make -C
  bench words` and `mathsteps`.

## V3.0 (2026-11-25)

NICE has no interrupts (#162): IRQ, NMI, `INT`, `RTI`, and `WAIT` are
gone, with the timer, the console's receive interrupt, and the hidden
state but `halted`, and a program polls. A jump or a call to an address
takes one word (#192): `JMP`, `JMPR`, and `CALL` are the control
commands 4, 5, and 6, with a distance of 21 bits, and a translated
program has 17% to 20% fewer words. The debug link is version `0x10`,
a new major.

**Upgrade notes.**

- **NICE has no interrupts** (#162): no IRQ, no NMI, no `INT`, `RTI`,
  or `WAIT`, no vector table, and no hidden state but `halted`. ISA.md
  §7 says why, and what polling costs. A program that used them polls.
  `RTI`, `INT`, and `WAIT` are errors in niceasm, "NICE has no
  interrupts", and their words, the control commands 1 to 3, are
  reserved and halt the processor.
- **SR bits 31, 30, and 23..0 are F1, F0, and U**, storage for
  software, where they were I, E, and VBASE. The conditions are `?F1`
  and `?F0`. niceasm still takes `?I` for `?F1`, and `?E` and `?M` for
  `?F0`, and nicedis prints the new names. The hardware no longer
  writes bit 31.
- **`JMP`, `JMPR`, and `CALL` with an address are one word** (#192),
  with a signed distance of 21 bits from the next instruction, 2²⁰
  words either way. A target out of reach is an error in niceasm, and
  the source then writes the long form, which reaches any address:
  `MOVE PC, label`, after `ADD @--SP, 2, PC` for a call. Every label
  after a jump or a call moves down, so a program that counts on the
  size of a jump must change: a table of `JMP label` entries has one
  word an entry, where it had two, and code that reads or patches the
  constant word of a jump writes `MOVE PC, label`. `JMPR label` is no
  longer `ADD PC, PC, offset`.
- **`CALL` pushes through R13**, which the hardware gave no meaning
  before. A call of a label is one step, where it was two, so the step
  count of a program falls by one for each such call.
- **Old and new binaries.** A `.bin` file of `V2.6` without `RTI`,
  `INT`, or `WAIT` runs unchanged, as the long forms are ordinary
  instructions. One with them halts there, with "reserved control
  instruction". A `.bin` file of `V3.0` halts on an emulator or a core
  of `V2.6` at the first one-word jump or call that it runs.
- **NiceMonMEGA65** follows in MJoergen/NiceMonMEGA65#169 and
  MJoergen/NiceMonMEGA65#172. Its releases up to `V2.6` have an older
  core, where a program of `V3.0` halts so, and serve the debug link
  in version 8 or older, on which the tools of `V3.0` stop (DEVICES.md
  §8). The tools of `V2.6` work with its `V2.6`.
- **The devices.** The timer at `0xFFFFFF10`–`0xFFFFFF1F` and the
  console's receive interrupt at `0xFFFFFF02` are gone, and their
  words are reserved for I/O: ordinary memory in the emulator. The
  interrupt counter is gone, and `0xFFFFFF52` and `0xFFFFFF53` read 0.
  DEVICES.md keeps §1.9 and §4 as short sections, so that the other
  sections keep their numbers.
- **niceemu** has no `--irq`, `--nmi`, or `--no-timer-irq`. Its trace
  has no interrupt entries, and its report no pending requests. A run
  ends with `HALT`, a reserved control word, or the step limit, and a
  skip of `TIME_SKIP` has no early end.
- **The debug link is version `0x10`**, major 1 (DEBUG.md §9). The
  registers `0xFFFFFFD0`, `0xFFFFFFD1`, and `0xFFFFFFD7` read 0 and
  take no write, bits 6 to 10 of the control register read 0, and the
  halt reasons 3 and 4 do not occur. A host of version 8, such as
  nicedbg of `V2.6` or a board's tools, stops on it, and nicedbg of
  `V3.0` stops on a system of major 0. nicedbg has no `nmi`.
- **Both cores lose ports**: the NMI and IRQ requests, `waiting_o`,
  `wstep_o`, and the hidden state, `in_service_o`, `after_rti_o`,
  `saved_pc_o`, and `saved_sr_o`. `timer.vhd`, `console_irq.vhd`, and
  `irq_merge.vhd` are gone, and `debug_link.vhd` loses its ports for
  the wait, the hidden state, the pending requests, and the NMI
  request. A system takes them out where it instantiates the core and
  the link.
- **Timing**, out of context on the MEGA65 on 2026-11-25. With 4
  breakpoints and 4 watchpoints, as the boards have, the pipelined
  core meets its budget in the default flow: the clock has 0.291 ns
  left, the inputs 2.374 ns, and the outputs 2.240 ns. Over the seven
  counts of breakpoints and watchpoints of `make timing-spread`, the
  budget is met in four, in either flow, and one, 2 breakpoints and 4
  watchpoints, misses the clock of 10 ns by 5 ps in the default flow.
  That flow's medians, 0.255, 2.379, and 2.246 ns, differ from those
  of `V2.1` by less than one run varies. The FPU is unchanged: it
  misses its budget out of context as in `V2.4`, with +0.424 ns where
  the budget is 1.0 ns, and still meets 100 MHz.
- **The demo's self-test has no timer test**, and its image changes
  with the one-word calls, so a board that keeps the demo in its ROM
  builds the ROM again.
- Zig stays 0.17.0.

**Specification and documents**

- ISA.md §7 is "No interrupts": why NICE has none, and what polling
  costs. §1.3 names the SR bits F1, F0, and U, and §1.4 leaves
  `halted` as the only hidden state. §5.3 has the control class with
  `HALT`, `JMP`, `JMPR`, and `CALL`, and the reserved commands 1 to 3
  and 7 to 31. §1.2 gives R13 its one meaning in the hardware. §9 and
  §10.1 have the one-word forms beside the long ones, and Appendix B
  the departures from the sources (#162, #192).
- DEVICES.md has no timer and no receive interrupt. §3 has no
  interrupt counter, and its jump and store counters count the
  one-word forms. §8 says what a board of an older release does with
  a program and a debugger of `V3.0`, and that NiceMonMEGA65 has the
  blocks and arrows of the character ROM from its `V2.6` on (#208).
- DEBUG.md describes version `0x10`, and §9 says what a host does on
  another major.
- MICROARCH.md is without the interrupts, and has the one-word forms
  in DECODE, which redirects FETCH from the instruction word, never
  predicts a `JMP`, and predicts a backward `JMPR` with a condition
  as taken.
- HISTORY.md says how the interrupts went and how the jump and the
  call of one word came, with the figures of both. `decisions.md` has
  the ideas that the two dropped, and the proof of the whole core for
  every cycle (#59).
- README.md's worked example is `hello.nasm` as the tools print it
  now, and `doc/check_readme.py` compares its listing and its outputs
  with them in `make -C doc/intro test`.
- The slides have `poll.nasm` in place of `irq.nasm`, a slide "No
  interrupts", and the control class with `JMP`, `JMPR`, and `CALL`.
  `hello.nasm` calls its `PUTS` with `CALL`, and returns with `RET`.
- The fifteenth review, `doc/review/fifteenth-repository-review.md`,
  read the documents of this release. Its findings are fixed.

**Assembler (`niceasm`, `nicedis`)**

- `JMP`, `JMPR`, and `CALL` with an address assemble to one word, and
  a target out of reach is an error that gives the distance and the
  reach. `JMP` and `CALL` with a register or a memory operand are the
  instructions they were (#192).
- `RTI`, `INT`, and `WAIT` are errors, and cannot be labels or `.EQU`
  names. `?F0` and `?F1` are conditions, with `?E`, `?M`, and `?I` as
  their old names (#162).
- nicedis decodes the three one-word forms, prints `?F0` and `?F1`,
  and shows the words of the old `RTI`, `INT`, and `WAIT` as `.DAT`,
  "reserved control word". It names the target of a one-word jump or
  call by its label wherever the label lies, also below address 16,
  where a constant stays a number.

**Emulator (`niceemu`)**

- The interrupts, the timer, and the console's receive interrupt are
  gone, with their options, their trace lines, and the halts for
  `INT` inside an interrupt routine and `RTI` outside one (#162).
- It runs the one-word `JMP`, `JMPR`, and `CALL`, with the probes
  `short` and `shortfar`, the second at both ends of the reach (#192).
- The usage text of `--symbols` and `--stack` names the step limit,
  at which both act too.
- The version is 3.0.0.

**Debugger (`nicedbg`)**

- It speaks major 1 of the link, and stops on another major with a
  message that gives the version it found. `nmi` is gone, and `status`
  shows no wait and no hidden state (#162).
- `d` and the line after a step show the one-word forms, with the
  label of a target.

**Runtime (`runtime/`)**

- The routines call and jump in one word, so each takes a step fewer
  for each call in it, and the comments give the new counts. The
  float library is 400 words, where it was 483.
- ABI.md gives the call as `CALL label`, with the long call for a
  label out of reach, and has no rules for interrupt routines.

**Translator (`nicewasm`, `nicebuild.py`)**

- The output's jumps and calls are one word (#192). From a memory of
  2¹⁹ reserved words on, which is 32 pages, a jump or a call to a
  label outside the module keeps the long form, as the files joined
  after the module lie after the memory. A hand-written file joined
  with `--asm` after such a memory writes the long forms itself.

**Benchmarks**

- Words: `bench.c` goes from 11878 to 9869, Dhrystone from 20886 to
  16797, CoreMark from 30648 to 25235, and `float.c` from 10550 to
  8632.
- Cycles on the pipelined core: `bench.c` goes from 2351494 to
  2341190, `hand.nasm` from 1252613 to 1247655, Dhrystone from 2278
  to 2253 a run, and CoreMark from 1078661 to 1068822 an iteration.
  The speed is the same to within the alignment of the jump targets.
- `words.py` takes `--options`, and `make words` also prints the
  benchmark's size with the flags for speed, 7589 and 5445 words.

**Demo (`demo/`)**

- The self-test has no test of the timer's interrupt, and the demo's
  code has the one-word jumps and calls, so the counts on its screens
  are lower.

**FPGA cores (`hdl/`)**

- Both cores are without the interrupts (#162) and run the one-word
  `JMP`, `JMPR`, and `CALL` (#192). The pipelined core has 7090 LUTs
  and 3212 registers at the median of `make timing-spread`, where it
  had 7642 and 3225.
- The performance counters have no interrupt counter. The fetch
  statistics have 14 causes of a cycle and four of a flush, where they
  had 15 and five, and the retire log the letters `a` to `n` and `A`
  to `D`.
- `make sweep` and `make strides`, the interrupt sweeps, are gone, and
  `make test` takes 5 minutes in GHDL on 20 CPUs, where it took 13
  (#196).
- hdl/README.md has the timing of this release, both flows of
  `make timing-spread`, and `SPREAD` of `timing_budget.py` their
  ranges.

**Release**

- `make slow` has no interrupt sweeps. It takes 4 minutes in nvc on
  20 CPUs, and 57 with `SIM=ghdl`.
- `release.py preflight` sees a sentence that waits for a closed
  issue when a short clause stands between the "yet" or the "until"
  and the issue, and warns of a tag of NiceMonMEGA65 that the table
  of board tags lacks.

## V2.6 (2026-11-23)

The character ROM has blocks and arrows at `0x80`–`0x99`, which were
blank (#204), so that a program that draws a large clock, a wind
arrow, or a picture of half blocks needs no font RAM.

**Upgrade notes.**

- **`0x80`–`0x99` of the character ROM are no longer blank** (#204).
  The code of each glyph is the low byte of its Unicode code point:
  the blocks U+2580–U+258F at `0x80`–`0x8F`, and the arrows
  U+2190–U+2199 at `0x90`–`0x99`. `0x9A`–`0x9F`, `0x7F`, and
  `0x00`–`0x1F` stay blank. A program that shows ISO 8859-1 text, or
  that copies the ROM into the font RAM and writes its own glyphs from
  `0x80`, shows the same as before.
- **The word at `0xFFFE3000`**, row 0 of `0x80`, reads `0xFFFF` in a
  ROM with these glyphs, and 0 in one without, so a program can tell.
  NiceMonMEGA65 follows in MJoergen/NiceMonMEGA65#171, and until then
  its ROM has them blank.
- `hdl/src` has the same files and the same ports, and nothing in
  `hdl/` changes, so the timing is that of `V2.4`: the core meets its
  budget, and the FPU misses its budget out of context as in `V2.4`,
  with +0.424 ns on its own paths in the default flow, where the budget
  is 1.0 ns. It still meets 100 MHz. The address map is that of `V2.5`.
  The debug link stays version 8, and Zig stays 0.17.0.

**Specification and documents**

- DEVICES.md §1.8 has the glyphs, the rows of the blocks, and the word
  at `0xFFFE3000`, and §8 says that NiceMonMEGA65's ROM does not have
  them yet (#204).
- DEVICES.md §8 and demo/README.md say that NiceMonMEGA65 shows 28
  rows and 160×112 pixels from its `V2.5`, where they said that it shows
  25 and 160×100 until MJoergen/NiceMonMEGA65#157.
- The note on the font's license in README.md names the four diagonal
  arrows, which are not Spleen's.

**Emulator (`niceemu`)**

- `font/gen_font.py` takes 22 of the 26 glyphs from Spleen 2.2.0 by
  their code points, and draws the four diagonal arrows, which Spleen
  lacks, from the rows of ↗. `src/font.zig` is generated again. The
  probe `font` reads rows of the new glyphs (#204).
- The version is 2.6.0.

**Demo (`demo/`)**

- Its screen of the 256 characters shows the new glyphs. Its code and
  its screens are unchanged.

**Benchmarks**

- The figures are those of `V2.4`: neither the cores, the translator,
  nor the benchmarks change.

## V2.5 (2026-11-21)

The emulator's screen has 28 rows of 80 characters, where it had 25, and
its chunky mode 160×112 pixels, in a window of 1280×896 (#203). On
NiceMonMEGA65's display of 1280×1024, the 28 rows and the debugger's
strip of 4 fill the 1024 lines. nicedbg has `add_options()` and `run()`,
for a front end that runs it as one of its subcommands (#202).

**Upgrade notes.**

- **The screen has 28 rows** (#203): 2240 words,
  `0xFFFF0000`–`0xFFFF08BF`, and the chunky mode 160×112 pixels, 17920
  words to `0xFFFF45FF`. It is a change of the address map of
  DEVICES.md: the words `0xFFFF3E80`–`0xFFFF45FF` were ordinary memory
  after the screen, and now show. A program written for 25 rows runs
  unchanged and leaves the last 3 blank, and a picture of 100 rows of
  pixels leaves the last 12 as they are. No register tells the rows.
  The board follows in MJoergen/NiceMonMEGA65#157: until then it shows
  25 rows and 160×100 pixels, and a program written for more loses the
  rest there.
- **`nice_screen_clear` writes 2240 words in 6722 steps**, where it
  wrote 2000 in 6002, so an expected step count of a program that calls
  it grows by 720. `NICE_SCREEN_ROWS`, `screen_rows`, and `SCREEN_ROWS`
  are 28, and `NICE_PIXEL_ROWS`, `pixel_rows`, and `PIXEL_ROWS` 112.
- **`--screen` prints up to 28 rows.** A screen that uses rows 0 to 24
  prints as before, as the blank rows at the bottom are dropped. In the
  chunky mode the line is `Screen: 160x112 pixels`, which changes every
  expected output of the mode, and `--color` prints up to 56 lines of
  pixels.
- **`-2004` keeps the 25 rows**, the 160×100 pixels, and the window of
  1280×800, as 28 rows at `0x400` would reach into the words after the
  screen of 2004, which are the program's.
- **The demo's typewriter and key codes reach row 27.** Its image
  changes, so a board that keeps the demo in its ROM builds the ROM
  again. A board that shows 25 rows hides the last 3, and the cursor
  once it is there.
- `hdl/src` has the same files and the same ports, and nothing in
  `hdl/` changes, so the timing is that of `V2.4`. The debug link stays
  version 8, and Zig stays 0.17.0.

**Specification and documents**

- DEVICES.md §1.1, §1.3, §1.4, §1.10, and its address map have the 28
  rows, the 160×112 pixels, and the window of 1280×896, with the sizes
  of `-2004` beside them (#203).
- DEVICES.md §8 says that NiceMonMEGA65 has the chunky mode on the
  MEGA65 from its `V2.3`, where it said that the board has none, and
  that the board shows 25 rows and 160×100 pixels until
  MJoergen/NiceMonMEGA65#157.
- doc/review/decisions.md: no register tells the size of the screen,
  the chunky mode does not stay 160×100, and `-2004` does not get 28
  rows (#203).
- doc/review/fourteenth-repository-review.md reviews the documents of
  this release.

**Emulator (`niceemu`)**

- The screen, the chunky mode, and the window are as above (#203).
  `doc/window.png` is retaken at 1280×896.
- `make window-test` runs the unit tests of the window with `DISPLAY`
  and `WAYLAND_DISPLAY` unset. One of them opens a window of each size
  on SDL's dummy video driver, and checks its size and what it shows.
- The version is 2.5.0.

**Runtime (`runtime/`)**

- `nice_screen_clear`, `nice_screen_put`, and the constants of `nice.h`,
  `nice.zig`, and `nice.rs` follow the 28 rows and the 112 rows of
  pixels (#203).

**Debugger (`nicedbg`)**

- `nicedbg.add_options()` adds nicedbg's options to a parser, and
  `nicedbg.run()` runs on what it parses (#202). `main()` is the two on
  a parser of its own, and takes what it took. `nicedbg.DESCRIPTION` is
  the sentence that `nicedbg.py --help` prints: "An interactive debugger
  on the debug link of doc/DEBUG.md.", where it printed "nicedbg: an
  interactive debugger on the debug link of doc/DEBUG.md."

**Demo (`demo/`)**

- The typewriter has 18 rows, where it had 15, and the key codes 20,
  where they had 17 (#203). The other demos keep their layout.

**Benchmarks**

- The figures are those of `V2.4`: neither the cores, the translator,
  nor the benchmarks change.

**Release**

- `release.py preflight` warns of a document that waits for an issue of
  another repository, with "yet" or "until" before it, when that issue
  is closed. A warning fails nothing.

## V2.4 (2026-11-19)

The FPU's `DIGITS` rounds its digits once, so they are those of C's
`%.*e` (#200). The demo's F11 tests the RAM up to `0xCFFF`, which leaves
the top 12K words of a board to its monitor (#195). `make -C hdl test`
takes 13 minutes in GHDL, where it took 19, and keeps the load of the
machine within `-j` (#193, #197).

**Upgrade notes.**

- **`DIGITS n` gives another last digit for about 1% of the values**
  (#200), in the emulator and in `hdl/src/fpu.vhd`. With 15 digits,
  -41610939429.713050842 gave the digits 416109394297130, and now gives
  416109394297131, as C does. The digits are |X| · 10^k rounded once,
  ties to even, where `SCALE10` rounded to a binary64 value first, and
  `NEAREST` then rounded that. An expected output with such a digit
  changes. The board follows in MJoergen/NiceMonMEGA65#154.
- **The demo's F11 tests 8192 words**, `0xB000`–`0xCFFF`, where it
  tested the 12288 up to `0xDFFF` (#195). Its image and the text of its
  screen change, so a board that keeps the demo in its ROM builds the
  ROM again.
- **The FPU misses its timing budget out of context, as in `V2.3`.** On
  the MEGA65 it leaves +0.424 ns on its own paths in the default flow
  and +0.330 ns in the `timing` flow, where the budget is 1.0 ns and
  `V2.3` left +0.364 ns and +0.811 ns. It still meets 100 MHz. The
  worst path is from the operation of the arithmetic unit to its
  multiplier in the default flow, and from the top of the stack to the
  start of the arithmetic unit in the `timing` flow. The functions of
  `V2.3` took the margin (#194), and the six new states of `DIGITS`
  are the only change to the FPU since. It takes 10045 LUTs and 2760
  registers, where it took 9536 and 2698. A board checks its own build.
- `hdl/src` has the same files and the same ports: only `fpu.vhd`
  changes. The debug link stays version 8, and Zig stays 0.17.0.

**Specification and documents**

- DEVICES.md §11.3: the digits of `DIGITS n` are |X| · 10^k, with
  k = n − 1 − e, rounded once to a whole number, ties to even (#200).
  They are those of a correctly rounded conversion for every k from −22
  to 22, which for 15 digits takes |X| from about 10^−8 to 10^37, and
  beyond unless the product is within 2^−46 ulp of a halfway point.
- DEVICES.md §11.3: `IDIV` and `MOD` divide the 32-bit integers, where
  the section said that the datapath does them as `DIV` and `TRUNC`
  (#199), and `IDIV` of −2³¹ by −1 is named as the one result of a word
  operator that is no signed 32-bit integer. The FPU does as before.
- doc/review/decisions.md: `IDIV` of a nonzero value by 0 stays
  invalid, and gives no infinity (#198).

**Emulator (`niceemu`)**

- `DIGITS` rounds once (#200). `test/fpu_model_test.py` checks the
  model's digits against Python's `%e`, digit for digit, and the values
  of the issue and three exact ties are hand-checked vectors.
- The version is 2.4.0.

**FPGA cores (`hdl/`)**

- `fpu.vhd` rounds `DIGITS` once, with six more states and no new
  arithmetic (#200). The slowest `DIGITS` that a scan found takes 3372
  cycles, where it took 3365, and `tb_fpu` bounds it at 4050.
- `tb_fpu` replays the FPU's vectors in 8 shares in parallel,
  `run/fpu/1` to `run/fpu/8`, in 86 seconds together, where its one run
  took 10 minutes in GHDL (#193).
- The interrupt sweeps and `make programs` take a token from make's
  jobserver for each simulation (#197), so `make test` runs as many
  simulations at once as `-j` says, also under the top-level `make
  test`: a load of 20 to 26 on 20 CPUs, where it reached 100. `make -n`
  prints the sweeps and `make programs`, and does not run them.

**Benchmarks**

- The figures are those of `V2.3`: neither the cores, the translator,
  nor the runtime changes.

**Demo (`demo/`)**

- F11 tests the 8192 words from `0xB000` to `0xCFFF` (#195), and its
  screen names them.

## V2.3 (2026-11-17)

The FPU has the functions of `math.h`, `SIN` to `HYPOT`, each a sequence
of its own commands, in the emulator and in `hdl/src/fpu.vhd` (#182,
#183). The C library's `math.h` runs on them, and the float library in
software is gone (#184). A program that uses floats checks for the FPU
at its start, and traps with code 9 without it (#179). The emulator's
screen has a chunky mode of 160x100 pixels (#187). niceasm takes spaces
in an expression (#174), the runtime names the screen's colors (#175), a
heap works in a memory with only its start reserved (#168), the C
library has `scanf` without floats (#177), and the Enter key is CR in
nicedbg's console and ends a line in the runtime (#189, #191).

**Upgrade notes.**

- **The float library in software is gone** (#184): `runtime/float.zig`,
  `float.wasm`, and the generated `float.nasm`, `--no-fpu` of nicewasm
  and nicebuild, `make -C runtime float.nasm`, and `NO_FPU=1` in the
  Makefiles of the runtime, the C library, and the benchmarks. A program
  that uses floats runs only on a system with the FPU. Its start-up code
  checks for it and traps with code 9 (#179), where in `V2.2` it
  computed wrong results. The check writes `0xFFFFFF88`, `0xFFFFFF8C`,
  and `0xFFFFFF8D`, which lie in the range of the screen's registers on
  a NiceMonMEGA65 before its `V2.2`. `niceemu --no-fpu` stays.
- **The functions of `math.h` have other bits** (#184). `log`, `log2`,
  `exp`, and `pow` follow fdlibm and FreeBSD where they followed musl,
  so `exp(1)` is the double above e. The float functions round a
  binary64 result, so `acosf(-1)` and `atanf` of an infinity are the
  nearest floats. `exp2` and `hypot` are new. The library defines the
  label of each, such as `_pow`, so a program that uses floats and
  exports a function of such a name no longer assembles. A program
  without floats does.
- **niceasm reads a line with a comma by its commas only** (#174).
  `ADD R1 R2, R3` is an error now, and `.DAT 1 +5, 3` is two words, 6
  and 3, where it was three.
- **The console's Enter key is CR** (#189, #191). nicedbg's console
  sends CR where it sent LF, and `fgetc`, and so `getchar`, `fgets`,
  and `scanf`, return a CR as `'\n'` and a CR LF as one `'\n'`. A program
  that read the bytes of `stdin` as they came has `nice_getc` for that.
  `readLine` and `read_line` end a line at a lone CR too.
- **The emulator's screen is 16000 words** (#187),
  `0xFFFF0000`–`0xFFFF3E7F`, and `0xFFFFFF87` is the screen's mode word,
  where it was reserved and kept any value: a write of a value other
  than 0 and 1 now writes 0. `--no-screen-mode` makes it memory again,
  and the runs that compare a core with the emulator pass it.
- **`hdl/src` has a new file, `fpu_seq_pkg.vhd`**, which `fpu.vhd`
  needs: a build that lists the files, as NiceMonMEGA65's `core.mk`
  does, adds it after `fpu_pkg.vhd`. The FPU takes 5.5 block RAMs with
  it, where it took none.
- **The FPU misses its timing budget out of context.** On the MEGA65 it
  leaves +0.364 ns on its own paths in the default flow and +0.811 ns
  in the `timing` flow, where the budget is 1.0 ns and `V2.2` left
  +1.276 ns and +1.097 ns. It still meets 100 MHz. The worst path, from
  the top of the stack to the data of a read, is none that the
  functions touch: the same ROM with one function at another address
  leaves +0.898 ns, so the figure follows the placement
  (hdl/README.md, #194). A board checks its own build.
- `0x1E` and `0x1F` of the FPU are `XMUL` and `CHOP`, and `0x40`–`0x4F`
  the functions, where they set the invalid flag. `SINH` to `ATANH`,
  `0x50`–`0x55`, which DEVICES.md named in `V2.2`, are not defined.
- nicewasm takes the imports `nice.heap_end` and `nice.grow` (#168), and
  `malloc` and the heaps of `nice.zig` and `nice.rs` use them. A module
  built against the runtime of `V2.3` does not translate with the
  nicewasm of `V2.2`.
- nicedbg's `help` prints one line for each command (#190), which a tool
  that reads it must follow (MJoergen/NiceMonMEGA65#143).
- The demo joins `runtime/colors.nasm` (#175), so a build that joins
  `demo.nasm` by itself needs the file too.
- `bench/words.py` has no `--library`.
- The debug link stays version 8, and Zig stays 0.17.0.
- The board follows in MJoergen/NiceMonMEGA65#150.

**Specification and documents**

- DEVICES.md §11.3: the functions `SIN`, `COS`, `TAN`, `ASIN`, `ACOS`,
  `ATAN`, `ATAN2`, `LN`, `LOG2`, `LOG10`, `EXP`, `POW2`, `POW`, and
  `HYPOT`, among `0x40`–`0x4F` (#182). Each is a sequence of the FPU's
  commands that follows a C source, musl's, fdlibm's, or FreeBSD's,
  operation by operation, and the section names the source, the bound
  of its error, and the values it needs on the stack above its
  operands. `SIN`, `COS`, and `TAN` take an operand below 2^20 · π/2,
  and give a NaN beyond. All are within 1 ulp, but `HYPOT`, within
  1.1, and `ATAN2`, within 1.6, whose bits are musl's. `POW` leaves out
  the series of `e_pow.c` for a Y next to 1, which is up to some 700
  ulp off for an |X| above 2^31, and takes its general path there.
- DEVICES.md §11.3: `XMUL`, a product and then its error, and `CHOP`,
  which clears the low word of X (#182).
- DEVICES.md §11.3: a proven bound for `SCALE10` beyond k = 22, in
  `doc/review/scale10-bound.md`, where it gave only what samples showed
  (#181).
- DEVICES.md §11.5: the times of the functions in the FPGA
  implementation, and that a program with floats is joined with all of
  `float_fpu.nasm`, 483 words.
- DEVICES.md §1.10: the screen's mode word at `0xFFFFFF87`, 0 for the
  text and 1 for 160x100 pixels, a word each at
  `0xFFFF0000` + 160 y + x, colored by bits 31..20 (#187). A write of a
  mode that a system lacks writes 0, so a program reads back what it
  wrote.
- DEVICES.md §8: NiceMonMEGA65 has the FPU from its `V2.2` on, at
  `0xFFFFFF88`–`0xFFFFFF8F`, and serves version 8 of the link (#188).
- ISA.md §10.1, §10.2, and Appendix B: on a line with a comma, only
  commas separate the operands, and an operand may hold spaces around a
  `+` or a `-`, and after a `*` (#174).
- WASM.md: trap code 9, no FPU, and the check at the start (#179); the
  imports `nice.heap_end` and `nice.grow` (#168). It no longer names a
  float library in software.
- doc/review/decisions.md: no C compiler that targets NICE (#66), no
  linker or split C library (#67), no step counter on the debug link
  (#147), no C library that prints 15 digits with the FPU (#186), and
  nicebuild keeps the whole memory of a program (#168).
- doc/review/thirteenth-repository-review.md, a review of the documents
  and the tests before this release, with its findings resolved.

**Assembler (`niceasm`)**

- An operand may hold spaces: `MOVE R1, end - data`, `JMP end + 2`,
  `N .EQU 2 + 3` (#174). An instruction or directive of one operand
  takes all of its words. A product has no space before its `*`, which
  starts a comment at the start of a word.

**Emulator (`niceemu`)**

- The FPU's functions (DEVICES.md §11.3), with `XMUL` and `CHOP`. The
  steps are in `src/fpu_seq.zig`, which `test/fpu_seq.py` writes from
  programs in a subset of Python, and `make test` checks that it is
  current. The reference model runs the same steps, and its directed
  vectors run every step of the functions and take every jump both
  ways.
- The unit test replays the FPU's vectors whenever they change. Zig
  took the run from its cache when only the vectors had changed, and
  `build.zig` now names the file as an input of the run.
- The chunky mode of the screen (#187): the window draws each pixel as
  a block of 8x8, `--screen` prints the size, and `--color` the pixels,
  two rows to a line. `--no-screen-mode` makes the mode word memory.
- A trap with code 9 is named "no FPU".
- The version is 2.3.0.

**Debugger (`nicedbg`)**

- The console passes the keys as typed, so Enter is CR, as in the
  emulator's window and on a board's UART (#189). It prints its first
  line once the terminal's modes are set.
- `help` prints one line for each command, with its arguments and its
  short name (#190).

**Runtime (`runtime/`)**

- `math.h` on the FPU (#184): `acos`, `asin`, `atan`, `atan2`, `exp`,
  `exp2`, `fmod`, `hypot`, `ldexp`, `log`, `log10`, `log2`, `pow`,
  `round`, and `scalbn`, and their float versions, are routines of
  `float_fpu.nasm`. `sin`, `cos`, and `tan` use the FPU below
  2^20 · π/2, and musl's reduction from there. A program that uses all
  the functions gets 7268 words of them, where it got 23413, and `sin`
  takes 43 steps on the emulator, where it took 670.
- The C library has `iscanf`, `fiscanf`, `siscanf`, and their `v`
  forms, which read no floats, so that a program that calls only them
  is joined without the float library (#177).
- `colors.nasm`, `nice.h`, `nice.zig`, and `nice.rs` name 15 colors of
  the screen, each as a foreground and as a background (#175), and the
  last three name the screen's mode word, its two modes, and the size
  in pixels.
- A line ends at CR too (#191): in `fgetc` and what reads through it,
  and in `readLine` and `read_line`.
- `malloc`, and the heaps of `nice.zig` and `nice.rs`, work in a memory
  with only its start reserved, and take a memory that ends before the
  heap starts as an empty heap (#168).
- `trapmsg.nasm` names code 9 "no FPU".

**Translator (`nicewasm`, `nicebuild.py`)**

- `___wasm_start` checks for the FPU in a module that uses a float
  instruction or imports a function of `math.h`, and traps with code 9
  without it (#179). The check takes 16 words.
- The imports `nice.heap_end`, the end of the memory in bytes, and
  `nice.grow`, which is `memory.grow` where the memory can grow and −1
  where only its start is reserved (#168).
- nicebuild joins the float library only for a label that the program
  uses and does not define, so a program without floats may have a
  function named `log` or `round`.
- `fuzz.py` and `diff_fuzz.py` make modules with floats (#180), and
  `diff_fuzz.py` runs its seeds in parallel.

**FPGA cores (`hdl/`)**

- `fpu.vhd` runs the functions from a ROM of steps and a ROM of
  constants, in `src/fpu_seq_pkg.vhd`, which `emulator/test/fpu_seq.py
  --vhdl` writes, and `make test` checks that it is current (#183). A
  step that is a command runs the states of that command, so a function
  gives the bits of the emulator. The ROM of steps has 5100 words,
  and there are 185 constants. The FPU takes 9536 LUTs and 5.5 block
  RAMs, where it took 9239 and none.
- `tb_fpu` replays the functions' vectors, bounds the cycles of each
  function 20% above the slowest operand that a scan found, and resets
  the FPU at 50 distances into a `POW`. The probe `fpufunc` runs the
  functions on both cores against the emulator. A property says that a
  reset leaves no function running.
- `make programs` makes 911 programs and runs 643, where it ran 610:
  the float modes of `fuzz.py` and the new tests.

**Benchmarks**

- `bench.c` runs the same instructions in its phases. The heap's new
  imports move its code, and the estimate is 2351155 cycles, 0.5% more
  than in `V2.2`; the pipelined core takes 2351494. Dhrystone takes 2278
  cycles a run on the pipelined core, 0.249 DMIPS/MHz, where it took
  2276, and CoreMark 1078661 cycles an iteration, 0.927 CoreMark/MHz,
  where it took 1065384. `float.c` takes 617442 cycles, and 355798 with
  `--inline-fpu`, as before.
- The figures of the float library in software are in HISTORY.md.

**Demo (`demo/`)**

- The demo names its colors with `runtime/colors.nasm`, which its
  Makefile joins (#175). Its image is the same, word for word.

## V2.2 (2026-11-14)

A floating-point unit, the FPU of DEVICES.md §11, holds a stack of 16
binary64 values, in the emulator and in `hdl/src/fpu.vhd`, and the float
library and nicewasm use it (#161). It meets 100 MHz on the MEGA65 out of
context (#172). A program may reserve only the start of its memory, with
`--memory-bytes` (#165). `doc/SYSTEM.md` is `doc/DEVICES.md` (#166). The
emulator has `TIME_SKIP` (#170), and the C library printf without floats
(#173).

**Upgrade notes.**

- **`nicebuild.py` joins `runtime/float_fpu.nasm`**, where it joined
  `float.nasm`. A program that uses floats now needs the FPU. It does not
  look for it, and on a system without one it computes wrong results and
  reports nothing (DEVICES.md §8, #179). `--no-fpu` joins the float
  library in software, as before. NiceMonMEGA65 has no FPU yet
  (MJoergen/NiceMonMEGA65#136), so a program for it with floats is built
  with `--no-fpu`. The tests of the runtime and the benchmarks take
  `NO_FPU=1` for the same.
- **`0xFFFFFF88`–`0xFFFFFF8F` are the FPU**, where they were words
  reserved for I/O that the emulator kept as memory. `niceemu --no-fpu`
  makes them memory again. With `--step-time`, a write to `0xFFFFFF5F`,
  `TIME_SKIP`, skips time, where it was ignored.
- **nicewasm's `--library-memory` and `--ram-bytes` are gone**, and so is
  nicebuild's `--ram-bytes`: `--memory-bytes` replaces all three.
  `nicebuild.py --ram` now takes a program that uses floats, unless with
  `--no-fpu`.
- **`doc/SYSTEM.md` is `doc/DEVICES.md`** (#166), with the same section
  numbers. A link to the old name on `main` breaks at this release.
  NiceMonMEGA65 follows in MJoergen/NiceMonMEGA65#130.
- **niceemu refuses a program that loads no word at 0** (#178), with
  status 1 and a hint at `--monitor`. Such a program, built with
  `nicebuild.py --monitor`, ran through the empty words up to `0x8000`
  and never stopped. With `--link` it loads as before.
- A start over the debug link resets the FPU. The link stays version 8.
- `hdl/src` has three new files, `fpu.vhd`, `fpu_unit.vhd`, and
  `fpu_pkg.vhd`, a device beside the cores, which do not change. The FPU
  acknowledges a request two cycles after it takes it, and holds STALL
  for up to some 3300 cycles while a command runs. `tb_core` has the
  generic `G_FPU`, and its watchdog waits 10000 cycles for a step.
- `make slow`, and so `release.py check`, runs `float.c` on both cores,
  `make -C emulator fpu-long`, and the fuzz of the C library, which needs
  clang and llvm-ar; `release.py preflight` asks for them.
- TODO.md is gone, and the rules for a change are in CONTRIBUTING.md
  only.
- Zig 0.17.0, as in V2.1.

**Specification and documents**

- DEVICES.md §11: the FPU at `0xFFFFFF88`–`0xFFFFFF8F`, a stack of up to
  16 IEEE 754 binary64 values, with views of the top as binary64,
  binary32, and a word, a status with the depth and sticky flags, and
  commands: the arithmetic, correctly rounded, with an S bit for binary32
  results; comparisons, `MIN`, `MAX`, `FMOD`, `ISQRT`, the roundings,
  the word operators, `SCALE2`, `SCALE10`, 16 constants, and the decimal
  commands `DIGITS n` and `FROMBCD`, which print and read 15 digits. The
  functions, such as `SIN`, are phase 2, their numbers reserved (#167).
  A request waits while a command runs, but a read of `FPU_CMD`. §11.5
  gives the rule for calls and the times in the FPGA implementation
  (#161).
- DEVICES.md §11.3: `DIGITS n` takes the smallest e for which the digits
  are below 10^n, so that it gives n digits always. `DIGITS 1` of 8 gave
  `1 · 10^1`, and `DIGITS 2` of 9.6 gave `1.0 · 10^1`; the 15 digits
  999999999999995 and above did not come back.
- DEVICES.md §3: `TIME_SKIP` at `0xFFFFFF5F` (#170). With `--step-time`
  a write of N counts N wait steps, as a wait does, ended early by a
  request. On a board a write is ignored.
- DEVICES.md §8: a system may leave out the FPU; NiceMonMEGA65 does not
  have it yet (MJoergen/NiceMonMEGA65#136). NiceMonMEGA65 sets the clock
  from the MEGA65's real-time clock in its ROM since its `V2.0.1`, and
  its `time` writes the real-time clock.
- WASM.md, Linear memory: a translator may reserve only the start of a
  program's memory, which then uses neither `memory.size` nor
  `memory.grow`, and an access past it traps (#165).
- DEBUG.md §6: a start resets the FPU.
- ABI.md: a float routine leaves the FPU's depth as it found it, so that
  a caller may keep 8 values there across a call.
- TOOLCHAIN.md gives the two float libraries, and the format of the
  `.sym` file and which tools write and read it.

**Emulator (`niceemu`)**

- The FPU of DEVICES.md §11, in `src/fpu.zig`, on the host's binary64
  values, with the same bits as `fpu.vhd`. `--no-fpu` makes its words
  memory. Its unit test replays the vectors of a reference model in
  exact arithmetic, `test/fpu_model.py`, on the host's CPU and on the
  baseline x86_64 CPU, and `make fpu-long` a million random accesses.
  `ISQRT`, `SCALE10`, and `DIGITS` use no `fma`, which Zig 0.17.0 gets
  wrong without the FMA instruction, so the emulators of a release give
  the same results: `ISQRT` of m², with m of 2^26 or more, gave m − 1
  there. `make dist` replays the vectors on its build.
- `TIME_SKIP`, with `--step-time` (#170). The probes `skip.nasm` and
  `skipreq.nasm` show its rules.
- `DIGITS` gives n digits always (DEVICES.md §11.3), as `fpu.vhd` does.
- A program that loads no word at 0 is refused (#178).
- The version is 2.2.0.

**Runtime (`runtime/`)**

- `float_fpu.nasm`, the 52 routines of `float.nasm` on the FPU, in 289
  words where `float.nasm` takes 6580. `test/float_fpu.py` compares the
  two on 41080 calls, with values kept on the FPU's stack across them.
- The C library has newlib's i family, `iprintf`, `siprintf`,
  `sniprintf`, and the others, which print no floats, so that a program
  that calls only them is linked without the float formatter: 4246 words
  for `iprintf` with `%d`, where `printf` takes 7298 (#173).

**Translator (`nicewasm`, `nicebuild`)**

- `--inline-fpu` writes the FPU's accesses inline, for speed: on
  `bench/float.c` 2.5% more words and 42% fewer cycles on the pipelined
  core.
- `--memory-bytes BYTES` reserves only the first BYTES bytes of the
  memory, or with `auto` as much as the module needs, so that
  `___wasm_start` clears less (#165).
- nicebuild joins `float_fpu.nasm`, or with `--no-fpu` `float.nasm`, and
  takes `--inline-fpu` and `--memory-bytes`.
- `run.py --keep` keeps a test program translated again with less
  memory where it runs the same, and `run.py` stops a program that runs
  away at 10 million steps.

**FPGA cores (`hdl/`)**

- `src/fpu.vhd`, the FPU of DEVICES.md §11, on its arithmetic unit
  `src/fpu_unit.vhd` (#161). `tb_fpu` and `tb_fpu_unit` replay the
  model's vectors, and `tb_core` runs the probes `fpu`, `fpustack`, and
  `fpudec` on both cores, compared with niceemu. Proofs cover its bus and
  its stack.
- The FPU meets 100 MHz on the MEGA65 out of context, in both flows,
  with 1.0 ns to spare (#172), and with the `DIGITS` of §11.3 by +1.276
  ns in the default flow and +1.097 ns in the `timing` flow. `make timing UNIT=fpu` times it, and
  `release.py check` runs it beside the core's. It registers each
  request.
- `make programs` runs each distinct program once, and a translator
  case with less memory where it runs the same: 610 programs of 8.7
  million steps, where it ran 867 of 14.9 million (#169).
- `tb_fpu` makes a request to each register wait for a command, resets
  the FPU while commands run, and bounds the cycles of each command, with
  the slowest values of a scan. `fpudec` runs on both cores with pauses,
  held pauses, and single steps, and the probe `fpuirq` is swept with
  interrupts during the FPU's commands. hdl/README.md has a section for
  the FPU.

**Benchmarks**

- `bench.c` runs the same instructions in its phases. The C library's
  i family moves its code, and the estimate is 2338771 cycles, 500 fewer
  than in V2.1, and the pipelined core takes 2339110. Dhrystone takes
  2276 cycles a run on the pipelined core, 0.250 DMIPS/MHz, where it
  took 2302.
- `float.c` with the FPU, and with `--inline-fpu`: on the pipelined
  core 617442 and 355798 cycles, 3.1 times and 5.3 times fewer than the
  1902079 of the float library in software. The cycle model takes the
  FPU's times, `--fpu-op` and `--fpu-long`, and `make compare` covers
  the two programs.
- `NO_FPU=1` builds in `build/nofpu/`.

**Release**

- `make slow` runs `float` and `float_inline` on both cores, `fpu-long`,
  and the fuzz of the C library with each float library.
  `release.py figures` checks the cycles of the two float programs on
  the pipelined core.
- `release.py check` runs `make timing` on the FPU too, and stamps each
  unit.

## V2.1 (2026-11-11)

The console raises an interrupt when input comes, so that a program can
wait for a key with `WAIT` (#153). The assembler has the
pseudo-instruction `JMPR`, a relative jump (#154). A host can raise an
NMI over the debug link, which is version 8 (#131). CoreMark runs beside
Dhrystone (#143).

**Upgrade notes.**

- `0xFFFFFF02` is `CONSOLE_IRQ`, where it was a word reserved for I/O
  that the emulator kept as memory. A program that stored a word there
  with bit 8 set now enables the console's interrupt.
- A request merges only with a pending one of its own source (ISA.md
  §7.1), where every IRQ merged with any pending one. With the timer the
  only source before, nothing that ran changes.
- The cores' contract b lets the IRQ vector change while `irq_valid_i`
  is high, as `irq_merge.vhd` changes it; the cores take the vector of
  the cycle of `irq_ready_o`. A device that kept it stable still meets
  the contract. The NMI vector stays stable until ready.
- `JMPR` is a mnemonic, in any case, so a program that uses it as a
  label or an `.EQU` name does not assemble. No file of the repository
  did.
- The debug link is version 8. A host of version 7 works with it
  unchanged (DEBUG.md §9). `hdl/src/debug_link.vhd` has the outputs
  `nmi_valid_o` and `nmi_vector_o` and the input `nmi_ready_i`, which a
  board leaves open until it wires them to the core
  (MJoergen/NiceMonMEGA65#106).
- Zig 0.17.0, as in V2.0.

**Specification and documents**

- ISA.md §7.1: requests of different sources do not merge. Each stays
  pending, and they are taken in turn, in an order that the system
  sets (#153).
- DEVICES.md §1.9: `CONSOLE_IRQ` at `0xFFFFFF02`, a vector in bits 7–0
  and an enable in bit 8, with which the console raises IRQ on an edge:
  when a byte enters an input where none waits, when the input ends, or
  when the enable is set while input waits. It gives the loop that waits
  for a byte with `WAIT`, and how to drain a stale request before a
  hand-over. §4: the timer and the console are the sources of IRQ, the
  timer's first. §8: a system may leave the receive interrupt out, and
  NiceMonMEGA65 does not have it yet (#153, MJoergen/NiceMonMEGA65#104).
- ISA.md §10.1: `JMPR target` is `ADD R15, R15, target-next`, where next
  is the address after it, so a loop's back edge that DECODE predicts
  needs no label after the jump. It takes an address, a condition, and
  no modifier. §9.2 and Appendix B name it, and `doc/review/decisions.md`
  no longer lists a relative branch as decided against (#154).
- DEVICES.md §8: NiceMonMEGA65 has the byte windows of §9, where a read
  of a byte or a halfword takes a cycle more than one of a word (#152).
- DEVICES.md §10: the clock keeps UTC, or local time on a system that
  sets it from a source that keeps local time, such as the MEGA65's
  real-time clock. A system's ROM may set it at its start. `time()`
  then returns local time (#158).
- DEVICES.md §8: NiceMonMEGA65 has the clock of §10, on both boards,
  and "set" stays 0 there until a program sets it. It also wires the 4
  watchpoints of link version 7, where V2.0 said it did not (#155).
- DEVICES.md §8 also says what NiceMonMEGA65 has had for some releases,
  where it said the board planned them: the link's registers from
  `0xFFFFFFD0`, the SD card slots 0 and 1, the network station of §6
  at `0xFFFFFFB0`, and the port for Ethernet frames.
- DEBUG.md §6 and §9: link version 8 adds the NMI request at
  `0xFFFFFFD7`. A write with bit 8 set raises an NMI with the vector of
  bits 7–0, and the register reads it back until the processor takes it.
  The link is a source of NMI of its own. A write while the processor is
  held or halted raises nothing, and a hold drops a pending request
  (#131). DEVICES.md §8 names the sources of NMI.

**Assembler (`niceasm`, `nicedis`)**

- `JMPR target` (#154). `nice.vim` shows it.
- `nicedis` writes `ADD R15, R15, c`, with no modifier, as `JMPR` to its
  target, which is a label where the symbols name one. So does
  `disassemble()`, and with it nicedbg's listing. Any other `ADD` to R15
  stays an `ADD`.

**Emulator (`niceemu`)**

- The console's receive interrupt of DEVICES.md §1.9 (#153). IRQ has a
  pending request for each source: the timer's, which `--irq` raises
  too, and the console's, taken after it. A `WAIT` with the enable set
  sleeps under `--window` until a key or a byte of the host comes. The
  probe `test/conirq.nasm` shows the rules and the order.
- `--link` serves link version 8, with the NMI request, a source after
  that of `--nmi` (#131). The `Pending:` line after a run names a
  request of either.
- `--link` no longer closes a host that connects in the instant after
  the last one closed: it reads the end of the old connection first
  (#159).
- The version is 2.1.0.

**Debugger (`nicedbg`)**

- `nmi VEC` raises an NMI with vector VEC (#131). `nicelink.Link` has
  `raise_nmi()`, which does not resend a write that was not answered,
  as the processor may have taken it.

**Runtime (`runtime/`)**

- The ten loops of `lib.nasm`, `muldiv_soft.nasm`, and `trapmsg.nasm`
  close with `JMPR`, which the pipelined core predicts taken, where they
  closed with `JMP` (#60, #154). The words change, the addresses and the
  steps do not.

**Translator (`nicewasm`)**

- The predicted jump back at the end of a loop is `JMPR top`, where it
  was `ADD R15, R15, top-next` with a label after it, and a short loop
  names its top `:-` (#154). The words are the same.

**FPGA cores (`hdl/`)**

- `src/console_irq.vhd` holds `CONSOLE_IRQ` and raises the console's
  request, and `src/irq_merge.vhd` joins the timer's and the console's
  into the core's IRQ port, the timer's first, so that the two never
  merge (#153). `tb_core` runs the probe `conirq` on both cores, plain,
  on a stalling memory, and with held pauses, compared with niceemu.
  Formal proofs cover both units, and the cores' contract b now lets the
  IRQ vector change before ready.
- `debug_link.vhd` is version 8, with the NMI request on
  `nmi_valid_o`, `nmi_ready_i`, and `nmi_vector_o`, held with its
  vector until the core takes it, and dropped by a hold (#131).
  `tb_debug_link` and `tb_link`, on both cores, test it, and the formal
  check of the link proves the handshake. The cores do not change.
- `make timing-spread` runs `make timing` with seven counts of
  breakpoints and watchpoints at once, and prints the least, the median,
  and the most of each slack (#151). A change elsewhere in the design
  moves the placement, and on the MEGA65 one run of the outputs varies
  from 1.554 to 2.963 ns in the default flow, and from 1.246 to 2.495 ns
  in the `timing` flow. So a single run cannot show a change of a few
  tenths, and `make timing` now says when a miss is by less than one
  run varies. The medians in the default flow are 0.396, 2.251, and
  2.357 ns, which meet the budget.
- The miss of the `timing` flow that the V2.0 notes put on the
  watchpoints is placement: with 2 breakpoints and no watchpoints it
  misses too, and with 2 breakpoints and 4 it has the best core slack
  of all (#149).
- The core does not change for the board's timing (#149, #156).
  NiceMonMEGA65 wires the 4 watchpoints, and builds its RAM without the
  block RAM cascade, which saves 0.8 ns on a read
  (MJoergen/NiceMonMEGA65#107). Its builds with the ROM meet in the
  `timing` flow: the R6 at 100 MHz by 0.057 ns, in 11 minutes, where it
  took up to an hour, the R3 by 0.122 ns, and the Nexys4DDR at 90 MHz by
  0.004 ns. Registers for `paused_o` and `halted_o` would only move the
  worst path to the next one.

**Benchmarks**

- No change for `bench.c` as built by default: 2339271 estimated
  cycles on the pipelined core, as in V2.0.
- CoreMark by EEMBC, in `bench/coremark/`, its upstream files unchanged
  but for the port in `core_portme.c` and `core_portme.h` (#143). The
  port reads the seeds and the iterations from the console, so one
  `coremark.wasm` serves every run, and times with the cycle counter.
  `coremarkcheck.py` checks the CRCs. `make test` runs both sets of seeds
  on the emulator, and `make core-coremark` one iteration on a core.
  Cycles per iteration: 675095 on the emulator, 7898812 on the
  multi-cycle core, and 1065384 on the pipelined core, 0.938
  CoreMark/MHz. These are not CoreMark scores, which need a board and a
  run of 10 seconds or more. Arm gives 2.33 CoreMark/MHz for the
  Cortex-M0.

**Release**

- `release.py check` reads the result of `make timing` from the
  directory that make writes, which names the breakpoints and the
  watchpoints since `V2.0`. In `V2.0` it read the old name, and its
  stamp recorded an error for the timing though the run met (#150).
- `make slow`, and so `release.py check`, runs `make core-coremark` on
  both cores, one iteration of CoreMark with its CRCs checked (#160).
  It takes 5 minutes on 20 CPUs, where it took 4.

## V2.0 (2026-11-09)

`WAIT` waits for an interrupt (#133). Five byte windows let a data
access take a byte address, and nicewasm uses them with
`--byte-windows` (#112). The assembler has anonymous labels (#145), and
the system has a clock of the time of day (#122). The debug link,
version 7, shows the wait and the hidden state of ISA §1.4 (#109), and
has watchpoints (#146). niceemu reports the lowest SP with `--stack`
(#132).

**Upgrade notes.**

- `WAIT` is a mnemonic (ISA §7.5), so a program with a label or an
  `.EQU` name `WAIT`, in any case of letters, no longer assembles until
  it is renamed. The slides' `irq.nasm`, the demo, and the emulator's
  tests renamed theirs. NiceMonMEGA65 follows with
  MJoergen/NiceMonMEGA65#92.
- The word `0x0C600000`, a reserved control command, is `WAIT` now,
  where it was reserved.
- Both cores have new ports, all with defaults that keep a system of
  V1.9 working: `waiting_o` and `wstep_o` for the wait; `in_service_o`,
  `after_rti_o`, `saved_pc_o`, and `saved_sr_o` for the hidden state;
  and the generic `G_WATCHES`, 0 to 4, default 0, with the inputs
  `wch_addr_i` and `wch_en_i` and the outputs `wch_hit_o` and
  `wch_pc_o` for the watchpoints. `debug_link.vhd` takes them on
  inputs that default to 0. NiceMonMEGA65 follows with
  MJoergen/NiceMonMEGA65#93, MJoergen/NiceMonMEGA65#98, and
  MJoergen/NiceMonMEGA65#99.
- The debug link is version 7, a new minor of major 0 (DEBUG.md §9).
  Its registers start at `0xFFFFFFD0`, where they started at
  `0xFFFFFFE0`, so a link request to `0xFFFFFFD0`–`0xFFFFFFDF` reaches
  the link, where it reached the system's words, which DEVICES.md
  reserved for I/O and no system used. A host of version 6 works
  unchanged.
- DEVICES.md has two new parts of the address map: the clock at
  `0xFFFFFF46`–`0xFFFFFF49` (§10), `hdl/src/tod.vhd` on the cores, and
  the byte windows of §9, data addresses with top nibble 1 to 5. The
  windows are a property of the memory, in `hdl/sim/wb_mem.vhd`, and
  leave `hdl/src` as it is. A program whose data is at an address of
  top nibble 1 to 5, as R14 with E = 1 or with N set as a pointer, or a
  VBASE of `0x100000`–`0x5FFFFF`, reaches the windows there.
  NiceMonMEGA65 follows with MJoergen/NiceMonMEGA65#90 and
  MJoergen/NiceMonMEGA65#97.
- `nice_screen_clear` writes `0x000FFF20`, white on black, where it
  wrote `0x20` (#148). A program that reads a cleared word back sees
  the difference.
- With 4 watchpoints, the pipelined core misses the budget of its
  inputs and outputs in the `timing` flow on the MEGA65 (#149). With
  none, the default of `G_WATCHES`, it meets it in both flows. So
  NiceMonMEGA65, which does not wire the watchpoints yet, keeps the
  slack of its ports until it turns them on.
- Zig 0.17.0, as in V1.9.

**Specification and documents**

- ISA §7.5: `WAIT`, control command 3. It completes, and the processor
  runs no instruction until an NMI or IRQ is pending, also while E = 0
  or `in_service` = 1. Then the request is taken if it can be, and
  otherwise the instruction after the `WAIT` runs, so a test of a flag
  with E = 0 followed by `?Z WAIT` loses no wakeup (#133).
- ISA §10: anonymous labels. A lone `:` is a label, `:-` refers to the
  nearest one above, `:+` to the nearest one below, and each more sign
  to one further (#145). Appendix B has a row for them.
- ISA §8.2: a store through another address to a word that is fetched,
  as aliasing and the windows allow, leaves undefined which value runs.
- DEVICES.md §9: the byte windows. A data access at A with top nibble 1
  to 5 reaches word (A >> 2) AND `0x03FFFFFF`, whole, as a byte, or as
  a halfword, zero- or sign-extended, and a write through a byte or
  halfword window changes only that part (#112).
- DEVICES.md §10: the clock of the time of day, the seconds since the
  Unix epoch in 64 bits and the microseconds within the second, with a
  snapshot on a read of `CLOCK_USEC` and a set of all three at once. It
  runs while the processor is held, paused, halted, or waiting, and
  only a reset of the system sets it to 0 (#122).
- DEVICES.md §3: a waiting processor runs, so the cycle counter, the
  microsecond counter, and the timer count on.
- DEBUG.md, version 7: bit 6 of the control register reads the wait;
  bits 7 and 8 `in_service` and `after_rti`; bits 9 and 10 the pending
  NMI and IRQ; `0xFFFFFFD0` and `0xFFFFFFD1` `saved_pc` and `saved_sr`
  (#109). Four watchpoints at `0xFFFFFFD4`–`0xFFFFFFDB`, each an address
  with an enable for reads and one for writes, stop the processor after
  the step that hit, with the notice `w` and bit 9 of the stop register
  (#146).
- decisions.md records the operand variants of #112, the bank select
  weighed against #109, a watchpoint that stops before the access, and
  Embench-IoT.

**Assembler (`niceasm`, `nicedis`)**

- `WAIT`, with no operands, and `nicedis` disassembles it (#133).
- Anonymous labels, `:` with `:-` and `:+` (#145). They are not in
  `--symbols`. `nice.vim` shows them, and `WAIT`.
- A `:` in a string or inside a term keeps the message it had before.

**Emulator (`niceemu`)**

- `WAIT`. A wait step counts in the cycle counter and the timer, and
  with `--step-time` in the microsecond counter. The emulator jumps
  over wait steps at once, with the same result as one by one. A wait
  that no request can end stops a run with "Stopped: waiting with no
  request to come", exit status 2, unless the run has the window or the
  link (#133).
- The byte windows of DEVICES.md §9 (#112), and the clock of §10, on the
  host's time, or with `--step-time` one microsecond per step from 0
  (#122).
- `--link` serves version 7: the wait, the hidden state, and the
  watchpoints (#109, #146).
- `--stack` prints the lowest value of R13 since its first change, and
  the words between it and the first value (#132).
- The report names the trap code 8 of nicewasm.
- The version is 2.0.0.

**Debugger (`nicedbg`)**

- `status` shows a wait for an interrupt, and a line for the interrupt
  state: in a routine, with `saved_pc` and `saved_sr`, after `RTI`, and
  the pending NMI and IRQ (#109, #133).
- `wp` sets a watchpoint on writes, reads, or both, and lists them, and
  `wpd` disables them. The `w` notice shows the instruction that hit
  (#146).

**Runtime (`runtime/`)**

- `nice.h` has `nice_clock`, `nice_clock_isset`, and `nice_clock_set`,
  and `time()` returns the clock's seconds, or −1 while it holds no
  time (#122).
- `nice_screen_clear`, and `screenClear` and `screen_clear` of the Zig
  and Rust wrappers, write a blank in white on black, `0x000FFF20`,
  where they wrote `0x20`, black on black, on which the cursor of
  DEVICES.md §1.4 could not show (#148). `NICE_SCREEN_BLANK`,
  `screen_blank`, and `SCREEN_BLANK` name the word.

**Translator (`nicewasm`)**

- `--byte-windows` accesses the memory through the windows. A byte
  load or store is one `MOVE`, and so is a halfword or a word whose
  alignment `--trust-alignment` trusts or the translator knows (#112).
  `nicebuild.py` passes the option on. In niceemu steps, with bounds
  checks and `--trust-alignment`, `bench` takes 1451191, from 1697021,
  and Dhrystone 199384, from 256400.
- With `--byte-windows`, nicewasm refuses a memory of more than 4096
  pages, and `___wasm_start` traps with code 8 if the memory ends past
  the windows' reach.

**FPGA cores (`hdl/`)**

- Both cores run `WAIT`: the pipelined core in a new mode with FETCH
  stopped, the multi-cycle core in BOUNDARY. A pause goes first and
  returns to the wait, and a step of a waiting core is one wait step
  (#133).
- `tod.vhd` is the clock of DEVICES.md §10, a Wishbone slave of four
  words, proven by `formal/tod.sby` (#122).
- `debug_link.vhd` is version 7, with the hidden state (#109) and the
  watchpoints (#146). With `G_WATCHES` above 0, each data access is
  checked, the vector read of an entry included, and a hit goes ahead
  of a pause request and an interrupt in WRITE. While a watchpoint is
  enabled, PREPARE holds the first read of an instruction until the one
  before has left WRITE, which costs speed only then.
- `make sweep` with one interrupt per run passes on both cores at
  5423a5b: pcfx in 4132 runs, with an NMI before each of its 2066
  steps and an IRQ before 2054 (12 have E = 0); sidefx in 14537 runs,
  with an NMI before 7168 of 7444 steps and an IRQ before 6701 (668
  have E = 0; 276 and 75 steps have no vector table and were left
  out).
- `make timing` on the MEGA65, in the default flow, with 4 breakpoints
  and 4 watchpoints: the core alone has +0.396 ns of slack, from
  +0.219 ns, and its inputs and outputs leave 2.251 and 2.539 ns, from
  2.503 and 2.674 ns. In the `timing` flow they leave 1.174 and 2.035
  ns, which misses the budget of 1.5 and 2.2 ns, with the core at
  +0.102 ns. The worst paths run from `pause_i` and from the
  watchpoints' `w_r.wch_any`, which fa8b2fa added (#149). With no
  watchpoints the `timing` flow leaves 2.176 and 2.422 ns, with the
  core at +0.077 ns, which meets it.

**Benchmarks**

- No change for `bench.c` as built by default: 2339271 estimated
  cycles on the pipelined core, as in V1.9.

## V1.9 (2026-11-07)

The math unit counts the bits of A and takes the square root of C
(#129), and the float library uses it. The C library gets `math.h`
from musl (#130) and the float conversions of `printf`, `scanf`, and
`strtod` (#68). Zig and Rust programs can use floats and their math
functions (#142). The pipelined core meets the input budget on the
MEGA65 again (#141).

**Upgrade notes.**

- The math unit's words `0xFFFFFF2A`–`0xFFFFFF2C` and
  `0xFFFFFF3C`–`0xFFFFFF3E`, which read 0, now hold `CLZ`, `CTZ`, and
  `POPCNT` of A, and the square root of C with its remainder. The
  ports of both cores, `wb_dmux`, the devices, and the debug link are
  as in V1.8. A system that instantiates `mpu.vhd` gets the words by
  rebuilding.
- `lib.nasm` now needs `muldiv_mpu.nasm` or `muldiv_soft.nasm` after
  it: `__clz`, `__ctz`, and `__popcnt` moved there, and `__clz64`,
  `__ctz64`, and `__popcnt64` call them. A program joined with
  `lib.nasm` alone no longer assembles. NiceMonMEGA65 follows with
  MJoergen/NiceMonMEGA65#89.
- Every program that calls `printf` grows by 3085 words. Every program
  that calls `scanf`, even for integers alone, is joined with
  `float.nasm`, as `nicebuild.py` and the test Makefiles now do.
- In the `timing` flow on the MEGA65, `dbus_ack_i` is within the
  budget of 1.5 ns again, so the miss in the V1.8 notes no longer
  holds.
- Zig 0.17.0, as in V1.8.

**Specification and documents**

- DEVICES.md §2 has the new words of the math unit: the bit counts of
  A, with 32 for `CLZ` and `CTZ` of 0, and `ISQRT64_Q`, `ISQRT64_R_LO`,
  and `ISQRT64_R_HI`, the root of C and its 33-bit remainder (#129).
- ABI.md and `nice.h` have `nice_isqrt64`, floor(√x) of a 64-bit
  value, on the math unit or in software.
- decisions.md records why there is no `long double`.

**Emulator (`niceemu`)**

- It computes the new words of the math unit. The probe
  `test/mpubits.nasm` checks them against a hand table, and `mpu` and
  `mpu64` read the words that were spare.
- The version is 1.9.0.

**Runtime (`runtime/`)**

- `__clz` searches by halves, in 19 steps for any value but 0, from up
  to 100. `__clz`, `__ctz`, and `__popcnt` are 3 steps on the math unit
  in `muldiv_mpu.nasm`. `_nice_isqrt64` is 4 steps there, and 584 in
  `muldiv_soft.nasm`.
- The float library takes its f32 quotient from one 64-bit divide and
  its f32 square root from `nice_isqrt64`. It is translated with
  `--no-mpu`, so it joins with either muldiv file. It is 6578 words,
  from 6583.
- The C library has `math.h`: musl 1.2.5's functions, unchanged, in
  double and float, within 1 ulp of the true value but `atan2f`'s 1.5,
  and the classification macros. No function sets `errno`. All 56
  functions are 23392 words (#130).
- `printf` has `%e`, `%f`, `%g`, and `%a`, and their capitals, by
  musl's `fmt_fp`, which needs no float library. `scanf` has the same
  conversions, and `stdlib.h` has `strtod`, `strtof`, and `atof`, by
  musl's `floatscan` in double, with five fixes listed in
  `floatscan.c` (#68).
- `nice.rs` has the trait `Float`, which gives a `no_std` program the
  math methods of `std` for `f64` and `f32`. Zig needs nothing (#142).
- `make -C runtime/libc fuzz` checks `printf`'s floats against Python,
  `strtod` and `strtof` against exact arithmetic, and the math
  functions against musl on the host and the true values.

**FPGA cores (`hdl/`)**

- `mpu.vhd` computes the new words in both cores. The bit counts are
  registered from A each cycle, and a read of one waits as a product
  does. The square root takes 2 bits of C a cycle, 33 cycles from a
  write to C or D. `tb_mpu` checks them against a model written
  another way, and `make formal` proves them for every A and every C.
  The probe `mpubits` runs on both cores, also on a memory that
  stalls.
- WRITE reports its cause to the fetch statistics without the paths
  from `dbus_ack_i`, and the pipeline derives it a cycle later, the
  same cycle for cycle. `make timing` on the MEGA65, in the default
  flow: the core alone has +0.219 ns of slack, from +0.343 ns, and its
  inputs and outputs leave 2.503 and 2.674 ns, from 2.524 and 2.715 ns.
  In the `timing` flow the inputs leave 1.683 ns, from 1.344 ns, which
  meets the budget, and NiceMonMEGA65 V1.8 meets 100 MHz on the R6 by
  +0.040 ns, from −0.135 ns (#141).

**Benchmarks**

- `float.c` is a benchmark of float code, in five phases with known
  results, checked against `floatexpected.py`. Against the library of
  V1.8 it takes 1058329 instructions, −15.3%, and 1917617 cycles on
  the pipelined core, −16.7% (#129).
- `make words` prints the size of the math module too.
- No change for `bench.c`: 2339271 estimated cycles on the pipelined
  core, as in V1.8.

## V1.8 (2026-11-07)

The performance counters count five events of a program, the same on
the emulator and both cores (#126), and the pipelined core's fetch
statistics say where its cycles go, by cause (#125, #137). The
debugger on the link moves here from NiceMonMEGA65, to `debugger/`
(#134). A program's code can run from a ROM (#138).

**Upgrade notes.**

- The fetch statistics move from `0xFFFFFF50`–`0xFFFFFF7F` to
  `0xFFFFFF60`–`0xFFFFFF7F`, 32 words with new meanings. The event
  counters take `0xFFFFFF4A`–`0xFFFFFF53`, which read 0 before.
- `stats_o` of the pipelined core has new fields: the cause of each
  cycle and of each flush, and the stalls of both buses. Its old
  fields for FETCH's buffer are gone. `perf.vhd` has 32 words, from
  16, and new inputs for the core's `retire_o` and data bus, which
  default to no events. `fetch_stats.vhd` has 32 words, from 48. The
  ports of both cores but `stats_o`, `wb_dmux`, the other devices, and
  the debug link are as in V1.7. NiceMonMEGA65 follows the new map
  with MJoergen/NiceMonMEGA65#85.
- The pipelined core leaves a system less time on `dbus_ack_i` and
  `instret_o`. In the `timing` flow on the MEGA65 it misses the input
  budget (FPGA cores below, #141).
- `nicedbg.py --port` runs at 230400 baud by default, as macOS has no
  higher rate. NiceMonMEGA65 runs its UART at 2000000 until
  MJoergen/NiceMonMEGA65#88, so it needs `--baud 2000000` until then.
- The start-up files of the runtime define `___wasm_trap_vector` and
  `___putc_vector`, which left `lib.nasm`. A program that joins
  `lib.nasm` with start-up code of its own defines them.
- Zig 0.17.0, as in V1.7.

**Specification and documents**

- DEVICES.md §3 has the event counters: the data reads, the stores, the
  skipped instructions, the jumps, and the interrupt entries and
  `INT`, each a 64-bit counter with a snapshot. They count what the
  program does, not what the processor does (#126).
- MICROARCH.md §8.1 describes the new fetch statistics: 15 causes
  that sum to the cycles, the flushes by cause, and the stalls of both
  buses (#125).
- WASM.md has the rules for a module whose code runs from a ROM: its
  mutable globals and memory go in RAM, and `___wasm_start` copies
  their initial values there at every start (#138).
- DEVICES.md §5 says that NiceMonMEGA65 has the font RAM, the character
  ROM, and the base from its V1.6 (#136).

**Emulator (`niceemu`)**

- It counts the five events of DEVICES.md §3. The probe
  `test/events.nasm` checks them against hand-worked counts.
- `--no-font` makes the font RAM and the character ROM ordinary
  memory, to compare a run with a core, whose test memory has
  neither.
- `tools/nicetap.py` joins the UDP socket of `--eth-udp` to a TAP
  device on Linux, so that a program in the emulator is on a real
  network (#135).
- `make test` runs `zig fmt --check` (#139).
- The version is 1.8.0.

**Debugger (`debugger/`)**

- `nicedbg.py` is the generic part of NiceMonMEGA65's `tools/mon.py`:
  the shell, with `--tcp` and `--port`. `nicelink.py` is the link and
  its transports, and `nicebin.py` loads a `.bin` and its `.sym`. A
  board imports them, with hooks for its own transports and memory
  (#134). `make test` runs them on `niceemu --link`.
- Fixed since the move: a second eof no longer kills it, `bd` refuses
  a number that is no breakpoint, a notice that arrives while
  `pending()` reads the PC is no longer lost, and a send to a full
  input buffer gives up after 2 s instead of hanging.

**Translator (`nicewasm`, `nicebuild.py`)**

- `nicewasm --ram ADDR` translates a program's module whose code runs
  from a ROM, with `--ram-bytes` for the size of its memory.
  `nicebuild.py --ram ADDR` builds such a program from C, Zig, or Rust.
  A program that uses floats, `--monitor`, and `--memory-pages` are
  errors with it (#138).

**Runtime (`runtime/`)**

- The trap and putc vectors are in the start-up code, so that the
  library holds no word that is written. The start-up code grows by
  two words.

**FPGA cores (`hdl/`)**

- `perf.vhd` has the event counters, from the core's `retire_o` and
  its own data bus, and `make formal` proves them.
- The pipelined core reports a cause for each cycle on `stats_o`,
  through two stages of registers, and `fetch_stats.vhd` counts them.
  On cputest the causes match the cycle model of `bench/pipecycles.py`.
- `make random-sweep` passes on both cores, seeds 1 to 1000: the
  random programs halt less often, and the testbench's timer and
  `irq_compare.py` were wrong, not the cores (#58, #140).
- `make timing` on the MEGA65 meets the budget in the default flow:
  the core alone has +0.343 ns of slack, from +0.503 ns in V1.7, and
  its inputs and outputs leave 2.524 and 2.715 ns, from 3.056 and
  2.836 ns. The `timing` flow, which NiceMonMEGA65 builds with, leaves
  the inputs 1.344 ns, from 2.204 ns, which misses the budget of 1.5
  ns. The fetch statistics by cause (179d19e, #125) took the
  difference. #141 is to win it back. `hdl/README.md` has the new
  slacks of the ports on both boards.

**Benchmarks**

- `make compare` sets the model's cycles beside the pipelined core's
  by cause, in 12 groups, which agree to the cycle but for two pairs
  counted on the other side of a boundary (#137).
- No change: 2339271 estimated cycles on the pipelined core, as in
  V1.7.

## V1.7 (2026-11-05)

The network station and a port for Ethernet frames join the I/O
range, in DEVICES.md, the emulator, and as devices of the cores (#124,
#121). The demo of NiceMonMEGA65's ROM moves here, to `demo/`, and
runs in `niceemu --window` (#91).

**Upgrade notes.**

- `0xFFFFFFB0`–`0xFFFFFFBF` is the network station, and
  `0xFFFFFFC0`–`0xFFFFFFCF` the port for Ethernet frames. Both were
  reserved words, ordinary memory in the emulator. A program that kept
  data there loses it. No program of the repository did.
- DEVICES.md's "Systems built on the FPGA core" is §8, from §6. The
  ninth review keeps its references to §6, with a note that says so.
- The I/O address map changes, and there are two new devices,
  `hdl/src/net_regs.vhd` and `hdl/src/eth_regs.vhd`, for a board to
  connect. The ports of both cores, `wb_dmux`, the other devices, and
  the debug link are as in V1.6. NiceMonMEGA65 has the station at
  `0xFFFFFF98`–`9D` and moves it with MJoergen/NiceMonMEGA65#78.
- Zig 0.17.0, as in V1.6.

**Specification and documents**

- DEVICES.md §6 is the network station: the IP and MAC addresses, the
  counts of frames received and sent, and `NET_STATUS`, with the TCP
  port of the debug link and a bit for a connected host. Only a system
  reset sets the addresses, not a start or the link's clear (#124).
- DEVICES.md §7 is the port for Ethernet frames: a queue of 4 frames
  received, one send buffer, and one window of 8 words into them, which
  `ETH_CHUNK` moves. A frame starts at byte 2 of its buffer, so that the
  fields of IPv4 and UDP fall on words. The station keeps ARP for its
  address, the pings to it, and the TCP of the link, and the program
  gets the other frames for it (#121).
- DEBUG.md's start names the station, which keeps its addresses and
  counts, and the port, whose frame being sent finishes first.
- decisions.md records why `NET_IP` does not give the address of
  `--link`, why the port has one window and not two, the features of
  wasm that the translator will not support (#104), no stack check in
  each prologue (#72), and no `long double` or `__int128` from C (#70).

**Emulator (`niceemu`)**

- The station's addresses are registers with their reset values. The
  counts read 0, and `NET_STATUS` follows `--link`. The probe
  `test/net.nasm` and `test/link.py` check them.
- The port takes frames from `--eth-in FILE`, at the write that enables
  it and at each send, so a run is the same each time, and from a UDP
  socket with `--eth-udp` and `--eth-peer`. `--eth-out FILE` writes the
  frames sent. The station answers ARP and ping before the queue. The
  probe `test/eth.nasm` and `test/udp.py` check it.
- The version is 1.7.0.

**Translator (`nicewasm`, `nicebuild.py`)**

- Function types with more than one result, passive segments, the
  table instructions, and the reference instructions in code are not
  planned. Their error messages, and those of any other unsupported
  opcode, drop "yet" (#104).

**FPGA cores (`hdl/`)**

- `net_regs` holds the station's addresses for the board, and takes
  the counts and the status from it. `eth_regs` has the port's
  registers and buffers, with a port to the board's station. The net
  and eth probes run on both cores against `niceemu`, with
  `sim/eth_sim.vhd` as the station, and `make formal` proves both.
- The cores do not change. `make timing` on the MEGA65 meets the budget
  with V1.6's figures: the core alone has +0.503 ns of slack, and its
  inputs and outputs leave 3.056 and 2.836 ns to the system around it.

**Demo (`demo/`)**

- The demo moves here from NiceMonMEGA65: the typewriter, the key
  codes, the font and colors, the counters, the comet, and F11's
  self-test, which shows the station's addresses and `NET_STATUS`. It
  runs in `niceemu` behind the runtime's stand-in for a monitor, and
  `build/demo.bin` is the program alone, for a board to join behind
  its own. A board gives its own text with `TEXT=`. `make test`
  compares its screens with the hand-checked `test.expected` (#91).

**Benchmarks**

- No change: 2339271 estimated cycles on the pipelined core, as in
  V1.6.

## V1.6 (2026-11-05)

The emulator's window draws from a font in the address space: a font
RAM of 256 glyphs that a program writes, Spleen as a character ROM
beside it, and a font base that selects which the window shows (#115).
The translator writes a source operand 0 as R0, which saves its
constant word (#127), and its output uses the pseudo-instructions of
ISA.md §10.1 (#128).

**Upgrade notes.**

- In the emulator, `0xFFFE0000`–`0xFFFE1FFF` is the font RAM, which keeps
  only bits 15..0 of a write, and `0xFFFE2000`–`0xFFFE3FFF` is the
  character ROM, which reads Spleen and drops a write. Both were
  ordinary memory. A program that kept data there loses it. No program
  of the repository did.
- `0xFFFFFF86` is the font base, among the words reserved for I/O. In
  the emulator it is ordinary memory that the window reads, as the
  cursor's words are. It is 0 at the start, so the window shows Spleen,
  as before, until a program writes it.
- The ports of both cores, `wb_dmux`, the devices, and the debug link are
  as in V1.5.
- Zig 0.17.0, as in V1.5.

**Specification and documents**

- DEVICES.md §1.8 is the font: the layout of a glyph, 32 words of 16
  pixels with the leftmost in bit 15, the font RAM, the character ROM,
  and the base, whose value 0 shows the ROM and `0xFFFE0000` the RAM.
  The other values are reserved, and show the ROM. The font RAM and the
  base are 0 at the start and after the link's clear (#115).
- DEVICES.md's memory map has the two ranges and the base, and §6 says
  that a board draws from the same font, and that until
  MJoergen/NiceMonMEGA65#71 the ranges alias NiceMonMEGA65's RAM.

**Emulator (`niceemu`)**

- `--window` draws each cell from the font that the base selects, and
  redraws a cell when its word, its cursor, or its glyph changes. A
  write to a glyph shows at the next redraw, and a write to the base
  changes the whole screen (#115).
- Instruction fetches, `--dump`, and the debug link see the font RAM and
  the ROM as a data access does. `--screen` and `--color` still print
  the screen's codes as text.
- The probe `test/font.nasm` reads the ROM, copies a glyph into the font
  RAM, and selects it.

**Translator (`nicewasm`, `nicebuild.py`)**

- A source operand 0 is written as R0, which reads 0 without a constant
  word: `MOVE x, 0` is `MOVE x, R0`, the `CLR x` of #117, in one word.
  The benchmark's module is 8438 words, from 8531, Dhrystone's 12360,
  from 12517, `test/safe.zig` 5903, from 5932, and the float library
  6583, from 6895. The steps do not change (#127).
- The output writes the idioms as the pseudo-instructions of ISA.md
  §10.1: `JMP`, `CMP`, `TST`, `PUSH`, `POP`, `CLR`, `NOP`, `RET`, and
  `CALL`, in the functions, the helpers, and the start code. Each
  assembles to the same words, so the `.bin` files do not change (#128).

**FPGA cores (`hdl/`)**

- The cores do not change. `make timing` on the MEGA65 meets the budget
  with the figures of V1.5.

**Benchmarks**

- The phases of the translated benchmark take 2339271 estimated cycles
  on the pipelined core, from 2356816, 0.7% fewer, since fewer
  constant words leave fetch behind. The steps do not change (#127).
- `cycprof.py` counts the runs of a `CALL` line, two instructions, once
  for each call (#128).

## V1.5 (2026-11-04)

The emulator and the FPGA have an SD card controller at
`0xFFFFFFA0`–`0xFFFFFFAF` (#107). A program reads and writes the
sectors of a card through a buffer of one sector, and `niceemu` gives a
slot an image file. DEVICES.md's memory map assigns a block of the I/O
range to each device that is planned (#123).

**Upgrade notes.**

- In the emulator, the 16 words at `0xFFFFFFA0`–`0xFFFFFFAF` are the SD
  card's registers, where they were memory. A program that kept data
  there loses it. No program of the repository did.
- `0xFFFFFFB0`–`0xFFFFFFCF` and `0xFFFFFF46`–`0xFFFFFF49` are reserved
  for the network station (#124), Ethernet frames (#121), and the clock
  of the time of day (#122). The emulator keeps them as memory until
  each device lands.
- The ports of both cores, `wb_dmux`, and the debug link are as in V1.4.
  A start of the processor resets the SD card controller with the other
  devices, but lets a Write that has begun finish.
- Zig 0.17.0, as in V1.4.

**Specification and documents**

- DEVICES.md §5 is the SD card controller: the registers `SD_CSR`,
  `SD_LBA`, `SD_CHUNK`, `SD_ERROR`, `SD_SELECT`, `SD_LAST`, and
  `SD_SLOTS`, and the buffer of 128 words, read and written 8 at a time
  through `SD_BUF0`–`SD_BUF7`. The commands are Init, Read, and Write.
  No read has a side effect, so the debug link needs no rule for it. It
  says what busy, the slots, reset, the debug link, and interrupts do to
  the controller (#107).
- DEVICES.md: the former §5, the systems built on the FPGA core, is §6,
  and lists the SD card slots of the MEGA65 and the Nexys4DDR.
- DEVICES.md's memory map: `0xFFFFFFA0`–`AF` for the SD card,
  `0xFFFFFFB0`–`BF` for the network station, `0xFFFFFFC0`–`CF` for
  Ethernet frames, and `0xFFFFFF46`–`49` for the clock. `0xFFFFFFD0`–`DF`
  stays free (#123).
- DEBUG.md §6 and §7.3: a start resets the controller, but a Write that
  has begun finishes first, and the controller runs on while the
  processor is paused.
- `doc/review/decisions.md`: a data port with a cursor, a buffer mapped
  as 128 words, a DMA engine, and commands that take time in the
  emulator were decided against.

**Emulator (`niceemu`)**

- `--sd0 FILE` and `--sd1 FILE` put a card in slot 0 or 1, whose
  sectors are the file's. The emulator has 2 slots, with images or
  without. A card is SDHC, write-protected when the file cannot be
  written, and "changed" at the start. A command ends in the write that
  starts it, and a Write goes to the file at once (#107).
- niceemu refuses to start with an image that is empty or whose size is
  not a multiple of 512 bytes. A failed read or write of the file is
  error 5.

**FPGA cores (`hdl/`)**

- `src/sd_regs.vhd` is the controller's registers and buffer, for
  `G_SLOTS` slots. It passes a command to a protocol engine of the
  board: a start with the command, the slot, and the sector, a byte port
  into the buffer, and done with the error. `busy_o` is high while a
  command runs. With `G_HOLD_ACK`, the ACK of the write that starts a
  command waits for its end (#107).
- `sim/sd_sim.vhd` is an engine over image files, held in memory and
  never written back. `tb_core` maps the controller with it, and the
  probe `emulator/test/sd.nasm` runs on both cores against niceemu, also
  on a stalling memory and with held pauses.
- `make formal` proves the bus and engine ports of `sd_regs`, with the
  held ACK and without it, and `tb_sd_regs` tests a reset during a
  command and a card taken out.
- The cores do not change. `make timing` on the MEGA65 meets the budget
  with V1.4's figures: the core alone has +0.503 ns of slack, and its
  inputs and outputs leave 3.056 and 2.836 ns to the system around it.

**Benchmarks**

- The cycle counts do not change.

## V1.4 (2026-11-03)

The assembler has the pseudo-instructions `JMP`, `CMP`, `TST`, `PUSH`,
`POP`, `CLR`, and `NOP` (#117), and products in expressions (#118).
Without bounds checks, the translator folds an access's offset into the
word operand (#119), and its random test checks the memory at the end
(#120). The emulator's README names a host tool for the debug link (#92).

**Upgrade notes.**

- `JMP`, `CMP`, `TST`, `PUSH`, `POP`, `CLR`, and `NOP` are mnemonics, in
  any case, so a program that uses one as a label or an `.EQU` name does
  not assemble. No file of the repository did. Nothing else changes: the
  ports of both cores, `wb_dmux`, the devices, the address map of
  DEVICES.md, and the debug link are as in V1.3.
- `*` in an operand that follows a space still starts a comment, so
  `4 * x` assembles as `4`. The assembler now warns about it (#118).
- Without bounds checks, WASM.md no longer defines an access past the
  end of the memory, also when base + offset passes 2^32, which used to
  wrap to the bottom of the memory (#119). An access in the memory is as
  before.
- Zig 0.17.0, as in V1.3.

**Specification and documents**

- ISA.md §10.1 defines the seven, each one instruction: `JMP target` is
  `MOVE R15, target`, `CMP a, b` is `SUB[M] R0, a, b`, `TST a` is
  `MOVE[M] R0, a`, `PUSH x` is `MOVE @--R13, x`, `POP x` is
  `MOVE x, @R13++`, `CLR x` is `MOVE x, R0`, and `NOP` is `MOVE R0, R0`.
  None takes a modifier. §9.1, §9.2, and Appendix B name them (#117).
- `doc/review/decisions.md`: `INC`, a signed compare, and a relative
  branch were decided against.
- ISA.md §10.2: a constant may be an expression of `+`, `-`, and `*`.
  `*` binds tighter, a leading sign is on the first product, and an
  `.EQU` name is its value as a whole, so with `N .EQU 2+3`, `4*N` is
  20. §10.1 says that `4 *x` is `4` and a comment (#118).
- WASM.md: without bounds checks, an access whose bytes are all in the
  memory is as with them, and one past the end reads or writes NICE
  words that it does not define (#119).
- `doc/review/decisions.md`: dropping the `AND` that takes a word index
  modulo 2^30 without bounds checks was decided against. It would save
  about 6% of the benchmark's steps, but it is needed when the `i32.add`
  of an address wraps and still gives one in the memory (#119).
- DEBUG.md and `emulator/README.md`, Debug link: NiceMonMEGA65's
  `tools/mon.py --tcp` is a host tool for the link that works with
  `niceemu --link`: it loads, runs, pauses, steps, sets breakpoints, and
  disassembles, with labels from `--symbols` (#92).

**Assembler (`niceasm`)**

- The seven assemble as ISA.md §10.1 says, with their operands checked
  as those of the instruction (#117). `nicedis` writes the instructions,
  never the pseudo-instructions. `nice.vim` highlights them.
- Expressions take `*`, as in `4*label` or `.BLK 2*N`. `INT`, `.BLK`,
  and `.RES` check the value before it wraps, as before. A `*` comment
  after a constant operand gives a warning, since a product has no
  spaces (#118).

**Translator (`nicewasm`, `nicebuild.py`)**

- With `--no-bounds-checks`, an offset that is a multiple of 4 goes into
  the word operand, and the word index and the byte in the word come
  from the base, with no `ADD`: for byte and halfword accesses, and for
  word accesses on the fast path. The benchmark takes 0.3% fewer steps
  in 0.9% fewer words, and with `--trust-alignment` too, 0.4% fewer steps
  in 3.4% fewer words (#119).
- `test/fuzz.py` compares the linear memory at the halt with the model's,
  word for word. The memory starts with a pattern in which no two words
  are alike, and `main` starts with accesses at array addresses that
  wrap. A translator that drops the `AND` of #119 now fails every seed
  that `make test` runs, where it passed all of them (#120).

**FPGA cores (`hdl/`)**

- `hdl/src` does not change. `make timing` on the MEGA65 meets the
  budget with V1.3's figures: the core alone has +0.503 ns of slack, and
  its inputs and outputs leave 3.056 and 2.836 ns to the system around
  it.

**Benchmarks**

- The cycle counts do not change: 2356816 estimated cycles in the phases
  of the translated benchmark on the pipelined core, as at V1.3, and the
  benchmark's module is 8531 words. The sources use the new
  pseudo-instructions, which assemble to the same words (#117).

## V1.3 (2026-11-03)

The assembler has `CALL` and `RET` (#93). Debug link version 6 lets a
host write R1–R15 while the processor is paused (#102), and over TCP
holds a host back instead of losing its console bytes (#110). Rust and Zig
programs have a heap (#69, #105) and read console input a line at a time
(#106). The translator handles tail calls (#103) and can trust the
alignment hints (#113). The emulator's microsecond counter keeps the
host's time (#114), and its window runs as fast as the host can (#116).

**Upgrade notes.**

- `CALL` and `RET` are mnemonics, so a program that uses either as a
  label or an `.EQU` name does not assemble. No file of the repository
  did.
- The debug link is version 6 (#102). A write of R0–R15 while the
  processor is not paused gets `e04`, where it got `k`, and a `W` that runs
  from the devices into R0–R15 while held or halted writes nothing. A host
  of version 5 never wrote these words, which were read only, so it works
  as before.
- Over TCP, a console byte that finds the input buffer full waits up to
  50 ms for room, and the bytes behind it wait too, before it is lost with
  `o` (#110). A host that sends no more than the free-space register
  allows never sees the wait. One that sends requests behind unpaced
  console bytes may wait longer than 100 ms for the answer.
- `debug_link` has the input `rx_flow_i` and the generic `G_WAIT`
  (#110). The input defaults to 0, so a board that does not connect it
  loses a byte at once, as before. A board ties it high while it serves
  the link over TCP.
- Both cores have the inputs `reg_we_i`, `reg_idx_i`, and `reg_data_i`,
  and `debug_link` the outputs `reg_we_o`, `reg_idx_o`, and `reg_data_o`
  (#102). The inputs default to 0, so a system that does not connect them
  works as before, but a host's write of R1–R15 does not reach the
  core. A board connects the link's outputs to the core's inputs.
- The emulator's microsecond counter counts the host's time, not one
  microsecond per step (#114). A test whose expected output has a count
  of it worked out by hand needs `--step-time`. A program that divides
  the cycle counter by the microsecond counter gets the host's rate of
  steps, which varies.
- With `--window`, the emulator runs as fast as the host can, where it
  ran one step per microsecond (#116). A program that keeps time by the
  timer or by counting steps runs tens of times faster; `--speed 1000000`
  gives it the old pace. A program that waits on the microsecond counter
  runs as before. While a program polls the console or `TIME_LO` in a
  loop, niceemu sleeps, so a wait on the counter may end up to 1 ms late.
- `wb_dmux`, the devices, and the address map of DEVICES.md are as in V1.2.
- Zig 0.17.0, as in V1.2.

**Specification and documents**

- ISA.md §10.1 defines the pseudo-instructions `CALL target` and `RET`:
  `ADD @--R13, n, R15` then `MOVE R15, target`, where n is the size of
  the `MOVE` in words, and `MOVE R15, @R13++`. A condition applies to
  both words of a call. §9.1 says the constant is the size of the jump,
  and Appendix B lists them (#93).
- `doc/review/decisions.md`: a macro facility was decided against, since
  a text macro cannot pick the constant of a call.
- DEBUG.md: debug link version 6. R1–R15 take a write while the
  processor is paused, with the rules of a register-direct write of ISA
  §4.3, and leave the hidden state of ISA §1.4 alone. A write of R0–R15
  while not paused is answered with the new error `04` (#102).
- DEBUG.md §1, §4, §5, §7, and §9: on a transport with flow control, a
  console byte that finds the input buffer full waits up to 50 ms for
  room before it is lost with `o`, and after that `o` the bytes are lost
  at once until the buffer has room. A packet with no console byte ahead
  of it is never held. DEVICES.md §5 says so for a board's FIFO (#110).
- DEVICES.md §5 describes the aliasing of a RAM of 2^N words, with 64K
  and 128K words as the examples, and says how a program learns the
  size. ABI.md says what "up to the SP" means under a monitor on such
  a system (#111).
- DEVICES.md §3: the emulator's microsecond counter counts the host's
  monotonic time while the processor runs, and with `--step-time` one
  microsecond per step (#114). §1.6: the window runs as fast as the host
  can and sleeps in a wait loop, and `--speed` paces it (#116).

**Assembler (`niceasm`)**

- `CALL target` and `RET` assemble as ISA.md §10.1 says, with 1 or 2 for
  the constant from the target's mode, so `CALL R2` is right where the
  written idiom needs `ADD @--SP, 1, PC` (#93). `nicedis` writes the two
  instructions, never `CALL` or `RET`. `nice.vim` highlights them.

**Emulator (`niceemu`)**

- `--link` serves debug link version 6: R1–R15 take a write while the
  processor is paused, and a write of R0–R15 while it is not gets `e04`
  (#102).
- A console byte that finds the input buffer full waits up to 50 ms for
  room, and niceemu reads nothing more from the connection meanwhile, so
  a flood of console bytes to a program that reads loses nothing (#110).
- The microsecond counter counts the host's time, less the time the
  processor is held, paused, or halted, so a program that waits on it
  waits real time with or without `--window`. `--step-time` counts one
  microsecond per step, as before (#114).
- `--window` runs as fast as the host can by default, as without the
  window, and sleeps while the program polls the console or `TIME_LO` in
  a loop, so a program that waits for a key leaves the host's cores idle.
  `--speed N` paces the run, for a program that keeps time by the timer
  or by counting steps (#116).

**Runtime and C library**

- `nice.rs` has `Heap`, a `GlobalAlloc`, so a `#![no_std]` Rust program
  can use `Vec`, `String`, `Box`, and the rest of the `alloc` crate: first
  fit, as the C library's `malloc`, with alignments above 8, and growth
  with `memory.grow` up to `--memory-pages` (#69).
- `nice.zig` has `nice.heap`, a `std.mem.Allocator` that works as
  `nice::Heap` does, for `ArrayList` and the rest of the standard
  library. Zig's own `wasm_allocator` takes a 64 KB page per size class,
  too much for a board with 64K words (#105).
- `nice.zig` has `readLine(buf)` and `nice.rs` has `read_line(buf)`. They
  read a line of console input into a buffer, without the `"\n"` and a
  `"\r"` just before it. A longer line is cut off and its rest dropped, and
  a last line with no `"\n"` is returned, then `null` or `None`. In Rust,
  bytes that are not UTF-8 end the string at the last whole character
  (#106).

**Translator (`nicewasm`, `nicebuild.py`)**

- `return_call` and `return_call_indirect` translate to a jump, after
  the stack arguments go into the function's own and the frame and the
  saved registers go, with the checks of `call_indirect` (traps 6 and 7).
  A callee with more words of stack arguments than the function is
  called instead. A callee whose results differ from the function's is
  an error (#103).
- `nicebuild.py` turns on the tail-call feature of clang, Zig, and rustc,
  so `[[clang::musttail]]` and `@call(.always_tail, ...)` compile. The
  compilers then also emit `return_call` for a call just before a
  return (#103).
- `--trust-alignment`, for `nicewasm` and `nicebuild.py`: an access of 4
  or 8 bytes whose alignment hint is 4 bytes or more is taken to be at a
  multiple of 4, without the test of DESIGN.md. A misaligned access then
  reads or writes the word that holds its first byte. With
  `--no-bounds-checks`, the benchmark takes 13% fewer steps and 10% fewer
  cycles in 28% fewer words, and Dhrystone 11%, 8%, and 34% (#113).

**FPGA cores (`hdl/`)**

- Both cores take a register write while paused, with R0 unchanged and
  bit 24 of R14 set, and go on from a written R15 (#102). The pipelined
  core takes it in WRITE's `PAUSED_ST`.
- `debug_link` is version 6: a write of R1–R15 while paused drives the
  core's register write and the copy that a read returns, and a write of
  R0–R15 while not paused gets `e04`. The side client gets `side_err_o`
  for it (#102).
- The proofs of both cores, of WRITE, and of the link cover the writes,
  and `tb_link` and `tb_debug_link` test them (#102).
- `debug_link` holds a console byte that finds `free_i` at 0 for up to
  `G_WAIT` cycles, 50 ms, while `rx_flow_i` is high, with `rx_ready_o`
  low. Its proof bounds the wait, and `tb_debug_link` and `tb_link` test
  it (#110).
- `make timing` on the MEGA65 meets the budget: the core alone has
  +0.503 ns of slack, and its inputs and outputs leave 3.056 and 2.836 ns
  to the system around it, where V1.2's release check had 0.314, 2.254,
  and 2.456 ns.

**Benchmarks**

- The cycle counts do not change: 2356816 estimated cycles in the phases
  of the translated benchmark on the pipelined core, as at V1.2, and the
  model agrees with the core. The benchmark's module is 8531 words, as at
  V1.2. `hand.nasm` and `simple.nasm` use `CALL` and `RET`, which
  assemble to the same words as before (#93).

## V1.2 (2026-10-31)

The emulator shows the screen in a window while the program runs, with a
keyboard, a cursor, and the pace of a board (#83). Programs that a monitor
in ROM runs, at `0x8000`, print on the monitor's screen (#87, #88), and
the end of a host's input no longer silences the keyboard (#89).

**Upgrade notes.** A program that runs on the emulator with the
runtime's start-up files needs no change, and a C program only a
rebuild. In the order of who must act:

- `_exit` moves from `lib.nasm` into the start-up files, so a program
  that joins `lib.nasm` without a start-up file of the runtime's, and
  calls `exit`, must define `_exit` itself. New global labels:
  `___putc_vector` and `___console_putc` in `lib.nasm`, and `___exit.sp`
  in the `_mon` start-up files (#87, #88).
- The C library's `nice_putc` is an import from `env`, so every `.wasm`
  file that links `libc.a` was rebuilt, and `make -C runtime/libc wasm`
  rebuilds a program's own.
- `nice_putc` and `nice_print` write through `___putc_vector`, and may
  change R1–R6 and the flags when another routine is behind it. With the
  console, `_nice_putc` still changes nothing, and `_nice_print` changes
  R1 and the flags, no longer R2. The trap report uses R9, not R3. Each
  character costs a step or two more.
- The end of the input is the line's. After a break on a board's UART, or
  a half-close or disconnect on the emulator's link, a keyboard's bytes
  still reach the program, and over TCP a new connection starts the input
  anew (#89). A board's FIFO should do the same (DEVICES.md §5).
- With `--window`, the emulator runs one step per microsecond, so a
  timer period of P cycles lasts P microseconds, not P/100 as at 100 MHz,
  and `--speed` sets another rate. Without `--window` it runs as fast as
  the host can, as before.
- The window is optional. `zig build -Dwindow`, or `make window` in
  `emulator/`, builds niceemu with it, and fetches SDL 3 and compiles it
  from source, with no system packages. A build without `-Dwindow`
  fetches nothing and needs only Zig, as before. Zig 0.17.0, as in V1.1.
- `--link ADDR:PORT` serves the debug link on another address than
  `127.0.0.1`, so that a host on another computer can connect (#84).
- For a board: DEVICES.md §1 now defines the bytes of the keys, which NiceMonMEGA65's
  keyboards already send, and the cursor at `0xFFFFFF80`–`0xFFFFFF82`,
  numbered as the board's screen registers. In the emulator these words
  stay ordinary memory. The ports of both cores, `wb_dmux`, and the
  devices are as in V1.1.
- For a board: the debug link (`hdl/src/debug_link.vhd`) has a side port for a client
  inside the system (#86), and `rx_resume_i`, a pulse that starts the
  line's input anew after a break, for a board that serves the link over
  TCP (#90). The new inputs have defaults, so a board that does not
  connect them builds as before. The protocol is still version 5.

**Specification and documents**

- DEVICES.md §1 specifies the window: the screen in 16×32 characters, the
  cursor, the keys, and the pace of one step per microsecond. With the
  window, a console read returns 0 while no byte waits, as a board's
  does. With `--link`, the keys and the host's bytes share the input
  buffer, as a board's keyboard and UART share its FIFO. DEBUG.md §7 says
  that a read does not wait then.
- DEBUG.md §7: the emulator serves the link on `127.0.0.1` unless it is
  given another address (#84).
- DEBUG.md §6: while the processor runs, a system should return the
  current R0–R15, as the emulator always did (#85). §3: a system may have
  a client of its own for the debug registers and the memory, with no
  lock between it and the host (#86).
- ABI.md, "Programs under a monitor": a program that a monitor in ROM
  loads at `0x8000` and calls on its stack, with R1 = its putc routine
  or 0, R2 = `argc`, and R3 = `argv`, returns to it with `main`'s result
  in R1, and may use the memory from `0x8000` up to the SP it was called
  with. At the return the monitor may rely on SP and R1 only (#87).
  Device routines: `___putc_vector`, which `nice_putc` and `nice_print`
  write through (#88).
- DEVICES.md §1 and §5, and DEBUG.md §1 and §7: a break, a half-close, or
  a disconnect ends the line's input, not the keyboard's, and over TCP
  the connection is the line (#89).
- Two documents are new. doc/TOOLCHAIN.md has the tools, what each reads
  and writes, the steps that build a program, and the host tools they
  need; it was the README's Toolchain section. CONTRIBUTING.md has the
  tests and the rules for a change, for human contributors. The README is
  for users: it sums up the emulator, says how to build it, and runs a
  worked example. `hdl/src/`, `sim/`, `test/`, and `formal/` each have a
  README that lists their files.
- A second worked example in the README runs
  `doc/intro/examples/keys.nasm` in the window. It writes a title in
  color, and echoes the keys typed on the screen with a blinking cursor.
  `make -C doc/intro test` runs it from a file of keys.

**Emulator (`niceemu`)**

- `--window` shows the screen in a window of 1280×800 pixels, which
  scales when resized, with the font Spleen 16×32, as on NiceMonMEGA65.
  The console reads the file of `--input`, if given, then the keys typed
  into the window, and not stdin. A read returns 0 while no byte waits.
- The run is paced at one step per microsecond, so that the microsecond
  counter keeps the host's time. The timer still counts one cycle per
  step, so its period of P cycles lasts P microseconds, not P/100 as at
  100 MHz. `--speed N` sets another
  rate, and `--speed 0` runs as fast as the host can.
- At the halt or the step limit, the report is printed, and the window
  stays until it is closed. Closing it before ends the run with the new
  exit status 4.
- `--window` works with `--link`: the window shows the screen over every
  run, also while the processor is held, and closing it ends niceemu.
- `make window-test` runs `test/window.py` on SDL's dummy video driver,
  with no display, and CI runs it in a job of its own.
- `--link ADDR:PORT` serves the debug link on ADDR, an IPv4 address or an
  IPv6 one in brackets, so that with `0.0.0.0` a host on another computer
  can connect (#84). `--link PORT` still serves it on `127.0.0.1` only.
  The link has no authentication.
- With `--window --link`, keys typed after the host's input has ended
  reach the program, and a read returns `0x200` only while no byte
  waits. A new connection clears the end of the input, so a second host
  can type to a program that read the end (#89).

**Runtime and C library**

- `start_mon.nasm`, `start_wasm_mon.nasm`, and `start_wasm_trap_mon.nasm`:
  the start-up code for a program under a monitor (#87). `exit` is the
  `_exit` of the start-up file: the `HALT` after `main` in the plain
  files, and a return to the monitor in these. `test/monitor.nasm` stands
  in for a monitor in the tests, which `make programs` in `hdl/` runs on
  the cores too.
- `___putc_vector`: `nice_putc`, `nice_print`, and the C library's
  output, `printf` included, go through it, so that the start-up code
  under a monitor sends them to its screen (#88). The trap report follows
  it too. `nice.h` declares `nice_putc` as an import from `env`, as it
  does `exit`.
- `nice_getc`, `getchar`, and the `getc` of `nice.zig` and `nice.rs`
  return the end once the line's input has ended; a keyboard's bytes may
  still come after it (#89).

**Translator (`nicewasm`, `nicebuild.py`)**

- `nicebuild.py --monitor` builds a program for a monitor, with
  `start_wasm_trap_mon.nasm`, or `start_wasm_mon.nasm` with
  `--no-trap-report` (#87). `test/build.py` runs one after the runtime's
  stand-in for a monitor.

**FPGA cores**

- The debug link returns the core's registers while the processor runs,
  not those of the last stop, so a host sees R15 move (#85).
- The debug link has a side port, word by word, for a client inside the
  system, such as an on-board debugger: `side_valid_i`, `side_we_i`,
  `side_addr_i`, `side_data_i`, `side_done_o`, `side_err_o`, and
  `side_data_o` (contract g in its header). The host keeps the UART or
  TCP line while the client works, and gets the notices of its stops
  (#86). A host's word now waits for the link to take it, so a word that
  comes during another client's access is not lost.
- The debug link has `rx_resume_i`, a pulse that starts the line's input
  anew after a break: `eoi_o` falls, and the host's console bytes reach
  the program again. A board that serves the link over TCP pulses it when
  a host connects, as the emulator starts the line anew at a connection
  (#90). Nothing else changes: the breakpoints, the hold, and the pause
  stay. A resume wins over a break in the same cycle. DEBUG.md §7 lists
  it among the rules the link asks of its board, and says which of its
  TCP rules are the emulator's.
- `make formal` proves the link with a free side client, and the covers
  run with and without one. It proves that `eoi_o` is low in the cycle
  after `rx_resume_i`.
- `hdl/Makefile` keeps `/opt/Xilinx/2025.1/Vivado/bin/vivado` as the
  default of `VIVADO`, so that `make timing` works as is on the machine
  that has it; another machine sets `VIVADO` (#61).

**Benchmarks**

- The cycle counts do not change: 2356816 estimated cycles in the phases
  of the translated benchmark on the pipelined core, as at V1.1. The
  output between the phases costs a call per byte now, outside them. The
  benchmark's module is 8531 words, from 8537, with `nice_putc` an
  import (#88).

**Release**

- Each release has niceemu for x86_64 Linux as files to download: a
  static build without the window, and a build with it for glibc 2.31
  or later (#101). `.github/workflows/release.yml` builds them with
  `make -C emulator dist`, runs the tests on each, and creates the
  release from the tag's section of these notes.
- `release.py tag` refuses a tag whose version differs from that in
  `emulator/build.zig.zon`, and `release.py section` prints the section
  of a tag.

## V1.1 (2026-10-28)

A disassembler, `errno` in the C library, and debug link version 5, in
which a clear ends the halt. The long simulations run in nvc, so
`make slow` takes 4 minutes instead of about 8 hours at V1.0.

**Upgrade notes.**

- The debug link is now version 5: when a clear starts, bit 1 of the
  control register, the halt reason, and the stop register read 0
  (#79). `debug_link.vhd` and `niceemu --link` both do this. Its ports
  do not change, and a host of versions 1 to 4 works with it. This is a
  new minor of major 0 (DEBUG.md §9).
- No other interface change: the ports of both cores, `wb_dmux`, the
  devices, and the address map of DEVICES.md are as in V1.0. A system
  built for V1.0 needs no change in its VHDL.
- `make slow` and `release.py check` need nvc, tested with 1.20 here
  and 1.23 in CI. `make slow SIM=ghdl` runs them in GHDL instead.
- Zig 0.17.0, as in V1.0.

**Specification and documents**

- DEBUG.md §9 sets the rules for versions (#81). The version byte is a
  major in bits 7–4 and a minor in bits 3–0. A new minor keeps every
  host of an older minor of its major working. The table of versions
  moves to §9.
- WASM.md, "Traps", installs a trap handler in NICE assembly, not in C
  code that does not build (#75).
- The seventh review, `doc/review/seventh-repository-review.md`, of the
  changes since V1.0. Its fixes are in the sections below.
- Open items, undecided questions, and ideas are GitHub issues.
  `TODO.md` only points there, and `doc/review/decisions.md` lists what
  was decided against.

**Emulator (`niceemu`)**

- With `--link`, a pause ends a console read that waits for input
  (#56). The processor pauses before the read, with nothing taken, and
  a go on runs it again. A step at such a read pauses again at once. An
  instruction that reads the console twice gets back the byte its first
  read took.
- `--link` serves debug link version 5.

**Assembler (`niceasm`)**

- `nicedis.py` disassembles a `.bin` file into `.nasm` in the layout of
  `nicefmt.py`, which `niceasm` assembles back to the same words (#80).
  With `--symbols` it uses the labels of a symbol file, read as
  `niceemu --symbols` reads it. `--start` and `--end` are decimal, or
  hex with `0x`.

**Runtime and C library**

- `errno.h`, with `EINVAL`, `EDOM`, `ERANGE`, and `EILSEQ` (#82).
  `strtol` and `strtoul`, and so `atoi` and `atol`, set `errno` to
  `ERANGE` on an overflow.
- `strtol` and `strtoul` convert nothing for a base other than 0 and 2
  to 36, and set `errno` to `EINVAL`. Before, a base above 36 read past
  the end of the string.

**FPGA cores**

- `debug_link.vhd` follows version 5. No other change to `hdl/src` but
  in `G_FORMAL` and comments.
- `make timing` has its own budgets for the inputs and the outputs of
  the core: 1.5 and 2.2 ns, from what NiceMonMEGA65 measured in its
  system at V1.0 (#57).
- `SIM=nvc` runs the core simulations in nvc, with the same traces as
  GHDL (#77). `make test` stays in GHDL, which is faster on short runs.
- `make strides` sweeps the interrupt programs with strides 17, 31, and
  64 in minutes. `make sweep`, one interrupt per run, takes hours and is
  run only after a change to the interrupt path.
- `make formal` proves every assumption of a stage proof of the stage
  it names. CI runs it with the OSS CAD Suite, and the bounded check of
  the whole pipelined core covers 12 cycles, not 8.

**Benchmarks**

- The cycle counts do not change: 2356816 estimated cycles in the phases
  of the translated benchmark on the pipelined core, as at V1.0.

**Release**

- `make slow` runs both cores at once, in nvc, and leaves `hdl make
  programs` to CI (#76). It took 4 minutes on 20 CPUs.
- CI runs the programs in nvc, one job per core, on Node 24 actions and
  Ubuntu 24.04. It checks the digest of the OSS CAD Suite it downloads.
- The checklist names the debug link's version among the interface
  changes, and its row in DEBUG.md §9 among the documents.
- A release here that misses timing on the MEGA65 gets no release of
  NiceMonMEGA65.

## V1.0 (2026-10-27)

The first release that is not a candidate. The cores, the debug link, and
the address map are those of RC06; this release moves the tools to Zig
0.17, lays out NICE assembly in columns, and names the releases as
versions.

**Upgrade notes.**

- Zig 0.17.0 is now the only supported version. Zig 0.15 no longer builds
  `niceemu` or the Zig runtime modules.
- No interface changes: the ports of both cores, `wb_dmux`, the devices,
  `debug_link.vhd`, and the address map of DEVICES.md are as in RC06. A
  system built for RC06 needs no change in its VHDL.
- Releases are now named `Vmajor.minor`. NiceMonMEGA65's release with
  the same name pins this one, and its releases that keep the submodule
  add a third number, such as `V1.0.1`
  ([release/RELEASE.md](release/RELEASE.md#version-names)).

**Specification and documents**

- DEBUG.md's table of protocol versions lists version 4, the breakpoints
  of RC06.
- All NICE assembly in the documents and the slides is laid out in
  columns.

**Emulator (`niceemu`)**

- Builds with Zig 0.17.0, on its `std.Io` interface. Its behavior, the
  trace format, and the debug link do not change.

**Assembler (`niceasm`)**

- Every `.nasm` file in the repository is laid out in columns: the label
  in column 0, the condition in column 8, the mnemonic in column 16, the
  operands in column 24, and the comment in column 40, with spaces only.
  The binaries do not change.
- `nicefmt.py` checks that layout, and with `--write` fixes a file. It
  keeps every word and comment. `make test` checks every `.nasm` file.
- `nice.vim` is a Vim syntax file for `.nasm` files (assembler/README.md).

**Runtime and C library**

- The Zig modules are rebuilt with Zig 0.17. The float library is 6895
  words, not 7079, and `test/safe.zig` 5932, not 5156.

**Translator (`nicewasm`, `nicebuild.py`)**

- The output of `nicewasm` follows the column layout.
- The README no longer warns against Zig's own wasm backend
  (`-fno-llvm`): with Zig 0.17, `runtime/test/nicezig.zig` built with it
  prints the same as with LLVM.

**FPGA cores**

- No change to `hdl/src`. `make timing` compares the MEGA65 slacks with a
  budget in `hdl/test/timing_budget.py`: the core alone meets 10 ns, and
  its ports leave 1.5 ns to the system around it. A miss warns and fails
  nothing.
- README.md shows a badge for 100 MHz on the MEGA65, which NiceMonMEGA65
  writes for its last tag. RC06 met it there: WNS +0.376 ns.

**Benchmarks**

- The cycle counts do not change: 2356816 estimated cycles in the phases
  of the translated benchmark on the pipelined core, as at RC06.

**Release**

- `release.py tag` names the tag `V1.0`, then the next minor version, and
  refuses a name that is not `Vmajor.minor` or does not come after the
  last tag.
- `release.py check` runs `make timing` and records the budget result in
  the stamp, without gating on it. NiceMonMEGA65 (RELEASE.md step 7)
  follows the tag and gates nothing.

## RC06 (2026-10-26)

**Upgrade notes.**

- Both cores have two new inputs without defaults, `brk_addr_i` and
  `brk_en_i`, and a generic `G_BREAKS` (0 to 8, default 0). A system
  without breakpoints ties `brk_en_i` to all zeros. Otherwise connect them
  to the new outputs `brk_addr_o` and `brk_en_o` of `debug_link.vhd`, with
  the same `G_BREAKS` on both.
- A core with breakpoints can pause on its own: `paused_o` rises while
  `pause_i` is 0. It goes on only after `pause_i` has been 1 and is 0
  again. `debug_link.vhd` does this.
- `run_i` of the performance counters and the fetch statistics must now
  be low while the core is paused, too: drive it with
  `not paused_o and not halted_o` of the core, and low while it is held.
- The debug link is now version 4. A host checks the version register at
  `0xFFFFFFF2` before it uses a breakpoint.

**Specification and documents**

- DEBUG.md: debug link version 4 adds up to eight breakpoints (#55), the
  notice `x`, and the stop register, which lasts until the next go on. A
  connection clears the breakpoints.
- DEVICES.md: the cycle and microsecond counters stop while the core is
  paused. The microsecond counter is exact for any clock of 1 MHz or more.

**Emulator (`niceemu`)**

- `--link` serves debug link version 4, with four breakpoints.
- A signal ends a console read, so Ctrl-C works while a program waits for
  input.

**Assembler (`niceasm`)**

- `--symbols` is refused when it names the input or the output.

**Runtime and C library**

- The trap report prints `trap ?: unknown trap` for a code above 7.
- `CLOCKS_PER_SEC` is a `clock_t`.

**Translator (`nicewasm`, `nicebuild.py`)**

- `nicebuild.py` has `--asm`, rejects a stack or memory size that is not
  positive, checks the output path early, names the failing script, and
  says so when the compiler is not installed.

**FPGA cores**

- Both cores and `debug_link.vhd` have breakpoints (#55). DECODE of the
  pipelined core compares the addresses ahead, so the cycle counts do not
  change.
- `debug_link.vhd` drops a packet whose checksum has a high digit that is
  not hex, and none of its bytes reaches the program, as in niceemu.
- The formal checks prove the multi-cycle core's ports by k-induction, and
  WRITE's interrupt ports of the pipelined core for every cycle.

**Benchmarks**

- The cycle counts do not change: 2356816 estimated cycles in the phases
  of the translated benchmark on the pipelined core, as at RC05.

**Release**

- `release/RELEASE.md` is the release checklist, and `release/release.py`
  scripts its mechanical parts. `make release-check` runs the gates.
- `make wasmcheck` rebuilds the checked-in `.wasm` files and compares them.
- CI runs the programs on each core in three shards.

## RC05 (2026-10-26)

**Upgrade notes.**

- Both cores have a new input, `pause_i`. Tie it to `'0'` if the system does
  not pause the core.
- `debug_link.vhd` has three new ports without defaults: the output
  `pause_o`, and the inputs `paused_i` and `halt_reason_i`. Connect them to
  the core's `pause_i`, `paused_o`, and `halt_reason_o`.
- `halted_o` of both cores now rises only once no bus cycle is open, as
  `paused_o` does, so a system can take over the buses when it rises.
- The debug link is now version 3. A host checks the version register at
  `0xFFFFFFF2` before it uses the pause or the single step.

**Specification and documents**

- DEBUG.md: debug link version 2 adds a pause, and version 3 adds a single
  step (#53). A counter snapshot may be taken on a link read while the core
  is paused (#52). The debug UART runs at 2 Mbaud.

**Emulator (`niceemu`)**

- `--link` serves debug link version 3, with the pause and the single step.

**Runtime and C library**

- `fgets` with `n` = 1 stores `""` and returns `s`.
- `stdlib.h` defines `EXIT_SUCCESS` and `EXIT_FAILURE`.
- The trap report names the traps as the emulator does.

**Translator (`nicewasm`, `nicebuild.py`)**

- `nicebuild.py --symbols` keeps the names of a Zig program.
- `nicebuild.py` no longer passes the caller's `MAKEFLAGS` to the commands
  it runs.

**FPGA cores**

- Both cores have `pause_i`, `paused_o`, and `halt_reason_o` (#48). While
  `pause_i` is 1, the core stops at the next step boundary. One cycle of
  `pause_i` = 0 while paused runs exactly one step. `paused_o` and
  `halted_o` rise only once no bus cycle is open, so a system can take over
  the buses. `halt_reason_o` gives the reason of the halting step.
- `debug_link.vhd` serves the pause and the single step.
- Inside the pipelined core, DECODE, PREPARE, and WRITE now hand over with
  valid/ready handshakes. The cycle counts do not change.

**Benchmarks**

- Dhrystone refuses fewer than one run.

## RC04 (2026-10-24)

**Upgrade notes.**

- `fetch_stats.vhd` has a new input, `run_i`, which defaults to `'1'`. Drive
  it with "the core is running", as for `perf.vhd`, so that the statistics
  stop while the core is held or halted.

**Specification and documents**

- DEBUG.md specifies the debug link, a byte protocol to load, run, halt,
  and inspect a program over a UART or TCP.
- DEVICES.md: the input FIFO of a system drops input that arrives while the
  processor is held or halted, and a full FIFO sends the link's `o` notice
  (#47).
- A `W` request that wraps past `0xFFFFFFFF` is answered with error `02`.

**Emulator (`niceemu`)**

- `--link PORT` serves the debug link over TCP instead of running the
  program once. With PORT 0, it picks a free port.

**Translator (`nicewasm`)**

- A loop now closes with a conditional `ADD R15, R15, offset`, which the
  pipelined core predicts taken. The benchmark takes 1.2% fewer cycles.

**FPGA cores**

- `debug_link.vhd`, the byte-stream part of the debug link, with a formal
  proof.
- The pipelined core predicts a backward conditional `ADD PC, PC` taken.
- The fetch statistics stop while the core is held or halted, as the other
  counters do.
- Fixed: a request of the debug link could start a memory access while the
  board was still clearing memory, after a dropped `W` started the clear.

**Benchmarks**

- `simple.nasm` is `hand.nasm` with `vm` and `strings` as a simple C compiler
  would emit them.
- `hand.nasm` and `simple.nasm` close their loops so the predictor takes
  them.

## RC03 (2026-10-24)

**Upgrade notes.**

- `niceemu` has no step limit by default. It was 100000000. Use `-n N` to
  set one.
- `perf.vhd` has a new generic, `G_CLK_HZ`, which defaults to 100000000.
  Set it to the system's clock frequency, or the microsecond counter runs
  at the wrong rate.
- New global labels in the runtime: `_exit`, `___trap_report`, and the
  `___trap.*` labels of `trapmsg.nasm`. A program that defines one of them
  does not assemble together with the runtime. `start_wasm_trap.nasm` is a
  new start-up file.

**Specification and documents**

- DEVICES.md adds a microsecond counter, `TIME_LO` and `TIME_HI` at
  `0xFFFFFF44` and `0xFFFFFF45`.
- The reserved I/O words are ordinary memory for data accesses in the
  emulator.

**Assembler (`niceasm`)**

- `--symbols FILE` writes the labels to a file.

**Emulator (`niceemu`)**

- The microsecond counter, which counts one microsecond per step.
- `--symbols FILE` reads the labels from `niceasm --symbols`. After a halt
  other than `HALT`, it prints the location by label, and after a wasm
  trap, the trap code and its location.

**Runtime and C library**

- New: `assert.h`, `time.h` with `clock`, `exit`, `rand`, `srand`, `stdin`,
  `stdout`, `stderr`, and the `FILE` functions, and `strcspn`.
- `trapmsg.nasm` prints the code and address of a wasm trap.
- mchess, a chess engine, is a test of the C library.

**Translator (`nicewasm`)**

- `nicebuild.py` builds C, Zig, or Rust sources into a `.bin` file in one
  step. It installs the trap report and can write a `.sym` file.

**FPGA cores**

- The microsecond counter, derived from the clock frequency `G_CLK_HZ`, so
  that it is exact at any frequency.

**Benchmarks**

- Dhrystone 2.1 runs on the C library and is checked on the emulator and
  both cores (`make dhry`, `make core-dhry`). The pipelined core does 0.247
  DMIPS/MHz.

## RC02 (2026-10-23)

**Upgrade notes.**

- Interrupt requests of one kind that merge now keep the vector of the
  first request. Before, which vector was kept was left open.
- `perf.vhd` has a new input, `run_i`, which defaults to `'1'`. Drive it
  with "the core is running", so that the cycle counter stops while the
  core is held or halted.

**Specification and documents**

- ISA.md states the memory model: data accesses are sequentially
  consistent, and no fence or barrier is needed.
- ISA.md states that same-kind interrupt requests merge, that each number
  in a program must be below 2^32, the syntax of symbols and the stricter
  rule for labels, that `*` starts a comment only at the start of a word,
  and that control instructions take no constant words. DEVICES.md says the
  read counter is 0 at the start of a run, and that a reset does not
  clear it.
- DEVICES.md says how a system built on the FPGA core may differ from the
  emulator.
- The cycle counter and the timer's COUNT stop when the core halts.
- The repository is under the MIT license. The terms of the 2004 example
  programs are recorded.

**Assembler (`niceasm`)**

- Fixed: an operand with many `[` took quadratic time.
- The README documents the overlap rule, the size of `.BLK`, the output
  order, and other behavior.

**Emulator (`niceemu`)**

- A request that finds one of its kind pending keeps the older vector.
- The console is flushed after each write on a terminal, and the output is
  flushed on SIGINT, SIGTERM, and SIGHUP.
- The README documents the exit statuses, the loader, the dump format, and
  memory use.

**Translator (`nicewasm`)**

- Rejects more invalid modules, and a negative `--library-memory`.
- No traceback for a long name subsection or an output that cannot be
  written.
- Fixed: nested blocks took quadratic time.

**FPGA cores**

- Both cores follow the rule that merged requests keep the first vector.
- `hdl/README.md` states the rules for driving the pipelined core, and what
  a system may add to its paths.
- The performance counters have `run_i`, and the cycle counter stops while
  it is low.

## RC01 (2026-10-22)

The first release candidate. It holds:

- **The specification**, [doc/ISA.md](doc/ISA.md): the programmer's model,
  instruction format, addressing modes, interrupts, memory, assembler
  syntax, and `.bin` format. [doc/DEVICES.md](doc/DEVICES.md) gives the
  devices in the I/O range: console, math unit, performance counters, and
  timer.
- **`niceasm`**, the assembler, one Python 3 script with no dependencies. It
  reproduces the 2004 example `.bin` files byte for byte.
- **`niceemu`**, the emulator, in Zig 0.15, with a trace format for
  comparing it with the cores, and `--color` for the screen colors.
- **The runtime library**: start-up code, integer and floating-point
  routines, and a small C library (`printf`, `string.h`, `malloc`, and a
  few more). [runtime/ABI.md](runtime/ABI.md) gives the C ABI.
- **`nicewasm`**, which translates WebAssembly into NICE assembly, so C,
  Zig, and Rust programs run on NICE.
- **Two FPGA cores** in VHDL-2008: a simple multi-cycle core and the
  pipelined core of [doc/MICROARCH.md](doc/MICROARCH.md). Both pass every
  comparison with the emulator in GHDL, and formal checks cover their ports,
  four stages of the pipeline, the devices, the shifter, and the ALU. The
  example board design is in
  [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65).
- **A benchmark**, six kernels timed with the performance counters, in
  translated C and written by hand.
- **A beginner's introduction** in slides, [doc/intro/](doc/intro/).
