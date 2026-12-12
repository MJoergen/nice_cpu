# doc

The documents of the NICE processor. [ISA.md](ISA.md) is the
specification, and it wins over every other document here.

| Path | What it is |
|---|---|
| [ISA.md](ISA.md) | The instruction set: the specification for everything else here. |
| [DEVICES.md](DEVICES.md) | The devices that the emulator maps into the I/O range: console, math unit, performance counters, SD card, network station, Ethernet frames, clock, floating-point unit, sound, and random numbers. Below the range, the screen with its modes, the font, the sprites, the keys held down, and the SD card's buffer. |
| [TOOLCHAIN.md](TOOLCHAIN.md) | The tools: what each reads and writes, the steps that build a program, and how the tools use each other. |
| [DEBUG.md](DEBUG.md) | The debug link: how a host reads and writes the memory of the emulator or a board, and loads and starts a program. |
| [MICROARCH.md](MICROARCH.md) | The design note for the pipelined FPGA core. |
| [REFERENCES.md](REFERENCES.md) | The NICE and QNICE sources the specification is based on. |
| [HISTORY.md](HISTORY.md) | How the design and the tools got here: what the documents used to say, and the steps of the optimizations. |
| [review/](review/) | Notes on how each ISA decision was reached, and the reviews of the repository, each with its findings and how they were resolved. ISA.md supersedes them. |
| [intro/](intro/nice_intro.pdf) | A beginner's introduction to NICE: slides, with example programs that assemble and run. |

## Diagrams

`pipeline.tex` is the block diagram of MICROARCH.md, and `flow.tex` its
timing diagram of one instruction. `make diagrams` in the top directory renders
them to PNGs. Edit the `.tex`, and commit both it and the `.png`.

`window.png` is the screenshot in the top
[README](../README.md#worked-example-with-the-window): niceemu's window,
with `--window`, running `intro/examples/keys.nasm` on an Xvfb display,
after `Hello, NICE!` was typed into it with xdotool, captured with
ImageMagick's `import`.

## Test

    make test

This runs `check_refs.py`. It checks that every `FILE.md §n.m` in the
repository names a section that FILE.md has, and that every link of every
Markdown file names a file that exists and a heading it has.

`check_readme.py` checks the two worked examples of the top
[README](../README.md#worked-example) against the tools: that each
listing is as in the example's file, and that each command of niceasm
and niceemu prints what the README shows, where a line `...` stands for
lines left out. It needs the emulator, so `make -C intro test` runs it,
after the example programs of the slides.

`make typecheck` checks both scripts with `mypy --strict` (install mypy
first).
