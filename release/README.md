# release

`release.py` scripts the mechanical parts of [RELEASE.md](RELEASE.md).
Python 3, standard library only, `mypy --strict` clean. The judgment calls
stay with you: whether the open [issues](https://github.com/MJoergen/nice_cpu/issues) block a
release, whether the documents still tell the truth, and the NiceMonMEGA65 step,
which follows the tag and gates nothing.

    python3 release/release.py preflight      # step 1
    python3 release/release.py check          # steps 2.4 to 5; make release-check
    python3 release/release.py figures        # step 2.4
    python3 release/release.py ci [--wait] [--repo OWNER/NAME]    # step 6
    python3 release/release.py notes          # a draft of the section of RELEASE_NOTES.md
    python3 release/release.py tag [NAME] [--allow-partial] [--repo OWNER/NAME]    # step 8
    python3 release/release.py section NAME   # the section of a tag, for release.yml

Each command stops at the first failure and exits with status 1.

| Command | What it does |
|---|---|
| `preflight` | The branch is `main`, the tree is clean, `HEAD` is `origin/main` after a fetch, `zig version` is 0.17.0, the tools are on `PATH`, `gh` is logged in. Warns of a document that waits for an issue of another repository, with "yet (OWNER/NAME#N)", "until OWNER/NAME#N", or "so far" before the issue, when that issue is closed, as the sentence is then stale: the issue is the first one after the "yet", the "until", or the "so far" in the same sentence, at any distance. The release notes, HISTORY.md, and the reviews are left out. Warns of a release tag of NiceMonMEGA65 that the table of board tags at the top of RELEASE_NOTES.md lacks. A warning fails nothing. Prints the next tag. |
| `check` | Needs a clean tree. Checks that the three 2004 `.bin` files are unchanged since the last tag, then runs `make all`, `make formal` with `make timing` beside it, `make slow` on the cores of `--cores` (default both) at once, `make -C bench compare`, and `make diagrams`, and checks that the tree is still clean. `make all` has run `pdfcheck`, so the slides need no step. Then runs `figures`. The timing is `make -C hdl timing` for the MEGA65, beside `make formal`, as Vivado's slack does not depend on the load, judged against the budget in `hdl/test/timing_budget.py`. That step is no gate: a miss or a Vivado error is shown and recorded, and `tag` still works. The log of each step is in `release/build/`. On success it writes `release/build/stamp.json` with the commit, the time, the timing result, and the steps. `--skip-slow` and `--skip-formal` skip steps, and `--cores` runs fewer cores; each marks the stamp partial. `--skip-timing` skips the timing and does not. |
| `figures` | Runs `make -C bench cycles`, and checks that [bench/README.md](../bench/README.md) quotes the summary line and the total of `bench.bin`, and the cycles of `float` and `float_inline` on the pipelined core, from the logs that `make slow` leaves in `hdl/build/`, or skips them where there is no log. The other programs are not checked. |
| `ci` | Finds the push runs of `ci.yml` on `HEAD`, and checks that every job of the file, each `programs` job among them, succeeded in one of them. A failed job fails the check at once. `--wait` polls until the jobs finish. `--repo` names the GitHub repository if `origin` is not it. |
| `notes` | Prints a draft of the section of [RELEASE_NOTES.md](../RELEASE_NOTES.md) for the next tag: the Zig version, the benchmark cycles against the last tag, the changes to `hdl/src` and `doc/DEVICES.md`, and the commit subjects since the last tag. |
| `tag` | Refuses unless the version in `emulator/build.zig.zon` is the tag's (`1.2.0` for `V1.2`), the files that [emulator/README.md](../emulator/README.md#download) names are the tag's, the tree is clean, the stamp is for `HEAD` and not partial (`--allow-partial` accepts a partial one), RELEASE_NOTES.md has a section for the tag, and CI passed. Shows the section, asks, creates an annotated tag with the section as its message. The name is the next minor version, `V1.0` after the release candidates, unless given; a given name must be `Vmajor.minor` and come after the last tag ([RELEASE.md](RELEASE.md#version-names)), and asks again before pushing it. |
| `section` | Prints the section of [RELEASE_NOTES.md](../RELEASE_NOTES.md) of the tag NAME, its heading without `##` on the first line. Refuses unless the version in `emulator/build.zig.zon` and the files that emulator/README.md names are the tag's, and the section exists. [release.yml](../.github/workflows/release.yml) makes the release's title and text of it. |

The stamp is what makes "do not go on while one fails" hold: a new commit
makes it stale, and `tag` will not use it, unless the commits since the stamp changed
only RELEASE_NOTES.md. `release/build/` is not committed.

`make test` and `make typecheck` in this directory test the parts of
`release.py` that need no repository, tools, or network. `make test`
also fails when emulator/README.md names the files of another release
than the version of `emulator/build.zig.zon`.
