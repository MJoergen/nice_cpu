#!/usr/bin/env python3
"""Tests of the parts of release.py that need no tools or network, but
for make -n on hdl/Makefile."""

import subprocess
import sys
import tempfile
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import release  # noqa: E402

CYCLES = """\
bench.bin: 1697422 instructions, 2438761 cycles (estimate), CPI 1.437
  cycles above 1/instruction: 741664
  phase         instr    cycles    CPI   main extra cycles per instruction
  rng64         52768     83026  1.573   mpu 0.34
  total       1652811   2356816  1.426
hand.bin: 493964 instructions, 1260293 cycles (estimate), CPI 2.551
  total        491309   1252534  2.549
simple.bin: 733185 instructions, 1504993 cycles (estimate), CPI 2.053
  total        720284   1480786  2.056
"""

NOTES = """\
# Release notes

## RC06 (2026-11-01)

Six.

## RC05 (2026-10-26)

Five.

- A list.

## RC0 (2026-01-01)

Zero.
"""


def check(cond: bool, what: str) -> None:
    if not cond:
        raise SystemExit(f"FAIL: {what}")


def test_core_total() -> None:
    out = ("phase      instructions       cycles  result\n"
           "norm             11679        40812  7703cd00  ok\n"
           "total           180304       617442\n")
    check(release.core_total(out) == "617442", "the cycles of the total row")
    check(release.core_total(out.replace("total", "sum")) is None, "no total row")
    check(release.core_total("total 1 2 1.0\n") is None, "a row of make cycles is not a core's")


def test_figure_lines() -> None:
    f = release.figure_lines(CYCLES)
    check(sorted(f) == ["bench.bin", "hand.bin", "simple.bin"], "one entry per program")
    check(f["bench.bin"][0] == "bench.bin: 1697422 instructions, 2438761 cycles (estimate), CPI 1.437", "bench summary")
    check(f["bench.bin"][1] == "total 1652811 2356816 1.426", "bench total, spaces normalized")
    check(f["hand.bin"][1] == "total 491309 1252534 2.549", "hand total")
    check(f["simple.bin"][1] == "total 720284 1480786 2.056", "simple total")
    check(release.figure_lines("  rng64 1 2 1.0\nphase total 1 2\n") == {}, "phase rows are not totals")
    check("bench.bin" not in release.figure_lines(CYCLES.replace("bench.bin: ", "other: ")), "no bench summary")


def test_bench_totals() -> None:
    check(release.bench_totals(CYCLES) == ["2356816"], "the first total is the benchmark's")
    check(release.bench_totals("nothing") == [], "no total")


def test_next_tag() -> None:
    def tags(names: str) -> mock.Mock:
        return mock.Mock(return_value=names)

    with mock.patch.object(release, "git", tags("RC01\nRC02\nRW01\nRC10\nRC9\nv1")):
        check(release.release_tags() == ["RC01", "RC02", "RC9", "RC10"], "RCnn tags in numeric order")
        check(release.next_tag() == "V1.0", "V1.0 after the RCnn tags")
    with mock.patch.object(release, "git", tags("V1.10\nRC06\nV2.0\nV1.9\nV1\nV1.0.1\nv2.1")):
        check(release.release_tags() == ["RC06", "V1.9", "V1.10", "V2.0"], "versions after RCnn, in numeric order")
        check(release.next_tag() == "V2.1", "the next minor version")
    with mock.patch.object(release, "git", tags("RW01")):
        check(release.next_tag() == "V1.0", "first tag")


def test_waiting_issues() -> None:
    text = ("It does not have it yet (MJoergen/NiceMonMEGA65#104). It shows 25 rows until\n"
            "MJoergen/NiceMonMEGA65#157, and has the mode (MJoergen/NiceMonMEGA65#144).\n"
            "Not yet (#12). Until then. See a/b#3. Until a-b/c.d#7 it waits, and\n"
            "it does not wire it yet (MJoergen/NiceMonMEGA65#104).")
    board = "MJoergen/NiceMonMEGA65"
    check(release.waiting_issues(text) == [(board, 104), (board, 157), ("a-b/c.d", 7)],
          "yet and until before an issue of another repository, each once")
    check(release.waiting_issues("It has the FPU (MJoergen/NiceMonMEGA65#136).") == [],
          "an issue cited for what a board has")
    check(release.waiting_issues("Until then, see a/b#3.") == [("a/b", 3)],
          "an issue later in the sentence of an until")
    # A clause between the "yet" and the issue, as in the sentence of #208
    check(release.waiting_issues("Its ROM does not have the blocks at `0x80`–`0x99` yet, so\n"
                                 "`0xFFFE3000` reads 0 there (MJoergen/NiceMonMEGA65#171).") == [(board, 171)],
          "a short clause between the yet and the issue")
    check(release.waiting_issues("It shows 25 rows until its `V2.5` is out (a/b#5).") == [("a/b", 5)],
          "a version with a period is no end of the sentence")
    check(release.waiting_issues("It is not there yet. It has the FPU (MJoergen/NiceMonMEGA65#136).") == [],
          "the issue of the next sentence")
    # The sentences of the eighteenth review, which a limit of 80 characters missed
    check(release.waiting_issues("It does not have the mode yet, nor the palette and the frame counter (§1.11): "
                                 "on its releases so far, `0xFFFFFF10` is RAM, and `0xFFFD2000`–`0xFFFD20FF` "
                                 "reach the RAM, which repeats through the address space (a/b#189).") == [("a/b", 189)],
          "an issue at any distance in the sentence of a yet")
    check(release.waiting_issues("On its releases so\nfar, a write with bit 8 writes 0 (a/b#190).") == [("a/b", 190)],
          "so far, on two lines")
    check(release.waiting_issues("It has the mode (a/b#144), and no sprites yet.") == [],
          "an issue before the yet")
    check(release.waiting_issues("Not yet\n\nIt has the FPU (a/b#136).") == [],
          "a blank line ends a sentence")
    check(release.waiting_issues("It runs until F12 ([§1.5](../doc/DEVICES.md#15-keyboard)), or see "
                                 "x/doc/DEVICES.md#15 and a/b#15-c.") == [],
          "the path of a link is no issue")
    check(release.waiting_issues("yet (OWNER/NAME#N), until OWNER/NAME#N") == [],
          "an example with no number")


def test_missing_board_tags() -> None:
    notes = ("# Release notes\n\nIts tags that pin each are:\n\n"
             "| nice_cpu | NiceMonMEGA65 |\n|---|---|\n"
             "| `V2.0` | none yet |\n| `V1.9` | `V1.9`, `V1.9.1` |\n| `V1.8` | none |\n| `RC06` | `RC06` |\n\n"
             "## V2.0\n\n| `V1.9` | `V1.9.2` |\n")
    tags = ["archive/old", "V1.9.2", "V1.9.1", "V1.9", "V1.8", "RC06", "RC05", "v1", "V2"]
    check(release.missing_board_tags(notes, tags) == ["V1.9.2", "V1.8", "RC05"],
          f"the board's tags that the table lacks: {release.missing_board_tags(notes, tags)}")
    check(release.missing_board_tags(notes, []) == [], "no tags, as when gh cannot read them")


def test_stale_waits() -> None:
    texts = {"a.md": "not yet (o/r#1), until o/r#2", "b.md": "until\no/r#2, yet (o/r#3)"}
    with mock.patch.object(release, "run", side_effect=["open", "closed", ""]) as gh:
        lines = release.stale_waits(texts)
    check(lines == ["a.md, b.md: waits for o/r#2, which is closed",
                    "b.md: waits for o/r#3, which gh cannot read"], f"the stale waits: {lines}")
    check(gh.call_count == 3, "gh reads each issue once")
    check(gh.call_args_list[1].args[0] == ["gh", "api", "repos/o/r/issues/2", "--jq", ".state"],
          "the call of gh")
    with mock.patch.object(release, "run", side_effect=["open"]):
        check(release.stale_waits({"a.md": "until o/r#1"}) == [], "an open issue is no line")
    names = "README.md\0RELEASE_NOTES.md\0doc/HISTORY.md\0doc/review/decisions.md\0release/README.md"
    with mock.patch.object(release, "git", return_value=names):
        check(list(release.documents()) == ["README.md", "release/README.md"],
              "the documents that say what is true now")


def test_ci_status() -> None:
    import json

    expected = release.ci_jobs()
    check("programs" in expected and "formal" in expected, "the jobs are read from ci.yml")

    def jobs(**kw: tuple[str, str]) -> str:
        names = {n: ("completed", "success") for n in expected if n != "programs"}
        names["programs (pipeline)"] = ("completed", "success")
        names["programs (multicycle)"] = ("completed", "success")
        names.update(kw)
        return json.dumps({"jobs": [{"name": n, "status": s, "conclusion": c} for n, (s, c) in names.items()]})

    def state(run_list: str, *views: str) -> str:
        with mock.patch.object(release, "run", side_effect=[run_list, *views]):
            return release.ci_status("abc")[0]

    def runs(*events: str) -> str:
        return json.dumps([{"databaseId": i, "event": e} for i, e in enumerate(events, 1)])

    one = runs("push")
    check(state("[]") == "missing", "no run")
    check(state(one, jobs()) == "passed", "all jobs passed")
    check(state(one, jobs(formal=("completed", "failure"))) == "failed", "a job failed")
    check(state(one, jobs(formal=("completed", "skipped"))) == "failed", "a skipped job is not a success")
    check(state(one, jobs(hdl=("in_progress", ""))) == "pending", "a job is running")
    check(state(one, jobs(**{"programs (multicycle)": ("queued", "")})) == "pending", "a programs job is running")
    check(state(one, jobs(hdl=("in_progress", ""), formal=("completed", "failure"))) == "failed", "a failure counts at once")
    check(state(runs("pull_request")) == "missing", "only push runs count")
    check(state(runs("push", "push"), jobs(hdl=("completed", "cancelled")), jobs()) == "passed", "a rerun passes")
    check(state(runs("push", "push"), jobs(hdl=("completed", "cancelled")), jobs(hdl=("queued", ""))) == "pending", "a rerun waits")
    with mock.patch.object(release, "run", side_effect=[one, '{"jobs": []}']):
        check(release.ci_status("abc")[0] == "failed", "jobs missing from the run")
    only = json.dumps({"jobs": [{"name": "programs (pipeline)", "status": "completed", "conclusion": "success"}]})
    with mock.patch.object(release, "run", side_effect=[one, only]):
        check(release.ci_status("abc")[0] == "failed", "most jobs missing")


def test_notes_section() -> None:
    check(release.notes_section(NOTES, "RC05") == "RC05 (2026-10-26)\n\nFive.\n\n- A list.\n", "a middle section")
    check(release.notes_section(NOTES, "RC06") == "RC06 (2026-11-01)\n\nSix.\n", "the first section")
    check(release.notes_section(NOTES, "RC0") == "RC0 (2026-01-01)\n\nZero.\n", "the last section, not RC05")
    check(release.notes_section(NOTES, "RC07") is None, "no section")
    check(release.notes_section(NOTES, "RC5") is None, "RC5 is not RC05")


def test_version() -> None:
    zon = '.{\n    .name = .niceemu,\n    .version = "1.2.0",\n    .fingerprint = 0x1,\n}\n'
    check(release.zon_version(zon) == "1.2.0", "the version of a build.zig.zon")
    check(release.zon_version(".{ .name = .x }") is None, "no version")
    check(release.version_is_tags("1.2.0", "V1.2"), "1.2.0 is V1.2's")
    check(release.version_is_tags("1.10.0", "V1.10"), "1.10.0 is V1.10's")
    check(not release.version_is_tags("1.1.0", "V1.2"), "1.1.0 is not V1.2's")
    check(not release.version_is_tags("1.2.1", "V1.2"), "1.2.1 is not V1.2's")
    check(not release.version_is_tags(None, "V1.2"), "no version")
    check(not release.version_is_tags("0.0.6", "RC06"), "a release candidate has no version")
    check(release.zon_version(release.ZON_FILE.read_text()) is not None, "the real build.zig.zon has a version")
    readme = ("Each release from V1.2 on has niceemu. The files\nof V3.1 are:\n\n"
              "| `niceemu-V3.1-x86_64-linux.tar.gz` | Without the window. |\n"
              "| `niceemu-window-V3.2-x86_64-linux.tar.gz` | With it. |\n\n"
              "    $ tar xzf niceemu-V3.1-x86_64-linux.tar.gz\n")
    check(release.readme_tags(readme) == ["V3.1", "V3.2"], f"the tags of a README's files: {release.readme_tags(readme)}")
    check(release.readme_tags("niceemu from V1.2 on, and niceemu-window") == [], "no file is no tag")
    with mock.patch.object(release, "ZON_FILE") as zon_file, mock.patch.object(release, "EMU_README") as emu_readme:
        zon_file.read_text.return_value = '.version = "3.2.0",'
        emu_readme.read_text.return_value = readme
        for name, want in (("V3.1", "version 3.2.0, not that of V3.1"), ("V3.2", "the files of V3.1, not those of V3.2")):
            try:
                release.check_version(name)
                check(False, f"check_version({name}) passes")
            except release.Failure as e:
                check(want in str(e), f"check_version({name}): {e}")
        emu_readme.read_text.return_value = readme.replace("V3.1", "V3.2")
        release.check_version("V3.2")
    # The tree: the README names the files of the version that build.zig.zon has
    real = release.zon_version(release.ZON_FILE.read_text()) or ""
    tags = release.readme_tags(release.EMU_README.read_text())
    check(len(tags) == 1 and release.version_is_tags(real, tags[0]),
          f"emulator/README.md names the files of {tags}, and build.zig.zon has {real}")


def test_stamp_covers() -> None:
    def git(*args: str, check: bool = True) -> str:
        if args[0] == "merge-base":
            return args[1] if args[1] in ("aaa", "bbb") else "other"
        return changed

    with mock.patch.object(release, "git", git):
        changed = "RELEASE_NOTES.md"
        check(release.stamp_covers("aaa", "aaa"), "the same commit")
        check(release.stamp_covers("aaa", "bbb"), "only the notes changed")
        check(not release.stamp_covers("zzz", "bbb"), "not an ancestor")
        changed = "RELEASE_NOTES.md\nhdl/src/pipeline.vhd"
        check(not release.stamp_covers("aaa", "bbb"), "code changed")
        changed = "README.md"
        check(not release.stamp_covers("aaa", "bbb"), "another document changed")


def test_timing_budget() -> None:
    """A miss, an error, and a met budget are recorded, and none raises."""
    with tempfile.TemporaryDirectory() as t:
        root = Path(t)
        with mock.patch.object(release, "ROOT", root):
            out = release.timing_dir("mega65")
        out.mkdir(parents=True)
        (root / "release" / "build").mkdir(parents=True)
        code = 0
        written = ""

        def run(*args: object, **kwargs: object) -> subprocess.CompletedProcess[str]:
            if written:
                (out / "budget.json").write_text(written)
            return subprocess.CompletedProcess([], code)

        with mock.patch.object(release, "ROOT", root), mock.patch.object(release, "BUILD", root / "release" / "build"), \
                mock.patch.object(subprocess, "run", run):
            check(release.timing_budget()["status"] == "error", "no budget.json is an error")
            written = '{"status": "missed", "board": "mega65"}'
            check(release.timing_budget()["status"] == "missed", "a miss is recorded")
            written = '{"status": "met", "board": "mega65"}'
            check(release.timing_budget()["status"] == "met", "a met budget")
            code = 1
            check(release.timing_budget()["status"] == "error", "a failed make is an error, not a raise")
            (out / "budget.json").write_text('{"status": "met"}')
            written = ""
            check(release.timing_budget()["status"] == "error", "a stale budget.json is not read")
            code = 0
            written = '{"status": "met"}'
            fpu = release.timing_dir("mega65", "fpu")
            fpu.mkdir(parents=True)
            opm = release.timing_dir("mega65", "opm")
            opm.mkdir(parents=True)
            pcm = release.timing_dir("mega65", "pcm")
            pcm.mkdir(parents=True)
            r = release.timing_budgets()
            check(r["status"] == "error", "the FPU without a budget.json makes the whole an error")
            units = r["units"]
            check(isinstance(units, dict) and units["pipeline"]["status"] == "met"
                  and units["fpu"]["status"] == "error", "each unit is recorded")
            out = fpu
            r = release.timing_budgets()
            check(r["status"] == "error", "the core without a budget.json is an error")
            written = ""

            def run_all(*args: object, **kwargs: object) -> subprocess.CompletedProcess[str]:
                for d, text in ((release.timing_dir("mega65"), '{"status": "met"}'), (fpu, written),
                                (opm, '{"status": "met"}'), (pcm, '{"status": "met"}')):
                    d.joinpath("budget.json").write_text(text)
                return subprocess.CompletedProcess([], 0)

            with mock.patch.object(subprocess, "run", run_all):
                written = '{"status": "missed"}'
                check(release.timing_budgets()["status"] == "missed", "a miss of the FPU is a miss")
                written = '{"status": "met"}'
                check(release.timing_budgets()["status"] == "met", "all met")


def test_timing_dir() -> None:
    """timing_dir is the directory that make -C hdl timing writes to, as
    make -n prints it from the Makefile's TIMING_DIR."""
    hdl = release.ROOT / "hdl"
    for unit in release.TIMING_UNITS:
        p = subprocess.run(["make", "-s", "-n", "-C", str(hdl), "timing", *release.timing_args("mega65", unit)],
                           capture_output=True, text=True, check=True)
        made = {hdl / w for line in p.stdout.splitlines() if line.startswith("mkdir -p ")
                for w in line.split()[2:]}
        check(made == {release.timing_dir("mega65", unit)}, f"make timing UNIT={unit} writes to {made}")


for t in (test_timing_dir, test_timing_budget, test_core_total, test_figure_lines, test_bench_totals, test_next_tag, test_waiting_issues, test_missing_board_tags, test_stale_waits, test_ci_status, test_notes_section, test_version, test_stamp_covers):
    t()
print("release tests passed")
