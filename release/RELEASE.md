# Release checklist

The steps to take before a release, in order. Each step is cheaper than the
ones after it, so a problem is found as early as possible. Do not go on to
the next step while one fails.

A release needs a clean working tree on `main`. The slow checks come last
because they take the longest.

This repository is FPGA-agnostic and has no bitstream, and it does not
depend on any board repository. It can be released at any time. NiceMonMEGA65
carries the core to the boards as a git submodule, and it is the example
design that shows the core meets 100 MHz on the MEGA65. That is an
achievement to keep, not a gate: step 7 happens after the tag, and a miss
only shows (the badges, and the release notes of the next tag).

## Version names

A release here is named `Vmajor.minor`: `V1.0`, `V1.1`, and so on, with a
new major version when a change asks for it. The release candidates
`RC01` to `RC06` came before `V1.0`.

A release here that meets timing on the MEGA65 gets a release of
NiceMonMEGA65 with the same name, which moves its `nice_cpu` submodule
to the tag. One that misses gets none, and NiceMonMEGA65 stays on the
last tag that met. A release of NiceMonMEGA65 that leaves the submodule
alone adds a third number:

| NiceMonMEGA65 | `nice_cpu` | What it is |
|---|---|---|
| `V1.0` | `V1.0` | the submodule moved to `V1.0` |
| `V1.0.1` | `V1.0` | a change in NiceMonMEGA65 only |
| `V1.0.2` | `V1.0` | another one |
| `V1.1` | `V1.1` | the submodule moved to `V1.1` |
| none | `Vx.y` | a `Vx.y` that missed timing on the MEGA65 |

So the first two numbers of a NiceMonMEGA65 tag always name the
`nice_cpu` tag it pins. NiceMonMEGA65 pins only tags of this repository,
never a commit between them. If it needs a fix from here, that is a
release here first.

The mechanical parts are scripted by [release.py](README.md),
which each step names. `make release-check` runs steps 2.4 to 5, and
leaves a stamp that `release.py tag` requires. The rest is by hand.

## 1. Prepare

Run `python3 release/release.py preflight`. It checks items 1 and 3 and the
tools. Item 2 is by hand.

1. `main` has the release: it is moved forward to the branch of the work,
   `dev-V<next>` ([CONTRIBUTING.md](../CONTRIBUTING.md)), with
   `git merge --ff-only`, and pushed. `git status` is clean, and the branch
   is `main`, up to date with `origin`.
2. No open [issue](https://github.com/MJoergen/nice_cpu/issues) blocks the release, or the release notes
   say why it is acceptable. The milestone of the release has no open
   issue left: close it, or move what remains to the next milestone.
3. The toolchain is the one in [README.md](../README.md): Zig 0.17.0, not the
   latest release or master. Check `zig version`.

## 2. Documentation

1. [doc/ISA.md](../doc/ISA.md) says what the code does. A behavior change
   starts there, and Appendix B lists every departure from the sources.
2. Each document says only what is true now. What used to be true is in
   [doc/HISTORY.md](../doc/HISTORY.md). A sentence that waits for an
   issue of another repository, as "not yet (MJoergen/NiceMonMEGA65#N)",
   "until MJoergen/NiceMonMEGA65#N", or "on its releases so far", is
   stale once that issue is closed, and `release.py preflight` warns of
   it: of the first issue after one of the three in the same sentence. So
   a sentence that cites an issue for what a board has does not say "yet",
   "until", or "so far" before it. It also warns of a
   tag of NiceMonMEGA65 that the table of board tags at the top of
   RELEASE_NOTES.md lacks. Neither is a gate, as a release never waits
   for a board.
3. Every README agrees with the options, formats, and error behavior of its
   tool.
4. The figures quoted in the documents (the cycle counts of the benchmark,
   the word counts, the timing) are those you measure in steps 3 to 5. The
   cycle counts are in `bench/README.md`, and the timing in
   `hdl/README.md` and [doc/MICROARCH.md](../doc/MICROARCH.md). No step
   below runs `make -C bench words` and `make -C bench mathsteps`, which
   need clang: run them after a change of the runtime, the C library, or
   the translator, as `runtime/README.md` quotes their sizes and steps.
5. The diagrams match their sources: after an edit of a `.tex` in `doc/`, run
   `make diagrams` and commit both the `.tex` and the `.png`.
6. The slides match: `make pdfcheck`. After an edit of
   `doc/intro/nice_intro.tex`, run `make -C doc/intro pdf` and commit both.
7. American spelling, plain short sentences, the Oxford comma.
8. [RELEASE_NOTES.md](../RELEASE_NOTES.md) has a section for the new tag,
   with the date, as CONTRIBUTING.md requires. `release.py notes` drafts its
   Zig version, benchmark cycles, interface changes, and commit subjects;
   the text is yours. It is the message of the tag. It may be committed
   after `release.py check`: `tag` accepts commits since the stamp that
   change only RELEASE_NOTES.md. A new debug link version
   says whether it is a new minor or a new major, and a change in a new
   minor follows the rules of DEBUG.md §9. Its row in the table of
   versions of DEBUG.md §9 names the new tag before `release.py check`,
   as a change to DEBUG.md after the stamp makes it stale. The table of
   board tags at the top of RELEASE_NOTES.md gets a row for the new tag,
   `none yet` until NiceMonMEGA65 follows (step 7).
9. The version in `emulator/build.zig.zon` is the new tag's: `1.2.0` for
   `V1.2`. It names the release the build is from, and the files of the
   release. The Download section of
   [emulator/README.md](../emulator/README.md#download), which each
   archive holds, names those files with the new tag too. `release.py
   tag` and the release workflow refuse a tag that either does not
   match, and `make -C release test` fails when the two differ. Set both
   before `release.py check`, as a change to them after the stamp makes
   the stamp stale.

## 3. Quick checks

These are what CI runs, so a green CI run on the release commit is the same
evidence, but run them locally too. Do not edit `hdl/src` while they run.

1. Everything quick, in parallel:

       make test

2. The type checks, and the VHDL style check (`pip install vsg`):

       make typecheck
       make lint

3. Or all four of test, typecheck, lint, and pdfcheck at once:

       make all

Every part must pass. A bug fix or new rule has its test (CONTRIBUTING.md,
"Rules"). The 2004 example `.bin` files must be unchanged.

CI also runs `make -C emulator window-test`, the window on a build with
SDL (emulator/README.md, Window), in a job of its own. It is not in `make
test`, as its build replaces the emulator that the other tests run, so
its gate is the green CI run of §6.

`release.py check` runs steps 3 to 5 in one go, and step 2.4 and the
diagram check of step 2, and writes the stamp. The slides are checked by
`make all`. The sections below say what it runs.

## 4. Formal checks

Run these alone, not next to other work, as some proofs take minutes;
`release.py check` runs only `make timing` beside them, four Vivado
runs, one after the other, of some ten minutes in all: the core, the
FPU, the sound, and the sample player. CI
pins an OSS CAD Suite (hdl/README.md, The formal checks), which may differ
from a local install, so a proof that passes on one and fails on the
other is worth a look.

    make formal

## 5. Slow checks

These need nvc ([hdl/README.md](../hdl/README.md), Running the tests).
They run on both cores at once, in parallel:

    make slow                 # CORES="pipeline multicycle", the default
    make slow CORES=pipeline  # one core

That is, for each core, `bench make core` (the benchmark's two programs,
each a run of its own), `bench make core-dhry` (Dhrystone), `bench make
core-coremark` (one iteration of CoreMark), `bench make core
CORE_PROGRAMS="float float_inline"` (the float benchmark, with the FPU's
accesses called and inline, one run for both), and once beside them
`emulator make fpu-long` (the FPU's vectors with a million random
accesses) and `runtime/libc make fuzz` (the random tests of `printf`,
`strtod`, and `math.h`, which need clang). Each benchmark run, Dhrystone, CoreMark, the float run,
`fpu-long`, and the fuzz takes one CPU. `release.py figures` then checks that `bench/README.md`
quotes the cycles of `float` and `float_inline` on the pipelined core.
In nvc they take 4 minutes on 20 CPUs, builds included (2026-11-25).
`SIM=ghdl` runs them in GHDL instead, which takes 57 minutes there,
bound by the benchmark on the multi-cycle core.
Every line must say `PASS`, and both cores must agree with
`niceemu`.

`hdl make programs`, the runtime and translator programs on the core, is
not part of `make slow`: CI runs it on both cores, in nvc,
and step 6 needs those jobs to pass.

Then refresh the estimate against the core:

    make -C bench compare     # after make core

If a figure in the documents changed, go back to step 2.4.

### Timing

`release.py check` also runs `make -C hdl timing` (`BOARD=mega65`, about 10
minutes for the four), for the core, with `UNIT=fpu` for the FPU, with `UNIT=opm`
for the sound, and with `UNIT=pcm` for its sample player, and compares the
slacks with the budget in
[hdl/test/timing_budget.py](../hdl/test/timing_budget.py): the core alone must
meet the 10 ns clock, and the paths from the core's inputs and to its
outputs must leave the system around it 1.5 and 2.2 ns. The FPU, the
sound, and the sample player must keep 1.0 ns on their own paths, and
the core's 1.5 and 2.2 ns at their ports.
The stamp has the result of each, and the worst of them. This is **not a
gate**. A miss prints a warning and goes into the stamp, and `tag` shows
it. If it missed, say so in the release notes, with the cause, or the
commit to blame. The out-of-context figures are a proxy: the memory and
the devices of a real system take some of the time left, so the budget
for the ports is a margin, not a promise. The two figures keep about 0.2
ns of the slack that NiceMonMEGA65 measured inside its system at `V1.0`.
One run varies with placement by more than that margin, and a miss by
less than one run varies says so: then `make -C hdl timing-spread`, the
median of seven runs, with `UNIT=fpu` for the FPU, tells noise from a real loss
([hdl/README.md](../hdl/README.md#timing)).
Skip the run with `--skip-timing`.

A change to `hdl/src` that touches the paths of the groups in
`timing_groups.rpt` needs a `make timing` before and after it, with both
figures in the commit message, so that a feature does not quietly take the
100 MHz. For a small change, compare the medians of
`make timing-spread` instead, since one run varies by more.

## 6. CI

Push the release candidate and wait for every job of
[ci.yml](../.github/workflows/ci.yml) to pass on that exact commit. That
includes the `programs` jobs, one for each core.
Cut no tag before they are done.
`python3 release/release.py ci --wait` does it. If `origin` is not on
GitHub, add `--repo OWNER/NAME`.

## 7. NiceMonMEGA65 (after the tag, not a gate)

NiceMonMEGA65 is the example design and the real-world test of the core: a
board can differ from the simulation in timing, which no test here shows.
It depends on this repository, never the other way. Do this after the tag,
from a clone with the submodule, or later, at your pace.

1. In NiceMonMEGA65, point the `nice_cpu` submodule at the tag:

       git -C nice_cpu fetch
       git -C nice_cpu checkout <tag>
       git submodule status

2. Follow the "After a submodule bump" steps of its
   [CLAUDE.md](https://github.com/MJoergen/NiceMonMEGA65/blob/main/CLAUDE.md),
   and its own release checklist, and, if it meets timing, tag it with the
   same name as the tag here (Version names). Anything that changed in
   the address map, a device, or the ports of the core (see "Interface
   changes" below) must be matched in `src/` there.
3. Its bump script writes the result for the tag (the timing in the system,
   the date, and the tag) to the file that the badge in
   [README.md](../README.md) reads. Until then the badge still shows the
   tag before. If the timing was missed, the badge shows it, and the cause
   is an [issue](https://github.com/MJoergen/nice_cpu/issues) here.
4. Compare its timing with `make -C hdl timing` here (`BOARD=mega65`,
   `FLOW=default` or `timing`). A large difference means the budget in
   `timing_budget.py`, the figures in
   [doc/MICROARCH.md](../doc/MICROARCH.md), or the open
   [issues](https://github.com/MJoergen/nice_cpu/issues) are out of date.

If NiceMonMEGA65 needs a change to follow an interface change, it is a
commit there. A release here never waits for it.

### Interface changes

Tell NiceMonMEGA65 about anything that changes what an integrator sees, and
record it in the release notes:

- the ports of either core, or of `wb_dmux` and the devices;
- the I/O address map of [doc/DEVICES.md](../doc/DEVICES.md);
- `regs_o`, `retire_o`, `stats_o`, or the reset behavior;
- the clock assumptions of the performance counters;
- the version and the rules of the debug link (DEBUG.md §9), and the
  ports of `hdl/src/debug_link.vhd`.

## 8. Release

1. Update the figures in the documents (step 2.4), and commit them. If this
   changes any VHDL or code, go back to step 3.
2. `git status` is clean, and CI is green on the commit to tag.
3. Run `release.py tag`. It refuses without a stamp for this commit that
   covers both cores, formal, and the slow checks, without a section for the
   tag in [RELEASE_NOTES.md](../RELEASE_NOTES.md), and without green CI. It
   shows the section, asks before it makes an annotated tag with the section
   as its message, and asks again before it pushes. NiceMonMEGA65 pins the
   submodule to this tag (its `git submodule status` shows `(V1.0)`, for
   example), and its own tag has the same name (Version names). `tag`
   takes the next minor version unless given a name, and refuses a name
   that is not `Vmajor.minor` or does not come after the last tag. The section says what
   changed since the last release, in particular the Zig version, the effect
   on the benchmark cycles, and any interface change from the list above.
   By hand:

       git tag -a --cleanup=whitespace V1.0 -m "<the section>"
       git push origin V1.0

4. The push of the tag starts
   [release.yml](../.github/workflows/release.yml). It builds niceemu for
   x86_64 Linux, with and without the window, with `make -C emulator
   dist`, runs the emulator's tests on each, and creates the GitHub
   release, with the section of the tag as its text and three files:
   the two archives and `SHA256SUMS`
   ([emulator/README.md](../emulator/README.md#download)). Wait for it,
   and check that the release has the three files:

       gh run watch $(gh run list --workflow release.yml --limit 1 --json databaseId -q '.[0].databaseId')
       gh release view <tag>

   If it failed on a passing cause, such as the network, rerun it with
   `gh run rerun`. Otherwise run `make -C emulator dist` on a checkout of
   the tag, with the fix it needs, and create the release by hand with
   `gh release create`, as release.yml does. A tag is never moved.
5. Then step 7, whenever you like. Reference this tag in the tag message
   of NiceMonMEGA65, and put its tag in the row of the table at the top of
   RELEASE_NOTES.md.
