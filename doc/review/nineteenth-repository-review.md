# Nineteenth review of the repository, at commit d917eee

Reviewed on 2026-12-12: the 32 commits between `V3.3` and the head of `dev-V3.4`, commit d917eee ("doc: when the core counts the free chunks"), before the release `V3.4`. They are the 10 issues of the milestone. `nicebuild.py --entries` builds functions into routines that a running program loads and calls (#246). A sprite may be mirrored, magnified, and drawn behind the foreground (#232), and bit 9 of the mode word gives the text an underline and a blink (#245). `RANDOM` at `0xFFFFFF52` is a word of random numbers (#249). The queue of Ethernet frames is in chunks, and bit 3 of `ETH_CSR` keeps out the broadcasts (#250). The SD card's buffer is also a block at `0xFFFB0000` (#244). A host on the debug link holds keys down (#240), `niceemu --link` takes `--input FILE` (#251), `--frames` replaces the frames of an earlier run (#242), and the tools on a UART set its low latency mode (#243). This review looks at the documents: what they say that is not so, and what they leave out. CLAUDE.md, which a session of Claude Code reads first, has a part of its own (§5).

**How it was checked.** Each document that says what is true now was read whole, not only its diff, and its statements checked against the code, a test, or a run. I read README.md, CONTRIBUTING.md, CLAUDE.md with `hdl/CLAUDE.md`, TOOLCHAIN.md, doc/README.md, RELEASE.md, the `V3.4` section of RELEASE_NOTES.md, the new sections of HISTORY.md, decisions.md, and DEVICES.md §8, and the 10 issues with their comments beside HISTORY.md and decisions.md. CLAUDE.md was checked line by line against the tree and the Makefiles. Three fork agents read the rest, each in a scratch copy of the tree: the READMEs of the emulator, the debugger, and the demo with DEVICES.md and DEBUG.md; the documents of `hdl/` with MICROARCH.md; and the documents of the assembler, the runtime, the translator, the benchmarks, and the slides, where the work was to measure each figure again. I checked each of their findings against the tree, or by a run of my own, before it went in here, and those that did not hold are not here.

On the unchanged tree, in the scratch copies, these ran and pass: `make test` in the assembler (15 lines of `PASS`), the emulator (117), the debugger (121), the runtime (79), the translator (847), `bench/` (82), the demo, `hdl/` (661, in 703 s at `-j8`), `doc/`, `doc/intro` (6), and `release/`, every `make typecheck` of these, `make -C hdl lint`, `make -C doc/intro pdfcheck`, `make wasmcheck` (60 files), `make slow SIM=nvc`, and `make -C bench words`, `hazards`, `cycles`, `mathsteps`, `dhry`, `coremark`, `ray`, `profile`, and `compare`. `make -C bench core-ray` ran on the pipelined core in nvc with both programs. The formal jobs of `random`, `eth_regs`, and `sd_regs` ran with every task. In Vivado 2025.1 ran `random.vhd`, `eth_regs.vhd`, and `sd_regs.vhd` out of context, the last two at `V3.3` as well, and `eth_regs.vhd` at f9bc329. `V3.3`'s emulator was built, to compare the times, and `V3.3`'s translator and runtime were run, to tell what is new from what is older. `git archive HEAD` was unpacked, and `make test` run in it (§3.2). The board's repository was read at its tags and its branches, and its issues with `gh api`. `release.py preflight`, `notes`, and `figures` ran on the head.

CI is green on d917eee, all 16 jobs. It ran what was not run here: `make -C emulator window-test`, `make ymfmcheck`, the 49 tasks of `make formal`, and `make programs` on both cores, 662 programs each. Not run at all: `make timing` and its spread, as no file of their four units changed, `make -C emulator dist`, and `release.py check`.

## Summary

**The release steps are open**, as expected before the tag (§1). The notes of `V3.4` are written, by component, and have no part "Upgrade notes.", which each release since `V3.0` has, though this release changes what a program, a host, and a station see: the sentences are spread over the items. They lack the version, the Zig version, and the benchmark's cycles (§1.1). One of their figures compares `eth_regs.vhd` with a commit inside the branch: `V3.3`'s has 132 LUTs and 5.8 ns of slack, not 153 and 6.1 (§1.2). The table of board tags says "none yet" for `V3.3`, which the board tagged on 2026-12-10 (§1.3), `emulator/build.zig.zon` says `3.3.0`, and the emulator's README names the files of `V3.3` (§1.4). CI is green on the head. The stamp of `release.py check` is `V3.3`'s.

**What this release wrote is right in nearly all it says.** Each device and option of the 10 issues was probed on the emulator, each figure of the benchmarks measured again, and each of the three changed units synthesized again: they hold, but for these (§2):

- **DEVICES.md §8** says that NiceMonMEGA65 has the underline and the blink "from its `V3.4` on". The board has no `V3.4`, its issue for them is open, and its VHDL has neither. The demo's README and the notes say the same (§2.1). It also ties the queue in chunks to a board issue that says of itself that it changes no VHDL (§2.9), and §15 and §8 send the reader to each other for what feeds the generator (§2.8).
- **decisions.md** still lists "the buffer mapped as 128 words" as decided against, in an entry of `V1.5`. #244 did it (§2.2).
- **`colors.nasm`** tells a program in assembly to write `NICE_FG_WHITE & ~NICE_ATTR_MASK`, which niceasm does not assemble (§2.4).
- **translator/README.md** says that an output file that cannot be written gives a message. A `.sym` file that cannot be written gives a traceback, after the `.bin` is written (§2.5).
- **bench/README.md** has two word counts that are 2 too high (§2.3), **emulator/README.md** says that a fetch outside the I/O range reads 0 only in the byte windows (§2.6), **demo/README.md** lists what the demo writes without the mode word (§2.7), **hdl/README.md** lists the probes that the cores leave out without four of them (§2.10), and **MICROARCH.md §8** gives the word of `RANDOM` to `perf.vhd` and the SD card's unit its 16 words alone (§2.11).

**The older errors are small ones** (§3). TOOLCHAIN.md counts eight tools where its table has nine (§3.1). `make test` fails in the source archive of a release, as three of its checks ask git for the files, and the documents name Python, make, and Zig as what it needs (§3.2). hdl/README.md says that `make programs` makes 920 programs and runs 649, which are 939 and 662 (§3.8), and that `G_CYCLE_COUNTER` moves two words, which are nine (§3.9). Five more are lists and citations that stopped at an older release (§3.3 to §3.7).

**Five things are in no document** (§4). The weightiest is at a routine: `nice_sprites_on` with the attributes' bit in its mode returns 0, and shows no sprites, on a system that has the sprites and not the attributes, which is `V3.3`'s emulator and the board as released. The rule that avoids it is in DEVICES.md, and not where the routine is described (§4.1). Seven lists lack the random numbers, the block, the routines for a host, or the attributes (§4.2). Four points that the issues decided against are not in decisions.md, and HISTORY.md has no part for what three of the issues replaced (§4.3). No document says how the figures of the three units were made, and their slacks are those between registers (§4.4). hdl/README.md's account of the tests, the proof, and the station's rules of `eth_regs` is `V3.3`'s (§4.5).

**CLAUDE.md is right in all it says, and lags in what it lists** (§5). Every path of its Layout exists, and every target of its Commands. Four lines of the Commands lack a test that their Makefile runs (§5.1), three entries of the Layout lack what the tree has since (§5.2), and six targets that a session needs are not there, `make slow` first (§5.3). Four rules of the work are in no file of the repository: the branches, `gh api` for the issues, `hdl/src` while tests run, and where a review goes (§5.4).

**One test does not hold its sentence** (§6): `randombus` passes when `tb_core`'s decoder never selects `random.vhd`, and so does every other run of `make test` and of `make programs`.

No finding is in the behavior of a core or of the emulator. Two are at the edge of a tool's: the traceback of `nicebuild.py` (§2.5), which `V3.3` has too, and `nice_sprites_on` (§4.1). The emulator takes 6% longer for a step than `V3.3`'s, which comes of the compare with the SD card's block at each fetch (§7).

**The findings are fixed**, on 2026-12-12, each in a commit of its own on `dev-V3.4`, with a paragraph "**Resolved.**" under it. The smaller ones of §7 are four commits, and the label of #244 was set by hand (§1.5). The branch is not pushed. Two issues came of the review: #253, whether `make test` should run in a tree without git (§3.2), and #254, the three units as units of `make timing` (§4.4).

What the fixes added beside sentences. Five checks are new or stronger. `randombus` reads each word of `RANDOM` as the count of a shift, and runs a third time with the word as memory, so a decoder that does not select the generator fails `make test` on both cores (§6.1). `tb_random` holds the bit of the state that an input bit goes to, against a model of the cipher (§7). `formal/eth_regs.sby` has a task `cover_nohold`, which reaches the cover that no task built (§7). `translator/test/build.py` has the output files that cannot be written (§2.5), and the emulator's unit test of the byte windows the two addresses at their start (§7). Two fixes change what a tool does: `nicebuild.py` names every output file that fails, and finds it before the build if the file is there (§2.5), and the emulator tests an address for plain memory first, which makes it faster than that of `V3.3`, 5.7 s where 7.4 for the loop of §7, where the review found it slower. `nice_sprites_on` is as it was, and its rule is where the routine is described (§4.1).

What the fixes cost, and what they left. `make test` of `hdl/` has two runs more, and `make formal` one task more, of 2 seconds. The words of §5.4, in CONTRIBUTING.md, RELEASE.md, CLAUDE.md, and `hdl/CLAUDE.md`, state how the user works, so they are a proposal. The three units of §4.4 are still no units of `make timing`, and `make test` still needs a git checkout (§3.2): the documents say so, and #254 and #253 ask whether that should change. nvc's warnings and the three commit messages stay (§7). The emulator's times in the notes are of one host.

On the result `make all` passes, which is `make test`, with 1933 lines of `PASS`, every `make typecheck`, `make -C hdl lint`, and `make -C doc/intro pdfcheck`. So do `make slow` in nvc, `make -C hdl programs` in nvc, 662 of 662 on each core, `make wasmcheck`, `release.py figures`, and `make -C emulator window-test` in a copy of the tree, with its 18 tests. Of `make formal`, the two cover tasks of `eth_regs` ran. Not run: the rest of `make formal` and `make timing`, as the fixes change no VHDL under `hdl/src` but a comment of `random.vhd`, and `make ymfmcheck`, which the fixes do not touch.

What is left is the release's: the push of `dev-V3.4`, a green CI run on the new head, as CI has not run on the fixes, `release.py check`, whose stamp is that of `V3.3`, and with it the timing line of the notes and the date of the tag (§1.1). `release.py preflight` on the head fails only on the branch and on `origin/main`, as it does before a release starts, and warns of nothing.

## 1. The release

### 1.1 The notes of `V3.4` have no upgrade notes, and lack four lines

RELEASE_NOTES.md has the section, from line 48, and each of the 10 closed issues of the milestone is cited in it. Against the sections before it, and against RELEASE.md step 8.3:

- **No "Upgrade notes."** The sections of `V3.0` to `V3.3` each have that part, after the summary: what a program, a host, or a system of the release before sees change. This section has those sentences, but spread over its parts, each at the end of an item. They are: the blank of the screen is `0x000FFE20`, where `0x000FFF20`; `nice_sprite_show` no longer masks its bitmap number to 7 bits, so a number above 127 sets bits of the control word; a program that wrote memory at `0xFFFB0000`–`0xFFFB007F` writes the SD card's buffer; `SD_BUFFER` and `RANDOM` read other than 0; the mode word keeps bit 9, and a control word bits 12..8; `--frames DIR` removes the frames in DIR; `--input FILE` with `--link` is no error; a station must write the destination into words 0 and 1 of every frame, and `ETH_DROPPED` counts at `rx_done_i`; and `sd_regs.vhd` has two new inputs and a generic, whose defaults build it as before.
- **The version.** The section of `V3.3` has "The version is 3.3.0." under the emulator's heading (line 581). This one has no such line.
- **Zig.** RELEASE.md step 8.3 asks for the Zig version, and the sections before have "Zig stays 0.17.0." This one has none.
- **The benchmark cycles.** Step 8.3 asks for "the effect on the benchmark cycles". `release.py notes` drafts "Benchmark estimate: 2315058 cycles, +0 against V3.3 (2315058)". The section says nothing of them.
- **Timing.** The sections before give the result of `make timing` in the release check. The four units of `make timing` are unchanged: `git diff --stat main..HEAD -- hdl/src` names `random.vhd`, `eth_regs.vhd`, `sd_regs.vhd`, and the README alone. The line is the release check's to give.
- **The date.** The heading says 2026-12-10, the day of the first commit.

**Fix:** a part "Upgrade notes." with the sentences above, "The version is 3.4.0." under the emulator's heading, "Zig stays 0.17.0." and the benchmark's unchanged cycles in the upgrade notes, the timing after `release.py check`, and the date at the tag.

**Resolved.** The section has a part "Upgrade notes." with those sentences, "Zig stays 0.17.0." and the benchmark's 2315058 cycles in it, and "The version is 3.4.0." under the emulator's heading. The timing line waits for `release.py check`, and the date for the tag (RELEASE.md steps 5 and 2.8).

### 1.2 The notes compare `eth_regs.vhd` with a commit inside the branch

RELEASE_NOTES.md lines 306 to 309, in the item of #250: "One synthesis of the port alone, on the MEGA65's part, gave 363 LUTs, 96 of them RAM, 128 flip-flops, and 3 block RAM tiles, where 153, 8, 100, and 3, and 3.1 ns of slack at 10 ns, where 6.1". #250 is two commits to `eth_regs.vhd`: f9bc329, "no broadcasts", and 878307f, the queue in chunks. The "where" figures are those of the message of 878307f, "before and after", so they are of f9bc329, not of `V3.3`. The three states, out of context on the MEGA65's part at 10 ns, placed and routed:

| `eth_regs.vhd` of | LUTs | of them RAM | Flip-flops | Block RAM tiles | Slack |
|---|---|---|---|---|---|
| `V3.3` | 132 | 8 | 96 | 3 | 5.758 ns |
| f9bc329 | 153 | 8 | 100 | 3 | 6.073 ns |
| the head | 363 | 96 | 128 | 3 | 3.056 ns |

The item of `sd_regs.vhd`, lines 321 to 324, compares with `V3.3`, as the "where" of the notes does elsewhere: 141 LUTs and 5.535 ns there. The eighteenth review found three such figures in the notes of `V3.3` (its §1.1).

**Fix:** "where 132, 8, 96, and 3", and "where 5.8".

**Resolved.** The item reads "where 132, 8, 96, and 3" and "where 5.8", the figures of `V3.3`.

### 1.3 The table of board tags says "none yet" for `V3.3`

RELEASE_NOTES.md line 17. NiceMonMEGA65 has a tag `V3.3`, of 2026-12-10, which pins 2b471bd, `V3.3` here (`git ls-tree V3.3 nice_cpu` in the board's repository). `release.py preflight` warns of it:

      warn RELEASE_NOTES.md: the table of board tags lacks V3.3 of MJoergen/NiceMonMEGA65

**Fix:** `V3.3` in the row of `V3.3`, and a row `V3.4`, "none yet", as RELEASE.md step 2.8 asks.

**Resolved.** The row of `V3.3` names the board's `V3.3`, and `V3.4` has its row, "none yet". `release.py preflight` no longer warns of the table.

### 1.4 `emulator/build.zig.zon` says `3.3.0`, and the emulator's README names the files of `V3.3`

RELEASE.md step 2.9: both are the new tag's, set before `release.py check`, as a change to them after the stamp makes the stamp stale. emulator/README.md names the files in lines 14, 18, 19, 28, and 29. `release.py tag` refuses `V3.4` until both say so, and `make -C release test` passes now only because the two agree with each other.

**Fix:** `3.4.0`, and `V3.4` in the five places.

**Resolved.** `emulator/build.zig.zon` says `3.4.0`, and the emulator's README names the files of `V3.4` in the five places.

### 1.5 #244 has no label

CONTRIBUTING.md: "Label them `bug`, `enhancement`, `documentation`, `question`, or `idea`". Of the 10 issues of the milestone, #244 (the SD card's buffer in one link request) alone has none. Eight have `enhancement`, and #242 has `question`.

**Fix:** `enhancement`, the user's to set.

**Resolved.** #244 has the label `enhancement`, set at the user's word on 2026-12-12.

## 2. What the documents say that is not so

### 2.1 DEVICES.md §8: NiceMonMEGA65 "has them on the MEGA65 from its `V3.4` on"

Line 580, of the attributes of the text: "NiceMonMEGA65 has them on the MEGA65 from its `V3.4` on (MJoergen/NiceMonMEGA65#202), and its debugger's overlay has none. On its releases before that, and on the Nexys4DDR, whose `0xFFFFFF87` reads 0, a program finds none." The board has no attributes. Its issue #202 is open, in its milestone `V3.4` with seven others. Its last tag is `V3.3`, its branch for the next release is `dev-V3.3.1`, whose last commit names the coming release `V3.3.1`, and the VHDL of that branch has no underline, and no blink but the cursor's. So the sentence says what is planned. The five sentences beside it, written in the same days, say what is so: "has no generator yet", "has neither ... yet", "has no block yet", "has the sprites without the bits", and "as NiceMonMEGA65 does".

Two more places follow it. demo/README.md lines 87 to 89: "the row says `none`, as on the Nexys4DDR and on a NiceMonMEGA65 before its `V3.4`". And the notes of `V3.4`, lines 96 to 98: "§8 says that NiceMonMEGA65 has them on the MEGA65 from its `V3.4` (MJoergen/NiceMonMEGA65#202), and the Nexys4DDR not."

`release.py preflight` cannot see it: it warns of a sentence that waits for an issue that is closed, and this one states as done an issue that is open.

**Fix:** "NiceMonMEGA65 has none (MJoergen/NiceMonMEGA65#202): its mode word writes 0 for a value with bit 9, and on the Nexys4DDR reads 0", with what the issue plans left to the issue; "as on a NiceMonMEGA65" in demo/README.md; and the sentence of the notes to match.

**Resolved.** DEVICES.md §8 says "NiceMonMEGA65 has none yet (MJoergen/NiceMonMEGA65#202)", with what a write of bit 9 does on each board, read from the board's `scr_regs.vhd`. The demo's README sends the reader to §8 for which boards have the attributes, and the notes follow §8. With the "yet" before the issue, `release.py preflight` warns once #202 is closed.

### 2.2 decisions.md still has "the buffer mapped as 128 words" as decided against

Lines 7 to 13, the first entry, of #107 and of `V1.5`: "**Other register designs for the SD card** ... The buffer mapped as 128 words: a board has only 64 words of I/O left." #244 mapped the buffer as 128 words in this release, at `0xFFFB0000`, outside the I/O range, where the reason does not reach. The file's head says that its ideas were "weighed and dropped, with the reason, so that they are not proposed again". The three new entries of #244 are right, and none of them touches this one.

**Fix:** "The buffer mapped as 128 words inside the I/O range", and a clause that #244 put it in a block outside the range.

**Resolved.** The entry says "The buffer mapped as 128 words inside the I/O range", and that #244 mapped it in a block outside the range.

### 2.3 bench/README.md: the float benchmark is "8955 words", and "9381 words" inline

Lines 608 and 635: "The program is 8955 words, the float library among them." and "The program takes 9381 words, 426 more". `wc -l bench/build/float.bin` gives 8953, and `float_inline.bin` 9379. The two words are the `AND R2, R2, 0x7F` that f6dfbe8 took out of `_nice_sprite_show`: the same join with `V3.3`'s `lib.nasm` gives 8955 and 9381. The 426 holds, and so does the 4.8% of translator/README.md. No check reads the two figures: `release.py figures` reads the cycles.

**Fix:** 8953 and 9379.

**Resolved.** bench/README.md says 8953 and 9379 words.

### 2.4 colors.nasm gives a C expression to a program in assembly

runtime/colors.nasm lines 42 to 44, new in this release: "so a program with the attributes on clears them where it wants neither, as in NICE_FG_WHITE & ~NICE_ATTR_MASK." niceasm has no `&` and no `~`: an expression is numbers and symbols joined with `+`, `-`, and `*` (ISA.md §10). The line

      MOVE    R1, A & ~M

gives "error: no comma between 'A' and '&': on a line with commas, only commas separate the operands". The plain rewrite is wrong too: `NICE_FG_WHITE - NICE_ATTR_MASK` is `0xFFFFFE00`, as the mask has a bit that the foreground lacks, where `NICE_FG_WHITE - NICE_ATTR_UNDERLINE` is `0x000FFE00`. runtime/README.md lines 284 to 288 give the same expression, in the paragraph on what "the four files" name.

**Fix:** in colors.nasm, "as in NICE_FG_WHITE - NICE_ATTR_UNDERLINE, which takes out the one bit that the color has". In the README, the same for assembly beside the C expression.

**Resolved.** The comment of `colors.nasm` gives `NICE_FG_WHITE - NICE_ATTR_UNDERLINE`, which assembles to `0x000FFE00`, and runtime/README.md has it for assembly beside the C expression.

### 2.5 translator/README.md: "an output file that cannot be written is "nicebuild: FILE: Permission denied""

Lines 169 to 172, new in this release, and the notes say the same. It holds for the `.bin` file. With `--symbols` and a `.sym` file that cannot be written, `nicebuild.py` writes the `.bin` and ends in a traceback:

      PermissionError: [Errno 13] Permission denied: 't.sym'

The `.sym` file and the files of `--keep` are written after the `.bin`, with no guard. `V3.3` did the same with the `.sym`, so the tool is no worse. The sentence is wider than the tool.

**Fix:** the guard of the `.bin` around the `.sym` and the `--keep` files too, with a case in `test/build.py`. Or "a `.bin` file that cannot be written".

**Resolved.** Every output file of `nicebuild.py` has the guard: the `.bin`, the `.sym`, and the three files of `--keep`. One that is there and cannot be written is found before the build, and one that fails at its write, such as a directory in its place, gives its name and the reason. `test/build.py` has both cases for the `.sym` file and for a file of `--keep`, which fail on the old script. The README and the notes say so.

### 2.6 emulator/README.md: a fetch outside the I/O range reads 0 only "in the byte windows"

Lines 922 to 924: "Outside the range, a fetch reads what a data read does, the keys held down of DEVICES.md §14 among them, except in the byte windows, where it reads 0 (DEVICES.md §9)." Since this release a fetch from the block of the SD card's buffer reads 0 too: with `0xAAAA0019` stored at `0xFFFB0019`, the trace shows `fffb0019 00000000`. The row of the README's own map, line 440, says so: "Instruction fetches read 0."

**Fix:** "except in the byte windows and in the block of the SD card's buffer, where it reads 0 (DEVICES.md §9, §5)".

**Resolved.** The sentence says "except in the byte windows and in the block of the SD card's buffer, where it reads 0 (DEVICES.md §9, §5)".

### 2.7 demo/README.md: "The demo writes only these words, the screen, the cursor's registers, the math unit, the station's addresses, and its stack"

Lines 216 to 218. Since #245 the demo writes the screen's mode word too: `MOVE @MODE, R7` at demo.nasm line 447 for the key A, and a store of 0 at lines 1279 and 1395, when F12 leaves for the monitor and when a demo draws its frame. The head of `demo.nasm` lists the mode word.

**Fix:** "the screen's mode word" in the list.

**Resolved.** The list has "the screen's mode word".

### 2.8 DEVICES.md §15 sends the reader to §8 for what feeds the generator, and §8 sends them on

§15: "Its initial state is in the bitstream, so right after the load a word is only as hard to guess as the input so far, and §8 says for each board what feeds it." §8, **Random numbers**: "A system with it feeds the generator from sources of its own, the times of its events and the noise of a source, and its documents say which (§15). NiceMonMEGA65 has no generator yet". So §8 names no board's sources, and points back at §15. The notes say "§8 says what feeds the generator on each board".

**Fix:** in §15, "and a board's own documents say what feeds it (§8)". In the notes, "§8 says that a board's documents name what feeds the generator".

**Resolved.** §15 says "and a board's own documents say what feeds it (§8)", and the notes say that §8 "says that a board's documents name what feeds its generator".

### 2.9 DEVICES.md §8 ties the queue in chunks to an issue that does not bring it

§8, **Ethernet frames**: "It has neither "no broadcasts" nor the queue in chunks of §7 yet (MJoergen/NiceMonMEGA65#213): there bit 3 of `ETH_CSR` reads 0 after a write of 9, and the queue holds 4 frames of any length." That is so for the board's releases, which have `eth_regs.vhd` of `V3.3`. But #213 is "the monitor's use of "no broadcasts" and of the queue in chunks", and it says: "No VHDL changes here. Both are in `nice_cpu/hdl/src/eth_regs.vhd` ... So the bump of the submodule alone drops fewer frames". The board gets both with the core of `V3.4`, whether #213 is open or closed then. `release.py preflight` watches #213, so it would warn too late, or never. §7 says of the queue "on every system", which the same bump makes true of the board.

**Fix:** "NiceMonMEGA65 gets both with `eth_regs.vhd` of `V3.4`. Its releases with the core of `V3.3` or older have neither: there bit 3 ...", with #213 cited for the monitor's use alone.

**Resolved.** §8 says that a board has both with the core of `V3.4`, that NiceMonMEGA65's releases up to its `V3.3` have neither, and that its monitor does not use the two yet, with #213 cited for the monitor alone. The notes follow.

### 2.10 hdl/README.md: the probes that the cores leave out

Lines 1510 to 1519 list the emulator's probes that `make test` of `hdl/` does not run, "those that check what only the emulator has", each group with its reason: "`scrbound`, `screencolor`, `screeninvert`, `chunky`, `bitmap`, `sprites`, and `font` ...; `keys` the keys held down; `sound` and `pcm` ...; and `stack` and `trapsym` the options `--stack` and `--symbols`." Four probes of `PROBES` in `emulator/Makefile` are in neither that list nor `PROBES` of `hdl/Makefile`: `attrs` and `random` of this release, and `keyhold` and `steprate` of `V3.3`.

**Fix:** `attrs` with the screen's probes; `keyhold` with `keys`, for `--keys`; `steprate` with the clock's, for `--step-rate`; and `random` for the words of the emulator's generator, which `tb_random` and `randombus` test on the cores.

**Resolved.** The list has `attrs`, `steprate`, `keyhold`, and `random`, each with its reason. Its 21 names are the emulator's `PROBES` less those of `hdl/Makefile`.

### 2.11 MICROARCH.md §8 gives the word of the random numbers to `perf.vhd`, and has no word of the SD card's block

§8 is unchanged in this release, and the release made three of its sentences wrong.

- Lines 862 and 863, of the performance counters: "At `0xFFFFFF40`–`0xFFFFFF7F` (DEVICES §3), in two devices, with the clock below inside the range of the first." The word of random numbers is inside it too.
- Lines 884 to 886, of the clock: the decoder "gives the other words of `0xFFFFFF40`–`0xFFFFFF5F` to `perf.vhd`". It gives `0xFFFFFF52` to `random.vhd` (`tb_core.vhd` line 541).
- Lines 935 to 938: "`hdl/src/sd_regs.vhd` at `0xFFFFFFA0`–`0xFFFFFFAF` (DEVICES §5): the registers and the buffer". The decoder selects it for `0xFFFB0000`–`0xFFFB007F` as well, with `wb_buf_i` and `wb_word_i`.

§8 has an item for each device unit but `hdl/src/random.vhd`.

**Fix:** an item for the word of random numbers, "but the word at `0xFFFFFF52`" in the two sentences, and a sentence on the block in the SD card's item.

**Resolved.** §8 has an item for `hdl/src/random.vhd`, the two sentences on the range of `perf.vhd` name the word at `0xFFFFFF52`, and the SD card's item has the block with `wb_buf_i`, `wb_word_i`, and `G_BUFFER`.

## 3. Older errors

### 3.1 TOOLCHAIN.md: "There are eight tools. Seven run on the host"

Line 3. The table under it has nine rows, eight of them host tools. The count is of 2026-11-07, when `nicetap` came. 02b24bc, a fix of the eighteenth review, added the row of `nicefmt` on 2026-12-09 and left the count. Line 130 lists what Python runs, "`niceasm`, `nicedis`, `nicefmt`, `nicedbg`, `nicetap`, `nicewasm`, and the test scripts", without `nicebuild`, the ninth row.

**Fix:** "There are nine tools. Eight run on the host", and `nicebuild` in line 130.

**Resolved.** TOOLCHAIN.md says "There are nine tools. Eight run on the host", and the list of what Python runs has `nicebuild`.

### 3.2 `make test` needs a git checkout, which no document says

CONTRIBUTING.md lines 8 to 10: "The tests need what building the emulator needs: Python 3.10 or later, GNU make 4 or later with coreutils, and Zig 0.17 exactly." TOOLCHAIN.md line 139: "The tests use `make`, `cat`, `cmp`, `diff`, `sed`, `grep`, `cut`, and `nproc`." Three of the tests ask git for the files of the repository: the layout check of `make -C assembler test` (`git ls-files '*.nasm'`), `doc/check_refs.py` (`git ls-files`), and the mode of the `.wasm` files in `make -C doc test`. In the source archive of a release, which GitHub attaches to each, there is no `.git`, and `make test` fails. With `git archive HEAD` unpacked:

      $ make -C assembler test
      fatal: not a git repository (or any of the parent directories): .git
      usage: nicefmt.py [-h] [--write] files [files ...]
      nicefmt.py: error: the following arguments are required: files
      make[1]: *** [Makefile:22: layout] Error 123

      $ make -C doc test
      subprocess.CalledProcessError: Command '['git', 'ls-files']' returned non-zero exit status 128.

`assembler/test/dis.py` asks git too, and it alone walks the tree when there is no `.git`. The recipes also run `awk`, `seq`, `mktemp`, `xargs`, `printf`, and `wc`, of which `awk` is no part of coreutils.

**Fix:** "a git checkout" in CONTRIBUTING.md and in the Host tools of TOOLCHAIN.md, with `git` and `awk` in the list. Or the walk of `dis.py` in the other three, so that the archive of a release tests itself.

**Resolved.** CONTRIBUTING.md and TOOLCHAIN.md say that the tests run in a git checkout, and why, and TOOLCHAIN.md's list of commands has `git`, `awk`, and `xargs`, with the coreutils named as one. The walk without `.git` is not taken: `dis.py` says of its own that outside a checkout it takes the files that the tests of other directories write and remove while `make test` runs in parallel. Whether the tests should run in a tree without git is #253: in an unpacked archive of the head, `make -k test` fails at the layout check, at `check_refs.py`, and at that walk of `dis.py`, and in no other directory.

### 3.3 runtime/README.md: two lists of `lib.nasm` stop before the sprites and the keys

Lines 185 to 187: "`lib.nasm` also has the device routines of ABI.md, for the console, the performance counters, the emulator's character screen, the frame counter, and the bitmap mode." The table below it, and ABI.md, have the routines of the sprites and of the keys held down too, since `V3.2`. The comment at lib.nasm lines 60 and 61 is older still: "The device routines of ABI.md: the console (DEVICES §1), the performance counters (DEVICES §3), and the emulator's character screen."

Lines 127 to 130 name the `__nice.` names "that give the devices' addresses (`__nice.console`, `__nice.cycle_lo`, `__nice.cycle_hi`, `__nice.instr_lo`, `__nice.instr_hi`, and `__nice.screen`)". `lib.nasm` has 16 of them: `blank`, `frames`, `palette`, `mode`, `sprites`, `controls`, `colors`, `bitmaps`, `keys`, and `keysig` are not named, and no other file may define them either.

**Fix:** "the sprites, and the keys held down" in the first list and in the comment, and "the `__nice.` names in `lib.nasm`", without the six, in the second.

**Resolved.** The list of the device routines, in the README and in the comment of `lib.nasm`, has the sprites and the keys held down. The sentence on the `__nice.` names says what they give, the devices' addresses, the blank of the screen, and the two tables of the default palette, and names none of the 18.

### 3.4 debugger/README.md cites DEBUG.md §7.2 for the `b` at a connection

Lines 44 and 45: "the `b` notice that niceemu sends to each host that connects (DEBUG.md §7.2)". The sentence "The emulator sends `b` to each host that connects" is in §7.1, line 586. §7.2 has no `b`. The docstring of `wait_boot` in `debugger/nicelink.py`, line 789, cites §7.2 too. Both came here with the debugger on 2026-11-06.

**Fix:** §7.1 in both.

**Resolved.** Both cite DEBUG.md §7.1.

### 3.5 DEBUG.md §6 and §7.3: what runs on while the processor is paused

§6, lines 411 to 416: "The counters stop, so the program cannot tell that it was paused, but by the wall clock, by the clock of the time of day, ... by the sound and its sample player, ... and by a snapshot that a host's read replaced". §7.3, **Counters**: "The SD card controller, the clock of the time of day, and the sound with its sample player do not stop". The frame counter does not stop either: DEVICES.md §1.11 says that on a board "it counts with the display, 60 times a second, also while the processor is held, paused, or halted". It is of `V3.2`. And since this release the generator of the random numbers runs on, in a word that lies among the counters: `hdl/src/random.vhd` has no input that stops it. A program learns nothing of a pause from it, so only §7.3 needs it.

**Fix:** "by the frame counter of a board (DEVICES.md §1.11)" in §6, and the frame counter and the generator in §7.3.

**Resolved.** §6 has the frame counter of a board among what tells a program of a pause, and §7.3 has the frame counter and the generator of the random numbers among what does not stop.

### 3.6 DEVICES.md: its first paragraph and the lead of its memory map

Lines 4 to 7: "This file describes the devices that the emulator and the FPGA implementation map into it, and the character screen, window, font, and keyboard that only the emulator has." Line 68, of the memory map: "The byte windows, the I/O range, the screen, the font, and what the systems put in them." Neither names the sprites, the keys held down, or the blocks outside the range, which the map lists since `V3.2`. And the block of the SD card's buffer, new in this release, is one that the FPGA implementation has too, so "that only the emulator has" no longer covers all that lies outside the range.

**Fix:** "and outside it the byte windows, the block of the SD card's buffer, and what only the emulator has: the screen with its modes, the window, the font, the sprites, and the keys" for the first, and "the blocks for storage, input, and video" in the second.

**Resolved.** The first paragraph names what both systems have outside the range, the byte windows and the block of the SD card's buffer, and what only the emulator has, with the sprites and the keys held down. The lead of the memory map names the blocks for storage, input, and video.

### 3.7 demo.nasm: after a break the console "takes no byte, from the line or the keyboard"

demo/demo.nasm lines 53 to 56, which came here with the demo on 2026-11-05: "On the board it happens after a break on the line, or when an Ethernet host half-closes its connection, after which the console takes no byte, from the line or the keyboard, until the core is started again." DEVICES.md §8, **Console input**: "the UART's bytes are then dropped until the next start, ... but the keyboard's bytes still go into the FIFO, and a read returns them." The two disagree, and DEVICES.md wins over a comment. It was not checked on a board.

**Fix:** the comment after DEVICES.md §8: the line's bytes are dropped, and a key still arrives.

**Resolved.** The comment says that the console takes no byte from the line, that a key of the keyboard still arrives, and that the demo halts because the host has left. The board's `rx_fifo.vhd` was read for it, and agrees with DEVICES.md §8.

### 3.8 hdl/README.md: `make programs` "makes 920 programs and runs 649 of them"

Lines 1677 to 1679: "it makes 920 programs and runs 649 of them, the others being the same as one of those, with some 8.4 million steps on the emulator." The figures are of 2026-11-25. It makes 939, and runs 662, with 9269082 steps by the script's own count. CI says so on the head, for each core:

      PASS programs pipeline: 662 of 662 in build/programs/runtime, build/programs/translator, build/programs/fuzz, and 277 the same as one of them

Two of the 662 are new in this release, `libc_random` and `libc_random_none`.

**Fix:** 939, 662, and "some 9.3 million".

**Resolved.** The README says 939 programs, 662 of them run, and some 9.3 million steps.

### 3.9 hdl/README.md: `G_CYCLE_COUNTER` false "sends the two words of the cycle counter to the memory model"

Lines 1730 and 1731. It sends nine words there, as the head of `tb_core.vhd` says, lines 60 to 63: `CYCLE_LO` and `CYCLE_HI`, `TIME_LO` and `TIME_HI`, the four of the clock, and since this release `RANDOM`. The README's own part on the word of random numbers has it right: "With `G_CYCLE_COUNTER` false, `tb_core` makes the word memory instead". The paragraph on the random programs, lines 1641 to 1647, and the comment before `RANDOM_SEEDS` in `hdl/Makefile` name the counters and the clock, and not `RANDOM`.

**Fix:** the words of `tb_core.vhd`'s head in the first, and `RANDOM` in the other two.

**Resolved.** The sentence on the generic names the nine words, and the paragraph on the random programs and the Makefile's comment name `RANDOM` with the counters and the clock.

## 4. What the documents leave out

### 4.1 `nice_sprites_on` with the attributes: 0 is not "no sprites"

runtime/libc/include/nice.h lines 81 to 83: "nice_sprites_on shows the screen in mode with the sprites, and returns 1, if the system has them; or else in mode alone, and returns 0." lib.nasm lines 261 to 265 say the same, and that it "writes R1 with bit 8 set to the mode word and reads it back, which a system without the sprites reads as 0". Since this release a mode may have bit 9, the attributes. A system with the sprites and without the attributes writes 0 for `0x300`, and for `0x200` after it (DEVICES.md §1.10: "a write of any other value writes 0"). So `nice_sprites_on(NICE_MODE_ATTRS)` returns 0 there, and leaves the text mode without the sprites. The routine's steps with R1 = `0x200`, on two emulators:

| Emulator | R1 | The mode word |
|---|---|---|
| The head | 1 | `0x300` |
| `V3.3`, with the sprites and without the attributes | 0 | `0x000` |

Such a system is no thought experiment: NiceMonMEGA65 at its `V3.2` and `V3.3` has the sprites and not the attributes (DEVICES.md §8). DEVICES.md §1.10 has the rule, "A program finds the attributes in the same way, with `0x200`". Neither `nice.h`, `nice.zig`, `nice.rs`, `lib.nasm`, nor the table of runtime/README.md tells the caller of `nice_sprites_on` to find the attributes first.

**Fix:** a sentence at each: "The mode must be one that the system has, so a program that wants the attributes finds them first, with a write of `0x200` read back." Or the routine tries the mode without bit 9 before it gives up, at a few steps more on a system without the sprites.

**Resolved.** Each description of the routine says that the mode must be one that the system has, and that a program finds the attributes first (DEVICES.md §1.10): the comment of `lib.nasm`, the rows of ABI.md and of runtime/README.md, and the comments of `nice.h`, `nice.zig`, and `nice.rs`. The routine is as it was: a retry without bit 9 would add words to every program that joins `lib.nasm`, and move the benchmarks' figures.

### 4.2 Seven lists lack what this release added

Each list is in a paragraph that this release did not touch, or touched for another device.

- **README.md lines 49 to 55**, the devices that niceemu implements: "the console, the screen ..., the keys held down, the math unit, the performance counters, the SD card controller, the network station's registers, the port for Ethernet frames, the clock of the time of day, the floating-point unit, and the sound with its sample player". The random numbers are not there. CLAUDE.md and doc/README.md got them.
- **niceemu's usage text**, `emulator/src/main.zig` lines 35 and 36: "the performance counters and the clock at 0xFFFFFF40-0xFFFFFF7F". It names the SD card's buffer at `0xFFFB0000`, and not the random numbers, which its text of `--no-cycle-counter` calls `RANDOM` with no word of what that is.
- **DEVICES.md §3**, line 347: "With `--no-cycle-counter`, which makes the words of the cycle counter, the microsecond counter, and the clock memory". It makes `RANDOM` memory too, as §15 says, and the frame counter, as the memory map says.
- **runtime/README.md**, three sentences on the start-up code that know two kinds, a program and a program under a monitor:
  - Line 158, of `___wasm_trap_vector`: "It starts as `___wasm_trap`, or as `___trap_report` in `start_wasm_trap.nasm` and `start_wasm_trap_mon.nasm`." The start-up code that `nicebuild.py --entries` writes starts it as `___trap_report` too.
  - The item on `exit`, in the C library's notes: "with `start_wasm.nasm`, the `HALT` after `main`, ... and under a monitor a return to it". In routines for a host `exit` halts, as WASM.md and ABI.md say.
  - Lines 127 to 135, the labels that "no other file may define": they lack `___entry.NAME`, `___entries.N`, `___entries.start`, `___entries.ready`, and `___program_end` of that start-up code, which ABI.md shows.
- **translator/README.md lines 15 to 21**, the contents: under Usage, "nicewasm, nicebuild, and what nicebuild runs". The new part "Routines for a host" is between the last two, and is not there. Two older parts are missing as well: "A program's memory in part" and "Code in a ROM".
- **emulator/README.md lines 311 to 336**, what `test/window.py` checks. One of its 18 tests, `test_attrs`, the escapes of the attributes in the report with the window, is not there.
- **CLAUDE.md and doc/README.md**, the block of the SD card's buffer below the I/O range (§5.2).

**Fix:** the random numbers in the first three, with the frame counter in the third; a clause for the routines for a host in each of the three sentences; the three parts in the contents; and the attributes in the account of `window.py`.

**Resolved.** The six lists have what was missing: the random numbers in README.md and in niceemu's usage text, the frame counter and `RANDOM` in DEVICES.md §3, the routines for a host in the three sentences of runtime/README.md, the three parts in the contents of translator/README.md, and the attributes in the account of `window.py`. The seventh is §5.2's.

### 4.3 Four points that the issues decided against are in the issues alone

decisions.md has an entry for each of the 10 issues, and the entries were read against the "Decided" part of each issue. Their figures hold when recounted: 6 and 14 block RAM tiles more for 16 and 32 slots, 105 frames of 60 bytes where 128, 71 ms for 1627 bytes at 230400 baud, and 5, 14, 85, and 128 frames by (N + 33) / 32. Four points are missing:

- **A block for the buffers of the Ethernet frames** (#244, point 7). "No host tool reads frames through the link. And since #250 the read address of the queue is a sum of two registers, which a block would bring the bus's address into."
- **A check of the driver's name before the low latency mode is set** (#243, point 5): "Any serial port, not `ftdi_sio`'s alone."
- **A command of nicedbg for the host's keys** (#240, point 7): "`w 0xFFFC0002 0x10000` holds Left".
- **The window on SDL's dummy driver** as the way to run a program that polls the console under the link (#251, point 3).

HISTORY.md has a part for what #250, #244, #240, #251, and #242 replaced. What #232, #245, and #246 replaced is in the notes alone: that `nice_sprite_show` masked its bitmap number to 7 bits, in 5 steps, and a control word kept bits 31 and 6..0; that the blank of the screen was `0x000FFF20`, and a write of `0x200` to the mode word wrote 0; and that `nicebuild.py` left the `.bin` file to the assembler, and a host's routines were built by hand, as #246 tells under "Today".

**Fix:** the four entries in decisions.md, and a part in HISTORY.md for each of the three.

**Resolved.** decisions.md has the four entries, each beside the others of its issue, and HISTORY.md has the three parts: "The bits of a sprite's control word", "The attributes of the text", and "Routines for a host".

### 4.4 How the three units' figures were made

The notes and hdl/README.md give resources and slack for the three units that this release changed: `random` (146 LUTs, 303 flip-flops, 5.3 ns), `eth_regs` (363 LUTs, 3.1 ns), and `sd_regs` (148 LUTs, 5.7 ns). hdl/README.md says of them "One synthesis in Vivado 2025.1 ..., out of context" and "Out of context in Vivado, on the MEGA65's part at 10 ns". No script in the tree makes them: `timing.tcl` takes the core, `fpu`, `opm`, and `pcm`. Each figure came out again, to the LUT and to the picosecond, with a script of 20 lines: `synth_design -mode out_of_context`, a clock of 10 ns on `clk_i`, no delays on the ports, and for `eth_regs` and `sd_regs` place and route with the defaults. `random`'s 146 LUTs and 5.3 ns are those after synthesis, and routed it has 145 and 5.223 ns.

That the ports have no delays is what a reader must know. With the delays of 0 that `timing.tcl` sets, the paths from and to the ports count, and the slacks are others:

| Unit | Slack, no delays on the ports | Slack, delays of 0 |
|---|---|---|
| `random` | 5.223 ns | 4.850 ns |
| `eth_regs` | 3.056 ns | 2.789 ns |
| `sd_regs` | 5.734 ns | 4.632 ns, from the block RAM to `buf_data_o` |

**Fix:** "between registers, placed and routed", or "after synthesis" for `random`, at each figure. Or the three as units of `make timing`, which is an issue, not a fix.

**Resolved.** hdl/README.md says at the figures of `random` and of `sd_regs` how they were made, and gives beside each the slack with `timing.tcl`'s delays on the ports, 4.9 and 4.6 ns. The notes say "placed and routed with no delays on its ports" at the figures of `eth_regs` and `sd_regs`. The three are not units of `make timing`: whether they should be is #254.

### 4.5 hdl/README.md: the tests and the rules of `eth_regs` are those of `V3.3`

- **`tb_eth_regs`**, lines 1396 to 1402: "no frame taken or sent while not enabled, a frame that enters the queue only when whole, the queue filled and a frame dropped and counted, the window's chunks, ...". The paragraph did not change with #250. The head of `tb_eth_regs.vhd` lists what it checks now: the queue in chunks around the end of the RAM, a frame whose chunks are not free, a release in the cycle of `rx_start_i`, random steps against a model, and "no broadcasts".
- **`formal_eth_regs`**, lines 1941 to 1948: "`eth_regs`'s `G_FORMAL` proves the invariants of its two held ACKs and the queue". The head of `formal_eth_regs.vhd` names those of the queue: at most 256 chunks are used, the tail is the head plus the chunks used, and a word of the station lands only in a free chunk.
- **Two rules for a station**, which the notes and the head of `eth_regs.vhd` give, and the README's part on the port does not: "A frame that starts in the cycle of another's `rx_done_i` is not taken, and a release in the cycle of `rx_start_i` counts for the next frame only." The first is a rule that a board's station must know.

The first of the two rules is held by the proof alone: with `take_r <= en_v;` for `take_r <= en_v and not rx_done_i;`, `tb_eth_regs` passes, and `formal/eth_regs/prove` fails on `f_free`.

**Fix:** a sentence in each of the three places.

**Resolved.** The paragraph on `tb_eth_regs` lists what the testbench checks since #250, the one on `formal_eth_regs` names the three invariants of the queue, and the part on the port has the two rules for a station, with what holds each.

## 5. CLAUDE.md

CLAUDE.md is what a session of Claude Code reads first, with CONTRIBUTING.md, which it imports, and `hdl/CLAUDE.md` for work under `hdl/`. It was read line by line: each path of its Layout exists, each target of its Commands is a target of the Makefile it names, and the two cores do have the same ports but for `stats_o`. `hdl/CLAUDE.md` is right in its four lines: Vivado 2025.1 is at the path it gives, `hdl/Makefile` defaults `VIVADO` to it, and doc/review/pipeline-timing.md has the Method that `timing.tcl` follows. This release changed one line of CLAUDE.md, the random numbers in the devices of DEVICES.md. What follows is what lags, and what a session needs that no file in the repository tells it.

### 5.1 Four lines of the Commands lag their Makefiles

- **`cd emulator && make test`** lists "test/errors.py, link.py, wav.py, snap.py, udp.py, and tap.py". This release added `test/randomword.py`, which `make test` runs before `link.py` and `make typecheck` checks (8f9aae4). It is the one line of the four that this release made stale.
- **`cd runtime && make test`** lists "float_fpu.nasm against exact arithmetic, the rule of .ALIGN 2". Between them it runs `test/colors.py`, which compares the names of the colors, the attributes, the modes, the sprites, and the keys in `colors.nasm`, `nice.h`, `nice.zig`, and `nice.rs`, since 2026-11-14.
- **`cd doc && make test`** is "the section references and links of every Markdown file". It also fails on a checked-in `.wasm` file that is executable, since 2026-10-26.
- **`cd emulator && make window-test`** is "build with -Dwindow (SDL from source), run test/window.py headless". Before `window.py` it runs the unit tests of `window.zig` on that build, with `DISPLAY` and `WAYLAND_DISPLAY` unset, since 2026-10-31. One of those unit tests was what failed in CI before `V2.5` (the fourteenth review, §1.1).

**Fix:** `randomword.py` in the first, "test/float_fpu.py, colors.py, the rule of .ALIGN 2" in the second, "and the mode of the .wasm files" in the third, and "the unit tests of window.zig and test/window.py, with no display" in the fourth.

**Resolved.** The four lines name `randomword.py`, `test/colors.py`, the mode of the `.wasm` files, and the unit tests on the build with the window.

### 5.2 Three entries of the Layout lag the tree

- **`doc/DEVICES.md`:** "and below it the screen with its modes, the font, the sprites, and the keys held down". Since this release the block for storage, with the SD card's buffer at `0xFFFB0000`, is below the range too (DEVICES.md, Memory map). doc/README.md has the same list, without it.
- **`translator/nicebuild.py`** "builds a `.c`, `.zig`, or `.rs` file into a `.bin`". Since this release it also builds functions into routines for a host, with `--entries` (#246), which is another kind of output: no `main`, a table of entries, no start-up file.
- **`hdl/`** names the two cores and their files, and no device. The units that are built beside the core, and whose timing CONTRIBUTING.md asks a change to measure, are under `hdl/src/` too: the FPU, the sound and its sample player, the math unit, the counters, the clock, the random numbers, the registers of the SD card, the network station, and the Ethernet frames, the debug link, and the bus decoder. A session that looks for the word of random numbers finds no hint that it is VHDL here.

**Fix:** "the buffer of the SD card" in the list of DEVICES.md, here and in doc/README.md; "or, with `--entries`, functions into routines for a host" for `nicebuild.py`; and for `hdl/` one sentence, "The devices of DEVICES.md that have VHDL are in `src/` too, and `src/README.md` lists every file."

**Resolved.** The entry of DEVICES.md has the SD card's buffer, here and in doc/README.md, that of `nicebuild.py` has `--entries`, and that of `hdl/` says that the devices' units are in `src/` and that `src/README.md` lists every file.

### 5.3 The Commands lack `make slow` and five more

The Commands have 53 lines, nearly every target of every Makefile. These are targets that the documents send a reader to, and that the list lacks:

- **`make slow`**: the benchmarks on both cores in nvc, the FPU's long vectors, and the fuzz of the C library, 4 minutes. RELEASE.md §5 runs it, and `release.py figures` reads the logs that it leaves: after a change of the runtime, `figures` compares bench/README.md with the logs of the run before, until `make slow` has run again.
- **`make all`**: test, typecheck, lint, and pdfcheck, which RELEASE.md §3 names.
- **`make -C emulator dist`**: the two archives of a release, which CONTRIBUTING.md and CI name.
- **`make -C translator diff OLD=<rev>`**: the translator against an older one on random modules.
- **`make -C runtime/libc fuzz`**: the random tests of `printf`, `strtod`, and `math.h`.
- **`make -C hdl random`**: more random programs than `make test` runs, with the seeds given.

**Fix:** a line for each, `make slow` first.

**Resolved.** The Commands have a line for each of the six, `make all` and `make slow` after `make test`.

### 5.4 What a session needs, and no file in the repository says

Each of these is a rule of the work on this repository that has held for weeks. None is in CLAUDE.md, CONTRIBUTING.md, or RELEASE.md, so a session learns it only from the user, or from notes that it kept itself on one machine.

- **The branches.** `main` is the last release, and stays at its tag. The work for the next release is on `dev-V<next>`, now `dev-V3.4`, and a release starts by moving `main` forward to it. RELEASE.md step 1 says only that "the branch is `main`, up to date with `origin`", which is the state after that move. CONTRIBUTING.md names no branch, so a contributor who reads it starts from `main`, behind 32 commits. A "Closes #N" in a commit of the branch closes nothing until `main` has the commit, as GitHub acts on the default branch alone: the 10 issues of this milestone are closed, and `main` has none of their commits, so each was closed by hand. This is a gap of CONTRIBUTING.md and RELEASE.md as much as of CLAUDE.md.
- **`gh issue view` fails here.** With gh 2.45.0 it ends with "GraphQL: Projects (classic) is being deprecated ... (repository.issue.projectCards)" for every issue of this repository. `gh api repos/MJoergen/nice_cpu/issues/N` works, with `/comments` for the comments.
- **`hdl/src` while the tests run.** RELEASE.md §3 says "Do not edit `hdl/src` while they run", and a comment of `hdl/Makefile` says why: GHDL checks the timestamps of the sources. `hdl/CLAUDE.md`, where a session would look, does not.
- **Where a review goes.** The Layout says of `doc/review/` that it "records how decisions were reached". It also holds the reviews of the repository, 18 before this one, each a file there with a sentence in doc/REFERENCES.md, and their findings are fixed one commit each, with a paragraph "**Resolved.**" under the finding. doc/README.md says "the reviews of the tools". No file says how a review is recorded or closed, and the prefix `Review:` in CONTRIBUTING.md is all that hints at it.

**Fix:** a part "Branches" in CONTRIBUTING.md, three sentences, and the move of `main` as the first line of RELEASE.md step 1; the line on `gh api` in CLAUDE.md; the rule of `hdl/src` in `hdl/CLAUDE.md`; and two sentences on the reviews in CLAUDE.md's entry of `doc/review/`. These are the user's to decide: they say how the user works, and CLAUDE.md is the user's word to every session.

**Resolved.** CONTRIBUTING.md has a part "Branches", and RELEASE.md step 1 starts with the move of `main`. CLAUDE.md has the `gh api` line and an entry for `doc/review/` with how a review is recorded and closed, `hdl/CLAUDE.md` has the rule of `hdl/src`, and doc/README.md says "the reviews of the repository". The words are a proposal: they state how the user works, and are the user's to change.

## 6. A test that does not hold its sentence

### 6.1 `randombus` passes when the decoder never selects `random.vhd`

hdl/README.md lines 1551 to 1553: "`test/randombus.nasm` reads and writes the word of random numbers through `tb_core`'s bus decoder, and reads the words after it, which stay the performance counters'." The notes: "`tb_core` decodes it, and makes it memory with `G_CYCLE_COUNTER` false." The program moves each word of `RANDOM` to R0, which drops it, as the emulator's words and the core's differ. So it tells nothing of where the read went. With the decoder's line

      C_RANDOM when G_CYCLE_COUNTER and dbus_addr = X"FFFFFF52" else

made `C_RANDOM when false else`, the read goes to `perf.vhd`, which reads 0, and all three runs pass:

      PASS pipeline randombus
      PASS pipeline randombus_stall
      PASS multicycle randombus

What the program does hold is the other side: a decoder that sends `0xFFFFFF53` to `random.vhd` too fails it. So no run of `make test`, and none of `make programs`, fails when `tb_core` never connects the generator: `libc_random` and `libc_random_none` run with `G_CYCLE_COUNTER` false, where the word is memory, and pass on that change too.

The other half of the notes' sentence, that the word is memory with `G_CYCLE_COUNTER` false, is held by `make programs` alone. With the line without `G_CYCLE_COUNTER`, the probes that run with it false and the 160 random runs of `make test` pass, and the two programs fail:

      FAIL programs pipeline: 0 of 2

`tb_random` and the proof test the unit by itself, and a board has a decoder of its own, so the gap is in what the testbench says of itself, not in a core.

**Fix:** `randombus` keeps what is the same on both sides and differs by the device: whether a read of `RANDOM` is 0. A read of `random.vhd` and of the emulator is never 0, and a read of `perf.vhd` is 0. So `TST @RANDOM` and a register set by `?Z` holds the selection. A run of it with `G_CYCLE_COUNTER` false, where the word reads what was stored, holds the other half.

**Resolved.** The program reads each word as the count of a shift of 1 to the right, which is 0 for a word of the generator and 1 for the 0 of `perf.vhd`, so the trace is the same on the emulator and the core, and differs when the decoder does not select the generator. A third run of each core, `randombus_memory`, has `G_CYCLE_COUNTER` false. On both cores, `C_RANDOM when false` fails `randombus` and `randombus_stall`, the select without `G_CYCLE_COUNTER` fails `randombus_memory`, and a select of `0xFFFFFF53` too fails the first two.

## 7. Smaller ones

- **The emulator's speed.** 300 million steps of a loop of four instructions, with a store and a load, take 8.0 s on the head's build, where 7.5 to 7.6 s on `V3.3`'s: 6% more, on an idle machine, three runs of each in turn. With `--step-time` they take 8.2 s where 7.7. Builds of five commits between put the step at 98d9cdd, the block of the SD card's buffer: 7.2 to 7.5 s on the three builds before it, and 7.8 to 8.0 s on it. It adds a compare of the address with the block to each fetch, after those with the I/O range and the byte windows, and to each data access. The builds scatter by some 3% with the layout of the code, so the cost is between 3% and 8%. No document gives the emulator's speed, so none is wrong, and the notes do not name the cost.
- **hdl/README.md line 1031**: the generator's "logic is one or two LUTs deep". The worst path has three levels of LUT6, from the state to the reset of `wb_data_o`, which is the compare with 0. The notes' "a few levels of logic deep" is right.
- **`tb_random.vhd` lines 4 and 5**: "Four generators run from the load ... All three read in every cycle". Line 16, and hdl/README.md line 1375: "of 100 checked". The loop runs over the cycles 15 to 119, 105 words.
- **`formal_eth_regs.vhd` lines 23 to 25**: "The covers show a held send and a held enable that end with their ACK, and a send that runs on through a reset." `c_send_reset` is in the branch without the held ACK, and the `cover` task builds the other. Its log reaches 8 covers, and not that one. `eth_regs.sby` says: ""cover" reaches each cover statement." Older, of 2026-11-05.
- **hdl/README.md lines 1048 and 1049**, and `random.vhd`: "Bit i of `entropy_i` is XORed into the new bit i / 3 of the register i mod 3". No test holds which bit: with each moved one bit further, `tb_random` passes. No program depends on it.
- **hdl/README.md line 1107**: a system without the block "builds as before", a phrase for HISTORY.md. It is true: the unit with the defaults has 141 LUTs, 161 flip-flops, and 2 tiles, as that of `V3.3`.
- **hdl/README.md line 62**: `sim/` is "The trace writer, the memory model, and the SD card engine", without `sim/eth_sim.vhd`, the station of the Ethernet frames. Older.
- **MICROARCH.md lines 1099 to 1101**: "The math unit, the performance counters, and the fetch statistics of §8.1 are proven for every cycle too". 13 of the 21 jobs of `make formal` are devices, `random` the newest. Older.
- **hdl/README.md line 80**: `make formal` takes "28 minutes ... and 31 in CI (2026-11-14)". CI took 26.5 minutes on e6808d9 and 31 on the head, with 49 tasks. The figures hold, and their dates are a month old.
- **emulator/README.md line 82** is one line of 143 characters in a paragraph wrapped at 72, and line 77 lacks the Oxford comma. niceemu's usage text, `main.zig` lines 141 and 142: "1 on a usage, file or memory error".
- **`runtime/lib.nasm` lines 60 and 61** (§3.3).
- **Three commit messages** have body lines of 71 and 72 characters, where CONTRIBUTING.md says 70: 1928dce, f151095, and 0ccdf07. They are pushed, and the subjects of all 32 commits have at most 50.
- **nvc's messages.** `hdl/build/bench_pipeline.log` of `make -C bench core` in nvc is 24.7 MB of 68502 warnings of a metavalue, 55044 of them from the RAMs of `sd_regs.vhd` and `eth_regs.vhd`, whose addresses are undefined in cycles where no one reads them. They are in `V3.3` too.

**Resolved.** The emulator's speed: `read`, `write`, and `fetch` test first whether the address is below the byte windows, and go to the memory at once. The loop takes 5.7 s where V3.3 took 7.4, and CoreMark with 600 iterations 10.2 s where 11.1, and the notes say so. The generator: `tb_random` checks the first word that each pulse changes against a model of the cipher, which fails with the input bits moved by one and with the registers in another order. The README and the header of `random.vhd` give the worst path as three LUTs deep, and the testbench and the README say four generators and 105 words. The cover of `formal_eth_regs.vhd`: `eth_regs.sby` has a task `cover_nohold`, which builds the port without the held ACK and reaches `c_send_reset` at step 7, and `make formal` runs it. The sentences: the row of `sim/` names `eth_sim.vhd`, `make formal` has its times of 2026-12-10 and 2026-12-12, the unit without the block "has no logic for the block", MICROARCH.md names the devices, `wb_dmux.vhd`, the fetch statistics, and the debug link as proven, and the emulator's README and usage text have the wrap and the commas. The three commit messages are pushed and stay, and so do nvc's warnings, which `V3.3` has too.

## 8. What is correct

- **ISA.md** is unchanged, and the debug link stays version `0x10`: DEBUG.md's new sentences on the host's keys, on `--input FILE`, and on the block of the SD card's buffer agree with a host's requests to `niceemu --link`.
- **The 10 issues in the emulator**, each probed over the link or with a program. A host's write of the keys reads back, a start, a hold, and a clear keep them, and a new connection releases them (#240). Under `--link`, `--input FILE` gives each run the file and then `0x200`, and the seven uses that are errors give their messages (#251). `RANDOM` under `--step-time` is the README's function of the steps and the reads, a write is ignored, and two reads in one instruction differ (#249). `SD_BUFFER` reads `0xFFFB0000` with every option, the block and `SD_BUF0` to `SD_BUF7` are the same words, and a sector is 4 requests of 1184 bytes in all where 35 of 2366 (#244). The queue holds (N + 33) / 32 chunks a frame at every edge that was tried, 5 frames of 1514 bytes to 256 of 30, and bit 3 keeps the broadcasts out, uncounted, and still answers ARP (#250). `--frames` removes the files with a frame's name and no other, and reports its errors before the run (#242). The mode word keeps 0 to 2 with bits 8 and 9, and the escapes of `--color` have the underline and the blink (#245, #232).
- **Routines for a host** (#246): the README's example builds as written, 889 words from `0xB000`, and some 30 variants of it give what translator/README.md, ABI.md, and WASM.md say: the start at the first call, 4 steps an entry after it, the arguments on the stack, the FPU's stack, `--limit` at the end and one below it, and the conflicts of the options.
- **The figures.** Every figure of bench/README.md, runtime/README.md, translator/README.md, and MICROARCH.md §5.3 and §5.6 was measured again, on the emulator, in the model, and on both cores in nvc, and holds, but for the two of §2.3. `release.py figures` passes.
- **The names and values** of the attributes, the mode, the sprite's bits, `RANDOM`, and the blank `0x000FFE20` agree in `nice.h`, `nice.zig`, `nice.rs`, `colors.nasm`, and the READMEs' tables. No `0x000FFF20` is left.
- **`hdl/`**: the table of the 21 formal jobs against `FORMAL` and the `.sby` files; the list of the synthesis check; the folders' READMEs, which name every file and none that is missing; the README's parts on `random`, `eth_regs`, and `sd_regs` against the sources, with 17 mutants, which fail a test or a proof, all but those of §6.1 and one of §7; and the resources and slacks of the three units, to the LUT and the picosecond (§4.4). Nothing changed under `pipe_*`, `fpu*`, `opm*`, or `pcm.vhd`, so `make timing` has nothing new to say.
- **decisions.md**: its entries for the 10 issues against the "Decided" part of each, and their figures (§4.3).
- **The notes of `V3.4`**: every sentence of the parts on the translator, the runtime, and the demo, and the figures of the part on the cores, but for §1.2. The part on what a release must say is §1.1.
- **The License.** `random.vhd` is written from Trivium's specification, and the emulator's generator is its own, so no third-party code came with this release, and `make dist`'s archives need no new file.
- **CONTRIBUTING.md and TOOLCHAIN.md** on what CI runs, against `ci.yml`. The milestone `V3.4` has 10 closed issues and none open, and the four open issues have no milestone.
- **CLAUDE.md**: every path and every target (§5).

Not checked: the window, as `make -C emulator window-test` ran in CI alone; the "7 minutes" of `make test` in hdl/README.md, which took 506 s here beside the other runs; what a board does after a break (§3.7); `hdl/ASSUMPTIONS.md`, which was searched and not read, and MICROARCH.md §1 to §4, §6, and §7, which no commit of this release touches; and `core-ray` on the multi-cycle core.
