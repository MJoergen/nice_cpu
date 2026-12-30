# Twenty-first review of the repository, at commit 2c09a53

Reviewed on 2026-12-30: the four commits between `V4.0` and the head of `dev-V4.1`, commit 2c09a53 ("doc: the release notes of V4.1, so far"), before the release `V4.1`. The screen has a third mode of pixels, the high-resolution mode of 640×512 pixels with 16 colors (#259): mode 3 of the mode word in the emulator, two routines and the mode's names in the runtime, and DEVICES.md §1.13. A stand-in monitor with file entries (#258) was closed as not planned. No source of a core, of the assembler, of the translator, or of the debugger changed. This review looks at all of the release: the code, its tests, the documents, and the steps of RELEASE.md.

**How it was checked.** I read the whole diff, 1045 lines added and 165 removed in 50 files, against the text of #259 and against DEVICES.md, and searched the unchanged documents for each sentence that names the other modes of pixels, the end of the screen's words, or the room of the stack. No agent took part.

- **The suites.** On the tree, `make all` passes with 1981 lines of `PASS`, and so do `make slow` in nvc, `release.py figures`, and `make wasmcheck`. `make -C bench words` and `make -C bench mathsteps` print what they print at `V4.0`, line for line. CI's run on 2c09a53 is green in its 16 jobs, among them `make programs` on both cores and `make window-test`.
- **Mutants.** 22 of the emulator's new code in `cpu.zig`, `frame.zig`, and `main.zig`, and 15 of the runtime's in `lib.nasm`, `nice.c`, and `nice.h`, one at a time in scratch copies, each against the unit tests, the probes, `errors.py`, `snap.py`, and `link.py`, or against `colors.py` and the tests of `runtime/` (§2).
- **The probe's expected output.** A script of my own draws the 256 lines of `emulator/test/hires.expected` from the memory that the probe leaves, by §1.13, and they are equal.
- **The two ways to draw of §1.13**, each as a C program built with `nicebuild.py`: the picture of `--snap` looked at, and the frames of `--frames` decoded.
- **The board.** The tags of NiceMonMEGA65, its issue MJoergen/NiceMonMEGA65#255, the state of every board issue that the documents cite, and its `scr_regs.vhd`.
- **`release.py preflight`**, for its warnings.

The machine was shared with two other sessions, so nothing was timed. Nothing needed to be: `cpu.zig` differs by one constant of `isMode`, comments, and tests, so no code on the path of a step changed.

## Summary

**The mode is right.** I found no error in the emulator's code or in the runtime's routines. DEVICES.md §1.13, the READMEs, and the headers agree with them: the addresses, the counts, the order of the pixels, the 16 colors, the steps of the two routines, and what `-2004` shows. The example of §1.13 that draws in place runs as written. `make test` catches 32 of the 37 mutants. Of the other five, `make window-test` catches one, one changes nothing that shows, and three are in the tests of one routine (§2.1).

**Two things are for a decision before the tag.**

- **The trial build of the board is not done.** #259 puts it before the tag, as the count of rows is hard to change after a release (§1.1).
- **The README's CI badge says "failing"**, and has since the tag of `V4.0`: a download failed in the last run on `main` (§1.2).

**The rest is small**: the release's own steps, with a table of board tags that lacks three (§1.3), a routine whose write of color 0 no test sees (§2.1), and what four documents lack (§3).

**The findings are fixed**, on 2026-12-30, each in a commit of its own on `dev-V4.1` after the review's, eight in all, with a paragraph "**Resolved.**" under each. The trial build of §1.1 is the board's, and was done on the same day: the R3 and the R6 meet 100 MHz with the mode, and the mode runs on an R6, so no fallback is needed. The branch is pushed, and CI passes on ab4fe5e, its head with the fixes.

What the fixes added beside sentences. CI's two downloads retry after a reset, which `--retry` alone does not do (§1.2). `hires.nasm` and the C test `nice` see whether `nice_palette_hires` writes color 0, and the three mutants that passed fail (§2.1). A unit test of `frame.zig`, which every build runs, checks that the text and each mode of pixels show no word after the rows of `-2004`, and six mutants of those rows fail it (§2.2). `errors.py` runs the mode with `--no-screen-mode` (§3.1).

What the fixes cost, and what they left. `hires` takes 46150 steps, where 46149. The failed run on `main` was run again, and passes, so the badge says "passing" (§1.2). decisions.md has the two fallbacks of #259 too, in a commit after the board's build, which did not need them (§1.1, §3.2), and the split of two modes at a row is #261. On a board, the sprites in the mode and the R3 are not tried (§1.1).

On the result `make all` passes, with 1981 lines of `PASS`, every `make typecheck`, `make -C hdl lint`, and `make -C doc/intro pdfcheck`, and so does `make wasmcheck`, with the C test's `.wasm` file built again. The unit tests of the window's build pass, 159 where 158. Not run again: `make slow`, as the fixes change nothing that it runs, `make formal` and `make timing`, as they change no VHDL, and the rest of `make -C emulator window-test`.

What is left is the release's: `release.py check`, the sentence of the notes on the timing, and the date of the section at the tag.

## 1. The release

### 1.1 The trial build of the board, which #259 puts before the tag, is not done

#259, "The board": "No release here waits for the board (CONTRIBUTING.md), but the count of rows is hard to change after a release. So a trial build of the board with the new memory comes before the tag of V4.1. If it does not meet 100 MHz, the fallback is chosen then." The mode costs the board 8192 words of new memory, and its last R3 build met 100 MHz by 0.012 ns.

The board's issue, MJoergen/NiceMonMEGA65#255, has the build as its stage 1: the R3 and the R6, each with the mode and without it, with a result that "goes to nice_cpu#259". It says "Nothing has been built." No result is recorded: #259 has no comment, the one comment of the board's issue is of 2026-12-26, and the board repository has no branch but `main`, whose head is its `V4.0.2` of 2026-12-29.

The tag makes 512 rows and 16 colors a released mode. Both fallbacks of #259, 640×512 pixels with 4 colors and 640×256 with 16, would then change it.

**Fix:** the trial build first, as the issue decided. Or the tag without it, with a sentence in the notes that no board has built the mode, and that the issue's condition was dropped.

**Resolved.** The trial build is done, on 2026-12-30, and no fallback is needed: the mode stays at 640×512 pixels with 16 colors. The board built the R3 and the R6, each with the mode and without it, from its branch `issue-255-hires` at 0e0ef19, and a comment on #259 has the result. All four builds meet 100 MHz. With the mode the R6 has 0.085 ns of setup slack and the R3 0.074 ns, and without it they have 0.048 ns and 0.130 ns. The differences go both ways, so they look like placement, and the worst path with the mode goes from the ROM to the core's WRITE stage, not through the mode's logic. The mode takes 8 block RAMs: 318.5 of 365, where 310.5. The builds have the core of `V4.0`, and `hdl/` at the head differs from it in `hdl/README.md` alone. The mode runs on an R6 too, as a comment on MJoergen/NiceMonMEGA65#255 has it: the mode word keeps 3, 9 pictures have the hashes that a PC gets, the screen's 40960 words are right after each of 3 runs, and 600 frames at 60 a second miss none. Not tried on a board: the sprites in this mode, and the R3, which is built and not run. This review ran none of it. It changes no file here but this one and decisions.md, which gets the two fallbacks (§3.2).

### 1.2 The README's CI badge says "failing" since `V4.0`

README.md line 3 shows the badge of `ci.yml`, which is that of the default branch. The last run on `main`, 50019972031 of 2026-12-17 on 452024b, the commit of `V4.0`, failed in its job `formal`: the download of the OSS CAD Suite, `.github/workflows/ci.yml` line 242, ended with `curl: (56) Recv failure: Connection reset by peer`. The runs of `dev-V4.0` and of the tag passed on the same commit, so the release was right to go on. The badge read "failing" on 2026-12-30, 13 days later.

**Fix:** run the failed job again, `gh run rerun 50019972031 --failed`, which GitHub allows for 30 days, or let the release's push of `main` replace the run. And give the two downloads of `ci.yml`, lines 225 and 242, `--retry 3 --retry-all-errors`, so that a reset costs no run.

**Resolved.** The two downloads of `ci.yml` have `--retry 3 --retry-all-errors`. A server that resets the first connection in the middle of the body gives the same `curl: (56)` and exit 56 without them, and with `--retry 3` alone, and with both the file comes whole at the second try, with its digest right. The run on `main` was run again on 2026-12-30, and passes, so the badge says "passing".

### 1.3 The steps of RELEASE.md that are open

- **The version** (step 2.9): `emulator/build.zig.zon` says `4.0.0`, emulator/README.md names the files of `V4.0` in lines 14, 18, 19, 28, and 29, and the notes have no line "The version is 4.1.0."
- **The table of board tags** (steps 2.2 and 2.8): the row of `V4.0` says "none yet". NiceMonMEGA65 has `V4.0` of 2026-12-17, `V4.0.1` of 2026-12-19, and `V4.0.2` of 2026-12-29, each with its submodule at 452024b, the commit of `V4.0` here. `release.py preflight` warns of the three.
- **The notes** (step 2.8) lack the sentence on the timing, which those of `V4.0` have for the FPU's slack, and which `release.py check` gives. No VHDL changed: the diff of `hdl/` is one word of hdl/README.md. The date of the section, 2026-12-28, is to be that of the tag.
- **`release.py check`** has not run on this branch: there is no stamp. CI is green on 2c09a53, and the commit to tag is a later one.

The milestone `V4.1` has no open issue (step 1.2): #259 is closed, and #258 closed as not planned.

**Resolved.** `emulator/build.zig.zon` and the files that emulator/README.md names are of `V4.1`, the notes say "The version is 4.1.0.", and the row of `V4.0` in the table of board tags has the board's three, after which `release.py preflight` warns of none. The sentence on the timing, the date of the section, and `release.py check` are the release's, as step 2 of RELEASE.md has them.

## 2. The tests

| Mutants | Count | Caught by `make test` | Not caught |
|---|---|---|---|
| The emulator: the mode word, `drawPacked`, `hiresColor`, `drawMode`, `printHires`, `printPixels` | 22 | 20 | 2: the rows after those of `-2004` in the frame (§2.2), and a read of those rows in `printHires`, which prints none of them |
| The runtime: `_nice_hires_copy`, `_nice_palette_hires`, the two tables of colors, `nice.c`, `nice.h` | 15 | 12 | 3 (§2.1) |

The unit tests of `frame.zig` alone catch the mutants of what a draw skips: a palette compared in 15 or in 256 colors, and a change between the bitmap mode and this one with the same words. The unit tests and `snap.py` catch the order of the pixels in a word and the foreground, and the unit tests, the probe `hires`, and `errors.py` the order for `--color`. `colors.py` catches a wrong color in either table, and a wrong value of a name in `nice.h`.

### 2.1 No test sees whether `nice_palette_hires` writes color 0

Color 0 of the 16 is black, and every test calls the routine with a palette whose word 0 is 0: `runtime/test/hires.nasm` at the start of a run, and `libc/test/nice.c`, `nicezig.zig`, and `nicers.rs` after `nice_palette_default`, whose color 0 is black too. So a routine that leaves word 0 alone passes.

- **In assembly**: with `?!Z` before the `MOVE` of the loop in `lib.nasm`, which skips the store of word 0, `make -C runtime test` passes, with its 115 lines of `PASS`.
- **In C**: with the loop of `nice.c` from `v = 1`, the test `nice` passes.
- **The first word after the 16**, in C alone: with the loop to `v < 17`, which writes word 16, the test `nice` passes. It checks that color `0x6D` stays. `hires.nasm` does check word 16.

A program that calls the routine after it showed the bitmap mode with another color 0 needs the write.

**Fix:** `hires.nasm` writes a word that is not 0 to `0xFFFD2000` before the call, and `nice.c` to `NICE_PALETTE`, and checks 0 after it, and that word 16 stays.

**Resolved.** `hires.nasm` writes `0x00ABCDEF` to `0xFFFD2000` before the call, and its dump shows 0 there after it, in 46150 steps, one more. `libc/test/nice.c` writes words 0 and 16 of the palette before the call, and checks that word 0 is 0 and that word 16 stays. The three mutants fail now: the skipped store of word 0 in `lib.nasm` fails `hires`, and the loop of `nice.c` from 1 and its loop to 17 fail `nice`. The Zig and the Rust module call the routine of `lib.nasm`, so `hires.nasm` is their test of it.

### 2.2 The rows after those of `-2004` in the frame are checked by the window's test alone

With `px[0..]` in `drawMode`, which reads all 512 rows of the mode also with `-2004`, every test of `make test` passes. The unit test of `window.zig`, "the window is as high as its rows, and shows no word after them", fails on it: 157 of 160 pass, where 158 pass without the mutant, and 2 are skipped. So `make window-test` is the gate, which CI runs and `make test` does not. This is not new: the same mutant of the bitmap mode and of the chunky mode passes `make test` too. The PNG of `--snap -2004` ends at the last row, so `snap.py` cannot see it.

**Fix**, optional: a unit test in `frame.zig`, which every build runs, that draws each mode of a `Cpu` with `size_2004` and checks that the frame after its rows is black.

**Resolved.** `frame.zig` has the test "each mode shows the rows of its size, and no word after them": the text and the three modes of pixels, white in every word of the full screen, drawn with the size of `-2004` and with the full one, where the frame is white in the lines of the size and black after them. With `px[0..]` in `drawMode` it fails for the chunky, the bitmap, and the high-resolution mode, each alone, and so it does for the text with all 32 rows read, and for a row too few. The window's test stays, for the window's own height.

## 3. The documents

### 3.1 `--no-screen-mode` shows the new mode, and its row names two

emulator/README.md line 136: "The window shows the chunky mode while the word is 1, and the bitmap mode while it is 2, the sprites with bit 8 set, and the attributes of the text with bit 9 set." With the option, a program that writes 3 reads 3, and `--color` prints `Screen: 640x512 pixels` and its pixels, where the emulator of `V4.0` prints the text.

**Fix:** "and the high-resolution mode while it is 3".

**Resolved.** The row names the three modes, "the chunky mode while the word is 1, the bitmap mode while it is 2, and the high-resolution mode while it is 3", and DEVICES.md §1.13 beside the other sections. `errors.py` runs its program of the mode with `--no-screen-mode` too, and checks the same size and pixels.

### 3.2 decisions.md has nothing of what #259 left out

#259, "Considered and left out", has four points: the leftmost pixel in bits 31..28, no mode with `-2004`, 640×400 pixels with black bars, and two modes in one frame, split at a row. It also names two fallbacks, 640×512 with 4 colors and 640×256 with 16. decisions.md has such an entry for the screen's issues before it, "Other bits and kinds of sprites" (#232), "Other ways to the attributes of the text" (#245), and "Other forms of a sprite of 8 bits a pixel" (#248), and none for #259. The split at a row "can be an issue of its own", and no issue has it.

**Fix:** an entry "Other forms of the high-resolution mode" (#259) with the first three points and the two fallbacks. For the split, an issue with the label `idea`, or a fourth point.

**Resolved.** decisions.md has the entry "Other forms of the high-resolution mode" (#259), with the first three points, and with the two fallbacks as its fourth. #259 chooses between them if the board's trial build misses 100 MHz, so they came into the entry in a commit of their own, once the build met it (§1.1). The split at a row is not in it, as #259 does not decide against it. It is an idea, #261.

### 3.3 The notes leave out #258

The section of `V4.1` names #259 alone. The milestone holds #258 too, closed as not planned, with its entry in decisions.md (49be00c). The notes of `V3.5` say such a thing: "decisions.md has what #248 decided against, and why #247, collision detection of the sprites, and #253, `make test` without git, are not done."

**Fix:** a line under "Specification and documents": decisions.md has why a stand-in monitor with the file entries of NiceMonMEGA65 (#258) is not planned.

**Resolved.** The notes of `V4.1` have the line, under "Specification and documents": "decisions.md has what #259 decided against, and why #258, a stand-in monitor with the file entries of NiceMonMEGA65, is not done." It names the entry of §3.2 too.

### 3.4 Older and small

- **`-2004` has "100 rows of pixels"**: emulator/README.md line 116, and the usage text, `main.zig` lines 62 and 63. They are the rows of the chunky mode, from `V2.5`. The bitmap mode has had 200 since `V3.2`, and the new mode has 400. Say "and the rows of pixels that cover them", as the README's lines 219 and 220 do with the three counts.
- **doc/HISTORY.md line 1031** is 96 columns wide, in a paragraph wrapped at 72.

**Resolved.** The row of `-2004` in emulator/README.md and the usage text say "with 25 rows, and the 100, 200, or 400 rows of pixels that cover them", and the paragraph of doc/HISTORY.md is wrapped.

## 4. What is correct

- **The addresses and the counts**, worked out again: 40960 words to `0xFFFF9FFF`, 24320 words of stack from `0xFFFFA000` to `0xFFFFFEFF`, 20480 more from `0xFFFF5000` in the other modes, 32000 words to `0x80FF` and 256000 pixels with `-2004`, 327680 pixels, and some 1.7 ms for the copy at 4.1 cycles a word.
- **The mode word**: 3, `0x103`, `0x203`, and `0x303` are kept, and 4 writes 0, in a run and over the debug link. Every test that used 3 as a value with no mode uses 4 now.
- **The frame**: the pixels of `snap.py`'s own drawing, with the sprites in front and behind, with `-2004`, and with bit 9. A change of a color from 16 on draws no pixel of the picture. By reading, it still draws a sprite of 8 bits a pixel again, as the sprites carry the whole palette.
- **`--color`** of a whole picture: 256 lines, the longest 641 columns, as emulator/README.md says.
- **The steps**: 46084 for `_nice_hires_copy`, 50 for `_nice_palette_hires`, and the 46149 of `runtime/test/hires.expected` by the count in its header.
- **The 16 colors**: the tables of `lib.nasm` and `nice.c` are the 15 of `colors.nasm` in their order, which is that of `nice.h`, `nice.zig`, and `nice.rs` too, and orange.
- **Drawing in place** (§1.13): a C program with the formula as written draws 16 bars in the colors of `nice_palette_hires`, a diagonal, and the corners, and the PNG shows them. A frame at each count: a C program with `nice_frame_wait` and `nice_hires_copy` writes three frames, which `--frames` shows in turn. A frame as a static array needs more than the default memory, with `nicebuild.py --memory`, and the linker's message says so: "initial memory too small, 168064 bytes needed".
- **DEVICES.md §8** on the board: its `scr_regs.vhd` keeps only the modes that it has, so a write of 3 reads 0, and its screen has 32768 words. Of the 48 board issues that the documents cite, MJoergen/NiceMonMEGA65#255 alone is open, as §8 says with its "yet".
- **The sizes and the steps** of `make words` and `make mathsteps` are those of `V4.0`, and `release.py figures` passes after `make slow`.
- **The checked-in `.wasm` files** are current: `make wasmcheck` passes on its 60 files.
- **The 2004 example `.bin` files** are unchanged.

Not run here: `make formal` and `make timing`, as no VHDL changed; `make programs` on a core, and `make window-test` but for its unit tests, for which CI's run stands; and `make -C emulator dist` and `make ymfmcheck`. Not checked: the board's side of the mode, which is §1.1.
