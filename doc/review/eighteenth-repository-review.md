# Eighteenth review of the repository, at commit 5136061

Reviewed on 2026-12-09: the 33 commits between `V3.2` and the head of `dev-V3.3`, commit 5136061 ("doc: V3.3's notes, the rate's limit"), before the release `V3.3`. They make the FPU faster (#164): fewer steps in its functions, fewer cycles in a step, two steps of `DIV`, `SQRT`, and `FMOD` in a cycle, shifts in one cycle, and products of 27 bits. They add `.ALIGN` to the assembler, and `.ALIGN 2` before the entries and the loop heads of the runtime, of translated code, and of the hand-written benchmarks (#234). And they give niceemu `--snap`, `--frames`, `--keys`, and `--step-rate` (#238, #239, #241), a shorter span for the wait loops on a counter (#236), and more silence ahead of the window's sound (#237). This review looks at the documents: what they say that is not so, and what they leave out. `V3.2` had a code review and no review of its documents, so what it left is here too.

**How it was checked.** Each document that says what is true now was read whole, not only its diff, and its statements checked against the code, a test, or a run. I read README.md, CONTRIBUTING.md, CLAUDE.md, TOOLCHAIN.md, doc/README.md, RELEASE.md, release/README.md, ISA.md §10 with Appendix B, the `V3.3` section of RELEASE_NOTES.md, the new sections of HISTORY.md, decisions.md, and DEVICES.md §8, and the issues #164, #234 to #241 with their comments beside HISTORY.md and decisions.md. Three fork agents read the rest, each in a scratch copy of the tree: the READMEs of the emulator, the debugger, and the demo with DEVICES.md and DEBUG.md; the documents of `hdl/` with MICROARCH.md; and the documents of the assembler, the runtime, the translator, the benchmarks, and the slides, where the work was to measure each figure again. I checked each of their findings against the tree, or by a run of my own, before it went in here.

On the unchanged tree, in the scratch copies, these ran and pass: `make test` in the assembler (15 lines of `PASS`), the emulator (103), the debugger (111), the runtime (75), the translator (847), `bench/` (81), the demo, `hdl/` (655, at `-j8`, in 599 s), `doc/`, `doc/intro`, and `release/`, every `make typecheck` of these, `make -C hdl lint`, `make -C doc/intro pdfcheck`, `make wasmcheck` (59 files), `make -C emulator window-test` (17 tests), and `make -C bench words`, `hazards`, `cycles`, `mathsteps`, `dhry`, `coremark`, `ray`, `profile`, and `compare`. On both cores in nvc ran `make -C bench core`, the float benchmark, `core-dhry`, `core-coremark`, and `core-ray` with both programs, and `tb_fpu` with all eight shares. In Vivado ran `make timing UNIT=fpu` and `make timing-spread UNIT=fpu` in both flows. `V3.2`'s emulator, generator of the unit's vectors, FPU model, and benchmark were built or run beside the head's where a figure is compared with `V3.2`. CI passed all 16 jobs on the head. I asked GitHub for the state of the issues that the documents cite, compared the board's tags and its source at each tag with DEVICES.md §8 and the table of RELEASE_NOTES.md, and ran `release.py preflight`, `notes`, and `figures`. Not run here: `make formal` and `make programs`, which CI passed, and `release.py check`. The FPU's `prove_stack` and one `make programs` were started in a scratch copy and stopped before their end.

## Summary

**The release steps are open**, as expected before the tag (§1). The notes of `V3.3` are written, and lack the version, the Zig version, and the limit on a simulator's messages. Three of their figures compare with a commit inside the branch where the others compare with `V3.2` (§1.1). The table of board tags says "none yet" for `V3.2`, which the board tagged on 2026-12-04 (§1.2), `emulator/build.zig.zon` says `3.2.0` (§1.3), and the emulator's README names the files of `V3.1` (§1.4). CI is green on the head. The stamp of `release.py check` is `V3.2`'s.

**What this release wrote is right in nearly all it says.** ISA.md §10 agrees with niceasm on every rule of `.ALIGN` that was probed. Every figure of bench/README.md, runtime/README.md, translator/README.md, DEVICES.md §11, and MICROARCH.md §5.6 was measured again, and so were the FPU's cycles, resources, and timing in hdl/README.md: they hold, but for these (§2):

- **hdl/README.md** says that the sample player's longest hold is 16 times the FPU's longest command. It is 27 times (§2.1). Its `make test` takes 8 minutes, not 5 (§2.3).
- **MICROARCH.md §5** has `hand.nasm`'s 52002 dropped reads, 4.1%, of `V3.2`. They are 48002, 3.9% (§2.2).
- **bench/README.md** says that #164 "lists ways to make it faster", gives the model's `float_inline` "within 5%" where it is 5.4%, and shows a line of the profile with fetch cycles that `.ALIGN 2` removed (§2.4 to §2.6).
- **emulator/README.md** gives two rules of `--step-time` in steps, which `--step-rate` makes microseconds (§2.8), and **DEBUG.md §7.2** says that niceemu's other options work as usual with `--link`, where five are errors (§2.9).
- **"No lost cycle"** at an even address, in ISA.md §10.3, ABI.md, and the notes, is too strong: code that starts with an instruction of three words loses a cycle at either parity (§2.10).
- **Two figures in decisions.md** moved with the release (§2.11).

**The largest errors are older** (§3). DEVICES.md §8 says in five places that NiceMonMEGA65 lacks what its `V3.1` and `V3.2` have: the sound, the bitmap mode with the palette and the frame counter, the sprites, the keys held down, and the core built for its map register. `release.py preflight` warns of one of the five (§3.1). README.md and CLAUDE.md say that the formal checks cover "the devices but the sound", which they cover since `V3.1` (§3.2). The entry of decisions.md on `K` and `PICK` in one cycle counted the steps twice: the saving was 7% of a function's cycles, not 13%, and is 12% now that the other steps are faster (§3.3). Three lists of devices lack the sprites and the keys of `V3.2` (§3.4).

**Five things are in no document** (§4): what the five issues of this release decided against (§4.1); who must follow the rule of `.ALIGN 2`, which files are left out, and that nothing checks it (§4.2); the PNG files and the keys file in the lists of what niceemu does (§4.3); what `--frames` does with a directory that holds files, with a file that cannot be written, and at a signal (§4.4); and the FPU's worst path, which #164 names as the one to look at first (§4.5). Some smaller ones follow them (§4.6, §4.7).

No finding is in the behavior of a core or of the emulator. One is at the edge of a tool's: `--frames` leaves the files of an earlier, longer run in its directory, and the README's recipe would join them to the new frames (§4.4).

**Every finding is closed**, with a **Resolved** paragraph under each: all but one on `dev-V3.3`, with a commit for each, and §1.5 in the milestone. The release steps that a commit can do are done: the notes of `V3.3`, with their three lines and the figures of `V3.2` (§1.1), the table of board tags (§1.2), the version (§1.3), and the README's files (§1.4). The sentences and figures of §2 are right. So are the older ones of §3: DEVICES.md §8 says what the board has from its `V3.1` and its `V3.2`, the formal checks cover the devices, the saving of `K` and `PICK` is counted once, and the lists of devices have the sprites and the keys. What no document said is said: what the five issues decided against (§4.1), who follows the rule of `.ALIGN 2` and which files it leaves out (§4.2), the PNG files and the keys (§4.3), `--frames` and a directory that holds files (§4.4), the FPU's worst paths (§4.5), and the smaller gaps (§4.6, §4.7).

Three checks are new, so that three of the findings do not come back unseen. `runtime/test/alignrule.py` checks the rule of `.ALIGN 2` in the four files of the runtime and in the two hand-written benchmarks, in `make test` of each (§4.2). `release.py tag` and `section` refuse a tag when the emulator's README names the files of another, and `make -C release test` compares the two (§1.4). `release.py preflight` sees a sentence that waits for a closed issue at any distance between its "yet" and the issue (§3.1). No fix changes what a core, the emulator, the assembler, or the translator does with a program. niceemu's usage text names more devices (§3.4).

One issue came of the review: #242, whether `--frames` should refuse a directory that holds frames (§4.4). #236 and #237 are in the milestone `V3.3` (§1.5).

What the fixes cost, and what they left. A sentence that cites an issue of another repository for what a board has must now be worded without a "yet", an "until", or a "so far" before the issue, or `preflight` warns of it once the issue is closed (§3.1). The times of the cores' runs in GHDL, beside those in nvc that §3.6 measured, were not measured again. The date of the `V3.3` section is the day of these fixes.

On the result `make test` passes, with 1898 lines of `PASS`, and so do every `make typecheck`, `make -C hdl lint`, `make -C doc/intro pdfcheck`, and `release.py figures`. `make -C emulator window-test` passes its 17 tests in a copy of the tree. Not run: `make -C hdl formal`, `make slow`, and `make timing`, as the fixes change no VHDL but the comment at the head of `tb_fpu_unit.vhd`, and `make wasmcheck` and `make ymfmcheck`, which the fixes do not touch.

What is left is the release's: the push of `dev-V3.3`, a green CI run on the new head, as CI has not run on the fixes, and `release.py check`, whose stamp is `V3.2`'s. `release.py preflight` on the head fails only on the branch and on `origin/main`, as it does before a release starts, and warns of nothing.

## 1. The release

### 1.1 The notes of `V3.3` lack three lines, and compare three figures with a commit inside the branch

RELEASE_NOTES.md has the section, and every closed issue of the milestone is cited in it. Against the sections before it, and against the commits:

- **The version.** The sections of `V3.1` and `V3.0` say "The version is 3.1.0." and "The version is 3.0.0." under the emulator's heading. Those of `V3.2` and `V3.3` do not.
- **Zig.** RELEASE.md step 8.3 asks for the Zig version. `V3.1` has "Zig stays 0.17.0". `V3.2` and `V3.3` have no line.
- **The limit on a simulator's messages** (8929925, d15a4cd). A run of a core in `make test` or `make programs` now writes the simulator's messages to a file, and fails once they pass 256 MB. hdl/README.md says so under "What the tests check". The notes do not, and a user of `hdl/` with a core that warns in every cycle sees it.
- **Line 355:** "It has 127766 results, where 114761." The wide run of `tb_fpu_unit` had 110187 results in `V3.2`: its generator, run with the Makefile's `--wide 3000 --seed 1`, writes 110187 lines, and that of c434d7b writes 114761. The sentence before it, "752750 results, where 654062", does compare with `V3.2`.
- **Lines 340 and 341:** "51 and 47 for `DIV` and `SQRT`, where 83 and 79, 58 for `ISQRT`, where 97". hdl/README.md of `V3.2` has 82 and 79, and 99, and `V3.2`'s `tb_fpu` gives them. 83 and 97 are the figures of 0373b72, whose new vectors moved them, and HISTORY.md has them rightly for that state. The other figures of the sentence are `V3.2`'s.
- **The date.** The heading says 2026-12-03, the day `V3.2` was tagged.

**Fix:** the line "The version is 3.3.0." under the emulator's heading, "Zig stays 0.17.0." in the upgrade notes, a line under `hdl/` on the messages, 110187, "82 and 79", and 99, and the date at the tag.

**Resolved.** The section has "The version is 3.3.0." under the emulator's heading, "Zig stays 0.17.0." in the upgrade notes, and a line under `hdl/` on the messages of a simulator and their limit of 256 MB. The wide run has "127766 results, where 110187", and the most cycles "where 82 and 79" for `DIV` and `SQRT` and "where 99" for `ISQRT`, the figures of `V3.2`. The heading has 2026-12-09, the day of these fixes, which the day of the tag replaces if it is another. The section also has what this review's fixes changed for a user: the check of the rule of `.ALIGN 2`, the usage text, the README's sentences on `--frames` with #242, the entries of decisions.md, DEVICES.md §8, and a part "Release" for `release.py`.

### 1.2 The table of board tags says "none yet" for `V3.2`

RELEASE_NOTES.md line 17. NiceMonMEGA65 has a tag `V3.2`, of 2026-12-04, which pins 3cce895, `V3.2` here. `release.py preflight` warns of it:

      warn RELEASE_NOTES.md: the table of board tags lacks V3.2 of MJoergen/NiceMonMEGA65

**Fix:** `V3.2` in the row of `V3.2`, and a row `V3.3`, "none yet", as RELEASE.md step 2.8 asks.

**Resolved.** The row of `V3.2` says `V3.2`, which `git ls-tree V3.2 nice_cpu` in the board's repository shows at 3cce895, and the table has the row of `V3.3`, "none yet", as RELEASE.md step 2.8 asks. `release.py preflight` names no missing tag now.

### 1.3 `emulator/build.zig.zon` says `3.2.0`

RELEASE.md step 2.9: the version is the new tag's, set before `release.py check`, as a change to it after the stamp makes the stamp stale.

**Fix:** `3.3.0`.

**Resolved.** `emulator/build.zig.zon` says `3.3.0`, which `version_is_tags()` of `release.py` takes for the tag `V3.3`.

### 1.4 The emulator's README names the files of `V3.1`

emulator/README.md lines 14, 18, 19, 28, and 29: "The files of V3.1 are:", `niceemu-V3.1-x86_64-linux.tar.gz`, `niceemu-window-V3.1-x86_64-linux.tar.gz`, and the two commands that unpack and run one. The release `V3.2` has the files with `V3.2` in their names, and each archive holds this README, so the archive of `V3.3` would name the files of `V3.1`. The lines are of 2026-11-26. No step of RELEASE.md names them: step 2.9 sets `build.zig.zon` alone.

**Fix:** `V3.3` in the five places, and the README in step 2.9. Or no number: "The files of a release `Vx.y` are `niceemu-Vx.y-x86_64-linux.tar.gz`", which no release has to follow.

**Resolved.** The README names the files of `V3.3` in its five places. So that no release has to remember it, `check_version()` of `release.py`, which `tag` and `section` call, refuses a tag when the README names the files of another one, and `make -C release test` fails when the README's files and the version of `build.zig.zon` differ: it failed on the tree with `3.3.0` and the files of `V3.1`. RELEASE.md step 2.9 names the section, and release/README.md the check.

### 1.5 #236 and #237 are closed without a milestone

The milestone `V3.3` has 6 closed issues and none open. #236 (the span of 64 steps) and #237 (the silence ahead of the sound) were closed on 2026-12-04 by commits of this branch, and the notes cite both, but neither is in the milestone.

**Fix:** the milestone `V3.3` for both, the user's to set.

**Resolved.** Both are in the milestone `V3.3` since 2026-12-10, at the user's word. It has 8 closed issues and none open, and the notes cite each of the 8.

## 2. What the documents say that is not so

### 2.1 hdl/README.md: the sample player's hold is "16 times the FPU's longest command"

Lines 919 and 920, of the sample player's longest hold, 100000 cycles: "it is the longest hold of any device, 16 times the FPU's longest command." The FPU's longest command is `TAN` of a huge argument with 3694 cycles, as the table of the same file has it and `tb_fpu` measures it. 100000 / 3694 is 27. The 16 is 100000 / 6108, of `V3.2`.

**Fix:** "27 times".

**Resolved.** hdl/README.md says "27 times": 100000 cycles against the 3694 of `TAN` in its own table.

### 2.2 MICROARCH.md §5: the dropped reads of `hand.nasm` are `V3.2`'s

Lines 362 and 363: "Its other 52002 waits, 4.1%, were behind a jump that was taken". The pipelined core prints for `hand.nasm`, and bench/README.md line 189 quotes:

      hand:  Read waits: 1246680 cycles; went on: 269 for the condition, 0 for an older micro-operation; dropped: 0, 48002

48002 of 1246680 is 3.9%. `V3.2`'s build prints 52002, so `.ALIGN 2` moved it. a197ab5, which measured the section's figures again, did not reach this paragraph, whose other figures, 80 and 269 cycles, did not move. Line 343 of the same section says that the read wait is "7% of the cycles of the translated benchmark": `make -C bench cycles` gives 180100 of 2397851, 7.5%, where `V3.2` had 7.45%.

**Fix:** "48002 waits, 3.9%", and "7.5%".

**Resolved.** MICROARCH.md §5 has "48002 waits, 3.9%", as the core prints and bench/README.md quotes, and the read wait is "7.5% of the cycles of the translated benchmark and 12.1% of the hand-written one's": 180100 of 2397851, and 150388 of 1246685, in `make -C bench cycles`.

### 2.3 hdl/README.md: `make test` takes "5 minutes in GHDL on 20 CPUs (2026-11-22)"

Line 77. The last `make test` of `hdl/` in the main tree, on the head, alone on the machine, ran from 18:00:35 to 18:08:19 by the times of its files: 7.7 minutes. Its last log is that of the wide run of `tb_fpu_unit`, 1.7 minutes after the one before it. That run takes 373 s in GHDL where `V3.2`'s takes 163 s, and the small run 280 s where 211 s, timed on a loaded machine: the sweeps of the shifts and the products, and the `MULERR` after each `MUL`, are the difference.

**Fix:** "8 minutes in GHDL on 20 CPUs (2026-12-09), bound by the wide run of `tb_fpu_unit`", with the figure of one more run on an idle machine.

**Resolved.** hdl/README.md says "7 minutes in GHDL on 20 CPUs (2026-12-09), as long as the wide run of `tb_fpu_unit`, its longest run, takes". `make -C hdl test` in a fresh copy of the tree, on the idle machine, took 424 s, from 19:46:29 to 19:53:33: the wide run started in the first seconds and was the last to end, 2 minutes after the small run and 2.6 after the last share of `tb_fpu`.

### 2.4 bench/README.md: "#164 lists ways to make it faster"

Lines 623 to 625, after the cycles of an `ADD` and a `MUL`: "Issue #164 lists ways to make it faster." #164 was closed on 2026-12-09, its last comment ends "Left open here: Nothing", and its ways are this release.

**Fix:** drop the sentence.

**Resolved.** The sentence is gone. The paragraph ends at the unit's cycles for an `ADD` and a `MUL`.

### 2.5 bench/README.md and pipecycles.py: `float_inline` "within 5%"

bench/README.md lines 340 and 341: "The averages give `float.c` on the pipelined core within 1% and `float_inline` within 5%". The docstring of `bench/pipecycles.py`, lines 119 and 120, says the same. `make -C bench compare` after the core's runs:

      total        499447    499748   -0.1%
      total        248440    262560   -5.4%

The notes of `V3.3` say "within 6%".

**Fix:** "within 6%" in both places.

**Resolved.** bench/README.md and the docstring of `pipecycles.py` say "within 6%", as the notes do.

### 2.6 bench/README.md: the profile's example has fetch cycles that are gone

Line 506, the first line of the example of `make profile`:

      7722   26800         ADD     R7, R1, 2                  early20100 fetch6700

`bench/build/bench.cyc.txt` has, at the same instruction:

      7722   20100                 ADD     R7, R1, 2                            early20100

The label before it is a loop head, which has `.ALIGN 2` now, so its 6700 fetch cycles are gone, and no line of the file has `fetch6700`.

**Fix:** the line as the file has it. It is also an example of what #234 gave, if the text wants one.

**Resolved.** The example's first line is the file's: 20100 cycles, all of them `early`.

### 2.7 translator/README.md: `--inline-fpu` takes "5.0% more words"

Line 106: "On `bench/float.c`, the program takes 5.0% more words". `float.bin` has 8955 words and `float_inline.bin` 9381, as bench/README.md says: 426 more, 4.8%. It was 428 of 8641 in `V3.2`, 5.0%. DEVICES.md §11.5's "5% more words" holds.

**Fix:** "4.8%".

**Resolved.** translator/README.md says 4.8%: 9381 words against 8955.

### 2.8 emulator/README.md: two rules of `--step-time` are in steps

The README says, at lines 965 to 967, that "every rule that names `--step-time` holds for" `--step-rate`. Two rules do not, as they count steps:

- Lines 276 to 278, of the window's sound: "With `--step-time` they keep the time of the steps, so they sound right only at `--speed 1000000`." With `--step-rate 2000000 --speed 2000000` the note of DEVICES.md §12.5 plays whole on SDL's disk driver, 165132 of 169984 samples not silent and no gap, as with `--step-time --speed 1000000`. With `--step-rate 2000000 --speed 1000000` it has 82173 and 16 gaps. Line 963 has the rule rightly: "`--step-rate N --speed N` runs in real time".
- Lines 580 and 581, of the file of `--keys`: "a value of the frame counter of `--step-time`, one each 16667 steps". The probe `keyhold` halts after 83348 steps with `--step-time`, and after 166682 with `--step-rate 2000000`, with the same frames in R3 and R4.

**Fix:** "only at the `--speed` of the step rate: `--speed 1000000`, or `--speed N` with `--step-rate N`", and "one each 16667 µs of the microsecond counter, 16667 steps without `--step-rate`".

**Resolved.** The sound is right "only at the `--speed` of the step rate: `--speed 1000000`, or `--speed N` with `--step-rate N`", and a frame of the keys file is "one each 16667 steps, or with `--step-rate` each 16667 microseconds of its counter".

### 2.9 DEBUG.md §7.2: niceemu's "other options work as usual" with `--link`

Lines 659 and 660: "`-2004`, `--symbols`, `--no-cycle-counter`, and its other options work as usual." Line 619 names `--input` as an error with `--link`. Five more are:

      niceemu: --snap cannot be given with --link or --window
      niceemu: --frames cannot be given with --link or --window
      niceemu: --keys cannot be given with --link
      niceemu: --wav cannot be given with --link or --window
      niceemu: --pcm-wav cannot be given with --link or --window

The first three are of this release, and the two of the sound of `V3.1`.

**Fix:** "`--wav`, `--pcm-wav`, `--snap`, `--frames`, and `--keys` are errors with `--link`, as each belongs to one run from its start (the emulator's README)", before the sentence.

**Resolved.** DEBUG.md §7.2 names the five options as errors with `--link`, beside `--input`, before the sentence on the others. They are all that `parseArgs` of `main.zig` refuses with `--link`.

### 2.10 ISA.md §10.3, ABI.md, and the notes: an even address "with no lost cycle"

ISA.md line 538: "`.ALIGN 2` puts the next instruction at an even address, which a pipelined core fetches with no lost cycle after a jump". ABI.md line 118 and the notes, line 64, say that the core "reaches" such an address "with no lost cycle". MICROARCH.md §3, which all three cite, says less, and rightly: at an even target FETCH delays the code by the largest ⌈W(i)/2⌉ − 1 − i cycles, with W(i) the words of the first i + 1 instructions, which is a cycle when the first instruction has three words. So an even target is never worse than an odd one, and is not free.

The cycle model agrees. A loop of five instructions, the last an unconditional `JMPR`, that starts with `MOVE @0x2000, 0x1234`, three words, and `ADD R1, R1, R2`, one word, in either order, 1000 rounds:

| The loop's head | Three words first | One word first |
|---|---|---|
| At 4 | 9004 cycles, 1000 of them fetch | 8004, none |
| At 5 | 9004 | 9004 |

With the three words first, the even address gains nothing, and a cycle a round is lost at both.

**Fix:** in ISA.md, "which a pipelined core never reaches later after a jump than an odd one, and often a cycle sooner, as where the code there starts with an instruction of two words". ABI.md and the notes: "which cost the pipelined core no cycle for their parity".

**Resolved.** ISA.md §10.3 says that a pipelined core "never fetches" an even address "later after a jump than an odd one, and often a cycle sooner", and ABI.md, the notes, and the docstring of `align_targets` in `nicewasm.py`, which had the same words, say the same. MICROARCH.md §3 has the rule with its formula.

### 2.11 decisions.md: two figures that the release moved

- Line 292, of the C library split by function (#67): "saves 2578 words with `iprintf` in place of `printf` (runtime/README.md)". runtime/README.md line 439 now says 2592, and `make -C bench words` gives 6100 and 3508.
- Line 391, of one math unit (#171): a multiply "would also wait behind a long command, up to some 6100 cycles for `TAN` of a huge argument". The longest command takes 3694 cycles now. The reason stands.

**Fix:** 2592, and "some 3700 cycles". Or each entry names the release its figures are of, so that no release has to follow.

**Resolved.** decisions.md says 2592 words, as runtime/README.md does, and "some 3700 cycles". The sizes of the three runtime files in the entry of #67 (§3.7) are right too: 279, 141, and 487 words.

## 3. Older errors

None of these is of this release. §3.1, §3.4, and part of §3.3 are what `V3.2` left, which had no review of its documents.

### 3.1 DEVICES.md §8: five statements on NiceMonMEGA65 that its `V3.1` and `V3.2` overtook

c3377ea (#235) brought the rows and the pixels of the chunky mode up to date. These stayed:

- Line 544: "NiceMonMEGA65 does not have the mode yet, nor the palette and the frame counter (§1.11): on its releases so far, `0xFFFFFF10` is RAM" (MJoergen/NiceMonMEGA65#189). The board's notes of its `V3.2`: "The MEGA65 has nice_cpu's bitmap mode … with its palette of 256 colors at `0xFFFD2000`, and every board has the frame counter".
- Line 544: "NiceMonMEGA65 does not have them yet" (the sprites, MJoergen/NiceMonMEGA65#190). Its `V3.2`: "The MEGA65 has nice_cpu's 128 sprites", in `src/video/sprite.vhd`.
- Line 553: "NiceMonMEGA65 has no sound yet (MJoergen/NiceMonMEGA65#176)." Its `V3.1`: "The board has sound", the synthesizer and the sample player on the MEGA65, and "The Nexys4DDR has the synthesizer alone, on its mono jack, and the player's words read 0 there."
- Line 554: "NiceMonMEGA65 does not have it yet" (the keys held down, MJoergen/NiceMonMEGA65#191). Its `V3.2`: "Every board has nice_cpu's keys held down at `0xFFFC0000`–`07`".
- Line 556: "Until it builds the core of `V3.2` with the generics set, its own documents give the rule". Its `V3.2` passes `G_MAP_BASE` and `G_MAP_MASK` to the core, for `0xFFFFFF9D` (MJoergen/NiceMonMEGA65#188).

All five issues are closed, #176 in the board's milestone `V3.1` and the others in `V3.2`. `release.py preflight` warns of #176 alone. Its pattern takes an issue up to 80 characters after a "yet" or an "until": #189, #190, and #191 follow their "yet" by 180, 100, and 175 characters, and line 556 names no issue. The fix of the fifteenth review gave the pattern its 80 characters, for a sentence of the same kind.

**Fix:** each sentence as the others of §8 are written, "has it from its `V3.2` on (MJoergen/NiceMonMEGA65#N)", with what the releases before it do: the bitmap mode, its palette, and the sprites on the MEGA65 from `V3.2`, the frame counter and the keys on every board from `V3.2`, the sound from `V3.1`, with the synthesizer alone on the Nexys4DDR, and the generics from `V3.2`. And for `preflight`, every issue of another repository in a sentence with "yet", "until", or "so far", at any distance.

**Resolved.** DEVICES.md §8 says what NiceMonMEGA65 has, each statement checked against the board's documents at its tags `V3.1` and `V3.2`: the bitmap mode, its palette, and the sprites on the MEGA65 from its `V3.2` on, the frame counter and the keys held down on the MEGA65 and the Nexys4DDR from its `V3.2` on, the sound from its `V3.1` on, with the synthesizer alone on the Nexys4DDR, and the core built with the generics set to `0xFFFFFF9D` from its `V3.2` on (MJoergen/NiceMonMEGA65#188). Each says what the releases before it do, and what the Nexys4DDR lacks. The next commit is `preflight`'s.

**Resolved.** `release.py preflight` takes the first issue of another repository after a "yet", an "until", or a "so far" in the same sentence, at any distance, and no path of a link. On the tree before the fix above it names #176, #189, #190, and #191. One sentence of DEVICES.md §8 that cites MJoergen/NiceMonMEGA65#105 for what the board has said "not set yet", and says "has not been set" now, so `preflight` names no issue on this tree. Line 556 named no issue, so no pattern finds its like.

### 3.2 README.md and CLAUDE.md: the formal checks cover "the devices but the sound"

README.md lines 26 to 28, and the line of `make formal` in CLAUDE.md. Since 7ff6436 (#219, in `V3.1`) `formal/opm.sby` and `formal/pcm.sby` prove the bus port and the FIFO of the sound and of its sample player, `FORMAL` of hdl/Makefile has both, and hdl/README.md says so. 822ab6e wrote the three words on 2026-11-26, a fix of the sixteenth review, and #219 did not take them out three days later.

**Fix:** "the devices" in both.

**Resolved.** README.md and the line of `make formal` in CLAUDE.md say "the devices". `FORMAL` of hdl/Makefile has `opm` and `pcm`.

### 3.3 decisions.md: the saving of `K` and `PICK` in one cycle is counted twice

Lines 397 to 407: the change "would save some 13% of a function's cycles, from 11% for `ASIN` to 15% for `SIN`, on typical arguments: some 130 cycles of a `SIN` of 870, and 350 of a `POW` of 2500." The figures are of #164's comment of 2026-11-26, whose table has some 300 steps for a `SIN`, 50 of them `K` and 82 `PICK`.

The model runs half of that: 147.5 steps for a `SIN`, 24.3 of them `K` and 39.9 `PICK`, and for a `POW` 379.5, 52.0, and 121.7, where the comment has 762, 104, and 244. I counted the steps of `fpu_model.py` by kind, in two ways that agree, on 24 arguments each, in the ranges of HISTORY.md's tables, X from −10 to 10 for `SIN`. The cycles below are of those tables, the mean of 24 calls on the FPU of the cores.

| | `V3.2`: steps, `K` and `PICK` | Cycles | Saved | Head: steps, `K` and `PICK` | Cycles | Saved |
|---|---|---|---|---|---|---|
| `SIN` | 147.5, 64.2 | 869 | 7% | 121.5, 58.0 | 501 | 12% |
| `ASIN` | 97.3, 43.0 | 748 | 6% | 95.2, 43.0 | 469 | 9% |
| `POW` | 379.5, 173.7 | 2525 | 7% | 362.5, 171.7 | 1627 | 11% |
| `HYPOT` | 68.0, 28.0 | 425 | 7% | 38.5, 18.0 | 199 | 9% |

The issue has both counts: its comment of 2026-11-16 gives 380 steps for a `POW` and 68 for a `HYPOT`, at a sample argument, and that of 2026-11-26 gives 762 and 136. The fork that read `hdl/` counted the same way on arguments of its own, and timed the same calls in `tb_fpu`: 12% for `SIN`, 9% for `ASIN`, 11% for `POW`, and 9% for `HYPOT`.

So the idea was dropped on a saving twice what it was, and by chance the entry's "some 13%" is nearly right today, as the steps around `K` and `PICK` got faster. Its cycles are not: a `SIN` takes some 500, and would save some 58. The other reasons of the entry stand, and #164's comment of 2026-12-03 says that the decision does.

**Fix:** "some 11% of a function's cycles, from 9% for `ASIN` and `HYPOT` to 12% for `SIN`, on typical arguments: some 58 cycles of a `SIN` of 500, and 172 of a `POW` of 1630."

**Resolved.** The entry says "some 11% of a function's cycles, from 9% for `ASIN` and `HYPOT` to 12% for `SIN`, on typical arguments: some 58 cycles of a `SIN` of 500, and 172 of a `POW` of 1630". Its last reason named one worst path of the FPU, from the command's number to X. The reports of `make timing-spread UNIT=fpu` have that path as the worst of 2 of the 7 runs of the default flow, and the path from the ROM of the steps to X as the worst of 1, and of 3 in the timing flow, so the entry names both.

### 3.4 Three lists of devices lack the sprites and the keys held down

`V3.2` added DEVICES.md §13 and §14. These lists did not follow:

- README.md lines 50 to 54, "the devices of doc/DEVICES.md": the screen is "the 80×32 character screen", with no word of its chunky and bitmap modes, the sprites, or the keys held down.
- doc/README.md line 9, of DEVICES.md: "console, math unit, performance counters, SD card, network station, Ethernet frames, clock, floating-point unit, and sound", and the same list in CLAUDE.md, lines 19 to 21. Both say "into the I/O range", which the sprites and the keys are not in, but DEVICES.md has them.
- niceemu's usage text, `emulator/src/main.zig` lines 30 to 38, which names the devices and their addresses, and lacks the frame counter too.

**Fix:** "the screen with its three modes and its sprites" and "the keys held down" in README.md, "sprites, and keys held down" in the other two, and a sentence in the usage text.

**Resolved.** README.md has "the screen of 80×32 characters with its chunky and bitmap modes and its sprites, the keys held down", and the row of doc/README.md and the line of CLAUDE.md name, below the I/O range, the screen with its modes, the font, the sprites, and the keys held down. niceemu's usage text lists the devices of the I/O range in the order of their addresses, with the frame counter, the clock, and the screen's mode word, and then the screen, the font, the sprites with the palettes, and the keys held down, each with its address.

### 3.5 bench/README.md: the two counts do not agree "to the cycle"

Lines 463 to 469: "Both programs have the same cycles in each phase by both counts … Every other group of the translated program agrees to the cycle." `make -C bench compare`:

      bubble            +1        +1        +1        +1        +1        +1     72843     72849   +0.0%
      total                                                                    2315058   2315064   +0.0%

The core counts a bubble more in each phase of `bench.c`, and a read more in `vm` of `hand.nasm` (1239170 against 1239171). `V3.2`'s build has the same cycle a phase.

**Fix:** "Both counts agree in each phase but for a cycle: the core counts a bubble more in each phase of the translated program, and a read more in `vm` of `hand.nasm`."

**Resolved.** bench/README.md says that the counts agree in each phase "but for one cycle: the core counts a bubble more in each phase of the translated program, and a read more in `vm` of `hand.nasm`", and that every other group of the translated program "but the bubble" agrees to the cycle.

### 3.6 bench/README.md: the times of the multi-cycle core in nvc

Lines 18, 19, and 21: "3 minutes, and 2 on the multi-cycle core", "21 and 12 in nvc", and "97 seconds in nvc, 69 on the multi-cycle core". The multi-cycle core takes longer than the pipelined one in all three now: 230 and 339 s for `make core`, 29 and 38 s for `make core-dhry`, and 74 and 123 s for `make core-coremark`, with `PREBUILT=1` and the other forks running. `V3.2`'s build takes 28 and 31 s for Dhrystone, so the order turned before this release. The lines are of 2026-10-28 and 2026-11-10.

**Fix:** the times of one run of each on an idle machine.

**Resolved.** The three lines have the times of one run of each on the idle machine, in a fresh copy of the tree, each with its build in nvc: 233 and 334 s for `make core`, so "4 minutes, and 6 on the multi-cycle core", 29 and 38 s for `make core-dhry`, and 80 and 118 s for `make core-coremark`. The times in GHDL of the same lines were not measured again.

### 3.7 Smaller ones

- **decisions.md lines 288 and 289:** "`lib.nasm` (107 words), `muldiv_mpu.nasm` (128), and `float_fpu.nasm` (400". They have 279, 141, and 487 words, and had 262, 128, and 409 in `V3.2`.
- **`bench/hand.nasm` lines 23 and 24:** "as a C char does in ISA.md / ABI.md", with a stray "ISA.md". bench/README.md has "in ABI.md".
- **TOOLCHAIN.md's table of tools** has no row for `nicefmt`, which CONTRIBUTING.md and the assembler's README name.
- **emulator/README.md lines 298 to 309**, what `test/window.py` checks: no word of `test_frames`, of `V3.2`, that the frame counter counts the redraws and that a loop on it sleeps. §4.7 has the test of this release that the list lacks.
- **`emulator/src/main.zig` line 409:** the comment "Parse the value `s` of option `opt`: decimal, or hex after 0x." stands above `parseLink`, and belongs to `parseNumber`, which has none. `load`, at line 880, has two comments, one over the other.
- **demo/README.md line 251:** "`niceemu` shows no colors". It has `--color`, and now `--snap`. The sentence holds for the `--screen` of the demo's test.

**Resolved.** The six points: decisions.md has 279, 141, and 487 words (with §2.11). The header of `hand.nasm` says "in ABI.md", and its `.bin` is the same. TOOLCHAIN.md has a row for `nicefmt`, and names it among the tools that Python 3 runs (with §4.3). The README's list of `test/window.py` has `test_frames`. The comment of `parseNumber` in `main.zig` stands above it, and `load` has one comment. demo/README.md says that `--screen` prints no colors.

## 4. What the documents leave out

### 4.1 decisions.md has no entry of this release

The last change of decisions.md is of `V3.2`. What the five issues decided against is in their texts and comments. HISTORY.md and the notes have four of the ideas, in a sentence each. By issue:

- **#234:** `.ALIGN 2` before every label that a jump names (`bench.c` 1.9% more cycles, in HISTORY.md), before the entries alone (the raycaster with `RAY_FAST` 0.95% more, in HISTORY.md), before labels chosen from a profile (0.71% in the mean where the rule gives 0.64%), an even start for each joined file, and an option of nicewasm.
- **#164:** the count, the shift, and the exponent in one cycle (1211 LUTs more, a median of 0.613 ns, no run within the budget), the shift in two stages, and the right shifter alone; the whole product of 53 by 53 bits in 9 DSP blocks and chunks of 18 bits (both in the notes), and the early product alone; one-hot states for the unit, and DONE from a register.
- **#238:** `--snap STEP:FILE`, a device register for a snapshot, PPM files, and `--frames-every N`, changed frames alone, or a pipe to ffmpeg.
- **#239:** a schedule in steps, bytes for the console at a frame, and events written into the window's bitmap.
- **#241:** a model of the cycles in the emulator, a value for `--step-time` in place of a new option, and a window that the rate paces. The issue was closed with its two "Open questions" still in its text. The README answers both.

The sixteenth review found the same of the sound's issues, and its fix was one commit of entries.

**Fix:** an entry for each group, with the figures of the issues.

**Resolved.** decisions.md has an entry for each of the five issues, with what each weighed and dropped and the issue's own figures: `.ALIGN 2` at more places or at fewer (#234), more work in a cycle of the FPU's unit (#164, eight variants with their LUTs and medians), other ways to a picture of a run (#238), other forms of the schedule of keys (#239), and other ways to a board's speed (#241), where the two open questions of the issue's text are answered as the README answers them.

### 4.2 The rule of `.ALIGN 2`: who must follow it, what it leaves out, and nothing checks it

ABI.md line 118 has the rule, as a rule of "a routine written in assembly". Around it:

- **CONTRIBUTING.md**, under "NICE assembly", gives the layout and the anonymous labels, and no word of `.ALIGN 2`. A change that adds a routine to `lib.nasm` follows CONTRIBUTING.md.
- **The files left out.** `runtime/trapmsg.nasm` has none: its entry `___trap_report`, line 14, and the loop head at line 33 that a `JMPR` closes. Neither have the start-up files, as `_exit` of `start_mon.nasm`, line 19, after `JMP _main`. #234 decided so, "Not the start-up files, which run once", and ABI.md does not say it.
- **`hand.nasm` and `simple.nasm`.** bench/README.md, lines 116 to 134, and the header of `hand.nasm` give the rules that the hand-written version keeps to, so that the two programs measure the same work. The alignment is not among them, though `hand.nasm` has 49 `.ALIGN 2` and `simple.nasm` 59, and the padding before its loop heads runs: 1091 instructions more.
- **Nothing checks the rule** in the six files written by hand. `test/passes.py` checks nicewasm's pass alone. A script of the rule finds no departure today: an entry is a label of code after a jump without a condition, a return, a `HALT`, or data, and a loop head the target of a `JMPR` below it. It counts 33, 14, 22, 82, 49, and 59 labels that need `.ALIGN 2` in `lib.nasm`, `muldiv_mpu.nasm`, `muldiv_soft.nasm`, `float_fpu.nasm`, `hand.nasm`, and `simple.nasm`, each with one before it, and none elsewhere. One routine added without it moves the parity of nothing after it, so no test would show it, and the cycles that the documents quote would stay.

**Fix:** a sentence in CONTRIBUTING.md that names ABI.md's rule; "The start-up files and the trap report have none, as they run once" in ABI.md; the rule in the two lists of `bench/`; and the script as a test of `make -C runtime test` and `make -C bench test`.

**Resolved.** The rule has a test and a place in four documents. `runtime/test/alignrule.py` is the review's script: `make test` of the runtime runs it on `lib.nasm`, both `muldiv` files, and `float_fpu.nasm`, and that of `bench/` on `hand.nasm` and `simple.nasm`. It finds 151 and 108 `.ALIGN 2`, as `grep` counts them, and no departure. Each of the 223 in `lib.nasm`, `float_fpu.nasm`, `hand.nasm`, and `simple.nasm`, taken out in turn in a scratch copy, makes it fail, and its 20 cases of `--test` fail under each of 20 changes to its own rule. CONTRIBUTING.md names the rule under "NICE assembly", ABI.md says that the start-up files and `trapmsg.nasm` have none, as their code runs once, and that nothing but the check shows a routine without it, and the rules of `hand.nasm`, in bench/README.md and in its header, have it, with the padding that runs before a loop head.

### 4.3 README.md and TOOLCHAIN.md: the PNG files and the keys

- README.md lines 56 to 77, what niceemu can do, names the WAV files of the sound, and neither the frame as a PNG, nor every frame of a run, nor the keys held at chosen frames.
- TOOLCHAIN.md line 11, the row of niceemu: it reads "`.bin` and `.sym`", and writes "Console output, the registers, memory dumps, a trace, the WAV files of the sound, and the frames sent". The file of `--keys` and the PNG files are missing, and "the frames sent", the Ethernet frames, now reads as either kind.

**Fix:** in README.md, "write the frame that the window would show to a PNG file, at the end of a run or for every frame of it, and hold keys at chosen frames, so that a run that repeats gives a picture or a video of a game"; in TOOLCHAIN.md, "the PNG files of the screen's frames, and the Ethernet frames sent", and the keys file among what it reads.

**Resolved.** README.md has the PNG files and the keys held at chosen frames among what niceemu can do. The row of niceemu in TOOLCHAIN.md reads, for its devices, "the console's input, SD card images, Ethernet frames, and the keys of `--keys`", and writes "the PNG files of the screen's frames, and the Ethernet frames sent". The table also has the row of `nicefmt` that §3.7 missed.

### 4.4 `--frames`: a directory with files, a file that cannot be written, and a signal

emulator/README.md line 365 says "niceemu makes DIR if it is missing." It says for `--snap` what a file that cannot be written and a signal do, and for `--frames` neither. All three were run:

- **A DIR that holds the files of an earlier run keeps them.** After a run of 8 frames and one of 3 into the same DIR, it holds `000000.png` to `000007.png`, three new and five old. The README's ffmpeg line, `-i run/%06d.png`, would join the old tail to the new frames. #238 does not say it either.
- **A file that cannot be written ends the run at the first frame**, with status 1 and no report: `niceemu: cannot write ro/000000.png: AccessDenied`, where `--snap` fails before the run.
- **A signal leaves the frames written so far**, each whole: SIGINT after 2 s left 7474 files, each ending with `IEND`, and a whole WAV file, where `--snap` leaves an empty file, as the README says.

**Fix:** "niceemu makes DIR if it is missing, and removes nothing from one that is there: the files of an earlier, longer run stay after the new ones, so give each run a DIR of its own. A file that cannot be written ends the run there with status 1 and no report. A signal that ends the run leaves the files written so far, each whole." Whether niceemu should refuse a DIR that holds files is the user's to decide.

**Resolved.** The README says the three: that niceemu removes nothing from a DIR that is there, so that each run gets a DIR of its own, that a file that cannot be written ends the run there with status 1 and no report, and that a signal leaves whole files. Whether niceemu should refuse a DIR that holds frames is issue #242, labeled `question`, with no milestone.

### 4.5 The FPU's worst path is in no document

The last two comments of #164, and the messages of a604f89 and d8ddce8, name it: the subtraction of `ADD` and `SUB`, from the accumulator through 15 carry blocks to the enable of the result's register, "the path to look at first if the FPU's timing gets tight". In `make timing-spread UNIT=fpu` of today it is the worst path of 3 of the 7 runs of the `default` flow, with 0.255, 0.890, and 0.926 ns, and of the single run of the `timing` flow, with 0.874 ns. hdl/README.md, under "Timing", has the slacks and no path, and neither HISTORY.md nor decisions.md has it.

**Fix:** the two sentences after the FPU's table in hdl/README.md.

**Resolved.** hdl/README.md has a paragraph after the FPU's table, from the reports of the 14 runs of `make timing-spread UNIT=fpu` in both flows: the subtraction of `ADD` and `SUB`, from `acc_r` through 15 carry blocks to the enable of `res_r`, is the worst path of 4, with 0.255, 0.890, and 0.926 ns in the `default` flow, and the one to look at first, and the others end at X in 6 runs, at the stack's RAM in 2, and at another register in 2.

### 4.6 hdl/test: the third run of `tb_fpu_unit`, and what `core_runs.py` tests of itself

- hdl/test/README.md line 15, of `fpu_unit_vectors.py`: "every operation on every operand or pair of a format of 8 bits, or with `--wide`, random operands of binary64." The header of `tb_fpu_unit.vhd` says "at a small width and at the FPU's". Since ce2649c there is a third run, `--odd`, of `DIV`, `FMOD`, and `SQRT` on a format whose precision is odd, 197376 lines, and since a604f89 and d8ddce8 the wide run ends with every distance of each shift and the products, 6871 and 6134 lines. hdl/README.md and the header of the generator have all of it.
- hdl/test/README.md line 37, of `core_runs.py`: "Run by itself, it tests that client". Its self-test now also checks the writing and the reading of the simulator's messages, and the stop at the limit, and the module's docstring has no word of the messages.

**Fix:** the third run and the sweeps in the row and the header, and "and the stop of a simulator that writes too many messages" in the row of `core_runs.py`, with a paragraph in its docstring.

**Resolved.** The row of `fpu_unit_vectors.py` in hdl/test/README.md and the header of `tb_fpu_unit.vhd` have the third run, `--odd`, and the sweeps of the shifts and the products that end the wide run. The row of `core_runs.py` says that it writes the simulator's messages to `sim.log` and stops a run past 256 MB, and that its test of itself covers that, and the module's docstring has a paragraph on the messages.

### 4.7 Smaller ones

- **CLAUDE.md**, the line of the emulator's `make test`: "test/errors.py, link.py, and wav.py". It runs `test/snap.py` too.
- **translator/README.md lines 686 to 699**, what `test/passes.py` covers: no word of `align_targets`, which the new case `aligned_targets` tests. The docstring of `passes.py` still says "One case gives pseudo the lines".
- **emulator/README.md lines 298 to 309**, what `test/window.py` checks: no word of `test_busy`, of 0cc0945, that a program that reads `TIME_LO` between pieces of work does not sleep.
- **`emulator/src/keys.zig`**, its header: the bytes of the window's keys and the keys held down, and not the reader of the file of `--keys`, which 2829b78 put there.
- **doc/README.md** says that `window.png` was taken with Xvfb, xdotool, and `import`. That is true. #238 notes that `--snap` can take it now.

**Resolved.** The line of the emulator's `make test` in CLAUDE.md names `snap.py`, and `udp.py` and `tap.py`, which it lacked too. translator/README.md names `align_targets` among what `test/passes.py` covers, and the docstring of `passes.py` says that four cases give lines of the output. The README's list of `test/window.py` has `test_busy`, and the header of `keys.zig` the reader of the file of `--keys` (131f22d). The point on `window.png` asked for nothing.

## 5. What is correct

- **ISA.md §10.1, §10.3, and Appendix B** on `.ALIGN`, against niceasm: the padding and none at a multiple, the label and the anonymous label on its line, the count of 1 or more, the symbols of earlier lines, the words in the image, and the `NOP`. The example is `float_fpu.nasm`'s. The assembler's README, `nice.vim`, and the three usage texts agree, and nicefmt and nicedis take a padded file.
- **The rule of `.ALIGN 2`** holds in all six files written by hand (§4.2), and DESIGN.md's rule agrees with `align_targets`. No padding that code falls into is assembled in the runtime, and a word more before `lib.nasm` moves the model's cycles of the raycaster by none.
- **The four new options of niceemu**: the same 38 options in the README's table and the usage text, and every rule and message against the source and `errors.py`. `--step-rate` of 0, 4294967296, and `1.5e6` give the README's errors. The format of the keys file, the PNG format, the names and the number of the frames, the blink, and the README's ffmpeg recipe, which gives 179 frames and 2.983 s of video beside 3.000 s of sound. A snap takes 25 ms and a changed frame 22 ms, where the README says some 25 and some 20.
- **`--step-time` is no slower** than on `V3.2`'s build: 300 million steps took 5.6 to 8.0 s on the head and 8.6 to 11.3 s on `V3.2`'s, on a loaded machine.
- **The FPU in hdl/README.md**: every row of the most cycles of a command, against all eight shares of `tb_fpu` in GHDL and in nvc; the typical cycles of DEVICES.md §11.5 on 200 operands each; the slacks, the spread tables, `SPREAD`, and the budget, to the picosecond, in both flows; and 11029 LUTs, 2949 registers, 8 DSPs, and 5.5 block RAMs. The three runs of `tb_fpu_unit` have 752750, 127766, and 197376 results.
- **DEVICES.md §11.3**: the k of all 14 functions against `fpu_seq.py`, `TAN` 13 and 15 values in all for `POW`.
- **The benchmarks**: 2315385 and 1239255 cycles on the pipelined core, 499748 and 262560 for the float benchmark, 2249 a run of Dhrystone, 1053968 an iteration of CoreMark, 46.9 and 88.9 frames a second, the phases, the words, the steps of `make mathsteps`, and the 22 rows of MICROARCH.md §5.6. `release.py figures` passes.
- **HISTORY.md**: its new sections agree with the issues' figures where they were compared, the chain of `float.c`'s cycles, the 2114 of `FMOD`, and the section on the parity with #234's table.
- **The README's worked examples**: `check_readme.py` passes, 3 listings and 6 commands, and the quick start of the translator's README runs in C, Zig, and Rust.
- **RELEASE.md, release/README.md, CONTRIBUTING.md**, and the READMEs of the debugger, the demo, and the folders of `hdl/` were read whole, and nothing was found but what is above. #240 is open, and no document claims the host's keys.

Not checked: the times in GHDL of bench/README.md, "some 90 MB" of warnings and the counts of `make programs` in hdl/README.md, the 12 minutes of the FPU's `prove_stack`, and two figures of DESIGN.md, "105K steps" and "some 51000 cycles". The slides were read for figures and directives, and have none that this release moves.
