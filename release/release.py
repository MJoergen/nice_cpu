#!/usr/bin/env python3
"""The scripted parts of the release procedure of RELEASE.md.

    release.py preflight        step 1: tree, branch, toolchain, tools, and
                                a warning of a document that waits for a
                                closed issue of another repository, and of
                                a tag of the board that the table of
                                RELEASE_NOTES.md lacks
    release.py check            steps 2.4 and 3 to 5: run the gates, write the stamp
                                (the timing budget is shown, not a gate)
    release.py figures          step 2.4: the benchmark figures in bench/README.md
    release.py ci [--wait]      step 6: every CI job passed on HEAD
    release.py notes            a draft of the section of RELEASE_NOTES.md
    release.py tag [NAME]       step 8: tag HEAD, if the stamp and CI allow it
    release.py section NAME     the section of RELEASE_NOTES.md of a tag, for
                                the GitHub release (.github/workflows/release.yml)

Python 3 standard library only. The commands stop at the first failure and
exit with status 1.
"""

import argparse
import concurrent.futures
import datetime
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Optional

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "release" / "build"
STAMP = BUILD / "stamp.json"

ZIG_VERSION = "0.17.0"
TAG_PATTERN = re.compile(r"^V(\d+)\.(\d+)$")
# The release candidates RC01 to RC06 came before V1.0.
OLD_TAG_PATTERN = re.compile(r"^RC(\d+)$")

CI_YML = ROOT / ".github" / "workflows" / "ci.yml"
NOTES_FILE = ROOT / "RELEASE_NOTES.md"
ZON_FILE = ROOT / "emulator" / "build.zig.zon"
EMU_README = ROOT / "emulator" / "README.md"

# The cores that make slow must have run on.
CORES = ["pipeline", "multicycle"]

# The files that may change between check and tag: they are no code.
STAMP_FREE = {"RELEASE_NOTES.md"}

# The 2004 programs, whose .bin files are the original NICE.pm output.
ORIGINAL_BINS = ["assembler/test/count.bin", "assembler/test/print.bin", "assembler/test/replicate.bin"]

# The programs that must be on PATH, and the step that needs each.
TOOLS = {
    "git": "everything",
    "gh": "release.py ci",
    "make": "everything",
    "zig": "the emulator",
    "ghdl": "make test",
    "nvc": "make slow",
    "clang": "make slow, the fuzz of the C library",
    "llvm-ar": "make slow, the C library",
    "sby": "make formal",
    "yosys": "make formal",
    "vsg": "make lint, at the version of ci.yml",
    "pdflatex": "make diagrams, make pdf",
    "pdftoppm": "make diagrams",
}

# A sentence that waits for an issue of another repository, such as a
# board's: "not yet (OWNER/NAME#12)", "until OWNER/NAME#12", or "on its
# releases so far ... (OWNER/NAME#12)". The issue is the first one after
# the "yet", the "until", or the "so far" in the same sentence, at any
# distance: a sentence ends at a period before white space, or at a blank
# line. A sentence that cites an issue for what a board has is written
# without the three words before the issue. The path of a link, as
# doc/DEVICES.md#15-keyboard, is no issue.
WAITING = re.compile(r"\b(?:yet|until|so\s+far)\b(?:(?!\.\s|\n\s*\n)[^#])*?"
                     r"(?<![\w./-])([\w.-]+/[\w.-]+)#(\d+)(?![\w-])", re.I)
# The board repository, whose tags the table at the top of
# RELEASE_NOTES.md lists, and the names of its release tags.
BOARD = "MJoergen/NiceMonMEGA65"
BOARD_TAG = re.compile(r"^(?:RC\d+|V\d+\.\d+(?:\.\d+)?)$")
BOARD_ROW = re.compile(r"^\| `[\w.]+` \| (.*) \|$", re.M)
# The documents that say what was true, and so may wait for a closed issue.
PAST_DOCUMENTS = ("RELEASE_NOTES.md", "doc/HISTORY.md", "doc/review/")

# Where the benchmark figures are quoted, and what make -C bench cycles prints.
FIGURES_FILE = ROOT / "bench" / "README.md"
# The programs whose cycles on the pipelined core bench/README.md quotes,
# from the outputs that make slow leaves in hdl/build.
CORE_FIGURES = ("float", "float_inline")


class Failure(Exception):
    pass


def run(args: list[str], cwd: Path = ROOT, check: bool = True) -> str:
    """The output of a command, which must succeed unless check is False."""
    p = subprocess.run(args, cwd=cwd, capture_output=True, text=True)
    if check and p.returncode != 0:
        raise Failure(f"{' '.join(args)} failed:\n{p.stdout}{p.stderr}".rstrip())
    return p.stdout.strip()


def git(*args: str, check: bool = True) -> str:
    return run(["git", *args], check=check)


def head() -> str:
    return git("rev-parse", "HEAD")


def tree_is_clean() -> bool:
    return git("status", "--porcelain") == ""


def tag_key(name: str) -> Optional[tuple[int, int, int]]:
    """The order of a release tag: the RCnn tags before the Vmajor.minor
    ones. None for any other name."""
    if m := OLD_TAG_PATTERN.match(name):
        return (0, int(m[1]), 0)
    if m := TAG_PATTERN.match(name):
        return (1, int(m[1]), int(m[2]))
    return None


def release_tags() -> list[str]:
    """The tags named RCnn and Vmajor.minor, oldest first."""
    tags = [t for t in git("tag", "--list").split() if tag_key(t)]
    return sorted(tags, key=lambda t: tag_key(t) or (0, 0, 0))


def next_tag() -> str:
    """The next minor version. A new major version is named by hand."""
    tags = [t for t in release_tags() if TAG_PATTERN.match(t)]
    if not tags:
        return "V1.0"
    _, major, minor = tag_key(tags[-1]) or (0, 1, -1)
    return f"V{major}.{minor + 1}"


def say(ok: bool, text: str) -> bool:
    print(f"  {'ok  ' if ok else 'FAIL'} {text}")
    return ok


# ---------------------------------------------------------------- preflight


def waiting_issues(text: str) -> list[tuple[str, int]]:
    """The issues of other repositories that text waits for: (OWNER/NAME,
    number) for the first OWNER/NAME#n after each "yet", "until", and "so
    far" in the same sentence, in order, each once. The two parts may be
    on two lines, at any distance."""
    found: list[tuple[str, int]] = []
    for m in WAITING.finditer(text):
        issue = (m.group(1), int(m.group(2)))
        if issue not in found:
            found.append(issue)
    return found


def documents() -> dict[str, str]:
    """The Markdown files that say what is true now, by name: all but the
    release notes, HISTORY.md, and the reviews."""
    names = git("ls-files", "-z", "*.md").split("\0")
    return {n: (ROOT / n).read_text() for n in names if n and not n.startswith(PAST_DOCUMENTS)}


def stale_waits(texts: dict[str, str]) -> list[str]:
    """A line for each issue that a document of texts waits for and that
    is not open: the sentence that waits is then stale. gh reads each
    issue once."""
    where: dict[tuple[str, int], list[str]] = {}
    for name, text in texts.items():
        for issue in waiting_issues(text):
            where.setdefault(issue, []).append(name)
    lines = []
    for (repo, number), names in sorted(where.items()):
        state = run(["gh", "api", f"repos/{repo}/issues/{number}", "--jq", ".state"], check=False)
        if state != "open":
            what = f"is {state}" if state else "gh cannot read"
            lines.append(f"{', '.join(names)}: waits for {repo}#{number}, which {what}")
    return lines


def missing_board_tags(notes: str, tags: list[str]) -> list[str]:
    """The release tags of the board among tags that the table at the top
    of the release notes lacks, in the order of tags. The table is the
    rows before the first section, and the board's tags are in the second
    column."""
    table = notes.split("\n## ", 1)[0]
    have = {t for row in BOARD_ROW.findall(table) for t in re.findall(r"`([\w.]+)`", row)}
    return [t for t in tags if BOARD_TAG.match(t) and t not in have]


def check_preflight() -> bool:
    ok = True
    branch = git("rev-parse", "--abbrev-ref", "HEAD")
    ok &= say(branch == "main", f"branch is main (is {branch})")
    clean = tree_is_clean()
    ok &= say(clean, "working tree is clean")
    if not clean:
        print(git("status", "--short"))
    p = subprocess.run(["git", "fetch", "origin"], cwd=ROOT, capture_output=True, text=True)
    if say(p.returncode == 0, "git fetch origin"):
        local, remote = head(), git("rev-parse", "origin/main")
        ok &= say(local == remote, f"HEAD is origin/main ({local[:7]} against {remote[:7]})")
    else:
        ok = False
    if shutil.which("zig"):
        v = run(["zig", "version"])
        ok &= say(v == ZIG_VERSION, f"zig version is {ZIG_VERSION} (is {v})")
    for tool, why in TOOLS.items():
        ok &= say(shutil.which(tool) is not None, f"{tool} on PATH, for {why}")
    if shutil.which("vsg"):
        want = re.search(r"vsg==([\d.]+)", CI_YML.read_text())
        have = re.search(r"([\d.]+)\s*$", run(["vsg", "--version"]))
        if want and have:
            ok &= say(have.group(1) == want.group(1), f"vsg version is {want.group(1)}, as in ci.yml (is {have.group(1)})")
    if shutil.which("gh"):
        p = subprocess.run(["gh", "auth", "status"], cwd=ROOT, capture_output=True, text=True)
        ok &= say(p.returncode == 0, "gh is logged in")
        if p.returncode == 0:
            # A warning and no gate: a release never waits for a board.
            for line in stale_waits(documents()):
                print(f"  warn {line}")
            tags = run(["gh", "api", f"repos/{BOARD}/tags", "--paginate", "--jq", ".[].name"], check=False)
            for tag in missing_board_tags((ROOT / "RELEASE_NOTES.md").read_text(), tags.split()):
                print(f"  warn RELEASE_NOTES.md: the table of board tags lacks {tag} of {BOARD}")
    p = subprocess.run([sys.executable, "-m", "mypy", "--version"], capture_output=True, text=True)
    ok &= say(p.returncode == 0, "mypy installed, for make typecheck")
    print(f"  next tag: {next_tag()}")
    return ok


def cmd_preflight(_: argparse.Namespace) -> int:
    print("Preflight (RELEASE.md step 1)")
    return 0 if check_preflight() else 1


# ------------------------------------------------------------------ figures


def figure_lines(text: str) -> dict[str, tuple[str, str]]:
    """The summary line and the total row of each program in the output of
    make cycles, by program name (bench.bin, hand.bin, simple.bin)."""
    figures: dict[str, tuple[str, str]] = {}
    name, summary = "", ""
    for line in text.splitlines():
        s = " ".join(line.split())
        m = re.match(r"^(\w+\.bin): \d+ instructions, \d+ cycles \(estimate\)", s)
        if m:
            name, summary = m.group(1), s
        elif name and re.match(r"^total \d+ \d+ [\d.]+$", s):
            figures[name] = (summary, s)
            name = ""
    return figures


def core_total(text: str) -> Optional[str]:
    """The cycles of the total row of a program's output on a core."""
    m = re.search(r"^total\s+\d+\s+(\d+)\s*$", text, re.M)
    return m.group(1) if m else None


def core_figures(readme: str, required: bool) -> bool:
    """Whether bench/README.md quotes the cycles of each program of
    CORE_FIGURES on the pipelined core. Without required, a program that
    make slow has not run is skipped."""
    ok = True
    for name in CORE_FIGURES:
        out = ROOT / "hdl" / "build" / f"{name}_pipeline.out"
        if not out.exists():
            if required:
                ok &= say(False, f"make slow left {out.relative_to(ROOT)}")
            else:
                print(f"  skipped {name} on the pipelined core: make slow has not run")
            continue
        cycles = core_total(out.read_text())
        if cycles is None:
            ok &= say(False, f"{out.relative_to(ROOT)} has a total row")
            continue
        quoted = re.search(rf"\b{cycles}\b", readme) is not None
        ok &= say(quoted, f"bench/README.md quotes {cycles}, {name} on the pipelined core")
    return ok


def cmd_figures(a: argparse.Namespace, core: bool = False) -> int:
    """With core, the outputs of make slow on the pipelined core must be
    there, as cmd_check has just run it."""
    print("Figures (RELEASE.md step 2.4)")
    out = run(["make", "--no-print-directory", "-C", "bench", "cycles"])
    measured = figure_lines(out)
    if "bench.bin" not in measured:
        raise Failure("make cycles printed no summary and total for bench.bin")
    readme = FIGURES_FILE.read_text()
    flat = {" ".join(line.split()) for line in readme.splitlines()}
    # The README quotes the bench.bin summary line and the bench total row.
    # The other programs are quoted in prose and tables, which are not checked.
    summary, total = measured["bench.bin"]
    ok = say(summary in flat, f"bench/README.md has '{summary}'")
    cycles = total.split()[2]
    ok &= say(cycles in readme, f"bench/README.md quotes {cycles} ({total})")
    ok &= core_figures(readme, core)
    return 0 if ok else 1


# -------------------------------------------------------------------- check


def read_stamp() -> Optional[dict[str, object]]:
    try:
        data = json.loads(STAMP.read_text())
    except (OSError, ValueError):
        return None
    return data if isinstance(data, dict) else None


def make_step(name: str, args: list[str], log: Path) -> dict[str, object]:
    """Runs make with the output in log. A failure stops the release check."""
    print(f"  {name} ... ", end="", flush=True)
    t0 = time.time()
    with open(log, "w") as f:
        p = subprocess.run(args, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT)
    secs = time.time() - t0
    print(f"{'ok' if p.returncode == 0 else 'FAILED'} ({secs:.0f} s, {log.relative_to(ROOT)})")
    if p.returncode != 0:
        print("".join(log.read_text().splitlines(keepends=True)[-30:]))
        raise Failure(f"{name} failed")
    return {"name": name, "seconds": round(secs)}


# The arguments of make -C hdl timing, all named, so that timing_dir does
# not depend on the Makefile's defaults. test.py checks timing_dir against
# the directory make -n names.
TIMING_BREAKS = 4
TIMING_WATCHES = 4
# The units that make -C hdl timing builds: the pipelined core, the FPU, the
# sound, and its sample player.
TIMING_UNITS = ("pipeline", "fpu", "opm", "pcm")


def timing_args(board: str, unit: str = "pipeline") -> list[str]:
    return [f"UNIT={unit}", f"BOARD={board}", "FLOW=default", f"BREAKS={TIMING_BREAKS}",
            f"WATCHES={TIMING_WATCHES}"]


def timing_dir(board: str, unit: str = "pipeline") -> Path:
    """The directory make -C hdl timing writes to, its TIMING_DIR."""
    name = f"{board}-default-{TIMING_BREAKS}-{TIMING_WATCHES}" if unit == "pipeline" else f"{unit}-{board}-default"
    return ROOT / "hdl" / "build" / "timing" / name


def timing_log(unit: str) -> Path:
    return BUILD / ("timing.log" if unit == "pipeline" else f"timing_{unit}.log")


def timing_budget(board: str = "mega65", unit: str = "pipeline") -> dict[str, object]:
    """Runs make -C hdl timing for one unit and reads the budget it judged.
    Never fails the release: a miss, a Vivado error, or a skip is recorded.
    It prints nothing, as it runs beside make formal; show_timing shows the
    result."""
    out_dir = timing_dir(board, unit)
    (out_dir / "budget.json").unlink(missing_ok=True)
    with open(timing_log(unit), "w") as f:
        p = subprocess.run(["make", "-C", "hdl", "timing", *timing_args(board, unit)],
                           cwd=ROOT, stdout=f, stderr=subprocess.STDOUT)
    try:
        result = json.loads((out_dir / "budget.json").read_text())
    except (OSError, ValueError):
        result = {"status": "error", "board": board, "unit": unit}
    if p.returncode != 0:
        result["status"] = "error"
    return result  # type: ignore[no-any-return]


def timing_budgets(board: str = "mega65") -> dict[str, object]:
    """timing_budget for each unit of TIMING_UNITS, one after the other. The
    status is met if each unit met its budget, or else the worst of the
    units: error, then missed, then none."""
    units = {unit: timing_budget(board, unit) for unit in TIMING_UNITS}
    statuses = [r["status"] for r in units.values()]
    status = next((s for s in ("error", "missed", "none") if s in statuses), "met")
    return {"status": status, "units": units}


def show_timing(result: dict[str, object]) -> None:
    units = result.get("units")
    if not isinstance(units, dict):
        print(f"  timing (not a gate) ... {result['status']}")
        return
    for unit, r in units.items():
        log = timing_log(unit).relative_to(ROOT)
        print(f"  timing of {unit} (not a gate) ... {r['status']} ({log})")


def cmd_check(a: argparse.Namespace) -> int:
    print("Check (RELEASE.md steps 2.4 to 5)")
    if not tree_is_clean():
        print(git("status", "--short"))
        raise Failure("the working tree is not clean")
    sha = head()
    BUILD.mkdir(parents=True, exist_ok=True)
    STAMP.unlink(missing_ok=True)
    steps: list[dict[str, object]] = []

    def step(name: str, args: list[str]) -> None:
        steps.append(make_step(name, args, BUILD / (name.replace(" ", "_") + ".log")))

    tags = release_tags()
    if tags:
        changed = git("diff", "--name-only", tags[-1], "--", *ORIGINAL_BINS)
        if not say(changed == "", f"the 2004 .bin files are unchanged since {tags[-1]}"):
            raise Failure(f"changed: {changed}")

    step("make all", ["make", "all"])
    # The timing is shown, never a gate (RELEASE.md step 5, Timing). Vivado's
    # slack does not depend on the load, so it runs beside make formal.
    timing: dict[str, object] = {"status": "skipped"}
    with concurrent.futures.ThreadPoolExecutor(1) as pool:
        timed = None if a.skip_timing else pool.submit(timing_budgets)
        if not a.skip_formal:
            step("make formal", ["make", "formal"])
        if timed is not None:
            timing = timed.result()
            show_timing(timing)
    if not a.skip_slow:
        # Both cores at once, in parallel, in nvc (Makefile, make slow).
        step("make slow", ["make", "slow", "CORES=" + " ".join(a.cores)])
        if "pipeline" in a.cores:
            step("bench compare", ["make", "-C", "bench", "compare"])
    # The slides need no step: make all ran pdfcheck, and the PDF holds its build date.
    step("diagrams", ["make", "diagrams"])
    if not tree_is_clean():
        print(git("status", "--short"))
        raise Failure("make diagrams changed a file, or a step edited the tree: commit it and start again")
    if cmd_figures(a, core=not a.skip_slow and "pipeline" in a.cores) != 0:
        raise Failure("a figure in bench/README.md is out of date")

    if head() != sha:
        raise Failure("HEAD moved during the check")
    stamp = {
        "sha": sha,
        "date": datetime.datetime.now().isoformat(timespec="seconds"),
        "cores": [] if a.skip_slow else sorted(a.cores),
        "formal": not a.skip_formal,
        "timing": timing,
        "steps": steps,
    }
    STAMP.write_text(json.dumps(stamp, indent=2) + "\n")
    print(f"Passed on {sha[:7]}; stamp in {STAMP.relative_to(ROOT)}")
    if timing["status"] != "met":
        print(f"WARNING: the timing budget is {timing['status']} (hdl/test/timing_budget.py); "
              "tag does not need it, but the release notes should say so.")
    if a.skip_slow or a.skip_formal or set(a.cores) < set(CORES):
        print("The stamp records the skipped steps, and tag refuses it unless --allow-partial is given.")
    return 0


# ----------------------------------------------------------------------- ci


def ci_jobs() -> list[str]:
    """The jobs of ci.yml: the keys under jobs:."""
    body = CI_YML.read_text().split("\njobs:\n", 1)[1]
    return re.findall(r"^  ([\w-]+):\s*$", body, re.M)


def run_state(jobs: list[dict[str, str]]) -> tuple[str, str]:
    """(state, text) of the jobs of one CI run. Every job of ci.yml must be
    there, including each of a matrix (programs (pipeline) and so on), and
    must have succeeded. A failure counts even while other jobs run."""
    names = [j["name"] for j in jobs]
    absent = [e for e in ci_jobs() if not any(n == e or n.startswith(e + " (") for n in names)]
    if absent:
        return "failed", f"jobs not in the run: {', '.join(absent)}"
    bad = [j["name"] for j in jobs if j["status"] == "completed" and j["conclusion"] != "success"]
    if bad:
        return "failed", f"jobs failed: {', '.join(bad)}"
    waiting = [j["name"] for j in jobs if j["status"] != "completed"]
    if waiting:
        return "pending", f"waiting for: {', '.join(waiting)}"
    return "passed", f"all {len(jobs)} jobs passed"


def ci_status(sha: str, repo: Optional[str] = None) -> tuple[str, str]:
    """(state, text) of the push runs of ci.yml on sha: state is one of
    missing, pending, failed, passed. One passed run is enough, as a run
    that was canceled or failed on a runner is followed by a rerun or by the
    run of a tag. Pending beats failed, as a run may still pass. repo is
    OWNER/NAME, for an origin that gh cannot find."""
    gh = ["gh", "-R", repo] if repo else ["gh"]
    out = run([*gh, "run", "list", "--workflow", "ci.yml", "--commit", sha, "--limit", "50",
               "--json", "databaseId,event"])
    runs = [r for r in json.loads(out) if r["event"] == "push"]
    if not runs:
        return "missing", "no CI run for this commit: push it"
    results = []
    for r in runs:
        jobs = json.loads(run([*gh, "run", "view", str(r["databaseId"]), "--json", "jobs"]))["jobs"]
        results.append(run_state(jobs))
    for state in ("passed", "pending", "failed"):
        for st, text in results:
            if st == state:
                return st, text
    raise Failure("unreachable")


def cmd_ci(a: argparse.Namespace) -> int:
    print("CI (RELEASE.md step 6)")
    sha = head()
    if git("rev-parse", "origin/main") != sha:
        raise Failure("HEAD is not origin/main: push the commit first")
    while True:
        state, text = ci_status(sha, a.repo)
        if state == "pending" and a.wait:
            print(f"  {text}")
            time.sleep(60)
            continue
        say(state == "passed", f"{sha[:7]}: {text}")
        return 0 if state == "passed" else 1


# -------------------------------------------------------------------- notes


def bench_totals(text: str) -> list[str]:
    return re.findall(r"^\s*total\s+\d+\s+(\d+)\s+[\d.]+\s*$", text, re.M)[:1]


def draft_notes() -> str:
    """A draft of the section of RELEASE_NOTES.md, from the commits since
    the last tag. The text is to be written by hand: the subjects are not
    the notes."""
    tags = release_tags()
    last = tags[-1] if tags else None
    rng = f"{last}..HEAD" if last else "HEAD"
    log = git("log", "--reverse", "--format=- %s", rng)
    out = [f"## {next_tag()} ({datetime.date.today().isoformat()})", ""]
    out.append(f"Zig {run(['zig', 'version'], check=False) or ZIG_VERSION}")
    new = bench_totals(FIGURES_FILE.read_text())
    if last:
        old = bench_totals(git("show", f"{last}:bench/README.md"))
        if old and new:
            o, n = int(old[0]), int(new[0])
            out.append(f"Benchmark estimate: {n} cycles, {n - o:+d} against {last} ({o}).")
        out.append("")
        ports = git("diff", "--stat", last, "--", "hdl/src", "doc/DEVICES.md", check=False)
        out.append("Interface changes (check by hand against RELEASE.md, Interface changes):")
        out.append(ports if ports else "  none in hdl/src or doc/DEVICES.md")
    out.append("")
    out.append(f"Commits since {last}:" if last else "Commits:")
    out.append(log)
    return "\n".join(out) + "\n"


def cmd_notes(_: argparse.Namespace) -> int:
    print(draft_notes(), end="")
    return 0


def zon_version(text: str) -> Optional[str]:
    """The .version of a build.zig.zon, or None."""
    m = re.search(r'^\s*\.version\s*=\s*"([^"]*)"', text, re.M)
    return m.group(1) if m else None


def version_is_tags(version: Optional[str], name: str) -> bool:
    """Whether the version of build.zig.zon is that of the tag name:
    1.2.0 for V1.2 (RELEASE.md step 2.9)."""
    m = TAG_PATTERN.match(name)
    return m is not None and version == f"{int(m.group(1))}.{int(m.group(2))}.0"


def readme_tags(text: str) -> list[str]:
    """The tags in the names of a release's files that a README gives, as
    niceemu-V1.2-x86_64-linux.tar.gz and "The files of V1.2 are", each
    once, in order."""
    found: list[str] = []
    for m in re.finditer(r"\bniceemu(?:-window)?-(V\d+\.\d+)-|\bfiles\s+of\s+(V\d+\.\d+)\s+are\b", text):
        tag = m.group(1) or m.group(2)
        if tag not in found:
            found.append(tag)
    return found


def check_version(name: str) -> None:
    version = zon_version(ZON_FILE.read_text())
    if not version_is_tags(version, name):
        raise Failure(f"emulator/build.zig.zon has version {version}, not that of {name} (RELEASE.md step 2.9)")
    others = [t for t in readme_tags(EMU_README.read_text()) if t != name]
    if others:
        raise Failure(f"emulator/README.md names the files of {', '.join(others)}, not those of {name} "
                      f"(RELEASE.md step 2.9)")


def cmd_section(a: argparse.Namespace) -> int:
    check_version(a.name)
    section = notes_section(NOTES_FILE.read_text(), a.name)
    if section is None:
        raise Failure(f"RELEASE_NOTES.md has no section for {a.name}")
    print(section, end="")
    return 0


def notes_section(text: str, name: str) -> Optional[str]:
    """The section of RELEASE_NOTES.md of the tag name, from its heading to
    the next, without the leading ##, or None."""
    m = re.search(rf"^## ({re.escape(name)}\b.*?)(?=^## |\Z)", text, re.M | re.S)
    return m.group(1).strip() + "\n" if m else None


# ---------------------------------------------------------------------- tag


def confirm(question: str) -> bool:
    return input(f"{question} [y/N] ").strip().lower() == "y"


def stamp_covers(stamp_sha: str, sha: str) -> bool:
    """Whether the stamp of stamp_sha holds for sha: the same commit, or a
    descendant that changed only the files of STAMP_FREE."""
    if stamp_sha == sha:
        return True
    if git("merge-base", stamp_sha, sha, check=False) != stamp_sha:
        return False
    return all(f in STAMP_FREE for f in git("diff", "--name-only", stamp_sha, sha).split())


def cmd_tag(a: argparse.Namespace) -> int:
    print("Tag (RELEASE.md step 8)")
    name = a.name or next_tag()
    if not TAG_PATTERN.match(name):
        raise Failure(f"{name} is not a version Vmajor.minor, such as V1.0")
    tags = release_tags()
    if tags and (tag_key(name) or (0, 0, 0)) <= (tag_key(tags[-1]) or (0, 0, 0)):
        raise Failure(f"{name} does not come after the last tag, {tags[-1]}")
    if name in git("tag", "--list").split():
        raise Failure(f"tag {name} exists")
    check_version(name)
    if not tree_is_clean():
        raise Failure("the working tree is not clean")
    sha = head()
    stamp = read_stamp()
    if stamp is None or not stamp_covers(str(stamp.get("sha")), sha):
        raise Failure(f"no release.py check stamp for HEAD: run release.py check "
                      f"(only {', '.join(sorted(STAMP_FREE))} may change after it)")
    cores = stamp.get("cores")
    full = bool(stamp.get("formal")) and isinstance(cores, list) and set(CORES) <= set(cores)
    if not full and not a.allow_partial:
        raise Failure("the stamp skipped make formal or make slow on a core: "
                      "run release.py check in full, or pass --allow-partial")
    message = notes_section(NOTES_FILE.read_text(), name)
    if message is None:
        raise Failure(f"RELEASE_NOTES.md has no section for {name}: write it (release.py notes drafts it) and commit it")
    state, text = ci_status(sha, a.repo)
    if state != "passed":
        raise Failure(f"CI: {text}")
    print(f"  stamp and CI are good for {sha[:7]}")
    timing = stamp.get("timing")
    status = timing.get("status") if isinstance(timing, dict) else None
    print(f"  timing budget: {status or 'not in the stamp'}" + ("" if status == "met" else " (no gate)"))
    print(f"\nTag {name} on {sha[:7]}, with the section of RELEASE_NOTES.md as its message:\n\n{message}")
    if not confirm(f"Create tag {name}?"):
        return 1
    git("tag", "-a", "--cleanup=whitespace", name, "-m", message)
    print(f"  created {name}")
    if confirm(f"Push {name} to origin? (publishes it)"):
        git("push", "origin", name)
        print(f"  pushed {name}")
    else:
        print(f"  not pushed: git push origin {name}")
    print("Next, when you like: the NiceMonMEGA65 bump (RELEASE.md step 7). It does not gate this release.")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("preflight").set_defaults(fn=cmd_preflight)
    c = sub.add_parser("check")
    c.add_argument("--cores", nargs="+", default=CORES, choices=CORES, help="cores for make slow")
    c.add_argument("--skip-slow", action="store_true", help="skip make slow (a partial stamp)")
    c.add_argument("--skip-formal", action="store_true", help="skip make formal (a partial stamp)")
    c.add_argument("--skip-timing", action="store_true", help="skip make timing, which is no gate (10 minutes)")
    c.set_defaults(fn=cmd_check)
    sub.add_parser("figures").set_defaults(fn=cmd_figures)
    c = sub.add_parser("ci")
    c.add_argument("--wait", action="store_true", help="poll until the jobs finish")
    c.add_argument("--repo", metavar="OWNER/NAME", help="the GitHub repository, if origin is not it")
    c.set_defaults(fn=cmd_ci)
    sub.add_parser("notes").set_defaults(fn=cmd_notes)
    c = sub.add_parser("tag")
    c.add_argument("name", nargs="?", help="default: the next minor version, such as V1.1")
    c.add_argument("--allow-partial", action="store_true", help="accept a stamp that skipped steps")
    c.add_argument("--repo", metavar="OWNER/NAME", help="the GitHub repository, if origin is not it")
    c.set_defaults(fn=cmd_tag)
    c = sub.add_parser("section")
    c.add_argument("name", help="the tag, such as V1.2")
    c.set_defaults(fn=cmd_section)
    a = ap.parse_args()
    try:
        return int(a.fn(a))
    except Failure as e:
        print(f"release.py: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
