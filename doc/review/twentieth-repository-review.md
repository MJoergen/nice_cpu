# Twentieth review of the repository, at commit fe62b14

Reviewed on 2026-12-15: the 18 commits between `V3.4` and the head of `dev-V3.5`, commit fe62b14 ("nicehdl: make timing of three devices"), before the release `V3.5`. An instruction with a small constant takes one word, as a quick instruction (#252). A sprite may have 8 bits a pixel (#248). `make timing` takes three devices as units (#254). Collision detection of the sprites (#247) and `make test` without git (#253) were closed as not planned. This review looks at the documents: what they say that is not so, and what they leave out.

**How it was checked.** I read ISA.md, README.md, CONTRIBUTING.md, CLAUDE.md with `hdl/CLAUDE.md`, TOOLCHAIN.md, doc/README.md, RELEASE.md, the `V3.5` section of RELEASE_NOTES.md, the new parts of HISTORY.md and decisions.md, and the texts of #248 and #252. Three fork agents read the rest whole, each in a scratch copy of the tree: the READMEs of the emulator, the debugger, and the demo with DEVICES.md and DEBUG.md; the documents of `hdl/` with MICROARCH.md; and the documents of the assembler, the runtime, the translator, the benchmarks, and the slides. I checked the quoted text of their findings against the tree, and some of the findings by a run of my own. Where a figure is an agent's measurement that I did not repeat, the finding says so.

In the scratch copies, `make test` passes in the assembler, the emulator, the debugger, the runtime, the translator, `bench/`, the demo, `hdl/` (665 lines of `PASS`, in GHDL), and `doc/intro`. `make -C doc test` and `make -C doc/intro pdfcheck` pass on the tree. So do `make -C hdl lint`, and the formal jobs `nice_pkg`, `perf`, and the `prove` tasks of the five stages. `make -C bench words`, `hazards`, `cycles`, `mathsteps`, `profile`, `compare`, `ray`, `dhry`, and `coremark` ran, and the benchmark and the float benchmark on the pipelined core in nvc. `V3.4` was built, to compare with. CI on fe62b14 had not ended when this was written: 14 of its 16 jobs had passed, and `hdl` and `formal` still ran.

## Summary

**The specification is right.** I found no error in ISA.md: its encodings, its rule for when the assembler writes a quick instruction, and its Appendix B agree with the tools. No finding is in the behavior of a core, of the assembler, or of the emulator's results.

**Three things deserve a decision before the tag.**

- **A translated program cannot be built for a board as released** without steps that no document gives. The notes offer `niceasm --long`, and `nicebuild.py` has no such option (§2.1).
- **The notes are silent on two costs.** The timing budget is met by fewer variants than in `V3.4`, and the emulator takes longer for a step (§1.1, §1.2).
- **The probe `quick` does not test what three documents say it does.** Five of the 16 shifts are not in it (§3.1).

**The rest is what the quick instructions left behind**: figures and sentences from when every constant was a word (§2, §4), four sentences that wait for board issues that are closed (§2.3), and lists without the new names (§5). The release's own steps are open, as expected (§1.3). CLAUDE.md has no finding.

**The findings are fixed**, on 2026-12-15, each in a commit of its own on `dev-V3.5` after the review's, 16 in all, with a paragraph "**Resolved.**" under each. Nothing is pushed, and no issue is filed.

What the fixes added beside sentences. `nicebuild.py --long` builds a program for a released board, and `translator/test/build.py` checks it against `niceasm --long` (§2.1). `quick` runs every shift and the ends of each constant, and a mutant of any of the five shifts that it lacked fails it, on the emulator, where all five passed (§3.1). An `[L]` before four loops of the runtime keeps the documented steps, and `quickrun.py` now wants the same steps in both forms, which fails on the library as it was (§4.2). The emulator asks `quick()` once a step, not twice (§1.2).

What the fixes cost, and what they left. The emulator still takes some 11% longer than `V3.4`'s for a step on the loop, and 4% on the C program, which the notes now say: three more ways to shorten `execute` gained nothing. `quick` takes 326 steps, where 245. DEVICES.md §8 says what the board's releases up to `V3.3.1` have, and a later tag of the board makes those sentences incomplete, not false.

On the result `make all` passes, with 1972 lines of `PASS`, every `make typecheck`, `make -C hdl lint`, and `make -C doc/intro pdfcheck`. `quick` passes on both cores. Not run: `make formal`, `make timing`, and `make slow`, as the fixes change no VHDL but a comment of `pipe_decode.vhd`, and `make -C emulator window-test`.

What is left is the release's: the push of `dev-V3.5`, a green CI run on the new head, `release.py check`, and the date of the section at the tag.

## 1. The release

### 1.1 The notes do not say that the timing budget is met less often

RELEASE_NOTES.md, the item **Timing**: the medians "differ from those of `V3.4` by less than one run varies. The budget is met in five of the seven, in either flow. Two variants miss the clock of 10 ns in the default flow". It does not say what was before. hdl/README.md at `V3.4` has "6 of 7" and "7 of 7", with a least slack of the core of 0.045 and 0.086 ns, so every variant met the clock. The message of 408533c says it: "The budget is met in 5 of 7 in either flow, where 6 and 7 met it." HISTORY.md (Quick instructions) has the medians alone. The goal is 100 MHz on the MEGA65 (CONTRIBUTING.md), and a reader who follows it learns that from the commit alone.

**Fix:** "where six and seven met it in `V3.4`, and every variant met the clock", in the notes and in HISTORY.md.

**Resolved.** The notes say "where six and seven met it in `V3.4`, and every variant met the clock", and HISTORY.md has the counts before and after.

### 1.2 The emulator takes longer for a step, and no document says so

| User time, least of the runs | `V3.4` | fe62b14 | |
|---|---|---|---|
| A loop of five instructions in the long forms, the same `.bin`, 84 million steps | 1.71 s | 2.12 s | 24% more |
| A C program, built by each release's `nicebuild.py`, 68 million steps | 1.72 s | 1.85 s | 8% more |

Both emulators are built as `make -C emulator build` does, and their runs alternated, 12 and 8 of each. The host was loaded by another session, so the sizes are rough. An agent found the step at e90d8f9, "run the quick instructions", which calls `quick()` for each instruction. The notes of `V3.4` gave the emulator's speed. A test of the class before the call, in a scratch copy, won back some 5% only.

**Fix:** a faster path in `execute`, or a sentence in the notes.

**Resolved.** `writesR15` called `quick()` and then itself at every step. It now tests the class first, and the loop takes 1.78 s where the head took 1.98 and `V3.4` 1.60, and the C program 1.63 s where 1.77 and 1.56. Three other changes of `execute` gained nothing more. The notes say what is left, some 11% and 4%.

### 1.3 The steps of RELEASE.md that are open

- **The version** (step 2.9): `emulator/build.zig.zon` says `3.4.0`, emulator/README.md names the files of `V3.4` in lines 14, 18, 19, 28, and 29, and the notes have no line "The version is 3.5.0."
- **The table of board tags** (step 2.2): NiceMonMEGA65 has a release `V3.3.1`, of 2026-12-13, which pins `V3.3` here. The row of `V3.3` lacks it, and `release.py preflight` warns.
- **The date** of the section, at the tag.
- **CI** on the commit to tag, and `release.py check`, whose stamp is not of this commit.

**Resolved.** `emulator/build.zig.zon` says `3.5.0`, the emulator's README names the files of `V3.5`, the notes have "The version is 3.5.0.", and the row of `V3.3` names the board's `V3.3.1`. `release.py preflight` warns of nothing. The date of the section waits for the tag, and CI and `release.py check` for the push (RELEASE.md steps 2.8, 5, and 6).

## 2. What a user meets

### 2.1 No document says how to build a C, Zig, or Rust program for a system without the quick instructions

The upgrade notes: "for one without it, `niceasm --long` writes a `.bin` file that runs on both." `nicebuild.py` runs niceasm itself, has no `--long`, and neither its help nor translator/README.md speaks of it. Every released board is such a system. A program of `nicebuild.py` on `V3.4`'s emulator:

      Halted (reserved control instruction) after 1 steps, PC=00000001

This works, and ran on `V3.4`'s emulator:

      translator/nicebuild.py --keep -o p.bin p.c
      assembler/niceasm.py --long -o p.bin p.full.nasm

**Fix:** an option `--long` of `nicebuild.py` that it passes on, with a test, or the two commands in translator/README.md and in the upgrade notes. I recommend the option, as a board follows a release later than its users do.

**Resolved.** `nicebuild.py --long` passes the option on to niceasm, and `translator/test/build.py` checks that the program is that of `niceasm --long`, and runs it. translator/README.md and the upgrade notes name it.

### 2.2 DEVICES.md §8 does not say that released boards halt at a quick instruction

Line 580, **Core**, explains that a program that niceasm of `V3.0` assembles halts on a board with an older core. It has no word on `V3.5`, whose programs halt on every released board. MJoergen/NiceMonMEGA65#232, which follows #252, is open.

**Fix:** two sentences, with that issue and §2.1's way out.

**Resolved.** The item **Core** of §8 says that the releases of NiceMonMEGA65 up to its `V3.3.1` halt at the first quick instruction (MJoergen/NiceMonMEGA65#232), and that `niceasm --long` and `nicebuild.py --long` write a program for them, in the commit of §2.3.

### 2.3 DEVICES.md §8 waits for four board issues that are closed

`release.py preflight` warns of #202 (the attributes, line 582), #211 (the random numbers, 593), #213 (the monitor and the Ethernet frames, 587), and #215 (the SD card's block, 585) of NiceMonMEGA65. Two sentences without a "yet" are in the same state: #205 (the sprites' bits, 582) and #216 (the host's keys, 592). All six were closed on 2026-12-14. Their commits are on the board's `dev-V3.4`, which has no tag, so the sentences are still true of its releases, up to `V3.3.1`. They turn false at the board's next tag. The board's issue for bit 13 of a sprite, MJoergen/NiceMonMEGA65#233, is not named.

**Fix:** "its releases up to `V3.3.1` have none (MJoergen/NiceMonMEGA65#202)", which stays true, and the same for the other five. Name the issue of bit 13.

**Resolved.** The six sentences say "its releases up to its `V3.3.1`", which stays true after the board's next tag, and §8 names MJoergen/NiceMonMEGA65#233 for bit 13. `release.py preflight` no longer warns of DEVICES.md.

### 2.4 DEVICES.md §4: a block outside the I/O range "costs a program nothing"

Line 359, the rule for a new device: "An absolute address is a constant word wherever it points (ISA.md §2.3), so a block outside the range costs a program nothing." A quick instruction reaches the first and the last 2¹⁶ words alone. `MOVE R1, @0xFFFFFF40` is one word, `0d63ff40`, and `MOVE R1, @0xFFFD2000` two. The I/O range and the screen are within reach. The blocks at `0xFFFB0000` to `0xFFFDFFFF`, of the SD card, the keys, and the video, are not.

**Fix:** say that an access by an absolute address costs a word more there, and one through a pointer none. The rule stands, as a block is mostly reached through a pointer.

**Resolved.** §4 says that an access through a pointer costs no word more, and one by an absolute address one word in the first and the last 2¹⁶ words and two below `0xFFFF0000`.

### 2.5 The assembler matches the 2004 files "byte for byte" only with `--long`

CONTRIBUTING.md lines 53 to 55: "The assembler reproduces their original `.bin` files byte for byte". Without an option, all three differ now. assembler/README.md says that they need `--long`, but its table of tests (line 259) does not. TOOLCHAIN.md line 99, "so its example binaries can be compared directly", and the same words in assembler/README.md (Output format) have no `--long` either.

**Fix:** "with `--long`" in the four places.

**Resolved.** CONTRIBUTING.md, TOOLCHAIN.md, and the two places of assembler/README.md say "with `--long`". CONTRIBUTING.md names `quick.nasm` beside `cputest.nasm` too (§3.2).

## 3. What the documents say of the tests

### 3.1 `quick` does not run every shift, nor each constant at both ends

emulator/README.md line 1300: "`quick` runs every quick instruction (ISA.md §5.4), with its constants at both ends, R0, R14, and R15 as its registers, and every shift". MICROARCH.md lines 1096 to 1098 say the same, and the comment in `quick.nasm`, "opcodes 0 to 7 on 80000001 by 4", is of a part that runs five of the eight. `test/quick.bin` has 11 of the 16 opcodes: `C<1`, `C<<`, `0>C`, `1>C`, and `>>C` are missing. By the agent's reading, both ends of the constant are there for `MOVE Rx, c`, `ADD`, the accesses `@c[Ry]`, and the shift's count, and not for `CMP`, `AND`, `AND[M]`, and the accesses `@c`.

The agent made four of the missing shifts run as `0<0` in a copy of the emulator: the unit tests and `quick` still pass. The rest of `make test` was not run on that mutant. The random programs and the proof of `nice_pkg` have every shift, so the cores are covered.

**Fix:** the five shifts and the missing ends in `quick.nasm`, with results worked out by hand. A new rule gets a test (CONTRIBUTING.md), so I prefer that to weaker sentences.

**Resolved.** `quick.nasm` runs the five shifts with `[M]`, and the ends of 17 bits of `CMP`, `AND[M]`, and the accesses at c, and the other end of 13 bits of `AND`, each result worked out by hand. An emulator that runs any one of the five as `0<0` fails the probe, where it passed. Both cores pass it. The sentences of the README and MICROARCH.md are now true, and the comment of the shifts to the left is right.

### 3.2 `cputest` is no longer a test of "the whole instruction set"

CONTRIBUTING.md line 58 and emulator/README.md line 1284. It is assembled with `--long`, so it has no quick instruction.

**Fix:** "but the quick instructions, which `quick` tests", in both.

**Resolved.** emulator/README.md says "but for the quick instructions, which `quick` tests", and CONTRIBUTING.md names `quick.nasm` beside it.

### 3.3 hdl/README.md does not describe the new tests

- `short` and `shortfar` are described (What the tests check), and `quick` is not.
- Nothing says that the programs of `hdl/test` are assembled with `--long`. Only a comment in `hdl/Makefile` does. Who assembles one by hand gets another layout.
- Lines 1382 to 1386: `tb_perf` also counts a quick jump, and a quick store of R15, which is none.

**Fix:** a sentence for each.

**Resolved.** hdl/README.md describes `quick`, says that the other programs are assembled with `--long`, and names the quick `MOVE R15, c` and the quick store of R15 of `tb_perf`.

## 4. Figures and sentences from before the quick instructions

### 4.1 Sizes

| Where | It says | It is |
|---|---|---|
| DEVICES.md §11.5, line 959 | "some 20 words at every use" | some 12 |
| | "286 words of the library" | 176 |
| | "5% more words" | 4% |
| | "201 words more" | 122 |
| | "the whole library, 487 words" | 298 |
| translator/README.md line 109, `--inline-fpu` | "4.8% more words" | 4.1%, 7530 where 7236 |
| translator/README.md line 402 | "three words, not six" | not five |
| translator/DESIGN.md line 202 | "some 6 words" | 5 |
| decisions.md, #67 | `lib.nasm` (279 words), `muldiv_mpu.nasm` (141), and `float_fpu.nasm` (487) | some 224, 80, and 298 |

I measured the sizes of the libraries and of `printf`. The 12, 5, and 7530 words and the "not five" are the agents'. The entry of #67 had its last figure changed to 2108 by this release, and not the three before it.

**Resolved.** The sizes are those of the quick forms: some 12 words, 176, 4%, 122, and 298 in DEVICES.md §11.5, 4.1% and "not five" in translator/README.md, some 5 words in DESIGN.md, and some 224, 80, and 298 words in decisions.md.

### 4.2 Steps: the padding before a loop runs where it did not

The one-word forms move the parity of the code before a loop, so that the `NOP` of an `.ALIGN 2` now runs. These counts are one too low:

| Routine | Documented | Now |
|---|---|---|
| `_nice_palette_default` | 3586 | 3587 |
| `_nice_screen_clear` | 7682 | 7683 |
| `__udiv64` in software | 839 | 840 |
| `__umod64` in software | 842 | 843 |

They are in runtime/README.md lines 149 and 205, and in the comments of `lib.nasm` (lines 179 and 236) and `muldiv_soft.nasm` (110, 135, 140, 150, and 172). I ran the first, and the others are the agent's. `quickrun.py` lets the steps differ, so no test fails.

ABI.md has a rule for just this, and its example no longer works: "the code before it may take a word more or less instead, as `CLR` for `MOVE` with a 0 does." `MOVE R1, 0` is one word, as `CLR R1` is.

**Fix:** one `[L]` before each such loop, which gives the documented counts back, and ABI.md's example with `[L]`.

**Resolved.** An `[L]` is before each of the loops, and before that of `nice_frame_wait`, which had a step more too, so the documented counts hold. The size is the same. ABI.md's example is `MOVE[L] R1, 256`. `quickrun.py` no longer lets the steps differ, and fails on the library as it was.

### 4.3 Cycles and shares

By the model `bench/pipecycles.py`, measured by the agents:

| Where | It says | It is |
|---|---|---|
| demo/README.md lines 109 to 111, the sieve | 79000 cycles, 2.6 per instruction, 38 a microsecond | 76000, 2.5, and 40 |
| DESIGN.md lines 692 to 694, every target even | "1.9 % more cycles" | 2.1% |
| the same, the rule of `.ALIGN 2` | "0.8 % fewer" | 0.1%, 2310030 where 2312006 |
| hdl/README.md line 502, `strings` | 2.3 | 2.2 |
| MICROARCH.md line 371, dropped reads | 3.9% | 3.8% |
| MICROARCH.md line 443, `JMPR` in translated code | 4.4% | 4.5% |
| MICROARCH.md line 360 | 3.4% | 3.5% |

The second row of DESIGN.md is more than a figure: the rule now gains next to nothing on `bench.c`, for 0.7% of its code. It still keeps a change in one routine from moving the cycles of another (ABI.md).

**Resolved.** The demo's README has 76000 cycles, 2.5, and 40, hdl/README.md 2.2, and MICROARCH.md 3.5%, 3.8%, and 4.5%. DESIGN.md has 2.1% and 0.1%, with the 0.8% of the long forms, and says that the rule stays for its other reason, that a change in one function moves the cycles of no other.

### 4.4 decisions.md: the size of a statement "depends only on its operand modes"

The entry of #192, "An assembler that picks the long or the one-word form by the distance", gives this as its reason. ISA.md §10.1 now has "on its operand modes and on constants without a label". The decision stands, and its reason needs those words.

In the entry of #252 on destination mode 011, "about half of what the quick instructions save" is of the ROM's two images. In translated code it is 61 to 69%, by the issue's own table. Its "114" LUTs are of the prototype with sixteen commands, not of the eleven.

**Resolved.** The entry of #192 says "and on its constants without a label". The entry of mode 011 says "in the ROM's two images, and some two thirds in translated code", and that the 114 LUTs were of a prototype of sixteen commands.

## 5. Lists that lack the new names

- **What `nice_pkg` holds and proves**, without the quick instructions: hdl/README.md line 1871, MICROARCH.md line 1121, ASSUMPTIONS.md line 122, and hdl/src/README.md line 15.
- **The units of `timing.tcl`**, hdl/README.md line 60: four, where #254 made them seven.
- **DECODE's early jumps**, hdl/README.md line 481: "Turns a quick instruction into the one it stands for. Redirects FETCH at once for ... `MOVE R15, c`". A quick `MOVE R15, c` is not redirected (MICROARCH.md §5.4). Say "in its form of two words".
- **`NICE_SPRITE_8BIT`** in runtime/README.md line 375, the row of `nice.h`. The rows of Zig and Rust have theirs.
- **The slides.** "Quick instructions" lacks the rule that a jump, with the destination R15, stays long, though a later slide shows `MOVE R15, 4` as two words. "Two modifiers can follow the mnemonic" are three. The date is November 2026, in two places.

**Resolved.** The four lists name the long forms of the quick instructions, hdl/README.md has the seven units of `timing.tcl`, and it and the header of `pipe_decode.vhd` say "in their forms of two words". runtime/README.md has `NICE_SPRITE_8BIT`. The slides have the rule for R15, `[L]` among the modifiers, and December 2026, and `make -C doc/intro pdfcheck` passes.

## 6. Older and small

- **README.md line 13**: "a single instruction word format". ALU and SHIFT instructions share one, and the control and the quick instructions have others (ISA.md §2.1). Older than this release, and less true with it.
- **hdl/README.md lines 2293 and 2315**: "the two lemmas", and three follow. Older.
- **DEVICES.md line 625**: "as one access: nothing, can write the word", with a comma too many. Older.

**Resolved.** hdl/README.md says "the lemma of the signed correction" and "The three lemmas", the comma is gone, and README.md says "a 32-bit instruction word".

## 7. What is correct

- **ISA.md**, all of it, as far as reading and the examples show: I worked out the three example encodings of §5.4 and some of its commands by hand. The agent tried the assembler at the ends of 17, 13, and 8 bits, with `.EQU` names above and below, with labels, R15, `[L]`, and `--long`, and took 20000 random quick words through nicedis and back.
- **The "where N" figures of the notes** compare with `V3.4`, and not with a commit of the branch, which three reviews in a row had found wrong: 9690, 24702, 4920, 487, and 6100 words, and the timing's medians.
- **bench/README.md and runtime/README.md**: every other size and step that was measured.
- **README.md's worked example**, and the slides' listings.
- **Bit 13 of a sprite** (#248) in DEVICES.md §13, the emulator, and the runtime's names.
- **The resources of `eth_regs.vhd`** in Vivado (#254): 363 LUTs, 128 registers, and 3 block RAM tiles.
- **CLAUDE.md** against the Makefiles.
- **DEBUG.md**: nothing in it changed with #252 or #248.

Not checked: `make timing` of the core and its spread, whose figures I compared with the commit and `V3.4`'s README alone; `make programs` on a core; the multi-cycle core's cycles; the rows of Dhrystone, CoreMark, and the raycaster on a core; `make window-test`, `dist`, `ymfmcheck`, `wasmcheck`, and `fuzz`; and the figures of the FPU and the sound, whose sources did not change.
