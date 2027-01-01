# NICE system: the devices

The ISA ([ISA.md](ISA.md)) reserves the I/O range `0xFFFFFF00`–`0xFFFFFFFF`
and defines no device (ISA §8.3). This file describes the devices that the
emulator ([emulator/](../emulator/README.md)) and the FPGA implementation
([hdl/](../hdl/README.md)) map into it, what both have outside it, the
byte windows and the block of the SD card's buffer, and what only the
emulator has: the screen with its modes, the window, the font, the
keyboard, the sprites, and the keys held down. They are properties of those systems, not of the ISA. The
runtime library ([runtime/](../runtime/README.md)) has routines for them.

"ISA §8.2" refers to a section of ISA.md, and a plain "§2" to a section of
this file.

A data read is an operand read. An instruction fetch from the I/O range
reads 0 and reaches no device (ISA §8.3), so the tables below say what a
data read returns.

## Contents

- [Memory map](#memory-map)
- [1. Console, screen, and read counter](#1-console-screen-and-read-counter)
  - [1.1 Screen](#11-screen)
  - [1.2 Console](#12-console)
  - [1.3 Window](#13-window)
  - [1.4 Cursor](#14-cursor)
  - [1.5 Keyboard](#15-keyboard)
  - [1.6 Pacing](#16-pacing)
  - [1.7 Read counter](#17-read-counter)
  - [1.8 Font](#18-font)
  - [1.9 Reserved](#19-reserved)
  - [1.10 Chunky mode](#110-chunky-mode)
  - [1.11 Frame counter](#111-frame-counter)
  - [1.12 Bitmap mode](#112-bitmap-mode)
  - [1.13 High-resolution mode](#113-high-resolution-mode)
- [2. Math unit](#2-math-unit)
- [3. Performance counters](#3-performance-counters)
- [4. Reserved](#4-reserved)
- [5. SD card](#5-sd-card)
- [6. Network station](#6-network-station)
- [7. Ethernet frames](#7-ethernet-frames)
- [8. Systems built on the FPGA core](#8-systems-built-on-the-fpga-core)
- [9. Byte windows](#9-byte-windows)
- [10. Clock](#10-clock)
- [11. Floating-point unit](#11-floating-point-unit)
  - [11.1 Registers](#111-registers)
  - [11.2 Status](#112-status)
  - [11.3 Commands](#113-commands)
  - [11.4 Stack faults](#114-stack-faults)
  - [11.5 Rules for programs](#115-rules-for-programs)
- [12. Sound](#12-sound)
  - [12.1 Registers](#121-registers)
  - [12.2 The chip's registers](#122-the-chips-registers)
  - [12.3 Writes and samples](#123-writes-and-samples)
  - [12.4 Formulas](#124-formulas)
  - [12.5 Programs](#125-programs)
  - [12.6 Differences from the YM2151](#126-differences-from-the-ym2151)
  - [12.7 Sample player](#127-sample-player)
- [13. Sprites](#13-sprites)
  - [13.1 Memory](#131-memory)
  - [13.2 Showing them](#132-showing-them)
  - [13.3 Programs](#133-programs)
- [14. Keys held down, and joysticks](#14-keys-held-down-and-joysticks)
  - [14.1 Memory](#141-memory)
  - [14.2 The emulator](#142-the-emulator)
  - [14.3 Programs](#143-programs)
- [15. Random numbers](#15-random-numbers)

## Memory map

The byte windows, the blocks for storage, input, and video, the font, the screen, the I/O range, and what the systems put in them. The emulator's own map, with
its ordinary memory, is in [emulator/README.md](../emulator/README.md).

| Address | Words | What |
|---|---|---|
| `0x10000000`–`0x5FFFFFFF` | 5 × 2^28 | The byte windows onto words `0x00000000`–`0x03FFFFFF` (§9). |
| `0xFFFB0000`–`0xFFFB00FF` | 256 | The block for storage: the buffer of the SD card at `0xFFFB0000`–`0xFFFB007F` (§5). The other words are reserved for storage. |
| `0xFFFC0000`–`0xFFFC00FF` | 256 | The block for input: the keys held down at `0xFFFC0000`–`0xFFFC0007`, their signature at `0xFFFC0008`, and the joysticks and their signature at `0xFFFC0010`–`0xFFFC0012` (§14). The other words are reserved for input. With `--no-keys`, the emulator makes the keys, the joysticks, and the signatures ordinary memory. |
| `0xFFFD0000`–`0xFFFD7FFF` | 32768 | The block for video: the sprites' positions and control words at `0xFFFD0000`–`0xFFFD00FF`, their palettes at `0xFFFD1000`–`0xFFFD17FF`, and their bitmaps at `0xFFFD4000`–`0xFFFD7FFF` (§13), the palette of the bitmap mode and the high-resolution mode at `0xFFFD2000`–`0xFFFD20FF` (§1.12, §1.13), and the palettes of the rows of the latter at `0xFFFD3000`–`0xFFFD31FF` (§1.13). The other words are reserved for video. |
| `0xFFFE0000`–`0xFFFE1FFF` | 8192 | The font RAM (§1.8). |
| `0xFFFE2000`–`0xFFFE3FFF` | 8192 | The character ROM (§1.8). |
| `0xFFFF0000`–`0xFFFF9FFF` | 40960 | The emulator's screen: the characters of 80×32 in its first 2560 words (§1.1), 160×128 pixels (§1.10) or 320×256 pixels (§1.12) in its first 20480, or 640×512 pixels in all of them (§1.13). |
| `0xFFFFFF00` | 1 | Console (§1.2). |
| `0xFFFFFF01` | 1 | Read counter (§1.7). |
| `0xFFFFFF02`–`0xFFFFFF07` | 6 | Reserved for I/O (§4). |
| `0xFFFFFF08`–`0xFFFFFF0F` | 8 | Sound (§12): the synthesizer and the sample player. With `--no-sound`, the emulator makes them ordinary memory. |
| `0xFFFFFF10` | 1 | The frame counter (§1.11). With `--no-cycle-counter`, the emulator makes it ordinary memory. |
| `0xFFFFFF11`–`0xFFFFFF1F` | 15 | Reserved for I/O (§4). |
| `0xFFFFFF20`–`0xFFFFFF3F` | 32 | Math unit (§2). |
| `0xFFFFFF40`–`0xFFFFFF7F` | 64 | Performance counters (§3), but for `0xFFFFFF46`–`0xFFFFFF49`, the clock of the time of day (§10), and `0xFFFFFF52`–`0xFFFFFF53`, the random numbers and the raw sample of noise (§15). |
| `0xFFFFFF80`–`0xFFFFFF82` | 3 | Reserved for I/O. The emulator's window draws its cursor from them (§1.4). |
| `0xFFFFFF83`–`0xFFFFFF85` | 3 | Reserved for I/O. |
| `0xFFFFFF86` | 1 | Reserved for I/O. The emulator's window takes its font base from it (§1.8). |
| `0xFFFFFF87` | 1 | The screen's mode word (§1.10). |
| `0xFFFFFF88`–`0xFFFFFF8F` | 8 | Floating-point unit (§11). With `--no-fpu`, the emulator makes them ordinary memory. |
| `0xFFFFFF90`–`0xFFFFFF9F` | 16 | Reserved for I/O. |
| `0xFFFFFFA0`–`0xFFFFFFAF` | 16 | SD card (§5). |
| `0xFFFFFFB0`–`0xFFFFFFBF` | 16 | Network station (§6). |
| `0xFFFFFFC0`–`0xFFFFFFCF` | 16 | Ethernet frames (§7). |
| `0xFFFFFFD0`–`0xFFFFFFFF` | 48 | Reserved for I/O. The debug link's registers are here, for the link only ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)). |

## 1. Console, screen, and read counter

### 1.1 Screen

The emulator maps a character screen of 32 rows of 80 words at `0xFFFF0000`, row by row: row r, column c is the word at `0xFFFF0000` + 80·r + c, row 0 is the top, column 0 is the left edge, and the last word is at `0xFFFF09FF`. In the chunky mode of §1.10 and the bitmap mode of §1.12, the screen is 20480 words of pixels instead, and in the high-resolution mode of §1.13 it is 40960. The original emulator of 2004, `NICE.pm` ([REFERENCES.md](REFERENCES.md)), maps a screen of 25 rows at `0x400`. Here it is at `0xFFFF0000`, so that it does not overlap the code of programs longer than 1024 words, and the emulator's option `-2004` puts it back at `0x400` for the 2004 example programs. With `-2004` the screen keeps its 25 rows, which end at `0xBCF`, as 32 would reach into the words after it, `0xBD0`–`0xDFF`, which are the program's, and each mode of pixels has the rows that cover the 25 rows of text. A program written for fewer rows runs unchanged on 32, and leaves the rows after its last blank.

The screen word has the character in bits 7..0, the background color in bits 31..20, and the foreground color in bits 19..8. Each color is three 4-bit components, red, green, and blue, from the high bits to the low. A component `n` gives the byte `n × 0x11`, so `0x0` is no intensity and `0xF` is full. The palette of the bitmap mode (§1.12) has colors of 24 bits, a byte for each component, and a color of this section is the color of the palette with the bytes `n × 0x11`. The emulator's option `--color` prints the screen with these colors as ANSI escapes. Programs that write the 2004 layout should note one difference: the 2004 IDE (`nice_ide.pl`) inverts the three foreground components, so that `0x0` is full intensity and `0xF` is none, and here it is not inverted. The emulator's option `--invert-fg` inverts it, for the 2004 programs. A word with only a character, such as `0x41`, is black on black here, but white on black in the 2004 IDE. The background is the same in both. The runtime names 15 colors, such as `NICE_FG_YELLOW` and `NICE_BG_BLUE`, in `runtime/colors.nasm` for assembly and in `nice.h`, `nice.zig`, and `nice.rs` ([runtime README](../runtime/README.md#screen-colors)).

Bit 9 of the mode word (§1.10) turns on two attributes of each character, in the text mode only. Then bit 8 of the word, the lowest bit of the foreground's blue, underlines the character, and bit 20, the lowest bit of the background's blue, makes it blink. The blue of each color is then its top 3 bits, b, bits 11..9 of the word for the foreground and 23..21 for the background. They become a component of 4 bits by repetition, `b<<1 | b>>2`, so the blues are 0, 2, 4, 6, 9, `0xB`, `0xD`, and `0xF`, and then a byte by `n × 0x11`, as above. So the blues `0xE` and `0xF` both show as `0xF`, and white stays white. Red and green keep their 4 bits.

- **Underline.** Rows 28 and 29 of the cell, all 16 pixels, are the foreground, over the glyph, whichever font the base selects (§1.8). These are the rows of Spleen's `_`, so underlined cells side by side join, and the line crosses the descenders.
- **Blink.** In the off half of the cursor's blink (§1.4), the cell shows only its background, underline included. It blinks at the cursor's rate and in its phase, also when no cursor is shown.

The cursor swaps the colors after the attributes (§1.4). The attributes apply with `-2004` too. With `--invert-fg`, the attribute bits are those of the word as stored, and the foreground's components are inverted after its blue is made 4 bits. The runtime names the bits `NICE_ATTR_UNDERLINE` and `NICE_ATTR_BLINK`, and both together `NICE_ATTR_MASK`. Its named colors with a blue of `0xF`, the blue, magenta, cyan, white, and light blue, have the bits set, so a program that turns the attributes on clears them where it wants neither: `NICE_FG_WHITE & ~NICE_ATTR_MASK` is white without the underline. The blank that the runtime writes, `NICE_SCREEN_BLANK`, is white on black without the underline, with the foreground `0xFFE`.

### 1.2 Console

The emulator maps a console at `0xFFFFFF00`, and programs use it for input and output. Each write prints bits 7..0 of the word. Each data read takes the next input byte, if one waits, and returns:

| The input | A read returns |
|---|---|
| A byte waits | The byte in bits 7..0, with bit 8 set. |
| No byte waits | 0, from a UART or from the emulator's window (§1.3). From stdin, a file, or the simulation memory of the FPGA core, the read waits for the next byte or the end of the input instead, and never returns 0. |
| The input has ended | `0x200` (bit 9). A UART's input ends only if the system provides a break (§8), and a keyboard's never ends (§1.5). |

The emulator reads its input from stdin, or from the file of its option `--input`, also with `--link`, where each run reads the file anew ([DEBUG.md §7.2](DEBUG.md#72-the-emulator)), so stdin from `/dev/null` gives a console with no input. The simulation memory of the FPGA core reads a file too, and returns `0x200` without one. This repository has no UART. A system built on the FPGA core, such as the example design in [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65), maps one at the same address, with the same bits (MICROARCH.md §8).

### 1.3 Window

The emulator built with a window (its README says how) shows the screen in a window with its option `--window`, 1280×1024 pixels, while the program runs, or 1280×800 with `-2004`. On a display too small for that, the window opens scaled down to fit, with the same aspect. Each character is 16×32 pixels, from the font of §1.8, which is Spleen until the program selects a font of its own, with the colors of §1.1. The window shows the 2560 words of the screen, the 20480 pixels of the chunky mode (§1.10), the 81920 of the bitmap mode (§1.12), or the 327680 of the high-resolution mode (§1.13), which are 2000, 16000, 64000, and 256000 with `-2004`, with the sprites of §13 over them, and nothing else; the console still writes to stdout, or to the host with `--link`. It plays the samples of the sound and of its sample player on the host's audio device (§12.3, §12.7), unless `--no-sound` is given. The option `--snap FILE` writes the frame that the window would show at the end of a run, the halt or the step limit, to FILE as a PNG, also in a build without the window, with the cursor and the blinking cells of §1.1 in the on half of their blink, and `--frames DIR` writes each frame of the frame counter (§1.11) of a run with `--step-time`. When the program halts, the window stays, with the last screen, until it is closed. Closing the window before then ends the run. With `--link` ([DEBUG.md §7](DEBUG.md#7-transports)), the window opens when the emulator starts and stays open over every run. It shows the screen also while the processor is held, halted, or paused, so the host's writes to the screen show at once. Closing the window ends the emulator, as a signal does.

### 1.4 Cursor

The window draws a cursor from three words, numbered as the screen registers of NiceMonMEGA65 (§8). In the emulator they are ordinary memory, which the window only reads:

| Address | What |
|---|---|
| `0xFFFFFF80` | State. Bit 6 shows the cursor, bit 5 makes it blink, about twice a second, and bit 4 makes it small, the bottom 4 lines of the character. The other bits are ignored. |
| `0xFFFFFF81` | The cursor's column, 0 to 79. |
| `0xFFFFFF82` | The cursor's row, 0 to 31, or 0 to 24 with `-2004`. |

The cursor swaps the foreground and background colors of its character. With the attributes of §1.1, it swaps them after the underline and the blink, so in the off half of the blink, on a blinking cell, a cursor that does not blink shows a block of the foreground, or the foreground in its bottom 4 lines if it is small, and a blinking cursor is off, so the cell shows only its background. With a column or row out of range, or in the chunky mode (§1.10), the bitmap mode (§1.12), or the high-resolution mode (§1.13), no cursor is shown. The words are 0 at the start of a run, so the cursor is off.

### 1.5 Keyboard

With `--window`, the console reads the input of `--input`, if given, and then the keys typed into the window. It does not read stdin. A read returns 0 when no byte is waiting, as from a UART. Without `--link` it never returns `0x200`, as a keyboard has no end. A key gives these bytes, as xterm sends them:

| Key | Bytes |
|---|---|
| Letters, digits, symbols | The ASCII of the character typed, with the host's keyboard layout |
| Return, Enter | CR (`0x0D`) |
| Backspace, Delete | DEL (`0x7F`) |
| Tab, Esc | TAB (`0x09`), ESC (`0x1B`) |
| Up, Down, Right, Left | `ESC [ A`, `ESC [ B`, `ESC [ C`, `ESC [ D` |
| F1 to F4 | `ESC O P`, `ESC O Q`, `ESC O R`, `ESC O S` |
| F5 to F8 | `ESC [ 15 ~`, `ESC [ 17 ~`, `ESC [ 18 ~`, `ESC [ 19 ~` |
| F9 to F12 | `ESC [ 20 ~`, `ESC [ 21 ~`, `ESC [ 23 ~`, `ESC [ 24 ~` |
| Ctrl with a letter | Its control code, `0x01` to `0x1A`, so Ctrl-C is `0x03` |

A character outside ASCII and the other keys give nothing. A held key repeats as the host repeats it. The keys held down are in a bitmap of their own, apart from these bytes (§14).

With `--link`, the keys and the bytes from the host go into the one input buffer, in the order they arrive, as a board's keyboard and UART share one FIFO (§8). Keys typed while the processor is held or has halted are dropped, and keys typed while it is paused wait in the buffer, as the host's bytes do. A byte of a key waits until the buffer has room for two bytes, so that a byte from the host still finds room. When the host's input ends ([DEBUG.md §7](DEBUG.md#7-transports)), the host's bytes are dropped until the next start or the next connection, but the keys still go into the buffer, as after a break on a board's UART (§8). A read then returns a byte if one waits, and `0x200` otherwise. So a program that reads until the end still ends with the host's input, and one that reads on, as a monitor does, gets the keys.

### 1.6 Pacing

With `--window`, the emulator runs as fast as the host can, as without the window. The microsecond counter (§3) keeps the host's time, so a program that waits on it waits real time, and the screen changes as the program writes it. The cycle counter counts one per step (§3), at the host's rate of steps, tens of megahertz, which varies, so a program that keeps time by counting steps runs at a rate of its own. The option `--speed N` runs N steps a second for such a program: at `--speed 1000000`, one step per microsecond, the cycle counter counts at 1 MHz, where on a board of 100 MHz it counts at 100 MHz. A host that is too slow for N runs what it can, and the window's title says how much of N that is ([emulator/README.md](../emulator/README.md#window)).

While a program waits, the emulator sleeps. A console read that finds no byte, a read of `TIME_LO`, and a read of the frame counter (§1.11) are idle reads. Two console reads that find no byte within 1000 steps of each other mean a wait loop, and so do two reads of `TIME_LO` or the frame counter within 64 steps of each other. A loop that waits on a counter only compares and branches between two reads, while a program may read a counter often in the course of its work, as an interpreter that runs a handler at each new frame reads the frame counter before each statement, and such a program does not sleep. At each step of a wait loop, the emulator waits for a key or another event of the window, so a key still reaches the program at once: for up to a millisecond when the loop has read `TIME_LO` or the frame counter within the last 1000 steps, so that a wait on a counter ends at most a millisecond late, and for up to 10 milliseconds when it waits for a key alone. A program that polls the console less often than once in 1000 steps, or a counter less often than once in 64, never sleeps, and runs at full speed. With `--step-time`, a loop that reads `TIME_LO` or the frame counter does not sleep, as their time passes only with the steps (§3). With `--speed`, the pace sleeps instead, and the rule does not apply.

### 1.7 Read counter

At `0xFFFFFF01` the emulator and the simulation memory of the FPGA core map a read counter for tests. A data read of it returns the number of data reads of it since the last write to it, and a write sets that number. It is 0 at the start of a run, and a reset of the processor does not clear it. Tests use it to count the data accesses of ISA §8.2.

### 1.8 Font

The window draws each character from a font of 256 glyphs, one for each code, of 16×32 pixels. The emulator maps two fonts below the screen, and a word that selects the one the window shows:

| Address | What |
|---|---|
| `0xFFFE0000`–`0xFFFE1FFF` | The font RAM, read and write. A write keeps bits 15..0 of the word, so bits 31..16 read 0. |
| `0xFFFE2000`–`0xFFFE3FFF` | The character ROM, Spleen 16×32. A read returns the row, and a write is dropped. Its glyphs are those of ISO 8859-1, with blocks and arrows at `0x80`–`0x99` (below), and the codes `0x00`–`0x1F`, `0x7F`, and `0x9A`–`0x9F` are blank. |
| `0xFFFFFF86` | The font base. 0 shows the ROM, and `0xFFFE0000` the font RAM. The other values are reserved, and show the ROM. |

Both fonts have the same layout. The word at the font's address + 32·c + r is row r of the glyph of code c, row 0 at the top. Bits 15..0 are the 16 pixels of the row, the leftmost in bit 15. A set bit is drawn in the foreground color of §1.1, and a clear bit in the background color.

The codes `0x80`–`0x9F` are C1 control codes in ISO 8859-1, and have no glyph there. The ROM fills `0x80`–`0x99` with blocks and arrows. The code of each is the low byte of its Unicode code point, so a program that decodes UTF-8 maps U+2580–U+258F and U+2190–U+2199 to a code with `cp & 0xFF`:

| Codes | Code points | Glyphs |
|---|---|---|
| `0x80` | U+2580 | ▀ the upper half block |
| `0x81`–`0x87` | U+2581–U+2587 | ▁ ▂ ▃ ▄ ▅ ▆ ▇ the lower one eighth to seven eighths. `0x84` is the lower half block. |
| `0x88` | U+2588 | █ the full block |
| `0x89`–`0x8F` | U+2589–U+258F | ▉ ▊ ▋ ▌ ▍ ▎ ▏ the left seven eighths to one eighth. `0x8C` is the left half block. |
| `0x90`–`0x95` | U+2190–U+2195 | ← ↑ → ↓ ↔ ↕ |
| `0x96`–`0x99` | U+2196–U+2199 | ↖ ↗ ↘ ↙ |

The blocks fill their part of the cell exactly, so that blocks side by side show no lines between them. ▀ is `0xFFFF` in rows 0–15 and 0 in rows 16–31, and █ is `0xFFFF` in every row. The lower n eighths are `0xFFFF` in the bottom 4n rows and 0 above them, and the left n eighths have the left 2n pixels set in every row. The arrows ← ↑ → ↓ ↔ ↕ are Spleen's, and the four diagonal arrows are drawn to match them, with a stroke of 2 pixels, centered in the cell.

A program tells whether the ROM has these glyphs from the word at `0xFFFE3000`, row 0 of code `0x80`. It reads `0xFFFF` in a ROM with them, and 0 in one without, such as that of an older board (§8). A program that also runs there copies the ROM and draws its own glyphs only when it reads 0.

The font RAM and the base are 0 at the start of a run, and the debug link's clear makes them 0 again ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), so the window shows Spleen until a program writes the base. A program that wants Spleen's letters and a few symbols of its own copies the ROM into the font RAM, changes the glyphs it wants, and writes `0xFFFE0000` to the base. The base is an address, so that a later system can show a font from elsewhere in memory without changing what programs see.

The window draws every cell from the font that the base selects. While the font RAM is selected, a write to a glyph shows at the next redraw in every cell with its code, and a write to the base changes the whole screen at once. In the emulator, the base is ordinary memory that the window only reads, as the cursor's words are (§1.4), and is one of the words of NiceMonMEGA65's screen registers (§8).

The fonts are memory to every access. An instruction fetch reads them as a data read does, `--dump` and the debug link read and write them, and a write to the ROM is dropped from each. `--screen` and `--color` print the codes of the screen as text, whatever the font. The chunky mode (§1.10), the bitmap mode (§1.12), and the high-resolution mode (§1.13) draw no font.

### 1.9 Reserved

The console has no word at `0xFFFFFF02`. It is reserved for I/O (§4).

### 1.10 Chunky mode

The mode word at `0xFFFFFF87` selects how the screen is shown:

| Value | Mode |
|---|---|
| 0 | Text: the 80×32 characters of §1.1. |
| 1 | Chunky: 160×128 pixels, one word each. |
| 2 | Bitmap: 320×256 pixels, four to a word, in the colors of a palette (§1.12). |
| 3 | High resolution: 640×512 pixels, eight to a word, in 16 colors of the palette, or 16 for each row (§1.13). |

Bit 8 of the word shows the sprites of §13 over the screen, in each of the four modes: `0x100`, `0x101`, `0x102`, and `0x103` are the modes with the sprites.

Bit 9 of the word turns on the attributes of §1.1, underline and blink, in the text mode: `0x200`, or `0x300` with the sprites. The word keeps the bit in the other modes too, `0x201` to `0x203` and `0x301` to `0x303`, where it does nothing, and a pixel of the chunky mode keeps the 12 bits of its color.

Bit 10 of the word gives each row of the high-resolution mode a palette of its own (§1.13): `0x403`, or `0x503` with the sprites. The word keeps the bit in the other modes too, and with bit 9, where it does nothing.

In the chunky mode, the pixel in column x, 0 to 159, and row y, 0 to 127, is the word at `0xFFFF0000` + 160·y + x, row by row, as for the characters, so the 20480 words end at `0xFFFF4FFF`. Row 0 is the top, and column 0 the left edge. The pixel's color is bits 31..20 of its word, in the format of the background of §1.1, and bits 19..0 are ignored, so a screen of blank cells looks the same in both modes. Each pixel is a square block of 8×8 of the window's pixels (§1.3), and the 160×128 cover the same 1280×1024 as the 32 rows of text. The cursor (§1.4) and the font (§1.8) are not shown. With `-2004`, the pixels start at `0x400`, as the characters do, and are 160×100, the 16000 words to `0x427F`, which cover the 1280×800 of its 25 rows.

The word reads back the mode it keeps. A write of a mode that the system has, with or without the sprites, the attributes, and the palettes of the rows if it has them, keeps it, and a write of any other value writes 0, the text. So a program that wants the chunky mode writes 1 and reads the word back: 1 means the system has the mode, and 0 that it does not, and the screen is still text. A program finds the attributes in the same way, with `0x200`, and the palettes of the rows with `0x403`. The word is 0 at the start of a run and after a reset of the system, and the debug link's clear makes it 0 ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)). In the emulator it is a word of the memory, with the rule above for a write, so the clear makes it 0 as it does all the memory.

`--screen` prints only the size of the mode, `Screen: 160x128 pixels`, or `Screen: 160x100 pixels` with `-2004`, in the bitmap mode `Screen: 320x256 pixels` or `Screen: 320x200 pixels`, and in the high-resolution mode `Screen: 640x512 pixels` or `Screen: 640x400 pixels`. `--color` prints the size and the pixels, two rows to a line, each pair as an upper half block, `▀`, with the top pixel's color in the foreground and the bottom one's in the background, in the bitmap mode and the high-resolution mode the colors of the palette. The black pixels at the end of a line, and the lines after the last with a pixel that is not black, are left out, as the blanks of the text are.

The mode changes only how the screen is shown. A write to a pixel's word is a write to memory in every mode, and the words keep their values when the mode changes. The routines of the runtime that write the screen, such as `nice_screen_put` and `nice_screen_clear`, write characters, and so are for the text.

### 1.11 Frame counter

The word at `0xFFFFFF10` counts the frames of the display. It is read-only: it counts once at the start of each vertical blank, wraps from `0xFFFFFFFF` to 0, and ignores a write. A program waits for the count to change, and then has the blank to start what the display must not show half done, so that the screen does not tear.

- **On a board**, it counts with the display, 60 times a second, also while the processor is held, paused, or halted. Its value at a start is not defined, so a program uses the change of the count, or the difference of two reads.
- **In the emulator with `--window`**, it counts at each redraw of the window (§1.3), after the frame is drawn, about 60 times a second. So what a program writes right after a count is whole at the next redraw.
- **In the emulator without the window**, nothing redraws. There it counts the time of the microsecond counter (§3), once each 16667 µs: a read returns that time divided by 16667. So it stops while the processor is held, paused, or halted, and a reset sets it to 0.
- **With `--step-time`**, it counts once each 16667 steps, with or without the window, as the microsecond counter counts one each step, so that a run counts the same each time. A skip of `TIME_SKIP` moves it as it moves the microsecond counter. With `--step-rate N` it counts each 16667 microseconds of that counter, which N steps a second count (§3).

A read of it is an idle read (§1.6), so the emulator sleeps while a program waits for the next frame. `--no-cycle-counter` makes the word ordinary memory, as it does the words of the cycle counter, the microsecond counter, and the clock (§3), for comparing traces with an FPGA core, whose simulation has no display.

A system that has the bitmap mode (§1.12) or the high-resolution mode (§1.13) has the counter, and so does the emulator. On a system without it the word may be memory (§8), and a program that waits there for the count to change never ends.

### 1.12 Bitmap mode

In mode 2 of the mode word (§1.10), the screen is a bitmap of 320×256 pixels with 256 colors, for games that draw a whole frame, as those of the style of Wolfenstein 3D and Doom.

- **Pixels.** Each pixel is a byte, the number of a color of the palette, and a word holds 4 of them, row by row. The pixel in column x, 0 to 319, and row y, 0 to 255, is byte `x mod 4` of the word at `0xFFFF0000` + 80·y + x/4, so the 20480 words end at `0xFFFF4FFF`, the words of the chunky mode. Byte b is bits `8b+7..8b`, as in the byte windows (§9), so the leftmost pixel of a word is in bits 7..0, and an array of bytes in the memory of a C program, 4 to a word, copies to the screen word by word. Row 0 is the top, and column 0 the left edge. Each pixel is a square block of 4×4 of the window's pixels (§1.3), and the 320×256 cover the same 1280×1024 as the 32 rows of text.
- **Palette.** The 256 words at `0xFFFD2000`–`0xFFFD20FF` are the colors: pixel value v has the color of the word at `0xFFFD2000` + v. Each is a color of 24 bits, `0x00RRGGBB`: red in bits 23..16, green in bits 15..8, and blue in bits 7..0, from 0, no intensity, to `0xFF`, full. A write keeps bits 23..0 of the word, so bits 31..24 read 0, as the font RAM keeps its 16 bits (§1.8). The palette is memory to every access, as the fonts are: an instruction fetch reads it as a data read does, and `--dump` and the debug link read and write it. The sprites of 8 bits a pixel (§13.1) have its colors too, in every mode of the screen.
- **Start and clear.** The palette is 0 at the start of a run, and the debug link's clear makes it 0 ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), as it does the font RAM. So a program writes the palette before it shows the mode, or the screen is black. The runtime's `nice_palette_default` loads the colors of RGB 3-3-2 ([runtime README](../runtime/README.md#device-routines)).
- The cursor (§1.4) and the font (§1.8) are not shown, as in the chunky mode.
- **With `-2004`**, the pixels start at `0x400`, as the characters do, and are 320×200, the 16000 words to `0x427F`, which cover the 1280×800 of its 25 rows.

A program that wants the mode writes 2 to the mode word and reads it back, as for the chunky mode: 2 means that the system has the mode, and 0 that it does not. A system that has the mode has the frame counter of §1.11 too.

The palette is one part of a block for video at `0xFFFD0000`–`0xFFFD7FFF`, below the fonts, which a board decodes as one block, and its parts by bits 14..12 of the address. The palette is at `0xFFFD2000`, the palettes of the rows of §1.13 are at `0xFFFD3000`, and the sprites of §13 have the other parts, but for the words that §13.1 leaves reserved. In the emulator those are ordinary memory. `--no-screen-mode` makes the palette and the palettes of the rows ordinary memory too, as it does the mode word, for comparing traces with an FPGA core.

**How a program draws.** A program draws a frame in its own memory and copies it to the screen. The byte windows of §9 reach only the words below `0x04000000`, so a frame cannot be drawn in place a byte at a time, and a translated C program reaches the screen only through `nice.poke` and routines in assembly ([WASM.md](../translator/WASM.md)). The copy is 20480 words, which `MOVE @R2++, @R1++`, 16 to a pass of a loop, copies at some 4.1 cycles a word on the pipelined FPGA core, some 0.85 ms at 100 MHz. A display of 1280×1024 at 60 frames a second reads the 256 rows of the bitmap top to bottom in some 16 ms, so a copy that starts when the frame counter changes (§1.11), within the vertical blank, stays ahead of the display, and the display never shows half of a frame. A program that is late for the blank waits for the next count. The runtime's `nice_frame_wait` waits for the count to change, and its `nice_bitmap_copy` copies a frame.

### 1.13 High-resolution mode

In mode 3 of the mode word (§1.10), the screen is 640×512 pixels with 16 colors, for pictures that stay, sharper than those of the bitmap mode, and for frames of long runs of one color, such as a road.

- **Pixels.** Each pixel is 4 bits, the number of a color, and a word holds 8 of them, row by row, 80 words a row as in the bitmap mode. The pixel in column x, 0 to 639, and row y, 0 to 511, is pixel `x mod 8` of the word at `0xFFFF0000` + 80·y + x/8, so the 40960 words end at `0xFFFF9FFF`. Pixel k of a word is bits `4k+3..4k`, so the leftmost pixel of a word is in bits 3..0. Row 0 is the top, and column 0 the left edge. Each pixel is a square block of 2×2 of the window's pixels (§1.3), and the 640×512 cover the same 1280×1024 as the 32 rows of text.
- **The order of the pixels** is that of the bitmap mode at half the width. So an array of bytes in the memory of a C program, with two pixels a byte, the left one in the low 4 bits, copies to the screen word by word, as the bytes of a word are numbered from bit 0 (§9), and so does an array of words. A sprite's bitmap of 4 bits a pixel has its leftmost pixel in bits 31..28 (§13.1), so the same 8 pixels in a word of the picture are the mirror of those. PNG and BMP have the left pixel of a byte in its high 4 bits, so their bytes need the two swapped.
- **Colors.** The colors are the first 16 of the palette at `0xFFFD2000` (§1.12): a pixel of value v has the color of the word at `0xFFFD2000` + v, of 24 bits. The sprites of 8 bits a pixel have the colors of the same palette (§13.1), so their values 1 to 15 are the picture's colors, and a program with both keeps the sprites' own colors in the words from 16. With bit 10 of the mode word, each row has 16 of the 256 colors (below).
- **Start and clear.** The palette is 0 at the start of a run, so a program writes its colors before it shows the mode. The runtime's `nice_palette_hires` loads 16: the 15 colors that the runtime names, in their order, from black, and orange ([runtime README](../runtime/README.md#device-routines)). Those of `nice_palette_default` are for the bitmap mode: its first 16 are black and dark blues and greens, with no red.
- The cursor (§1.4) and the font (§1.8) are not shown, as in the chunky mode.
- **With `-2004`**, the pixels start at `0x400`, as the characters do, and are 640×400, the 32000 words to `0x80FF`, which cover the 1280×800 of its 25 rows.

A program that wants the mode writes 3 to the mode word and reads it back, as for the chunky mode: 3 means that the system has the mode, and 0 that it does not. A system that has the mode has the palette of §1.12 and the frame counter of §1.11 too.

**A palette for each row.** With bit 10 of the mode word, each row of the picture has 16 colors of its own among the 256 of the palette, so a picture has up to 256 colors, 16 in a row. The palettes of the rows are a table of 512 words in the block for video (§1.12):

| Address | Words | What |
|---|---|---|
| `0xFFFD3000` + y | 512 | Row y's palette p, in bits 3..0. |

- **The colors.** A pixel of value v in row y has the color of the word at `0xFFFD2000` + 16p + v. So p = 0 is the palette without the bit, and a program that does not set the bit sees no change, whatever the table holds.
- **What a write keeps.** A write keeps bits 3..0, so bits 31..4 read 0. They are reserved, and a program writes 0 to them.
- **Memory to every access**, as the palette is (§1.12): the words read back what a write kept, an instruction fetch reads them as a data read does, and `--dump` and the debug link read and write them. They keep their values while the bit is off or another mode is shown.
- **The foreground**, which hides a sprite with the bit behind, stays the pixels whose 4 bits are not 0 (§13.2), whatever p is. So value 0 is the backdrop in every palette.
- **The sprites of 8 bits a pixel** have the colors of the same 256 words (§13.1), so a program divides them between the two. A picture with all 16 palettes leaves no word for the sprites alone.
- **Start and clear.** The table is 0 at the start of a run, and the debug link's clear makes it 0, as it does the palette.
- **With `-2004`**, the first 400 words are used.

A program finds out whether the system has the palettes of the rows by writing `0x403` to the mode word and reading it back: `0x403` means that it has them, and 0 that it does not, and then the program writes 3. It writes the colors once. It writes the table right after a count of the frame counter (§1.11), as it writes its sprites (§13.2), so that the display shows no frame with half of a change. The runtime's `nice_row_palettes_copy` copies a table ([runtime README](../runtime/README.md#device-routines)).

**The stack.** The words of the screen are memory in every mode, and the runtime's stack starts at `0xFFFFFF00` and grows down towards them. A program that shows the mode has the 24320 words `0xFFFFA000`–`0xFFFFFEFF` for its stack, above the picture. Nothing detects a stack that grows into the picture. Under a monitor the stack is the monitor's ([ABI.md](../runtime/ABI.md)), and the system's documents say how much of it is above the picture.

**How a program draws.** A program draws in place, or draws a frame in its own memory and copies it to the screen, as in the bitmap mode.

- **In place**, for a picture that stays. `nice.peek` and `nice.poke` are one instruction each in a translated program ([WASM.md](../translator/WASM.md)), so a C program sets a pixel to color c without the byte windows, with `a = NICE_SCREEN + 80 * y + x / 8` and `s = 4 * (x % 8)`: `nice_poke(a, (nice_peek(a) & ~(15u << s)) | (c << s))`.
- **A frame at each count of the frame counter**, for a picture of long runs of one color, which a program writes a word of 8 pixels at a time. A frame takes 40960 words of the program's memory. The runtime's `nice_hires_copy` copies it as `nice_bitmap_copy` does, some 1.7 ms at 100 MHz at the 4.1 cycles a word of §1.12, and the display reads the 512 rows in some 16 ms, so a copy that starts when the counter changes stays ahead of it.
- **Not with textures at each frame.** The 327680 pixels are four times those of the bitmap mode, which is the mode for that.

## 2. Math unit

The emulator and the FPGA implementation map a math unit, the MPU, at `0xFFFFFF20`–`0xFFFFFF3F`. It multiplies and divides 32-bit integers, counts the bits of a 32-bit integer, and divides 64-bit integers and takes their square root.

The first 16 words work on the 32-bit operands A and B:

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF20` | `A` | the left operand A | sets A |
| `0xFFFFFF21` | `B` | the right operand B | sets B |
| `0xFFFFFF22` | `SMUL_LO` | bits 31..0 of A · B, signed | is ignored |
| `0xFFFFFF23` | `SMUL_HI` | bits 63..32 of A · B, signed | is ignored |
| `0xFFFFFF24` | `UMUL_LO` | bits 31..0 of A · B, unsigned | is ignored |
| `0xFFFFFF25` | `UMUL_HI` | bits 63..32 of A · B, unsigned | is ignored |
| `0xFFFFFF26` | `SDIV_Q` | the quotient of A / B, signed | is ignored |
| `0xFFFFFF27` | `SDIV_R` | the remainder of A / B, signed | is ignored |
| `0xFFFFFF28` | `UDIV_Q` | the quotient of A / B, unsigned | is ignored |
| `0xFFFFFF29` | `UDIV_R` | the remainder of A / B, unsigned | is ignored |
| `0xFFFFFF2A` | `CLZ` | the number of leading 0 bits in A, 32 for 0 | is ignored |
| `0xFFFFFF2B` | `CTZ` | the number of trailing 0 bits in A, 32 for 0 | is ignored |
| `0xFFFFFF2C` | `POPCNT` | the number of 1 bits in A | is ignored |
| `0xFFFFFF2D`–`0xFFFFFF2F` | | 0 | is ignored |

The next 16 words work on the 64-bit operands C and D. Each 64-bit value takes two words, low word first, as in [ABI.md](../runtime/ABI.md):

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF30`, `0xFFFFFF31` | `C_LO`, `C_HI` | the left operand C | sets that half of C |
| `0xFFFFFF32`, `0xFFFFFF33` | `D_LO`, `D_HI` | the right operand D | sets that half of D |
| `0xFFFFFF34`, `0xFFFFFF35` | `SDIV64_Q_LO`, `SDIV64_Q_HI` | the quotient of C / D, signed | is ignored |
| `0xFFFFFF36`, `0xFFFFFF37` | `SDIV64_R_LO`, `SDIV64_R_HI` | the remainder of C / D, signed | is ignored |
| `0xFFFFFF38`, `0xFFFFFF39` | `UDIV64_Q_LO`, `UDIV64_Q_HI` | the quotient of C / D, unsigned | is ignored |
| `0xFFFFFF3A`, `0xFFFFFF3B` | `UDIV64_R_LO`, `UDIV64_R_HI` | the remainder of C / D, unsigned | is ignored |
| `0xFFFFFF3C` | `ISQRT64_Q` | Q = floor(√C), C unsigned, which fits in 32 bits | is ignored |
| `0xFFFFFF3D`, `0xFFFFFF3E` | `ISQRT64_R_LO`, `ISQRT64_R_HI` | the remainder C − Q², which is at most 2Q and needs 33 bits | is ignored |
| `0xFFFFFF3F` | | 0 | is ignored |

- Each result depends only on the operands of its half, A and B or C and D, as they are when it is read. `CLZ`, `CTZ`, and `POPCNT` depend on A alone, and `ISQRT64` on C alone. A read has no side effect, so the results can be read in any order and any number of times.
- Signed operations treat the operands as two's complement. A signed product is exact in 64 bits.
- A signed quotient is rounded toward zero, and a signed remainder has the sign of the dividend, so A = Q · B + R and C = Q · D + R. This is C's `/` and `%`, and wasm's `div_s` and `rem_s`.
- Division by zero gives a quotient of all ones and a remainder equal to the dividend, signed and unsigned: Q = `0xFFFFFFFF` and R = A, or Q = `0xFFFFFFFF_FFFFFFFF` and R = C.
- The signed division of the most negative number by −1 gives Q = the most negative number and R = 0. That is `0x80000000 / 0xFFFFFFFF` = `0x80000000` for A and B, and −2⁶³ / −1 = −2⁶³ for C and D.
- floor(log2 A) is 31 − `CLZ`, for A other than 0.
- Reset sets A, B, C, and D to 0.

These are RISC-V's results for the two special cases. Software never needs to wait for a result. The FPGA implementation starts a new computation at each write to an operand, which may take many cycles, and holds off the acknowledge of a read of a result until the result is ready.

## 3. Performance counters

The emulator and the FPGA implementation map performance counters at `0xFFFFFF40`–`0xFFFFFF7F`: three 64-bit counters of cycles, instructions, and time, four 64-bit counters of the events of a program, and the fetch statistics of the FPGA implementation. The clock of the time of day (§10) and the word of random numbers (§15) are among them.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF40` | `CYCLE_LO` | bits 31..0 of the cycle counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF41` | `CYCLE_HI` | bits 63..32 of the cycle counter's snapshot | is ignored |
| `0xFFFFFF42` | `INSTR_LO` | bits 31..0 of the instruction counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF43` | `INSTR_HI` | bits 63..32 of the instruction counter's snapshot | is ignored |
| `0xFFFFFF44` | `TIME_LO` | bits 31..0 of the microsecond counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF45` | `TIME_HI` | bits 63..32 of the microsecond counter's snapshot | is ignored |
| `0xFFFFFF46`–`0xFFFFFF49` | | the clock of the time of day (§10) | as §10 says |
| `0xFFFFFF4A` | `READ_LO` | bits 31..0 of the data read counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF4B` | `READ_HI` | bits 63..32 of the data read counter's snapshot | is ignored |
| `0xFFFFFF4C` | `STORE_LO` | bits 31..0 of the store counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF4D` | `STORE_HI` | bits 63..32 of the store counter's snapshot | is ignored |
| `0xFFFFFF4E` | `SKIP_LO` | bits 31..0 of the skip counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF4F` | `SKIP_HI` | bits 63..32 of the skip counter's snapshot | is ignored |
| `0xFFFFFF50` | `JUMP_LO` | bits 31..0 of the jump counter, and takes a snapshot of it | is ignored |
| `0xFFFFFF51` | `JUMP_HI` | bits 63..32 of the jump counter's snapshot | is ignored |
| `0xFFFFFF52` | `RANDOM` | 32 bits that cannot be predicted, never 0 (§15) | is ignored |
| `0xFFFFFF53` | `NOISE` | the raw sample of the system's source of noise, or 0 without one (§15) | is ignored |
| `0xFFFFFF54`–`0xFFFFFF5E` | | 0 | is ignored |
| `0xFFFFFF5F` | `TIME_SKIP` | 0 | is ignored, but with `--step-time` the emulator counts a skip of the wait steps of that many microseconds (below) |
| `0xFFFFFF60`–`0xFFFFFF7F` | | the fetch statistics (MICROARCH.md §8.1), or 0 in the emulator | as MICROARCH.md §8.1 says, or is ignored in the emulator |

- The **instruction counter** counts the instructions that have completed since reset. Every instruction counts, including one whose condition is false and a control instruction. An instruction that reads `INSTR_LO` reads the number of instructions that completed before it.
- The **cycle counter** counts the clock cycles since reset while the core runs, and stops when the core is held, paused, or has halted, so a reading after a halt does not change. The emulator has no clock, so it counts one cycle for each instruction and each wait step of a skip (below), that is, for each step. With `--step-time`, a write to a full FIFO of the sound or of its sample player counts the cycles of its wait too, which are no steps (§12.3): one for each of its microseconds, or with `--step-rate N` those that N steps a second take for them. Its cycle counter is an approximation and differs from the FPGA implementation's.
- The **microsecond counter** counts microseconds since reset while the core runs, and stops when the core is held, paused, or has halted, like the cycle counter. The FPGA implementation derives it from its clock frequency, so for a clock of 1 MHz or more the count after N cycles is the integer part of N·10⁶ divided by the frequency, whether or not it is a multiple of 1 MHz: it adds 1000000 to an accumulator in each cycle, and counts a microsecond and subtracts the clock frequency in hertz each time the sum reaches it. The emulator counts the host's monotonic time, without the time the host sleeps, in microseconds since reset, less the time the processor was held, paused, or halted. A read of `TIME_LO` reads the host's clock. So a program that waits on the counter waits real time, as on a board, with or without the window and at any speed (§1.6). A console read that waits for input counts as running, as a board polls meanwhile. With the option `--step-time`, the emulator instead counts one microsecond for each step, as its cycle counter counts one cycle, so that a run counts the same each time. With `--step-rate N`, it counts the microseconds of a board with a clock of N Hz on which every step takes one cycle: after C cycles, the integer part of C·10⁶ / N, as the FPGA implementation counts them. `--step-time` alone is `--step-rate 1000000`. A program that needs a time in seconds divides by 1000000, whatever the board.
- In the emulator, the cycle counter and the microsecond counter have no fixed ratio, unless with `--step-time`, where it is 1, or N / 10⁶ with `--step-rate N`. A program that divides one by the other gets the rate at which the host runs steps, which varies from run to run.
- The **event counters** count what the program does, not what the processor that runs it does. So the emulator and every FPGA core count the same, and a program reads the same counts on each:
  - The **data read counter** counts the data reads of ISA §8.2: the operand reads. A read of `READ_LO` returns the number of data reads before it, the earlier reads of its own instruction included.
  - The **store counter** counts the data writes of ISA §8.2: the destination writes, and the push of `CALL`. It counts a write to a device too, and to a word that ignores it.
  - The **skip counter** counts the instructions whose condition was false.
  - The **jump counter** counts the instructions that are not skipped and write R15: as their register destination, in mode 000, 001, or 010, by the side effect of a field, in mode 001, 010, 101, or 110 (ISA §4), or as a one-word `JMP`, `JMPR`, or `CALL` (ISA §5.3). It counts a jump to the next instruction too. It does not count an instruction that halts.
  - A read of a counter's low word returns the events of the steps before its instruction, and for the data read counter also the earlier reads of its own instruction. The accesses of the debug link (DEBUG.md) are not the program's, and do not count.
- Reset sets all the counters and their snapshots to 0. No counter can be written. A program measures an interval as the difference of two readings.
- A counter wraps from `0xFFFFFFFF_FFFFFFFF` to 0. At one count per cycle at 100 MHz that takes over 5000 years.
- The **fetch statistics** count what the pipelined FPGA core does in each cycle: a cause for each cycle, and the flushes of its pipeline by cause, to show where the cycles of a program go. They depend on the core, so MICROARCH.md §8.1 describes them. The emulator has none: their words read 0 and ignore writes, and are not memory.

**Skipping time.** With `--step-time`, a write of M to `TIME_SKIP` makes the emulator count the wait steps of M microseconds after the step of the write, steps in which the processor runs no instruction: M, or with `--step-rate N` M·N / 10⁶, rounded up. It counts them at once, not one by one. So the cycle counter moves on by the wait steps, the microsecond counter and the clock of the time of day (§10) by their microseconds, M at the rate 10⁶, and the instruction counter and the event counters count nothing. The step limit cuts a skip short. The steps of a skip count toward the steps of the step limit and of the line the run ends with. A write of 0 skips nothing. Under the debug link, a pause takes effect during a skip, and a single step runs the rest of the skip with the step that follows it ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)). The FPGA implementation ignores the write, as it ignores a write of every word of the counters but those of the clock, and so does the emulator without `--step-time`, and the word reads 0 everywhere. With `--no-cycle-counter`, which makes the words of the cycle counter, the microsecond counter, the clock, the frame counter (§1.11), and `RANDOM` (§15) memory, `TIME_SKIP` stays a device, and a skip counts its steps.

A test that runs a program with `--step-time` counts the same each time, but a program that polls through minutes of its own time takes minutes of the host's. With `TIME_SKIP`, a program writes the time to its next poll, in microseconds, where it would spin, and polls again. On a board, and in a run without `--step-time`, the write does nothing, and the program polls more often, with the same result.

**Reading a counter.** Read the low word first, then the high word: `MOVE R1, @CYCLE_LO` then `MOVE R2, @CYCLE_HI`. The read of the low word copies the whole 64-bit counter into the snapshot, and the read of the high word returns the high half of the snapshot. So R2:R1 is the value at the time of the first read, even when the low word wraps from `0xFFFFFFFF` to 0 between the two reads. Each counter has its own snapshot.

## 4. Reserved

`0xFFFFFF02`–`0xFFFFFF07` and `0xFFFFFF11`–`0xFFFFFF1F` are reserved for I/O (§8). No system of this file maps a device there. `0xFFFFFF08`–`0xFFFFFF0F` are the sound's (§12), and `0xFFFFFF10` is the frame counter (§1.11).

These 21 words are all that is free of the 256 words of I/O, so a new device follows a rule. The range holds a device's few control and status words, and every word whose read has a side effect, as an instruction fetch reads 0 there (ISA.md §8.3). What comes in a count, for each sprite, color, or pixel, is a block of memory outside the range, with no side effects, as the screen and the fonts are (§1), the keys held down (§14), and the buffer of the SD card (§5). A block outside the range costs a program little: an access through a pointer in a register takes no word more, and one by an absolute address takes a constant word (ISA.md §2.3). Such an access is one word for the first and the last 2¹⁶ words of the memory, the I/O range and the screen among them, as a quick instruction (ISA.md §5.4), and two for the blocks below `0xFFFF0000`. Of the 21 words, `0xFFFFFF11`–`0xFFFFFF1F` are kept for video, after the frame counter, and `0xFFFFFF02`–`0xFFFFFF07` are spare.

## 5. SD card

The emulator and the FPGA implementation map an SD card controller at `0xFFFFFFA0`–`0xFFFFFFAF`. The controller does the whole protocol of the card. A program sees a buffer of one sector, 512 bytes, and the commands "read sector N into the buffer" and "write the buffer to sector N". A system has one or more slots for cards, and the controller serves the one that is selected.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFFA0` | `SD_CSR` | the status below | starts the command in bits 3..0 |
| `0xFFFFFFA1` | `SD_LBA` | the sector number | sets the sector number |
| `0xFFFFFFA2` | `SD_CHUNK` | the chunk, 0 to 15 | sets the chunk to bits 3..0 |
| `0xFFFFFFA3` | `SD_ERROR` | the error of the last command, 0 for none | is ignored |
| `0xFFFFFFA4` | `SD_SELECT` | the selected slot, 0 to 15 | selects the slot in bits 3..0 |
| `0xFFFFFFA5` | `SD_LAST` | the number of the card's last sector while "ready" is 1, and 0 otherwise | is ignored |
| `0xFFFFFFA6` | `SD_SLOTS` | the number of slots of the system | is ignored |
| `0xFFFFFFA7` | `SD_BUFFER` | the address of the block of the buffer, `0xFFFB0000`, or 0 on a system without it | is ignored |
| `0xFFFFFFA8`–`0xFFFFFFAF` | `SD_BUF0`–`SD_BUF7` | word 8·c + k of the buffer, where c is `SD_CHUNK` and k is 0 to 7 | writes that word |

The commands, in bits 3..0 of a write to `SD_CSR`:

| Command | Name | What it does |
|---|---|---|
| 0 | Init | Starts the card in the selected slot up, reads its size, and clears "changed" |
| 1 | Read | Reads the sector `SD_LBA` into the buffer |
| 2 | Write | Writes the buffer to the sector `SD_LBA` |
| 3–15 | | Nothing. The write is ignored. |

The status, from a read of `SD_CSR`:

| Bit | Meaning |
|---|---|
| 0 | Busy: a command runs |
| 1 | Error: the last command failed, and `SD_ERROR` says why |
| 2 | Present: a card is in the selected slot |
| 3 | Ready: the card in the selected slot has been started up by Init |
| 4 | Changed: a card has been put into the selected slot since the last Init of it |
| 5 | Write-protected: the card's switch is set |
| 9..8 | The card's type while "ready" is 1: 1 SDSC, 2 SDHC or SDXC. 0 while "ready" is 0 |
| others | 0 |

The errors in `SD_ERROR`:

| Error | Meaning |
|---|---|
| 0 | None: the last command succeeded, or none has run since reset |
| 1 | No card is in the selected slot |
| 2 | The card is not ready: Read or Write before a successful Init |
| 3 | Timeout: the card did not answer |
| 4 | CRC: the data from the card was corrupted |
| 5 | The card reported an error |
| 6 | Write-protected: Write to a card whose switch is set |
| 7 | Out of range: Read or Write of a sector after `SD_LAST` |
| 8 | Init failed |

**The buffer.** It is 128 words, and each word holds 4 bytes, little-endian: byte 4n of the sector is bits 7..0 of word n, and byte 4n + 3 is bits 31..24. A program sees the buffer 8 words at a time, through `SD_BUF0`–`SD_BUF7`, and `SD_CHUNK` chooses which 8. FAT is little-endian, so a 32-byte directory entry is one chunk, with the file's size in `SD_BUF7`, and entry i of a sector of the FAT is word i mod 8 of chunk i / 8. For code from the wasm translator, a word of the buffer is one `i32` ([translator/WASM.md](../translator/WASM.md)).

**The block of the buffer.** The 128 words of the buffer are also a block of memory outside the I/O range, in the block for storage (§4):

| Address | Words | What |
|---|---|---|
| `0xFFFB0000`–`0xFFFB007F` | 128 | The buffer: word n at `0xFFFB0000` + n. |
| `0xFFFB0080`–`0xFFFB00FF` | 128 | Reserved for storage. In the emulator they are ordinary memory. |

- **The same buffer.** Word n of the block is the word that `SD_BUF0`–`SD_BUF7` show as word n mod 8 of chunk n / 8. A write through one is read through the other. An access to the block neither uses nor changes `SD_CHUNK`.
- **`SD_BUFFER` tells.** It reads the block's address, `0xFFFB0000`, on a system with the block, and 0 on one without it (§8), where the addresses reach whatever the system has there otherwise. A program or a host reads it once, and at 0 it uses the chunks. The address is the same on every system that has the block.
- **An instruction fetch** from the block reads 0 in the emulator, and on a board may read the memory that the address aliases (§8, **Aliasing**). A program image has no words there.

**No side effects on a read.** A read of any of the 16 words changes nothing, and a write does only what the table says. So the debug link reads and writes them as the processor does, with no rule of its own ([DEBUG.md §3](DEBUG.md#3-requests-and-answers)). The same holds for the block of the buffer: a read of it changes nothing, and a write writes the word. A host reads a sector with a write of `SD_LBA`, the command, reads of `SD_CSR` until busy is 0, and one read of the 128 words of the block: 4 requests. It writes one with one write of the block before the command. Where `SD_BUFFER` reads 0, it uses 16 writes of `SD_CHUNK` instead, each followed by a read or a write of the 8 words at `SD_BUF0`: 35 requests.

**Busy.**

- A program waits for busy to be 0 before it starts a command, and after one.
- A read of `SD_CSR` after the write that starts a command returns busy 1 until the command has ended. When busy reads 0, the buffer, `SD_ERROR`, and the status are those of the finished command.
- In the emulator, and in the simulation of the FPGA core, a command ends in the write that starts it, so busy never reads 1. On a board a Read takes about a millisecond, and an Init up to hundreds. A program that waits for busy runs the same on both.
- While busy is 1, the buffer is not defined, and a write to `SD_CSR`, `SD_LBA`, `SD_SELECT`, `SD_BUF0`–`SD_BUF7`, or the block of the buffer is ignored. `SD_CHUNK` can be written at any time, and no command changes it.
- Every command ends: the controller has a timeout for each step of the protocol, so busy does not stay 1.

**Commands.**

- Each command sets `SD_ERROR`, and the error bit is 1 when `SD_ERROR` is not 0.
- A command checks, in this order, that a card is in the selected slot (error 1); for Read and Write, that the card is ready (2) and that `SD_LBA` is at most `SD_LAST` (7); and for Write, that the card is not write-protected (6). A command that fails a check changes nothing else.
- An Init that finds a card clears "changed". If it succeeds, it sets "ready" to 1, the type, and `SD_LAST`; if it fails, "ready" is 0.
- Read and Write leave "ready" as it is. A failed Read leaves the buffer not defined. A failed Write leaves the sector on the card not defined.
- `SD_LBA` is always a sector number, also for an SDSC card, whose byte addresses the controller computes. `SD_LAST` is the last sector's number, not the count, so that a card of 2 TB, 2³² sectors, fits.

**Slots.**

- `SD_SLOTS` is the number of slots that the system has, fixed when it is built, whether or not a card is in them. An empty slot counts.
- A change of `SD_SELECT` takes effect at once. The status then shows the other slot, and "ready" is 0 until an Init of it, as the slots may share one controller. A slot at or above `SD_SLOTS` shows no card, and every command on it fails with error 1.
- When a card is taken out, "ready" falls to 0. When one is put in, "changed" is set. Both stay so until the next Init of the slot.
- A slot whose card detect does not work shows "present" as 1 at all times, "write-protected" as 0, and "changed" only after reset. A command on it with no card fails with error 3 or 8. §8 says which systems have such a slot.

**Reset.** Reset, which a start of the processor gives the devices ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), lets a Write that has begun finish, so that no sector on the card is torn, and abandons any other command. The Write finishes on its own slot, and reports nothing. Then, or when that Write ends, the controller is idle, with slot 0 selected, `SD_CHUNK`, `SD_LBA`, and `SD_ERROR` 0, the error bit and "ready" 0, and "changed" set if a card is present. The buffer is not defined, and `SD_BUFFER` reads as before. Busy may read 1 after reset for as long as the Write takes, so a program waits for busy before its first command, as before any other.

**The debug link.** Nothing but reset affects the controller. It runs while the processor is held, paused, or halted, so a host can read and write the card then. A host that does so while a program is paused can restore `SD_CHUNK`, `SD_LBA`, `SD_SELECT`, and the buffer, which it can read first, as reads have no side effects. A host that uses the block of the buffer does not move `SD_CHUNK`, so it restores `SD_LBA`, `SD_SELECT`, and the buffer alone, the buffer with one read and one write. It cannot restore `SD_ERROR` and the error bit, which its own commands overwrite, nor "ready" and "changed", which an Init or a change of slot changes. So a host that uses the card of a paused program uses only the program's slot, does no Init, waits for the program's command to end before it starts, and lets its own end before the program goes on. The one exception is a card that is present, and neither ready nor changed. A host may do an Init of it, and then select another slot and the program's again, which leaves "ready" 0 and "changed" 0, as the program had them. The program then does its own Init, as it would have. A host that has written the card of a paused program leaves it in this state when it selects another slot and the program's again to make the program mount the card again, and the exception lets that host read the card again before the program has. While the processor is held or has halted, a host may do anything, since the program starts again from reset.

**The emulator.** `niceemu --sd0 FILE --sd1 FILE` gives a slot an image file, which holds the card's sectors in order. The emulator refuses to start with an image that is empty, or whose size is not a multiple of 512 bytes.

- The emulator has the block of the buffer with any images or none, as it has the controller, so `SD_BUFFER` reads `0xFFFB0000`. No option makes the block memory: the simulation of the FPGA core has it too.
- The emulator always has 2 slots, as the MEGA65 does, so `SD_SLOTS` is 2 with any images or none, and `--sd1` alone puts a card in slot 1 and leaves slot 0 empty.
- A card is present when its image is given. Its type is 2, SDHC, `SD_LAST` is the image's size in sectors minus 1, and it is write-protected when the file cannot be written.
- "Changed" is set at the start, so a program does the Init that it does on a board. There is no way to take a card out.
- A Write goes to the file at once.

Without an image, a program sees what it sees on a MEGA65 with both slots empty: `SD_SLOTS` is 2, "present" is 0, and every command fails with error 1.

## 6. Network station

A system that serves the debug link over TCP ([DEBUG.md §7](DEBUG.md#7-transports)) maps the registers of its network station at `0xFFFFFFB0`–`0xFFFFFFBF`. A program sees the station's addresses, its counts of frames, and the state of the link. A board fills them from its Ethernet hardware. The emulator has no Ethernet, and gives each word a meaning it can keep.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFFB0` | `NET_IP` | the IP address, the first byte in bits 31..24: `0xC0A80141` is 192.168.1.65 | sets the IP address |
| `0xFFFFFFB1` | `NET_MAC_HI` | the first two bytes of the MAC address in bits 15..0, and 0 in bits 31..16 | sets them to bits 15..0 |
| `0xFFFFFFB2` | `NET_MAC_LO` | the last four bytes of the MAC address, the first in bits 31..24 | sets them |
| `0xFFFFFFB3` | `NET_RX_GOOD` | the good frames received | is ignored |
| `0xFFFFFFB4` | `NET_RX_BAD` | the bad frames received, and the good ones that were dropped | is ignored |
| `0xFFFFFFB5` | `NET_TX` | the frames sent | is ignored |
| `0xFFFFFFB6` | `NET_STATUS` | the status below | is ignored |
| `0xFFFFFFB7`–`0xFFFFFFBF` | | 0 | is ignored |

`NET_STATUS`:

| Bits | What |
|---|---|
| 31 | 1 while a host is connected to the link over TCP |
| 30..16 | 0 |
| 15..0 | the TCP port on which the system serves the link |

**On a board.** The station answers ARP requests for its IP address and pings to it, and serves the link on the port of `NET_STATUS`. With the IP address at 0 it answers nothing, so a board on a network stays silent until a program or the link gives it an address. The counts wrap at 2^32. The board's documentation says what makes a frame good or bad. The frames that the station does not serve go to the port of §7, if the system has one, and are dropped otherwise.

**A write of an address.** On a board, a write to `NET_IP`, `NET_MAC_HI`, or `NET_MAC_LO` breaks the connection of a host, and a reply that is going out.

**Reset.** A reset of the system sets the IP address to 0, the MAC address to 02:4E:49:43:45:00, and the counts to 0. Unlike the other devices, the station is not reset by a start of the processor ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), nor by the link's clear, so that a host connected over TCP keeps its connection through a start, and a program finds the addresses that an earlier one set. The MAC address is a locally administered one. Two systems on one network need different ones.

**The emulator.**

- `NET_IP`, `NET_MAC_HI`, and `NET_MAC_LO` are registers with the reset values above, which keep what a program writes. The emulator serves the link where `--link` says, whatever `NET_IP` holds, and a write closes no connection.
- The counts read 0, also for the frames of §7.
- `NET_STATUS` gives the port of `--link`, and bit 31 while a host is connected to it. Without `--link` it reads 0.
- The emulator's reset is its launch: the registers keep their values for as long as it runs.

Bit 31 of `NET_STATUS` changes when a host connects, which depends on the host, so a program whose result depends on it does not run the same each time.

## 7. Ethernet frames

A system with a network station (§6) may map a port for Ethernet frames at `0xFFFFFFC0`–`0xFFFFFFCF`, through which a program sends and receives frames of its own. A program that does DHCP, DNS, NTP, or TFTP builds and parses the frames itself. The station keeps the frames it serves: the ARP requests for its IP address, the pings to it, and the TCP of the debug link. Every other frame that the station receives for its MAC address, or for everyone, goes to the program.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFFC0` | `ETH_CSR` | the status below | sets "enabled" to bit 0, and "no broadcasts" to bit 3 |
| `0xFFFFFFC1` | `ETH_RX_LEN` | the length in bytes of the frame at the head of the queue, and 0 when the queue is empty | releases that frame |
| `0xFFFFFFC2` | `ETH_TX_LEN` | 0 | sends the first N bytes of the frame in the send buffer, where N is the value written |
| `0xFFFFFFC3` | `ETH_CHUNK` | the chunk in bits 5..0, and the buffer in bit 8 | sets them to bits 5..0 and bit 8 |
| `0xFFFFFFC4` | `ETH_DROPPED` | the frames dropped because the queue had no room for them | is ignored |
| `0xFFFFFFC5`–`0xFFFFFFC7` | | 0 | is ignored |
| `0xFFFFFFC8`–`0xFFFFFFCF` | `ETH_BUF0`–`ETH_BUF7` | word 8·c + k of the buffer that bit 8 of `ETH_CHUNK` selects, where c is the chunk and k is 0 to 7 | writes that word of the send buffer |

The status, from a read of `ETH_CSR`:

| Bit | What |
|---|---|
| 0 | Enabled |
| 1 | A frame waits: `ETH_RX_LEN` is not 0 |
| 2 | Busy: a frame is being sent |
| 3 | No broadcasts: a frame to `FF:FF:FF:FF:FF:FF` does not enter the queue |
| 31..4 | 0 |

A program writes 0 to bits 31..4, 2, and 1 of `ETH_CSR`. Bit 1 is reserved.

**Enabled.** While "enabled" is 0, the queue is empty, no frame enters it, and a write of `ETH_TX_LEN` sends nothing, so a program that does not use the network sees no frame and sends none. The station answers as it does without the port. A write of `ETH_CSR` with bit 0 at 0 empties the queue and sets `ETH_DROPPED` to 0. So a program that sets "enabled" gets no frame from before.

**No broadcasts.** While bit 3 is 1, a frame to `FF:FF:FF:FF:FF:FF` does not enter the queue, and `ETH_DROPPED` does not count it, also when the queue has no room for it. The frames to other MAC addresses are not counted either. The station serves what it serves before the queue: the ARP requests for `NET_IP` are broadcasts, and it still answers them, so the system stays reachable. A frame that waits in the queue stays, also a broadcast that entered before the bit was set. A write of `ETH_CSR` sets the bit to its bit 3, so a program that writes 1 to enable the port clears the bit, and one that wants it writes 9. A system without the bit reads 0 in bit 3 after a write of 9, so a program finds out, and goes on with the broadcasts. A system with the bit has the queue in chunks below, so the bit also tells a program which queue it has.

Most broadcasts are the ARP requests of other hosts for other hosts, of no use to a program that has its address. The answers to a program's own ARP requests come to its MAC address, and so do the OFFER and the ACK of a DHCP server, unless the client asked for a broadcast with the flag. But a server's NAK is always a broadcast (RFC 2131 §4.1), and so is a datagram to 255.255.255.255 or to the network's broadcast address. So a program clears the bit while it waits for an answer of DHCP, and while it has a port open for datagrams to everyone.

**The queue.** It is a RAM of 2048 words, as 256 chunks of 8 words, the chunks of `ETH_CHUNK`, on every system. The frames lie one after the other, around the end of the RAM, and each starts with a chunk. A frame of N bytes takes (N + 33) / 32 chunks, rounded down: 1 for 14 to 30 bytes, 2 for 31 to 62, and 48 for 1503 to 1514. A frame enters at the tail when the station has received the whole frame, if the chunks that it takes are free. Otherwise it is dropped, and `ETH_DROPPED` counts it, also when a shorter frame after it fits. A release frees the chunks of the frame at the head. `ETH_RX_LEN` gives the length of the frame at the head, and a write of `ETH_RX_LEN`, of any value, releases it, so the next one takes its place. A write of `ETH_RX_LEN` while the queue is empty is ignored. The FPGA implementation counts the free chunks as a frame begins to arrive, since it writes the frame into those alone, so a release while a frame arrives makes room only for the frames after it. In the emulator a frame arrives whole, at once. A frame is 14 to 1514 bytes long, without the FCS. The station drops longer frames, and frames with a bad FCS, before the queue. `ETH_DROPPED` wraps at 2^32. No register tells the size of the queue. What it holds:

| Frame | Chunks | Frames |
|---|---|---|
| 1514 bytes, the longest | 48 | 5 |
| 566 bytes, 512 bytes of TCP's data | 18 | 14 |
| 66 bytes, an ACK with timestamps | 3 | 85 |
| 60 bytes, the shortest on the wire | 2 | 128 |

**Sending.** A write of N to `ETH_TX_LEN`, with N from 14 to 1514, sends the first N bytes of the frame in the send buffer, and busy reads 1 until the frame is sent. The station adds the FCS, and pads a frame of fewer than 60 bytes with zeros to 60. A write of any other N sends nothing. While busy is 1, a write of `ETH_TX_LEN` or of the send buffer is ignored. A program waits for busy to be 0 before it writes the next frame. In the emulator, and in the simulation of the FPGA core, a frame is sent in the write of `ETH_TX_LEN`, so busy never reads 1.

**The buffers.** There are two: the frame at the head of the queue, and the send buffer, which bit 8 of `ETH_CHUNK` selects, 0 for the queue and 1 for the send buffer. A program sees the selected one 8 words at a time, through `ETH_BUF0`–`ETH_BUF7`, and bits 5..0 of `ETH_CHUNK` choose which 8. A frame with its offset is at most 379 words, so it fits in chunks 0 to 47. A chunk of 48 to 63 reads 0 and ignores writes, as does the queue's buffer while the queue is empty. A write to the queue's buffer is ignored. A copy of a received frame into the send buffer changes bit 8 for each chunk.

Each word holds 4 bytes, big-endian, in network order as `NET_IP` has them: byte 4n of the buffer is bits 31..24 of word n, and byte 4n + 3 is bits 7..0. A frame starts at byte 2 of its buffer. Bytes 0 and 1 are not part of it: they read 0 in the queue's buffer, and the station does not send them from the send buffer. The lengths do not count them. With the offset, the fields of a frame fall on words:

| Word | What |
|---|---|
| 0 | The destination MAC address's first two bytes in bits 15..0, as `NET_MAC_HI` has them |
| 1 | Its last four bytes, as `NET_MAC_LO` has them |
| 2, 3 | The source MAC address, and the EtherType in bits 15..0 of word 3 |
| 4 | The first word of an IPv4 header |
| 7, 8 | The IPv4 source and destination addresses, as `NET_IP` has them |
| 9 | The UDP source port in bits 31..16 and the destination port in bits 15..0 |
| 11 | The first word of a UDP payload |

In the queue's buffer, the bytes after the frame's last byte are not defined. The send buffer keeps what a program writes to it, also through a start of the processor. It is 0 after a reset of the system.

**No side effects on a read.** A read of any of the 16 words changes nothing. So the debug link reads and writes them as the processor does ([DEBUG.md §3](DEBUG.md#3-requests-and-answers)). A host that reads the frames of a paused program restores `ETH_CHUNK` before the program goes on. A write of `ETH_CSR`, `ETH_RX_LEN`, or `ETH_TX_LEN` changes what the program sees.

**Reset.** Reset, which a start of the processor gives the devices ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), sets "enabled" and "no broadcasts" to 0, empties the queue, and sets `ETH_DROPPED` and `ETH_CHUNK` to 0. A frame being sent finishes first, so busy may read 1 after reset. The station is not reset (§6), and goes on answering on its own.

**The emulator.** The emulator has no Ethernet. Its frames come from a file or a UDP socket, and go to a file or the socket, with these options:

- `--eth-in FILE`: the frames that the station receives, one per line, each byte as two hex digits. Spaces between bytes are allowed, a `#` starts a comment that runs to the end of the line, and a line with no bytes is skipped. A line may start with `N:`, a decimal number and a colon: the frame then waits until the program has sent N frames since the emulator started. The lines are taken in order. At each write of `ETH_CSR` that sets "enabled" from 0 to 1, and each write of `ETH_TX_LEN` that sends a frame, every next line whose N has been reached arrives at the station, which serves it or passes it to the queue, where it is dropped and counted if it does not fit. The lines that arrive at a write of `ETH_CSR` see "no broadcasts" as that write leaves it. So a run is the same each time, and a test fills the queue on purpose with lines that enter at once.
- `--eth-out FILE`: the frames sent, the program's and the station's, one per line, each byte as two hex digits with a space between bytes, without the padding to 60 bytes. A line of `--eth-out` is a valid line of `--eth-in`.
- `--eth-udp [ADDR:]PORT` and `--eth-peer [ADDR:]PORT`, which go together: each frame travels as one UDP datagram, as QEMU's `-netdev socket,udp=` does. The emulator receives on PORT of ADDR and sends to the peer's, with ADDR 127.0.0.1 by default for both, written as for `--link` ([DEBUG.md §7](DEBUG.md#7-transports)). A datagram from any address arrives at the station when the emulator next looks, so a run over the socket is not the same each time. A datagram of fewer than 14 or more than 1514 bytes is dropped. Frames sent go to the peer padded to 60 bytes, as on the wire. Two emulators, each the other's peer, are two systems on one network. On Linux, `emulator/tools/nicetap.py` is a peer that joins the socket to a TAP device, and so to a real network ([emulator/README.md](../emulator/README.md#a-real-network)).

The emulator refuses to start with a line of `--eth-in` that is not hex, or that has fewer than 14 or more than 1514 bytes. Without `--eth-in` and `--eth-udp`, no frame enters the queue. Without `--eth-out` and `--eth-udp`, the frames sent go nowhere.

The emulator's station serves the frames that a board's does, by the same rules, before the queue. While `NET_IP` is not 0, it answers an ARP request for `NET_IP` with an ARP reply, and a ping to it with an echo reply, which go out as frames the program sends do, but do not count toward N. It keeps TCP to `NET_IP` and the port of `NET_STATUS`, while that is not 0. It passes a frame to the queue only if its destination is `NET_MAC_HI` and `NET_MAC_LO`, or `FF:FF:FF:FF:FF:FF`, and drops the others without counting them. The queue keeps out a broadcast while "no broadcasts" is 1, as on a board.

## 8. Systems built on the FPGA core

A board that wraps the FPGA core, such as [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65), may differ from the emulator in the points below. Its own README has the details.

- **Core.** A board has the core of one release of this repository, and runs the programs of that release. NiceMonMEGA65 has the core of `V3.0`, with no interrupts and with the one-word `JMP`, `JMPR`, and `CALL` of [ISA.md §5.3](ISA.md), from its `V3.0` on (MJoergen/NiceMonMEGA65#169, MJoergen/NiceMonMEGA65#172). Its releases before that have the core of `V2.6` or older, where the three are reserved control words, so a program that niceasm of `V3.0` assembles halts there at the first one-word jump or call that it runs. In the same way, every release of NiceMonMEGA65 up to its `V3.4` has a core without the quick instructions of [ISA.md §5.4](ISA.md), which halts at the first one that it runs, and its `V3.5` has them (MJoergen/NiceMonMEGA65#232). `niceasm --long` and `nicebuild.py --long` write a program that runs there and on the core of `V3.5`.
- **Reserved words.** `0xFFFFFF02`–`0xFFFFFF07`, `0xFFFFFF11`–`0xFFFFFF1F`, `0xFFFFFF80`–`0xFFFFFF86`, `0xFFFFFF90`–`0xFFFFFF9F`, and `0xFFFFFFD0`–`0xFFFFFFFF` are reserved for I/O. A board may use them if it documents them. A system without the clock of §10 has nothing at `0xFFFFFF46`–`0xFFFFFF49`. The emulator treats all these words as ordinary memory for data accesses, and only instruction fetches read 0 ([ISA.md §8.3](ISA.md)). NiceMonMEGA65 uses `0xFFFFFF80`–`0xFFFFFF87` for its screen registers, with the mode word of §1.10 at `0xFFFFFF87`, `0xFFFFFF90`–`0xFFFFFF9F` for its board's devices, and `0xFFFFFFD0`–`0xFFFFFFFF` for the debug registers of the link (**Debug link** below).
- **Screen.** A board's screen may be larger than the emulator's 80×32, or show fewer rows. NiceMonMEGA65's has 32768 words on the MEGA65, with 8192 more for the high-resolution mode from its `V4.1`, and 8192 on the Nexys4DDR. It shows all 32 rows from its `V3.2` (MJoergen/NiceMonMEGA65#183), 28 from its `V2.5` (MJoergen/NiceMonMEGA65#157), and 25 before, so a program written for 32 rows loses its last 4 on its `V2.5` to `V3.1`, or its last 7 before. Its debugger's strip goes over 4 of the program's rows while the debugger is up, the bottom 4 or the top 4, and its page over the other 28, and the program is not told. No register tells the rows. The runtime's `NICE_SCREEN_ROWS` is the 32 of §1.1, and a program for a system that shows another number takes it from that system's documents. The color format of §1.1 applies unchanged. The display offset belongs to the board. The emulator's window draws the cursor from the board's cursor registers (§1.4), but has no offset. A board may lack the chunky mode of §1.10, and then its mode word reads 0, so a program finds out (§1.10). A board that has it applies its display offset in the mode too. NiceMonMEGA65 has the mode on the MEGA65 from its `V2.3` (MJoergen/NiceMonMEGA65#144), with 160×128 pixels from its `V3.2`, 160×112 from its `V2.5` (MJoergen/NiceMonMEGA65#157), and 160×100 before, which cover its 32, 28, or 25 rows, so a program written for 128 rows of pixels loses its last 16 on its `V2.5` to `V3.1`, or its last 28 before. The Nexys4DDR, whose screen has 8192 words, has no mode: a write of 1 to its `0xFFFFFF87` writes 0, so a program finds no mode there. A board may lack the bitmap mode of §1.12 too, and then a write of 2 to its mode word writes 0, or the high-resolution mode of §1.13, and then a write of 3 writes 0. NiceMonMEGA65 has the high-resolution mode on the MEGA65 from its `V4.1` on (MJoergen/NiceMonMEGA65#255): a write of 3 to the mode word keeps 3, and the picture's 40960 words are at `0xFFFF0000`–`0xFFFF9FFF`, of which the last 8192, from `0xFFFF8000`, are a memory of their own. An instruction fetch from those 8192 reads the RAM that the address aliases (**Aliasing** below). On its releases before that, a write of 3 writes 0, and the screen's words end at `0xFFFF7FFF`. The Nexys4DDR does not have the mode: a write of 3 writes 0 there, and its screen's words end at `0xFFFF1FFF`. A board may have the high-resolution mode without the palettes of its rows (§1.13), and then a write with bit 10 to its mode word writes 0. NiceMonMEGA65 has none up to its `V4.1`, and its `0xFFFD3000`–`0xFFFD31FF` are not the table. NiceMonMEGA65 has the bitmap mode and its palette on the MEGA65, and the frame counter (§1.11) on the MEGA65 and the Nexys4DDR, from its `V3.2` on (MJoergen/NiceMonMEGA65#189). On its releases before that, `0xFFFFFF10` is RAM, and `0xFFFD2000`–`0xFFFD20FF` reach the RAM, which repeats through the address space. The Nexys4DDR has no mode, and its `0xFFFD2000`–`0xFFFD20FF` are RAM. A board may lack the sprites of §13, and then a write with bit 8 to its mode word writes 0. A board that has them applies its display offset to them too, and draws its debugger's strip over them. NiceMonMEGA65 has them on the MEGA65 from its `V3.2` on (MJoergen/NiceMonMEGA65#190). On its releases before that, a write with bit 8 writes 0, and `0xFFFD0000`–`0xFFFD7FFF` reach the RAM. The Nexys4DDR has no block RAM to spare for them: there a write with bit 8 writes 0, and the block is RAM. A board may lack the attributes of §1.1, and then a write with bit 9 to its mode word writes 0. NiceMonMEGA65 has the underline (bit 8) and the blink (bit 20) of §1.1 from its `V3.4` on, on the MEGA65 and the Nexys4DDR, once bit 9 of the mode word is set, and the mode word keeps bit 9 on the Nexys4DDR too (MJoergen/NiceMonMEGA65#202). Its releases up to its `V3.3.1` have none: on the MEGA65 a write with bit 9 writes 0, and on the Nexys4DDR `0xFFFFFF87` reads 0, so a program finds none. A board may have the sprites without bit 13 of the control word (§13.1), 8 bits a pixel, and then the bit reads 0, or without any of the bits 13..8, and then a control word keeps bits 31 and 6..0 alone, so a program finds out (§13.3). It may also have them without the width and the height, bits 27..14, which then read 0, and NiceMonMEGA65 has neither up to its `V4.1`. NiceMonMEGA65 has bits 12..8 on the MEGA65 from its `V3.4` on, the mirror and the magnification in x and in y, and the priority behind the foreground (MJoergen/NiceMonMEGA65#205), and bit 13 from its `V3.5` on (MJoergen/NiceMonMEGA65#233). Its releases up to its `V3.3.1` have the sprites without the bits, and its `V3.4` without bit 13.
- **Console input.** A UART or a keyboard feeds the same console at `0xFFFFFF00`, with the same bits (§1.2). A break on the UART may end the line's input: the UART's bytes are then dropped until the next start, and a read returns `0x200` once the FIFO is empty, but the keyboard's bytes still go into the FIFO, and a read returns them. So a monitor that a host leaves keeps running on the keyboard, and a program that reads until the end still ends with the host's input. A keyboard sends no break. A board's keyboard gives the bytes of the window's keys (§1.5), and may have more keys.
- **Input FIFO.** A system's input FIFO may lose bytes. NiceMonMEGA65 drops a UART byte that arrives when the FIFO is full, with the link's `o` notice ([DEBUG.md §4](DEBUG.md#4-notices)), or after a break. Over a transport with flow control, such as TCP, the byte waits up to 50 ms for room first ([DEBUG.md §1](DEBUG.md#1-the-byte-stream)). Input that arrives while the processor is held or has halted is dropped, as by `niceemu --link`, and input that arrives while it is paused waits in the FIFO ([DEBUG.md §1](DEBUG.md#1-the-byte-stream)). A keyboard byte waits until the FIFO has room for two, so that a UART byte still finds room.
- **SD card slots.** A system without an SD card controller has nothing at `0xFFFFFFA0`–`0xFFFFFFAF`. The MEGA65 has 2 slots: the microSD slot at the back, and the full-size slot underneath, the only one with write protect, whose card detect does not work on the R3 (§5). NiceMonMEGA65 numbers them 0 and 1 (MJoergen/NiceMonMEGA65#55). The Nexys4DDR has 1, its microSD slot. A system with the controller may leave out the block of the buffer of §5, and then its `SD_BUFFER` reads 0, and `0xFFFB0000`–`0xFFFB00FF` reach what it has there otherwise. NiceMonMEGA65 has the block from its `V3.4` on, on the MEGA65 and the Nexys4DDR (MJoergen/NiceMonMEGA65#215): its `SD_BUFFER` reads `0xFFFB0000`, the buffer is at `0xFFFB0000`–`7F`, and the block's other words, `0xFFFB0080`–`FF`, read 0 and take no write. Its releases up to its `V3.3.1` have no block: their `SD_BUFFER` reads 0, and the block's addresses reach the RAM, which repeats through the address space (**Aliasing** below), so a host that took the block for granted would read and write the program's memory there.
- **Network station.** A system that serves the debug link only on a UART, or not at all, has nothing at `0xFFFFFFB0`–`0xFFFFFFBF`. NiceMonMEGA65 has the station of §6 there, on the MEGA65 and the Nexys4DDR (MJoergen/NiceMonMEGA65#78).
- **Ethernet frames.** A system without a network station, or without the port, has nothing at `0xFFFFFFC0`–`0xFFFFFFCF`. NiceMonMEGA65 has the port, on the MEGA65 and the Nexys4DDR (MJoergen/NiceMonMEGA65#82), with a network stack in its ROM. "No broadcasts" and the queue in chunks of §7 are in the port itself, `hdl/src/eth_regs.vhd`, so a board has both with the core of `V3.4`. From its `V3.4` on, NiceMonMEGA65's monitor sets "no broadcasts" but during DHCP and while its UDP endpoint is open, and a poll takes up to 16 frames of the queue in chunks (MJoergen/NiceMonMEGA65#213). Its releases up to its `V3.3.1` have an older core, and neither: there bit 3 of `ETH_CSR` reads 0 after a write of 9, and the queue holds 4 frames of any length.
- **Clock.** A system may leave out the clock of §10, or set it at a reset of the system from a source of its own (§10). NiceMonMEGA65 has the clock, on the MEGA65 and the Nexys4DDR, reset only by a reset of the system. The MEGA65 has a real-time clock with a battery, on I2C, which keeps local time, as the MEGA65 core sets it. The monitor in NiceMonMEGA65's ROM sets the clock from it at its start, in that local time, when the clock has not been set and the real-time clock has not lost its time, and its command `time` writes the real-time clock too (MJoergen/NiceMonMEGA65#105). The clock then keeps the offset it started with, so it follows a change of daylight saving time only after a reset of the system, or when `time` sets it. So on the MEGA65 "set" is 1 after the ROM's start, unless the real-time clock lost its time. The Nexys4DDR has no real-time clock, and there "set" stays 0 until a program sets the clock.
- **Byte windows.** A system may leave out the windows of §9. Then a program translated to use them does not run there. NiceMonMEGA65 has them (MJoergen/NiceMonMEGA65#90), on the MEGA65 and the Nexys4DDR, in its RAM, and in its ROM while the ROM is shown. There a read of a byte or a halfword takes a cycle more than a read of a word, for the timing at 100 MHz, which does not change the step counts. An instruction fetch from a window reads the memory that the address aliases (**Aliasing** below): on NiceMonMEGA65 from its `V3.4` on, always its RAM, and never the ROM.
- **FPU.** A system may leave out the FPU of §11. Then it has nothing at `0xFFFFFF88`–`0xFFFFFF8F`, and runs integer programs only: the float library, `runtime/float_fpu.nasm`, uses the FPU. A program that nicewasm translates looks for the FPU at start-up, if it uses floats or a function of `math.h` that the float library holds, and traps with code 9 when it finds none ([WASM.md](../translator/WASM.md), Start-up). The check writes `0xFFFFFF88`, `0xFFFFFF8C`, and `0xFFFFFF8D` before it reads `0xFFFFFF8D`. A program written in assembly that joins `runtime/float_fpu.nasm` does not look for the FPU: on a system without one it reads what the system has at those words, and computes wrong results. NiceMonMEGA65 has the FPU from its `V2.2` on, on the MEGA65 and the Nexys4DDR (MJoergen/NiceMonMEGA65#136). Its releases before that have none, and their screen registers are at those words, so a program that uses floats does not run there.
- **Sound.** A system may leave out the sound of §12. Then it has nothing at `0xFFFFFF08`–`0xFFFFFF0F`, and a program finds that out from `OPM_STATUS`, whose bits 31..16 read `0x2151` only where the sound is (§12.1). A system with the sound may leave out its sample player (§12.7), whose words then read 0. A system that has the sound mixes the samples and converts them to the rate of its output (§12.3). NiceMonMEGA65 has the sound from its `V3.1` on (MJoergen/NiceMonMEGA65#176): the synthesizer and the sample player on the MEGA65, and the synthesizer alone on the Nexys4DDR, where the player's words read 0. On its releases before that, `0xFFFFFF08`–`0xFFFFFF0F` are memory.
- **Keys.** A system may leave out the bitmap of the keys held down of §14, and a program finds that out from its signature (§14.3). A system with it shows the keys of its keyboard there, by their USB HID usage IDs, and may not show every combination of keys held at once (§14.1). NiceMonMEGA65 has it from its `V3.2` on, on the MEGA65 and the Nexys4DDR (MJoergen/NiceMonMEGA65#191). On its releases before that, `0xFFFC0000`–`0xFFFC00FF` reach the RAM, which repeats through the address space (**Aliasing** below), so the signature reads back what was written. A system may leave out the host's keys (§14.1), and then ignores the host's write, as NiceMonMEGA65's releases up to its `V3.3.1` do. From its `V3.4` on, a host on the debug link holds keys down there with a write to `0xFFFC0000`–`07`, ORed with those of the keyboard (MJoergen/NiceMonMEGA65#216). The host's keys stay held when the host connects again, and a reset of the system releases them, where the emulator releases them at a new connection.
- **Joysticks.** A system may leave out the joysticks of §14, also if it has the keys, and a program finds that out from their signature (§14.3). One with a single joystick shows 0 for the other. A system may leave out the host's joysticks, and then ignores the host's write. NiceMonMEGA65 has no joysticks up to its `V4.1`: on the releases that have the keys, `0xFFFC0009`–`0xFFFC00FF` read 0 and take no write.
- **Random numbers.** A system may leave out the generator of §15, and its `0xFFFFFF52` then reads 0, so a program finds out. A system with it feeds the generator from sources of its own, the times of its events and the noise of a source, and its documents say which, and what its `NOISE` at `0xFFFFFF53` holds (§15). A system without a source of noise reads 0 there, as the emulator does. NiceMonMEGA65 has the generator from its `V3.4` on, on the MEGA65 and the Nexys4DDR, fed by its events (MJoergen/NiceMonMEGA65#211) and by the FPGA's XADC, which reads the FPGA's temperature sensor about a million times a second, and whose low 8 bits of each reading the generator takes (MJoergen/NiceMonMEGA65#230). There bits 31..16 of `NOISE` are a count of the readings, and bits 15..0 the last reading, whose top 12 bits are the XADC's. The board reads its first instruction about 10 ms after the XADC starts, which by then has read the sensor about 10,000 times. Its releases up to its `V3.3.1` have no generator, and their word reads 0 from its `V1.9` on. On its releases before that, the word is a fetch statistic of its core, but those have the core of `V2.6` or older, and do not run the programs of this release (**Core** above).
- **ROM.** A system may map a ROM at 0 that it can hide, so that a program loads at 0 as in the emulator. A program under a monitor in the ROM is at `0x40000` ([runtime/ABI.md](../runtime/ABI.md), Programs under a monitor), which is the RAM's first word with up to 256K words that repeat (**Aliasing** below), so it has the RAM under the ROM too, with the ROM shown.
- **Memory map.** A register whose write changes what memory an address reaches, such as one that hides the ROM, follows [ISA.md §8.2](ISA.md): a board names it in its documents, and the next instruction runs from the memory that the write left. A board builds the pipelined core with the generics `G_MAP_BASE` and `G_MAP_MASK` set to such registers ([hdl/README.md](../hdl/README.md#integrating-the-core)). The emulator has no such register. NiceMonMEGA65 has none from its `V4.0` on (MJoergen/NiceMonMEGA65#238): `0xFFFFFF9D` is reserved and reads 0, and a program is at `0x40000`, with the ROM shown. Only a host hides the ROM, with bit 3 of the debug link's control register ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)). Its `V3.1` to `V3.5` have a register at `0xFFFFFF9D`, which hides the ROM (MJoergen/NiceMonMEGA65#177), and its `V3.2` to `V3.5` build the core with the generics set to it (MJoergen/NiceMonMEGA65#188). On its `V3.1`, a program reaches the words that the write changes with a jump, a call, or a return, at least six instructions after the write.
- **Font.** A board that shows the screen on a display draws it from the font of §1.8, with the same font RAM, character ROM, and base, and its clear makes the font RAM and the base 0. An instruction fetch from `0xFFFE0000`–`0xFFFE3FFF` may reach the board's RAM there instead, as an alias (**Aliasing** below). NiceMonMEGA65 has the font RAM, the character ROM, and the base from its V1.6 (MJoergen/NiceMonMEGA65#71), on the MEGA65 and the Nexys4DDR; there an instruction fetch from the range reads the RAM it aliases. Its ROM has the blocks and arrows of §1.8 at `0x80`–`0x99` from its `V2.6` on (MJoergen/NiceMonMEGA65#171). In its releases before that they are blank, and `0xFFFE3000` reads 0.
- **Debug link.** A board may serve the debug link of [DEBUG.md](DEBUG.md) on its UART, or over TCP as the emulator does. Its debug registers at `0xFFFFFFD0`–`0xFFFFFFFF` are for the link only, so a program's data accesses there go to whatever the board has there otherwise. NiceMonMEGA65 serves the link in version `0x10`, major 1, from its `V3.0` on (MJoergen/NiceMonMEGA65#169). Its releases before that serve version 8, of major 0, and a host tool stops with a message on a major other than its own ([DEBUG.md §9](DEBUG.md#9-versions)): the tools of `V3.0` here work with the board from its `V3.0` on, and those of `V2.6` with the board before it.
- **Aliasing.** A system with 2^N words of RAM may decode only the low N address bits, so that the RAM repeats through the address space. Then the words of `0xFFFFFF02`–`0xFFFFFFFF` where it has no device or register alias the top words of the RAM, and the stack below `0xFFFFFF00` lands in them too. With 64K words they alias the RAM words `0xFF02`–`0xFFFF`, and `0xFFFF8000`–`0xFFFFFEFF` alias `0x8000`–`0xFEFF`; with 128K words, `0x1FF02`–`0x1FFFF` and `0x18000`–`0x1FEFF`. On a system with the high-resolution mode of §1.13, `0xFFFF8000`–`0xFFFF9FFF` are words of the picture, and not of the RAM. So with 128K words and the mode, as on the MEGA65 from NiceMonMEGA65's `V4.1` on, the RAM's words there are `0xFFFFA000`–`0xFFFFFEFF`, which alias `0x1A000`–`0x1FEFF`: the 24320 words of stack of §1.13. That is a property of the system, not a bug. A system may repeat its RAM but not its ROM. NiceMonMEGA65's ROM is at the first words of the address space alone from its `V3.4` on (MJoergen/NiceMonMEGA65#210), and in its releases before that repeats with the RAM. It is at `0x0000`–`0xFFFF` on the MEGA65 from its `V4.0` on (MJoergen/NiceMonMEGA65#238), and at `0x0000`–`0x7FFF` before that and on the Nexys4DDR. So while the ROM is shown, the RAM under it is also at the RAM's size plus the address, from `0x20000` on the MEGA65 and from `0x10000` on the Nexys4DDR, and on both from `0x40000`, where a program is. An instruction fetch from the fonts or a byte window there reads the RAM that the address aliases, and never the ROM. A system with the byte windows of §9 decodes the top four address bits for them first. A program learns the size from the system's documentation, or from a register in the system's own range (**Reserved words** above) if it has one. NiceMonMEGA65 has 64K words on the Nexys4DDR and 128K on the MEGA65, and a read-only word at `0xFFFFFF9E` that returns the RAM's words, which reads 0 in the emulator, where there is no limit (MJoergen/NiceMonMEGA65#68).

## 9. Byte windows

The memory is word-addressed (ISA §1.1), but code translated from wasm
holds byte addresses ([translator/WASM.md](../translator/WASM.md)). Five
windows let a data access take a byte address. A data access to an
address A whose top four bits are 1 to 5 reaches the word
W = (A >> 2) AND `0x03FFFFFF` of the memory. Byte b of a word is its
bits 8b + 7 to 8b, as in WASM.md, and halfword h is its bits 16h + 15 to
16h.

| Addresses | Window | A read returns | A write changes |
|---|---|---|---|
| `0x10000000`–`0x1FFFFFFF` | Word | Word W. | Word W. |
| `0x20000000`–`0x2FFFFFFF` | Byte | Byte A mod 4 of W, zero-extended. | Byte A mod 4 of W, to bits 7..0 of the value. |
| `0x30000000`–`0x3FFFFFFF` | Signed byte | Byte A mod 4 of W, sign-extended. | As the byte window. |
| `0x40000000`–`0x4FFFFFFF` | Halfword | Halfword bit 1 of A of W, zero-extended. | Halfword bit 1 of A of W, to bits 15..0 of the value. |
| `0x50000000`–`0x5FFFFFFF` | Signed halfword | Halfword bit 1 of A of W, sign-extended. | As the halfword window. |

So a program whose linear memory starts at word `MEMBASE` reads the byte
at byte address b with `MOVE R1, @0x20000000+4*MEMBASE[R2]`, with b in R2.
The word window ignores bits 1..0 of A, and the halfword windows bit 0,
so a word or a halfword through a window never straddles two words.

- **One access.** A read or a write through a window is one data access
  in the sense of ISA §8.2, and the counters of §3 count it once. A
  write changes only its byte or halfword, as one access: nothing
  can write the word between a read and a write of it.
- **The first 64M words.** W is below `0x04000000`, so a window reaches
  only words `0x00000000`–`0x03FFFFFF`, and never the I/O range, the
  screen, or the font.
- **No code.** An instruction fetch from `0x10000000`–`0x5FFFFFFF`
  reads 0 in the emulator, and on a board may read the memory that the
  address aliases (§8, **Aliasing**). A store through a window into
  instructions that the processor may have fetched leaves undefined which
  value runs (ISA §8.2): the pipelined core's check of
  [MICROARCH.md §5.5](MICROARCH.md#55-self-modifying-code) compares the
  address of the store, not the address of the word.
- **The debug link** reads and writes through the windows as the
  processor's data accesses do. A program image has no words in
  `0x10000000`–`0x5FFFFFFF`.

The emulator and the simulated memory of `hdl/sim` have the windows. A
board has them if it says so (§8).

## 10. Clock

The emulator and the FPGA implementation map a clock of the time of day at `0xFFFFFF46`–`0xFFFFFF49`, inside the block of the performance counters (§3). It keeps the time since the Unix epoch, 1970-01-01 00:00:00, as seconds and the microseconds within the second, in UTC, or in local time on a system that sets it from a source that keeps local time (§8). Time zones are for software. A program cannot tell UTC from local time by the clock; the system's documentation says which it keeps. On a system that keeps local time, `time()` returns local time, counted as seconds since the epoch, and a program that exchanges times with other machines, as network protocols do, is off by the offset of the time zone.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF46` | `CLOCK_USEC` | the microseconds within the second, 0 to 999999, and takes a snapshot of the seconds | sets the clock to the staged seconds and this many microseconds, and sets "set" |
| `0xFFFFFF47` | `CLOCK_SEC_LO` | bits 31..0 of the seconds' snapshot | stages bits 31..0 of the seconds |
| `0xFFFFFF48` | `CLOCK_SEC_HI` | bits 63..32 of the seconds' snapshot | stages bits 63..32 of the seconds |
| `0xFFFFFF49` | `CLOCK_STATUS` | "set" in bit 0, and 0 in bits 31..1 | clears "set", whatever the value |

- **Reading.** Read `CLOCK_USEC` first, then `CLOCK_SEC_LO` and `CLOCK_SEC_HI`. The read of `CLOCK_USEC` copies the seconds into the snapshot in the same instant, so the three give one time, even when a second ends between the reads.
- **Setting.** Write `CLOCK_SEC_LO` and `CLOCK_SEC_HI`, in either order, then `CLOCK_USEC`. The writes of the seconds only stage them, so the clock never shows a half-set time. The write of `CLOCK_USEC` sets the clock to the staged seconds and the microseconds written, at once, and sets "set" to 1. A value of 1000000 or more sets 999999. The staged seconds keep their value, so a second write of `CLOCK_USEC` sets the same second again.
- **"Set"** says that the clock holds a time: 0 after a reset of the system, and 1 once a program has set the clock, or the system has set it from a source of its own. A program that finds it 0 does not know the time. `time()` of the C library then returns -1.
- **It always runs.** The clock counts on while the processor is held, paused, or halted, and a start over the debug link (DEBUG.md §6) leaves it, its snapshot, the staged seconds, and "set" as they are. Only a reset of the system, when the FPGA is loaded or the emulator starts, sets them all to 0. So the time survives a start of a program, unlike the microsecond counter of §3. The seconds wrap from `0xFFFFFFFF_FFFFFFFF` to 0.
- The FPGA implementation counts the microseconds from its clock frequency, as the microsecond counter does (§3), but in every cycle.
- The emulator reads the host's clock of the time of day, plus an offset that a write sets, so a program that sets the clock sees the time it set run on. "Set" is 1 from the start, as the host knows the time. With `--step-time`, the clock instead counts the microseconds of the microsecond counter (§3), one for each step, a wait step of a skip included, or those of `--step-rate`, from 0 with "set" 0, so that a run reads the same each time. With `--no-cycle-counter`, the four words are memory, as are those of the cycle counter and the microsecond counter.
- A system may set the clock from a source of its own, such as a real-time clock with a battery, at a reset of the system, or by its ROM at its start after the reset, and then set "set" too (§8). It may take the time in local time when the source keeps it so.

To read the time into R3:R2 seconds and R1 microseconds:

                    MOVE    R1, @CLOCK_USEC
                    MOVE    R2, @CLOCK_SEC_LO
                    MOVE    R3, @CLOCK_SEC_HI

## 11. Floating-point unit

The emulator maps a floating-point unit, the FPU, at `0xFFFFFF88`–`0xFFFFFF8F`, and `--no-fpu` makes its words ordinary memory. The runtime's float library uses it, in `runtime/float_fpu.nasm`. The FPGA implementation has it too, in `hdl/src/fpu.vhd`. It holds a stack of up to 16 IEEE 754 binary64 values. A program pushes values, writes a command, and reads the result from the top of the stack. Phase 1 is the stack, the arithmetic, the conversions, and the decimal commands. Phase 2 is the functions, such as `SIN` and `LN`, of which those that §11.3 lists are defined.

X is the value on the top of the stack, Y the value below it, and the depth the number of values, 0 to 16. A 64-bit value takes two words, low word first, as in [ABI.md](../runtime/ABI.md) and the math unit (§2).

### 11.1 Registers

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF88` | `FPU_X_LO` | bits 31..0 of X | pushes a value with this word as bits 31..0, and 0 as bits 63..32 |
| `0xFFFFFF89` | `FPU_X_HI` | bits 63..32 of X | sets bits 63..32 of X to this word, and keeps bits 31..0 |
| `0xFFFFFF8A` | `FPU_X_S` | X rounded to binary32 | pushes this binary32 value, converted to binary64, which is exact |
| `0xFFFFFF8B` | `FPU_X_W` | X as a signed 32-bit integer, rounded toward zero and saturated | pushes this signed 32-bit integer, converted to binary64, which is exact |
| `0xFFFFFF8C` | `FPU_CMD` | 0 | runs the command (§11.3) |
| `0xFFFFFF8D` | `FPU_STATUS` | the depth, the flags, and the class of X (§11.2) | sets the flags to bits 11..8 of the value written |
| `0xFFFFFF8E` | `FPU_REL` | Y compared with X: `0xFFFFFFFF` (−1) if Y < X, 0 if Y = X, 1 if Y > X, and 2 if either is a NaN | is ignored |
| `0xFFFFFF8F` | | 0 | is ignored |

- **A read has no side effect.** It changes neither the stack nor the flags, so a memory dump of the I/O range changes nothing. Only a command pops. The values read depend only on X and Y, as the math unit's results depend only on its operands.
- **A push is two writes:** `FPU_X_LO` then `FPU_X_HI`. A write of `FPU_X_LO` alone pushes an unsigned 32-bit integer as raw bits, which the command `UTOF` (§11.3) then converts. A write of `FPU_X_HI` changes X in place, so no half of a value waits outside the stack, and an error between the two writes leaves a whole value behind.
- **A write sets no flag** but the stack fault (§11.4): a push onto 16 values, or a write of `FPU_X_HI` on an empty stack. Invalid, division by zero, and overflow are never set by a write, so a signaling NaN pushed through any of the four views sets no flag.
- **Through `FPU_X_S`.** A read rounds X to binary32 to nearest, ties to even, with subnormals. A NaN reads `0x7FC00000`. A value too large reads as an infinity of its sign. A write of a binary32 NaN pushes the canonical NaN.
- **Through `FPU_X_W`.** A read gives X rounded toward zero, `0x7FFFFFFF` for a larger X, `0x80000000` for a smaller X, and 0 for a NaN. This is wasm's `i32.trunc_sat_f64_s`. The class of X (§11.2) says whether it fits.
- **`FPU_REL`** compares as IEEE 754 does, so −0 = +0, and a NaN is unordered with every value. A missing Y or X is the canonical NaN (§11.4), so an empty stack reads 2.
- **An empty stack** reads as the canonical NaN, `0x7FF80000_00000000`, through `FPU_X_LO` and `FPU_X_HI`.
- **Waiting.** A command may take many cycles. While it runs, every access to the FPU waits until it ends, but a read of `FPU_CMD`: that returns 0 whether a command runs or not, so it need not wait. So software never needs to wait for a result, and no value read depends on time: a program reads the same values in the emulator, where a command takes no time, and on the FPGA.
- Reset sets the depth to 0 and the flags to 0.

### 11.2 Status

| Bits | What |
|---|---|
| 4..0 | The depth, 0 to 16. |
| 7..5 | 0. |
| 8 | Invalid: a NaN made from operands that are not NaNs, a signaling NaN as an operand, a conversion out of range, or a command word that is not valid (§11.3). |
| 9 | Division by zero: an infinity made from finite operands by `DIV` of a nonzero value by zero, or by a function of phase 2 at a pole, such as `LN` of 0. |
| 10 | Overflow: an infinity made from finite operands by rounding. |
| 11 | Stack fault: a push onto 16 values, or a pop or a copy of a value that is not there (§11.4). |
| 15..12 | 0. |
| 16 | X is negative: its sign bit, for a NaN too. |
| 17 | X is zero. |
| 18 | X is infinite. |
| 19 | X is a NaN. |
| 20 | X is whole: finite, with no fraction. A zero is whole, and an infinity is not. |
| 21 | X fits: rounded toward zero, it is −2³¹ to 2³¹ − 1, so that `FPU_X_W` reads it without saturating. 0 for a NaN and an infinity. |
| 31..22 | 0. |

- The **flags**, bits 11..8, are sticky. A command sets them and never clears them. A write of `FPU_STATUS` sets them to bits 11..8 of the value written, so a program clears them with a write of 0, and can save and restore them. A write changes nothing else.
- **A command that makes an infinity or a NaN from finite operands sets a flag**: invalid, division by zero, or overflow. That holds for every command, the decimal commands and the functions of phase 2 included. So a program that reads the flags once after a computation knows whether any step left the finite numbers. Underflow and inexact are not flags.
- The **class of X**, bits 21..16, depends on X alone. For an empty stack it is that of the canonical NaN: bit 19 only.
- A read of `FPU_STATUS` waits for a running command, as the other registers do, so the flags and the class are those after the command.

### 11.3 Commands

A command is a word written to `FPU_CMD`:

| Bits | What |
|---|---|
| 7..0 | The command number. |
| 15..8 | The operand n, for the commands that take one, and 0 for the others. |
| 16 | S: round the result to binary32, for `ADD`, `SUB`, `MUL`, `DIV`, and `SQRT`, and 0 for the others. |
| 31..17 | 0. |

A command word sets the invalid flag and changes nothing else in four cases:

- Its number is not defined in the tables below.
- Bits 31..17 are not 0.
- S is set where it does not apply.
- A bit of n is set that the command does not use. `PICK`, `DROP`, `CONST`, and `DIGITS` use all eight bits of n, `CMP` uses bits 2..0, `CLEAR` uses bit 0, and the other commands use none. So `ADD` with n = 5, `CMP 8`, and `CLEAR 2` set the invalid flag and do nothing more.

The bits that a command does not use are kept for later use. An n within the bits of its command that names nothing, such as `CONST 16` or `DIGITS 0`, is not among these cases: it has the rule of its command.

A command on two values takes Y and X, pops both, and pushes the result. Y is the left operand: `SUB` is Y − X, and `DIV` is Y / X. That is the order of an RPN calculator and of Forth. A command on one value replaces X with its result.

**Stack.**

| Number | Name | What it does |
|---|---|---|
| `0x00` | `NOP` | Nothing. |
| `0x01` | `CLEAR n` | Sets the depth to 0. With n = 0 the flags stay, and with n = 1 they are cleared too. |
| `0x02` | `DUP` | Pushes a copy of X. |
| `0x03` | `DROP n` | Pops n values, and 1 for n = 0. Popping more values than there are pops all, and sets the stack fault. |
| `0x04` | `SWAP` | Exchanges X and Y. |
| `0x05` | `OVER` | Pushes a copy of Y. |
| `0x06` | `PICK n` | Pushes a copy of the value n below X. `PICK 0` is `DUP`, and `PICK 1` is `OVER`. |

**Arithmetic.** These are IEEE 754's operations, rounded to nearest, ties to even, with subnormals.

| Number | Name | What it does |
|---|---|---|
| `0x10` | `ADD` | Y + X. |
| `0x11` | `SUB` | Y − X. |
| `0x12` | `MUL` | Y · X. |
| `0x13` | `DIV` | Y / X. |
| `0x14` | `SQRT` | √X. |
| `0x15` | `NEG` | X with its sign bit inverted. |
| `0x16` | `ABS` | X with its sign bit 0. |
| `0x17` | `MIN` | The smaller of Y and X. |
| `0x18` | `MAX` | The larger of Y and X. |
| `0x19` | `ROUND32` | X rounded to binary32, as a binary64 value. |
| `0x1A` | `ISQRT` | √X rounded toward zero, and then `TRUNC` of it. That is ⌊√X⌋, exact, for X < 2^106. |
| `0x1B` | `SIGN` | −1, 0, or 1, by the sign of X. A zero gives +0, and a NaN the canonical NaN. |
| `0x1C` | `CMP n` | Pops Y and X, and pushes −1 if the relation of Y to X is in n, and 0 if not. n is a mask: bit 0 for Y < X, bit 1 for Y = X, and bit 2 for Y > X. A NaN makes every relation false, gives 0, and sets the invalid flag. |
| `0x1D` | `FMOD` | The remainder of Y / X with the sign of Y, exact: Y − T · X, where T is the exact quotient Y / X rounded toward zero. It is C's `fmod`. An infinite Y or a zero X gives the canonical NaN and sets the invalid flag. |
| `0x1E` | `XMUL` | Pops Y and X, and pushes their product p = Y · X, rounded, and then its error, Y · X − p, rounded: p as Y and the error as X. |
| `0x1F` | `CHOP` | X with the low 32 bits of its encoding cleared. |

- **S.** With bit 16 set, `ADD`, `SUB`, `MUL`, `DIV`, and `SQRT` round their exact result once, to binary32 and not to binary64, and push that, which a binary64 value holds exactly. That is the correctly rounded binary32 result, for any operands. So a binary32 computation keeps its intermediate results on the stack and gets wasm's results, with no excess precision. The command without S and then `ROUND32` round twice, which is not always the same: for Y = 1 + 2^−24 and X = 2^−54, `ADD` gives 1 + 2^−24, which lies halfway between two binary32 values, and `ROUND32` then gives 1, where `ADD` with S gives 1 + 2^−23, as the exact sum lies above the halfway point. For binary32 operands the two are the same, because 53 ≥ 2 · 24 + 2. The overflow flag is set when the rounding to binary32 makes an infinity.
- **`NEG` and `ABS`** change the sign bit only, of a NaN too, and set no flag. They, the stack commands, and the writes of `FPU_X_LO` and `FPU_X_HI` keep the bits of a NaN. Every other command that makes a NaN makes the canonical NaN, `0x7FF80000_00000000`, which is RISC-V's rule.
- **A signaling NaN** as an operand sets the invalid flag in every command but `NEG`, `ABS`, and the stack commands, as in IEEE 754, where only copy, negate, and abs pass it on quietly. `ITOF`, `UTOF`, and `FROMBCD` read the bits of X as an integer or as digits, and not as a value, so a NaN's bits there are no NaN: `ITOF` of `0x7FF00000_00000001` converts that integer, and sets no flag.
- **`ISQRT`** is the square root of X rounded toward zero, and then `TRUNC` of that.
  - For X < 2^106 it is the whole part of the exact square root, ⌊√X⌋, for any X ≥ 0, whole or not, since ⌊√X⌋ then fits the 53 bits of a binary64 value.
  - From 2^106 on it is ⌊√X⌋ rounded toward zero. For X = 2^106 + 2^55, ⌊√X⌋ is 2^53 + 1, and `ISQRT` gives 2^53.
  - `SQRT` and then `FLOOR` is not ⌊√X⌋: for X = n² − 1 with n above about 2^26, `SQRT` rounds up to n. `ISQRT` is one command where `SQRT` and a correction would be several.
  - The special values follow from `SQRT` and `TRUNC`: −0 gives −0, +∞ gives +∞, a NaN gives the canonical NaN, and a negative X gives the canonical NaN and sets the invalid flag.
- **`MIN` and `MAX`** are wasm's: a NaN operand gives the canonical NaN, and −0 is less than +0.
- **`XMUL`** gives the product as a pair of binary64 values, whose sum is Y · X, exactly while the error is 0 or normal. The functions of phase 2 compute in such pairs, and so may a program. p and the flags are those of `MUL`. The error is rounded once, and is exact when it is 0 or normal: a product of two binary64 values has at most 106 significant bits, and the error holds those below p's 53. A product in the subnormals is rounded, and its error is not exact. An error that rounds to zero is +0. If p is infinite, the error is +0, and if p is a NaN, both are the canonical NaN.
- **`CHOP`** keeps the sign, the exponent, and the top 20 bits of the significand of X, as fdlibm's `SET_LOW_WORD(x, 0)`. The result has at most 21 significant bits, so the product of two such values is exact while it is normal, and X − `CHOP` X is exact too. A NaN gives the canonical NaN, as clearing the low word could make a signaling NaN an infinity, and a signaling NaN sets the invalid flag. It sets no other flag.

**Whole numbers and integers.**

| Number | Name | What it does |
|---|---|---|
| `0x20` | `FLOOR` | X rounded toward −∞. |
| `0x21` | `CEIL` | X rounded toward +∞. |
| `0x22` | `TRUNC` | X rounded toward zero. |
| `0x23` | `NEAREST` | X rounded to the nearest whole number, ties to even. |
| `0x24` | `ROUND` | X rounded to the nearest whole number, ties away from zero, as C's `round`. |
| `0x28` | `ITOF` | The 64 bits of X are a signed integer, and X becomes its value, rounded. |
| `0x29` | `UTOF` | The 64 bits of X are an unsigned integer, and X becomes its value, rounded. |
| `0x2A` | `FTOI` | X rounded toward zero, as a signed 64-bit integer in the bits of X. |
| `0x2B` | `FTOU` | X rounded toward zero, as an unsigned 64-bit integer in the bits of X. |

- `FLOOR`, `CEIL`, `TRUNC`, `NEAREST`, and `ROUND` keep the sign of a zero, and give a zero of the sign of X where the result is zero, so `ROUND` of −0.4 is −0. A NaN gives the canonical NaN.
- `ROUND` is not `FLOOR` of X + 0.5: for the largest value below 0.5, that sum rounds up to 1, and `ROUND` gives 0.
- `FTOI` and `FTOU` saturate a value out of range to the largest or the smallest integer, and give 0 for a NaN, and set the invalid flag for both. That is wasm's `trunc_sat`, with the flag for its `trunc`.
- A signed 32-bit integer converts both ways through `FPU_X_W`, with no command. An unsigned one is pushed by a write of `FPU_X_LO` and `UTOF`. A 64-bit one is pushed by writes of `FPU_X_LO` and `FPU_X_HI`, and `ITOF` or `UTOF`.

**Words.** These are BASIC's operators on whole numbers. Each operand is rounded toward zero, and must then fit a signed 32-bit integer, as bit 21 of the class says (§11.2). An operand that does not fit, or a NaN, gives the canonical NaN and sets the invalid flag. The result is a signed 32-bit integer as a binary64 value, which is exact, but for `IDIV` of −2³¹ by −1, which is 2³¹. A result of zero is +0, whatever the signs of the operands, as an integer has one zero only.

| Number | Name | What it does |
|---|---|---|
| `0x60` | `AND` | Y AND X, bit by bit. |
| `0x61` | `OR` | Y OR X, bit by bit. |
| `0x62` | `XOR` | Y XOR X, bit by bit. |
| `0x63` | `NOT` | The bits of X inverted, that is −X − 1. |
| `0x64` | `SHL` | Y shifted left by X bits. |
| `0x65` | `SHR` | Y shifted right by X bits, with 0 shifted in, as a 32-bit word. |
| `0x66` | `IDIV` | Y / X, rounded toward zero. |
| `0x67` | `MOD` | The remainder of `IDIV`, so Y = Q · X + R. A remainder that is not zero has the sign of Y. |

- For `SHL` and `SHR`, a shift by 32 or more gives 0, as the processor's shifts do (ISA.md §5.2). A negative count gives the canonical NaN and sets the invalid flag.
- `IDIV` and `MOD` by 0 give the canonical NaN and set the invalid flag. `IDIV` of −2³¹ by −1 is 2³¹, which a binary64 value holds. They divide the 32-bit integers, so `IDIV` of −1 by 2 is +0.
- With BASIC's tokens equal to the command numbers, every operator of BASIC is one write of `FPU_CMD`.

**Constants.**

| Number | Name | What it does |
|---|---|---|
| `0x30` | `CONST n` | Pushes entry n of the constant table. |

| n | Value | n | Value |
|---|---|---|---|
| 0 | 0 | 8 | 1/π |
| 1 | 1 | 9 | 1/10 |
| 2 | 10 | 10 | π/2 |
| 3 | π | 11 | 2π |
| 4 | e | 12 | log₂ e = 1/ln 2 |
| 5 | ln 2 | 13 | log₁₀ e = 1/ln 10 |
| 6 | ln 10 | 14 | log₂ 10 |
| 7 | log₁₀ 2 | 15 | √2 |

Each entry is the binary64 value nearest the number. An n above 15 is reserved for more constants: it pushes the canonical NaN and sets the invalid flag.

A multiplication by a reciprocal, such as `CONST 9` and `MUL`, is much faster than `DIV` (§11.5), but it rounds twice, so it is not always the correctly rounded quotient: 3 · 0.1 is 0.30000000000000004, where 3 / 10 is the binary64 value nearest 0.3.

**Exponents.**

| Number | Name | What it does |
|---|---|---|
| `0x38` | `SCALE2` | Y · 2^X, for a whole X, rounded once. |
| `0x39` | `SCALE10` | Y · 10^X, for a whole X, by the sequence below. |

- For both, an X that is a NaN or not whole gives the canonical NaN and sets the invalid flag. An infinite X counts as ±650 for `SCALE10`, and as ±2100 for `SCALE2`, which give the same results as the infinity would, but for 0 · ∞, which is 0. That count gives the value only: with an infinite X, an infinite result sets no overflow flag, as the infinity came in as an operand, as in 1 · ∞. A finite X, such as 1e300, sets it.
- **`SCALE10`'s sequence.** Let k = |X|, at most 650. Beyond that every finite nonzero Y overflows or underflows anyway.
  - If k ≤ 22, the result is Y · 10^k for X ≥ 0 and Y / 10^k for X < 0, rounded once, since 10^k is exact in binary64.
  - If k > 22, the sequence computes in pairs of binary64 values, a high and a low part, whose sum carries about 106 bits. The table holds 10^(2^i) for X > 0, and 10^(−2^i) for X < 0, for i from 0 to 8, each as such a pair: the high part is the binary64 value nearest the power, and the low part the binary64 value nearest the power minus the high part. r starts as the pair (Y, 0). For each bit i of k, from bit 0 to bit 8, if the bit is 1, r becomes r times the pair of bit i. Then, if bit 9 of k is 1, r is multiplied by the pair of bit 8 twice. The result is the high part plus the low part, rounded once.
  - A product of two pairs is Dekker's: the high parts' product, rounded, and its exact error, which the datapath has as the low half of its multiplier's product, plus the cross products, and then a renormalization. The emulator gets the exact error from `fma`. For the pairs (a_h, a_l) and (b_h, b_l), each step is one binary64 operation, rounded to nearest, ties to even:

    | Step | |
    |---|---|
    | p = a_h · b_h | The high parts' product. If p is infinite, the product is (p, 0), and the result is that infinity. |
    | e = fma(a_h, b_h, −p) | Its error, exact while p is normal. |
    | e = e + a_h · b_l | |
    | e = e + a_l · b_h | a_l · b_l is left out. |
    | h = p + e | If h is infinite, the product is (h, 0). |
    | l = e − (h − p) | |

    The product is (h, l). `emulator/test/fpu_model.py` computes the same steps exactly, and is the reference.
  - Within k ≤ 22 the result is correctly rounded. Beyond, the error has the bounds below, which [review/scale10-bound.md](review/scale10-bound.md) proves, and which the model's test checks. Let x be the exact Y · 10^X, with 2^E ≤ |x| < 2^(E+1). For a finite result:
    - For X > 0, every step is exact or rounds a normal result, and the error is at most 0.5 + 2^−46 ulp of x.
    - For X < 0 and E ≥ −1021, it is at most 0.5 + 1.5 · 2^(−1022−E) + 2^−46 ulp of x. The middle term comes from the steps of the last product whose results are subnormal: at most three, each off by up to half of 2^−1074. It is below 2^−52 from E = −969 on, about 2 · 10^−292, and 0.1875, 0.375, and 0.75 ulp for E = −1019, −1020, and −1021.
    - For X < 0 and E ≤ −1022, the error is at most (1.5 + 2^−46) · 2^−1074, but (2.5 + 2^−46) · 2^−1074 where the result rounds up past 2^−1021.
    - A search of 800,000 samples aimed at the lowest binades found 1.48 · 2^−1074 for E = −1022, none past 2^−1021, and 1.21, 0.86, and 0.68 ulp for E = −1021, −1020, and −1019. With single binary64 values the error was 3.3 ulp (#161).

**Decimal digits.**

| Number | Name | What it does |
|---|---|---|
| `0x3A` | `DIGITS n` | Pops X, and pushes the first n decimal digits of \|X\| in BCD, then their decimal exponent e. |
| `0x3B` | `FROMBCD` | The 64 bits of X are 16 digits in BCD, and X becomes their value, rounded once. |
| `0x3C` | `GETEXP` | The exponent E of X, as a whole number, with 2^E ≤ \|X\| < 2^(E+1), for a subnormal X too. A zero gives −∞ and sets the division-by-zero flag, an infinity +∞, and a NaN the canonical NaN. It is C's `logb`. |
| `0x3D` | `GETMANT` | X · 2^−E, with E as `GETEXP` gives it, so 1 ≤ \|result\| < 2, with the sign of X. A zero, an infinity, and a NaN stay, a NaN as the canonical NaN. |

- **`DIGITS n`**, for n from 1 to 15, is the step from a value to its printed form, as Forth's `REPRESENT`. After it, X is the exponent e, a whole number, and Y holds the digits d₁ to dₙ, with d₁ in bits 63..60 and each next digit in the next 4 bits, and 0 in the bits after dₙ. Then |X| ≈ d₁.d₂…dₙ · 10^e. Read as a 16-digit whole number by `FROMBCD`, Y is |X| · 10^(15 − e), and exactly so for n ≤ 15, since that number is D · 10^(16 − n) = 2^(16 − n) · D · 5^(16 − n), and D · 5^(16 − n) < 2^53. So `FROMBCD` and then `SCALE10` by e − 15 is the inverse of `DIGITS`, and only `SCALE10` rounds. BASIC keeps the typed digits of a constant in this format, so that `PRINT`, `STR$`, and `LIST` share one routine that writes digits. D, the digits as a whole number, is |X| · 10^k, with k = n − 1 − e, rounded once to a whole number, ties to even. For k from −22 to 22 that is the exact product. Beyond, it is the exact sum of the pair of `SCALE10`'s sequence, the high part and the low part before its last step adds them, which is within 2^−46 ulp of the product. So D is that of a correctly rounded conversion, such as C's `%.*e`, for every k from −22 to 22, which for n = 15 takes |X| from about 10^−8 to 10^37, and beyond unless the product is within 2^−46 ulp of a halfway point. e is the smallest whole number for which D < 10^n. So D has n digits, 10^(n−1) ≤ D < 10^n, and where the first n digits of |X| round up to 10^n, as 9.6 does for n = 1, D is 10^(n−1) with the e one higher: `DIGITS 1` of 9.6 is 1 · 10^1, and `DIGITS 2` of 9.6 is 9.6 · 10^0. The sign of X is not among the digits: the class of X has it before the command.
- An X of zero gives the digits 0 and e = 0. An infinite X or a NaN, and an n of 0 or above 15, give the canonical NaN for both and set the invalid flag.
- **`FROMBCD`** reads d₁ in bits 63..60 as the most significant digit, so a whole number of up to 16 digits is its own BCD, right-aligned. A digit above 9 gives the canonical NaN and sets the invalid flag. With `SCALE10`, it reads a decimal number: the digits, then the exponent, then `SCALE10`.
- 15 digits come back. A constant of up to 15 digits, read and printed with 15 digits, gives the same digits while each conversion is within 1.126 ulp. `DIGITS` rounds to a D below 10^15 once, from a product within 2^−46 ulp, and the read is within 0.875 + 2^−46 ulp from 2^−1020 up, about 8.9 · 10^−308. So every such constant from there up comes back. 17 digits would be needed to read back every binary64 value, and the datapath does not have the width for them.

- `GETEXP` and `GETMANT` together are C's `frexp`, up to a factor of 2: `frexp` gives `GETMANT` / 2 and E + 1. With `SCALE2` they are `ldexp`, `scalbn`, `logb`, and `ilogb`.

**Functions.** The numbers `0x40` to `0x5F` are the functions of phase 2. `SIN`, `COS`, `TAN`, `ASIN`, `ACOS`, `ATAN`, `ATAN2`, `LN`, `LOG2`, `LOG10`, `EXP`, `POW2`, `POW`, and `HYPOT` are defined. The numbers that the table leaves out are undefined, and set the invalid flag.

- **A sequence of steps.** Each function is a sequence of steps on the stack: commands of this section, and six steps that only the sequences have. `K` pushes a constant of the sequences, `KX` pops X and pushes the entry of a table of constants that the low 6 bits of X give, `PUT n` pops X and writes it in place of the value n below the new X, `JZ` pops X and jumps if it is zero, `JMP` jumps, and `POLE` marks an infinite result as a division by zero. The steps are in [`emulator/test/fpu_seq.py`](../emulator/test/fpu_seq.py), which is the reference. Its programs follow the C code that the table names operation by operation, and it compiles them to the steps. The arithmetic is in the order C gives it, so a result has C's bits. A test may come at another place than C has it, where that changes no result and saves steps: `SIN`, `COS`, and `TAN` test for an infinite X only after the test for a huge one, and `HYPOT` orders its tests for the operands that it does not scale (below). The emulator's table, `emulator/src/fpu_seq.zig`, and the ROMs of the FPGA implementation, `hdl/src/fpu_seq_pkg.vhd`, are written from them, and `make test` checks that they are current.
- **The stack.** A function pops its operands, as any command does (§11.4), and pushes them again. Its steps then keep their values in a frame above them, and end with the result in place of the operands. The frame takes up to k values above the operands, which the table gives, and fewer on some paths, as a variable takes its value where it is first given one. Where fewer than k are free, its pushes may drop the deepest values and set the stack fault, as any push does.
- **Special operands.** A NaN operand gives the canonical NaN, and a signaling one sets the invalid flag, before any step runs.
- **Flags.** The flags that the steps set are not kept, but the stack fault. A function sets its own: the invalid flag for a NaN result, and for an infinite result of finite operands the division-by-zero flag where the steps say `POLE`, and the overflow flag where not.
- **For C's `math.h`.** The C library's functions use these commands, through routines of the float library, in place of musl's code (runtime/README.md, Math functions). Where a sequence follows musl's code, its results are musl's, bit for bit, but for `SIN`, `COS`, and `TAN` of a huge X (below): the C library's float operations round as the FPU's do, and it has no fused multiply-add. Where C's special values differ from the rule for a NaN above, the routines of `pow` and `hypot` give C's.

| Number | Name | What it gives | From | k |
|---|---|---|---|---|
| `0x40` | `SIN` | sin X | musl's `sin.c`, `__sin.c`, `__cos.c`, `__rem_pio2.c`, and `__rem_pio2_large.c` | 13 |
| `0x41` | `COS` | cos X | musl's `cos.c`, `__sin.c`, `__cos.c`, `__rem_pio2.c`, and `__rem_pio2_large.c` | 13 |
| `0x42` | `TAN` | tan X | musl's `tan.c`, `__tan.c`, `__rem_pio2.c`, and `__rem_pio2_large.c` | 13 |
| `0x43` | `ASIN` | arcsin X | musl's `asin.c` | 10 |
| `0x44` | `ACOS` | arccos X | musl's `acos.c` | 10 |
| `0x45` | `ATAN` | arctan X | musl's `atan.c` | 9 |
| `0x46` | `ATAN2` | the angle of the point (X, Y), from −π to π, which is arctan(Y / X) in the right quadrant, as C's `atan2(Y, X)` | musl's `atan2.c` and `atan.c` | 11 |
| `0x48` | `LN` | ln X, the natural logarithm | fdlibm's `e_log.c` | 10 |
| `0x49` | `LOG2` | log₂ X | FreeBSD's `e_log2.c` and `k_log.h` | 10 |
| `0x4A` | `LOG10` | log₁₀ X | musl's `log10.c` | 11 |
| `0x4C` | `EXP` | e^X | fdlibm's `e_exp.c` | 7 |
| `0x4D` | `POW2` | 2^X | FreeBSD's `e_pow.c`, as `pow(2, X)` | 9 |
| `0x4E` | `POW` | Y^X, as C's `pow(Y, X)` | FreeBSD's `e_pow.c`, but for its series next to 1 | 13 |
| `0x4F` | `HYPOT` | √(Y² + X²), without an overflow or an underflow on the way | musl's `hypot.c` | 6 |

- **`SIN`, `COS`, and `TAN`** reduce X by π/2 as musl's `__rem_pio2` does for |X| below 2^20 · π/2, in up to three steps of 33 bits of π/2 each, and are within 1 ulp, the bound of musl's code that runtime/README.md states. From the value whose high word is `0x413921FB` and whose low word is 0, just below 2^20 · π/2, they reduce any finite X as musl's `__rem_pio2_large` does, by the first 1176 bits of 2/π in its table, all that a binary64 value needs, which `KX` reads 24 at a time. They take the digits of X times 2/π that musl takes, and add the fraction up exactly as a pair of doubles, where musl adds it in parts of π/2. So the reduced argument may differ from musl's in its last bits, and a few results by 1 ulp: 3 of 6039 in a test of random arguments. They are within 1 ulp too. An infinite X gives the canonical NaN and sets the invalid flag.
- **`ASIN`, `ACOS`, and `ATAN`** are within 1 ulp, the bound of musl's code. `ASIN` and `ACOS` of an X beyond ±1, and so of an infinity, give the canonical NaN and set the invalid flag. `ATAN` of ±∞ is ±π/2.
- **`ATAN2`** takes Y and X, pops both, and pushes the result. It is within 1.6 ulp. musl's `atan2` rounds Y / X before its `atan`. Where the quotient is just above a power of two and the result just below it, an ulp of the result is half an ulp of the quotient, so that rounding is up to 1 ulp of the result, and the `atan` rounds by half an ulp more. The worst error that is known is 1.52 ulp, of the Y `0xBFA003DEC75DA384` and the X `0x3FF003A708A81F8C`, whose quotient is just above 2^−5. The zeros and the infinities give what C's Annex F gives, by the signs of both operands: `ATAN2` of −0 and −1 is −π, of +0 and −0 is π, of ∞ and −∞ is 3π/4, and of −1 and ∞ is −0. Its steps test the sign of a zero as 1 / X < 0.
- **`LN`, `LOG2`, and `LOG10`** are within 1 ulp; the worst errors of 320,000 samples each are 0.76, 0.53, and 0.50 ulp. They reduce X to 2^k · m, with m from some √2/2 to √2, by `GETEXP` and `GETMANT`, which give the k and m that the C code gets from the bits of X, after it scales a subnormal X by 2^54. Of ±0 they give −∞ and set the division-by-zero flag; of an X below 0, and so of −∞, the canonical NaN and the invalid flag; and of +∞, +∞.
- **`EXP`** is within 1 ulp; the worst error of 320,000 samples is 0.83 ulp, and `EXP` of 1 is the double above e rounded, as fdlibm's `exp` gives it. Above some 709.78 it gives +∞ and sets the overflow flag, and below some −745.13 it gives +0. `EXP` of +∞ is +∞, and of −∞ +0. It scales its result by 2^k with `SCALE2`, so a subnormal result is rounded once.
- **`POW2`** is FreeBSD's `pow` of 2 and X, bit for bit, and within 1 ulp; the worst error of 320,000 samples is 0.82 ulp. Of a whole X it is exact, 2^X or the subnormal it is, so `POW2` of −1074 is 2^−1074. From 1024 on it gives +∞ and sets the overflow flag, and below −1075 it gives +0. `POW2` of +∞ is +∞, and of −∞ +0.
- **`POW`** takes Y and X, pops both, and pushes Y^X. It follows FreeBSD's `e_pow.c`, which is fdlibm's with its fixes: log₂ |Y| in two parts with some 20 bits more than binary64, times X, and then 2 to that. It is within 1 ulp; the worst error of 320,000 samples is 0.84 ulp. It leaves one part of that code out. For an |X| above 2^31 and a Y within 2^−20 of 1, `e_pow.c` takes log₂ Y from a short series, and counts on the series' first product, of Y − 1 and the constant `ivln2_h`, to be exact. It is not: the constant has 24 significant bits, where the code's comment gives it 21, so the product rounds where Y − 1 has more than 29, and the result of `e_pow.c` is up to some 700 ulp off. `POW` takes log₂ |Y| there as it does for any other X, and is within its bound; the worst error of 20,000 such samples is 0.78 ulp. So its results differ from FreeBSD's for these operands, and for no others. A whole power of a whole number is exact where it fits in 53 bits, so `POW` of 3 and 4 is 81, and of 10 and 22 is 10^22; 10^−5 is the double below 10^−5 rounded. The special values are C's Annex F: a negative Y gives a NaN and sets the invalid flag but for a whole X, and is negative for an odd X; ±0 to a negative X gives ±∞ or +∞ and sets the division-by-zero flag; −1 to ±∞ is 1; an overflow gives ±∞ and sets the overflow flag, and an underflow ±0. It departs from C in one way: a NaN operand gives the NaN, also where C gives 1, for 1^NaN and NaN^0.
- **`HYPOT`** takes Y and X, pops both, and pushes √(Y² + X²), which is musl's `hypot`, bit for bit. It squares with `XMUL`, whose error is the exact low part that musl's `sq` computes, and scales by 2^±700 where the squares would overflow or underflow. Its tests are musl's, in another order. The range of the larger operand comes first, as two operands that need no scale are neither infinite nor zero. musl's test of the exponents, whether they are more than 64 apart, comes only where the smaller operand times 2^64 is below the larger, which a product shows in fewer steps, and which must hold for exponents that far apart. It is within 1.1 ulp. The squares are added in two sums that each round, by up to 1.5 ulp of a square together where both operands are just above the same power of two. The root halves that and rounds once more, which gives 0.5 + 0.375 · √2 = 1.03 ulp. That is the worst error that is known, of `0x2D3000001617B6BC` and `0x2D3000000023FEDA`. A result above the largest double gives +∞ and sets the overflow flag. An infinite operand gives +∞, but a NaN operand gives the NaN, where C gives +∞ for an infinity and a NaN.
- **The bounds** are measured, not proven: `emulator/test/fpu_model_test.py` checks each on random operands, some of them from where the error of a function is the largest, and on the operands of the worst errors that are known, against the exact value to 90 digits, and to 420 for `SIN`, `COS`, and `TAN`, which a huge argument needs.
- The other numbers are kept for more functions.

### 11.4 Stack faults

A command pops its operands, then copies, then pushes its results. A command on one value pops X and pushes its result, which replaces X. `DUP`, `OVER`, and `PICK` copy a value and pop nothing.

- **A pop** of a value that is not there gives the canonical NaN for it, and sets the stack fault. The values that are there are popped.
- **A copy** of a value that is not there is the canonical NaN, and sets the stack fault.
- **A push** onto 16 values drops the deepest value, and sets the stack fault. A copy is taken before the push, so `PICK 15` on 16 values pushes a copy of the deepest value, and the push then drops that value.
- **The depth** after a command is therefore max(depth − pops, 0) + pushes, and at most 16.
- **The missing value is a NaN like any other**, and the command does with it what it does with a NaN. So `NEG` on an empty stack leaves the canonical NaN with its sign bit set, `0xFFF80000_00000000`, and `FTOI` leaves 0 and sets the invalid flag beside the stack fault.

Each of these sets the stack fault:

| Command | On | Leaves |
|---|---|---|
| `ADD` | one value | one value, the canonical NaN |
| `NEG` | an empty stack | one value, `0xFFF80000_00000000` |
| `DUP` | an empty stack | one value, the canonical NaN |
| `OVER` | one value | two values: the value as Y, and the canonical NaN as X |
| `SWAP` | one value | two values: the value as Y, and the canonical NaN as X |
| `SWAP` | an empty stack | two values, both the canonical NaN |
| `DROP 3` | two values | an empty stack |
| `DIGITS 15` | 16 values | 16 values: the digits as Y and the exponent as X, with the deepest value dropped |

- A write of `FPU_X_HI` on an empty stack sets the stack fault and is ignored.
- A read never sets a flag, so a read of an empty stack only returns the canonical NaN.
- A command word that is not valid (§11.3) changes nothing but the invalid flag, so it sets no stack fault.

The fault is a flag for a bug, and not a way to a deeper stack.

### 11.5 Rules for programs

- **Calls.** A routine may use 8 values of the stack, and leaves the depth as it found it. So a caller may keep up to 8 values on the stack across a call. A function of §11.3 needs more: its operands, and k values above them, up to 15 values in all for `POW`. [ABI.md](../runtime/ABI.md) takes this rule with nicewasm's use of the FPU, and the routines of `math.h` that run a function.
- **C.** Program size comes before speed. So nicewasm translates a float operation of wasm as a call of a short routine of the float library, which writes the FPU's registers, and not as the accesses themselves, which take some 12 words at every use for a binary64 operation. The float operations take 176 words of the library. nicewasm's `--inline-fpu` writes the accesses inline, for speed: on `bench/float.c` it costs 4% more words and saves 47% of the cycles on the pipelined core. The functions of `math.h` are such routines too, on the functions of phase 2, in 122 words more. A program that uses floats is joined with the whole library, 298 words.
- **Time.** The longest commands are `SIN`, `COS`, and `TAN` of a huge X, `DIGITS n`, which runs `SCALE10` more than once, `POW`, and `FMOD`, which takes one step for each bit of the difference of the exponents, up to some 2100 steps. They take a thousand cycles and more, some tens of microseconds at 100 MHz. The pause and the step of the debug link wait for the command that runs. In the FPGA implementation, `hdl/src/fpu.vhd`, `ADD` and `SUB` take some 14 cycles, whatever the distance of the exponents, `MUL` some 15, and `DIV` and `SQRT` some 40, so the sequences multiply by the constants of `CONST` where a correctly rounded quotient is not needed. `XMUL`, a product and then its error, takes some 27 cycles, and up to some 50, `ISQRT`, which is `SQRT` toward zero and then a rounding, some 55, `FMOD`, two steps in a cycle, up to some 1100, and `DIGITS` up to some 2100. A function runs its steps one after the other, a command in at most the time it takes alone, so `SIN` and `COS` take up to some 850 cycles below 2^20 · π/2 and some 3500 from there on, `TAN` up to some 1150 and 3700, `ASIN`, `ACOS`, and `ATAN` up to some 650, `ATAN2` up to some 750, `LN`, `LOG2`, `LOG10`, and `EXP` up to some 700, `POW2` up to some 600, `HYPOT` up to some 350, and `POW` up to some 1750.
- **The emulator** computes with the host's binary64 values, and gives the same bits as the FPGA implementation, since the operations are IEEE 754's and the sequences are part of this section. With `--no-fpu`, the eight words are ordinary memory, as on a system without the FPU.

To add two binary32 values in R1 and R2, and leave the binary32 sum in R3 and the stack as it was:

                    MOVE    @FPU_X_S, R1
                    MOVE    @FPU_X_S, R2
                    MOVE    @FPU_CMD, 0x10010 ; ADD, S
                    MOVE    R3, @FPU_X_S
                    MOVE    @FPU_CMD, 0x03  ; DROP

To push the microsecond counter (§3), as a binary64 value:

                    MOVE    @FPU_X_LO, @TIME_LO
                    MOVE    @FPU_X_HI, @TIME_HI
                    MOVE    @FPU_CMD, 0x29  ; UTOF

## 12. Sound

The sound is an FM synthesizer whose registers are those of Yamaha's YM2151, the OPM: 8 channels of 4 operators each, the 8 connections of the operators, an LFO, and noise. It gives a stereo sample of 16 bits 3579545/64 times a second, some 55930 times. A reference model in Python, `emulator/test/opm_model.py`, defines it, and the emulator and the FPGA implementation are to give the same samples from the same writes, bit for bit. The model follows ymfm by Aaron Giles, which is under the BSD 3-Clause license, and `make ymfmcheck` compares the two (§12.6). The emulator maps the sound at `0xFFFFFF08`–`0xFFFFFF0F`, and `--no-sound` makes its words ordinary memory. `--wav` writes its samples to a file. The FPGA implementation has it too, in `hdl/src/opm.vhd`. Beside the synthesizer, a sample player plays the samples that a program writes (§12.7).

### 12.1 Registers

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF08` | `OPM_WRITE` | 0 | queues a write of bits 7..0 to the register in bits 15..8, and ignores bits 31..16 |
| `0xFFFFFF09` | `OPM_STATUS` | the status below | with bit 31 set, resets the synthesizer (§12.3); otherwise is ignored |
| `0xFFFFFF0A`–`0xFFFFFF0C` | | the sample player's (§12.7) | |
| `0xFFFFFF0D`–`0xFFFFFF0F` | | 0 | is ignored |

The status:

| Bits | What |
|---|---|
| 1..0 | 0: the flags of timers A and B, which the sound does not have (§12.6). |
| 6..2 | 0. |
| 7 | 1 while a write waits in the FIFO, as the chip's busy flag. |
| 15..8 | The number of writes in the FIFO, 0 to 64. |
| 31..16 | `0x2151`, so that a program can tell the sound from memory. |

- **One word for a write.** The register and its data go in one word, so nothing waits between two halves of a write, and a pause or a memory dump cannot split one.
- **A read has no side effect.**
- **A reset by a program.** A write of `OPM_STATUS` with bit 31 set resets the synthesizer, as a start does (§12.3), and its other bits are ignored. Bit 31 of the status reads 0, so a program that writes back the status it read never resets. A write of the status never waits, even with the FIFO full, and a write of `OPM_WRITE` right after it goes into the empty FIFO. A monitor that takes over from a program resets the sound with two writes, the synthesizer's and the sample player's (§12.7):

                    MOVE    @OPM_STATUS, 0x80000000
                    MOVE    @PCM_STATUS, 0x80000000

- `0xFFFFFF0D`–`0xFFFFFF0F` are reserved for sound, such as a mixer.

### 12.2 The chip's registers

The registers are those of the YM2151, at the same numbers. A channel is numbered 0 to 7, and its operators are M1, M2, C1, and C2. Each operator has a slot, 0 to 31, which numbers its registers: M1 of channel c is slot c, M2 slot 8 + c, C1 slot 16 + c, and C2 slot 24 + c. So register `0x60` + s is the TL of slot s.

| Register | Bits | What |
|---|---|---|
| `0x01` | 1 | LFO reset: while 1, the LFO stays at the start of its wave. The other bits are ignored. |
| `0x08` | 2..0, 6..3 | Key on: the channel, and the key of M1, C1, M2, and C2, in bits 3, 4, 5, and 6. |
| `0x0F` | 7, 4..0 | NE, noise on C2 of channel 7, and NFRQ, its frequency. |
| `0x10`–`0x12`, `0x14` | | The timers. A write is ignored (§12.6). |
| `0x18` | 7..0 | LFRQ, the LFO's frequency. |
| `0x19` | 7, 6..0 | With bit 7 0, AMD, the depth of the LFO's AM; with bit 7 1, PMD, the depth of its PM. |
| `0x1B` | 1..0 | W, the LFO's waveform: saw, square, triangle, or noise. Bits 7..6, the chip's CT outputs, are ignored. |
| `0x20` + c | 7, 6, 5..3, 2..0 | R and L, the channel's outputs, FL, the feedback of M1, and CON, the connection. |
| `0x28` + c | 6..4, 3..0 | KC: the block, which is the octave, and the note. |
| `0x30` + c | 7..2 | KF, the key fraction, in 64ths of a semitone. |
| `0x38` + c | 6..4, 1..0 | PMS and AMS, the channel's sensitivity to the LFO's PM and AM. |
| `0x40` + s | 6..4, 3..0 | DT1, a small detune, and MUL, the multiple of the frequency. |
| `0x60` + s | 6..0 | TL, the total level. |
| `0x80` + s | 7..6, 4..0 | KS, the key scaling of the rates, and AR, the attack rate. |
| `0xA0` + s | 7, 4..0 | AMS-EN, the LFO's AM on this operator, and D1R, the first decay rate. |
| `0xC0` + s | 7..6, 4..0 | DT2, a coarse detune, and D2R, the second decay rate. |
| `0xE0` + s | 7..4, 3..0 | D1L, the sustain level, and RR, the release rate. |

The other registers keep what is written and do nothing. A read of a register is not possible, as on the chip.

The notes of KC are 0, 1, 2, 4, 5, 6, 8, 9, 10, 12, 13, and 14 for C#, D, D#, E, F, F#, G, G#, A, A#, B, and C, and the block of a C is that of the C# below it. The connections, with → for the modulation of the next operator, and the operators that the output sums:

| CON | Connection | Output |
|---|---|---|
| 0 | M1 → C1 → M2 → C2 | C2 |
| 1 | (M1 + C1) → M2 → C2 | C2 |
| 2 | (M1 + (C1 → M2)) → C2 | C2 |
| 3 | ((M1 → C1) + M2) → C2 | C2 |
| 4 | M1 → C1, M2 → C2 | C1 + C2 |
| 5 | M1 → C1, M1 → M2, M1 → C2 | C1 + M2 + C2 |
| 6 | M1 → C1 | C1 + M2 + C2 |
| 7 | | M1 + C1 + M2 + C2 |

At a reset, every register is 0 but `0x20`–`0x27`, which are `0xC0`, so that each channel goes to both outputs.

### 12.3 Writes and samples

- **The FIFO.** A write of `OPM_WRITE` goes into a FIFO of 64 writes. Before each sample, the oldest write in the FIFO, if any, changes its register. So one write takes effect in each sample, in the order of the writes, as the chip's busy time of about one sample spaces the writes of a program. A write of all 256 registers takes 256 samples, 4.6 ms.
- **A full FIFO** holds off the acknowledge of the write until the next sample takes a write from it, as the math unit (§2) and the FPU (§11.1) hold off theirs. So a program never needs to poll the status. A program that wants its writes to have taken effect waits for bit 7 to read 0. The pause and the step of the debug link wait for a write that a full FIFO holds, for up to one sample's time, 18 µs, and so must a watchdog of the system.
- **A key off and a key on in one sample** cannot happen, as one write takes effect in a sample. The envelope reads the key once in each sample, after the write.
- **The samples.** Each sample is a left and a right value, signed, of 16 bits, rounded as the chip's DAC rounds (§12.4). The FPGA implementation gives them with a strobe. The mixer, and the conversion to the rate of an output, are the system's. The emulator's window (§1.3) plays them on the host's audio device.
- **When a sample is computed.** The FPGA implementation adds 3579545 to an accumulator in each cycle, and computes a sample each time the sum reaches 64 times its clock frequency in hertz, which it subtracts, as the microsecond counter does (§3). At 100 MHz, that is once in 1787.94 cycles on average. With `--step-time`, the emulator does the same with one microsecond for each step: it adds 3579545 for each step, and computes a sample each time the sum reaches 64000000, once in 17.879 steps on average. With `--step-rate`, the samples follow the microseconds that the rate counts (§3), so they keep their rate in the time of the run, and a sample is computed at the step whose microseconds reach its time. A skip (§3) computes the samples of the steps it skips, and the samples stop at a halt. A write to a full FIFO there takes the microseconds to the next sample, which the cycle counter, the microsecond counter, and the clock count, as the wait steps of a skip, and the pace of `--speed` (§1.6) runs the cycles of the wait as it runs steps. Without `--step-time`, the emulator computes the samples of the host's time, so a write lands where the host's timing puts it.
- **It always runs.** The sound computes its samples while the processor is held, paused, or halted, and empties its FIFO meanwhile, so a note that sounds goes on sounding. In the emulator, a read over the debug link brings the sound no further: a host sees the status as of the program's last read or write of the sound's words.
- **A reset.** A reset of the system, a start over the debug link ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), and a write of `OPM_STATUS` with bit 31 set (§12.1), by a program or over the debug link, empty the FIFO and reset the sound: every register as above, every envelope at its end, 0x3FF, with its key off, every phase at 0, and the LFO and the noise at their start. So it is silent. The sample clock starts anew, so the next sample is due one sample's time after the reset. The FPGA implementation does not give a sample that it is computing when the reset arrives.

A log of writes, each with the number of the sample before which it takes effect, and at most one in a sample, gives the same samples in the model, the emulator, and the FPGA implementation. That is how they are tested. A log may also have resets, each before the write of its sample, if any, and numbered as the writes are: in the samples that are given, so that the first sample after a reset has the reset's number.

### 12.4 Formulas

The model gives these. `emulator/test/opm_model_test.py` checks the pitch with KF, DT2, and MUL, the times of the rates and the effective rate, the levels of TL and D1L, the LFO's period, and the DAC. The others, DT1, the scale of a modulation and of the feedback, the LFO's waves and depths, and the noise among them, rest on the comparison with ymfm (§12.6). The model, and not these formulas, defines the samples.

- **Pitch.** With KF 0, the frequency of KC is within 5 cents of 440 · 2^((12b + n − 56)/12) Hz, for the block b and the note's semitone n, 0 for C# to 11 for C. So A4, the block 4 and the note 10, is 439.94 Hz. KF adds KF/64 of a semitone. DT2 adds 600, 781, or 950 cents for 1, 2, or 3. MUL multiplies the frequency by MUL, or by 1/2 for 0. DT1 adds a few steps of the phase, more for a higher KC, and 4 to 7 subtract what 0 to 3 add.
- **Phase.** An operator's phase has 20 bits for a period of its wave, and adds its step in each sample. The step of a frequency f is f · 2^20 / (3579545/64).
- **Level.** The levels are attenuations, in steps of 2^(−1/64), some 0.094 dB. TL subtracts 8 steps for each 1, 0.75 dB. D1L is the level at which the first decay ends, 32 steps for each 1, 3 dB, but 15, which is 93 dB. An attenuation of 0x380 or more, some 84 dB, is silence.
- **Rates.** The effective rate r of AR, D1R, or D2R is 2R + K, and that of RR is 4RR + 2 + K, at most 63, where K is the key code KC >> 2, shifted right by 3 − KS. An AR, D1R, or D2R of 0 is r = 0, which never moves. The envelope steps once in 3 samples. In a decay or a release, the attenuation goes from 0 to 0x3FF in 8184 / ((4 + r mod 4) · 2^(⌊r/4⌋ − 11)) of its steps, for 8 ≤ r ≤ 59, and in 128 steps for r ≥ 60. An attack from 0x3FF to 0 takes 0.071 times as long, for 8 ≤ r ≤ 47. An attack at r = 62 or 63 starts at 0, so it takes no time.
- **The output.** Each operator gives a value of 14 bits, from −8168 to 8168. A modulation adds half the modulating operator's value to the phase, in 1024ths of the period. The feedback of M1 adds the sum of its last two values, shifted right by 10 − FL, for FL 1 to 7. A channel sums its operators of the table of §12.2, and clips the sum to 16 bits after each addition. The left and the right output sum the channels with L and R set.
- **The DAC.** A sum beyond 16 bits saturates to −32768 or 32767. Otherwise it keeps the 9 bits below its leading sign bit, rounded toward minus infinity, or all its bits if its magnitude is less than 512. So 8168 is 8160.
- **The LFO.** It adds (16 + F) · 2^S to a counter of 30 bits in each sample, for the high nibble S and the low nibble F of LFRQ, so its period is 2^30 / ((16 + F) · 2^S) samples, from 0.0008 Hz to 53 Hz. The 8 high bits of the counter index its wave. The AM of a channel is the wave's AM times AMD / 128, shifted left by AMS − 1, or 0 for AMS 0. The PM adds the wave's PM times PMD / 128, scaled by PMS, to the note in 64ths of a semitone.
- **The noise.** With NE, the noise replaces C2 of channel 7: a value of ±2 · (0x3FF − the attenuation of C2), whose sign follows a shift register of 17 bits clocked twice in each sample, sampled once in 32 − NFRQ of its clocks.

### 12.5 Programs

To play A4 on channel 0, with C2 alone and its envelope at once at full level:

                    MOVE    R1, OPM_WRITE
                    MOVE    @R1, 0x20C7     ; L, R, CON 7
                    MOVE    @R1, 0x284A     ; KC: block 4, A
                    MOVE    @R1, 0x607F     ; TL of M1, M2, C1: silent
                    MOVE    @R1, 0x687F
                    MOVE    @R1, 0x707F
                    MOVE    @R1, 0x5801     ; MUL of C2: 1
                    MOVE    @R1, 0x981F     ; AR of C2: 31
                    MOVE    @R1, 0xF80F     ; RR of C2: 15
                    MOVE    @R1, 0x0878     ; key on, channel 0

To stop it, write `0x0800`, the key off, which starts the release. At RR 15 it falls silent within 400 samples, 7 ms.

### 12.6 Differences from the YM2151

The model follows ymfm. `make ymfmcheck` runs random logs of writes through both, and needs git and a C++ compiler. It builds ymfm with one change: ymfm leaves out a channel whose operators are all silent in their release, and the chip and the model compute it. The sound differs from the chip where ymfm does, which is not known, and where it chooses to:

- **The timers.** Timers A and B, their flags, their interrupt, and the key on of CSM, are not there. A write of `0x10`, `0x11`, `0x12`, or `0x14` is ignored, and bits 1..0 of the status read 0. A program that waits reads the microsecond counter (§3).
- **The busy flag.** Bit 7 of the status is 1 while writes wait in the FIFO, and the chip's is 1 for about a sample after each write, during which it ignores a write. A program for the chip that polls bit 7 before each write runs on either.
- **The CT outputs** of `0x1B` and the bits of the test register `0x01` but the LFO reset do nothing.
- **The clock** is 3579545 Hz. A tune written for a chip at another clock, such as 4 MHz, plays at another pitch and tempo.
- **The output** is the value of the chip's DAC as a signed 16-bit number, and not the serial floating-point of the chip's pins.

### 12.7 Sample player

The sample player plays stereo samples of 16 bits that a program writes into a FIFO, at a rate that the program sets. The program decodes the samples, such as those of a WAV or an MP3 file, and the player only plays them.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF0A` | `PCM_DATA` | 0 | puts a sample into the FIFO |
| `0xFFFFFF0B` | `PCM_RATE` | the rate in Hz | sets the rate |
| `0xFFFFFF0C` | `PCM_STATUS` | the status below | clears the underrun flag, and with bit 31 set resets the player |

The status:

| Bits | What |
|---|---|
| 12..0 | The number of samples in the FIFO, 0 to 4096. |
| 14..13 | 0. |
| 15 | The underrun flag. |
| 31..16 | The depth of the FIFO, 4096. |

- **A sample** is one word: bits 31..16 are the left value and bits 15..0 the right one, each signed. A mono program writes the same value to both halves.
- **The FIFO** holds 4096 samples, 93 ms at 44100 Hz, more than three frames of an MP3 file. A program without interrupts (ISA.md §7) fills it between frames.
- **The rate.** A write of 0 stops the player: the FIFO keeps its samples, and none is played. A write of 1 to 999 sets 1000, and one above 48000 sets 48000. A read returns the rate that is set. A write of the rate takes effect from the next sample on, and keeps the time already counted toward it (**Time** below).
- **A write to a full FIFO** holds off its acknowledge until the next sample takes one from the FIFO, as for the synthesizer (§12.3), at most 1 ms at 1000 Hz, which a pause and a step of the debug link, and a watchdog of the system, wait for too. So a program never needs to poll the status. With the rate 0, nothing takes a sample, and a write to a full FIFO is dropped.
- **An underrun.** When a sample is due and the FIFO is empty, the player plays 0 and sets the underrun flag. The flag stays set until a write of `PCM_STATUS`, so that a program can tell that it fell behind. A program fills the FIFO before it sets the rate, and clears the flag after.
- **A read has no side effect.**
- **Time.** The FPGA implementation adds the rate to an accumulator in each cycle, and plays a sample each time the sum reaches its clock frequency in hertz, which it subtracts. With `--step-time`, the emulator adds the rate for each microsecond of the microsecond counter (§3), one a step, or those of `--step-rate`, and plays a sample each time the sum reaches 1000000. Without it, the emulator plays the samples of the host's time. A skip, a write to a full FIFO, a hold, a pause, and a halt are as for the synthesizer (§12.3): the player always runs.
- **A reset.** A reset of the system, a start over the debug link ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), and a write of `PCM_STATUS` with bit 31 set, by a program or over the debug link, empty the FIFO, set the rate to 0, clear the underrun flag, and the accumulator. The other bits of the write are ignored. Bit 31 of the status reads 0, so a program that writes back the status it read only clears the flag. A write of `PCM_STATUS` never waits, and a write of `PCM_DATA` right after it goes into the empty FIFO. A program that skips to another sound resets the player, fills the FIFO, and sets the rate again.
- **The samples** come out of the FPGA implementation with a strobe, at the player's rate, an underrun's 0 included. They are not mixed with the synthesizer's: the mixer, and the conversion to the rate of an output, are the system's (§12.3). The emulator's window plays both.
- **Finding the player.** A program reads `OPM_STATUS` first, whose bits 31..16 read `0x2151` only where the sound is (§12.1). Then the player is there if `PCM_STATUS` does not read 0.

To play the `n` samples at `buf`, at most 4096, at 8000 Hz:

                    MOVE    R1, PCM_DATA
                    MOVE    R2, buf
                    MOVE    R3, n
    :               MOVE    @R1, @R2++
                    DEC[M]  R3, R3
            ?!Z     JMP     :-
                    MOVE    @PCM_RATE, 8000
                    MOVE    @PCM_STATUS, 0  ; clear the underrun flag

A longer sound goes in the same way for its first 4096 samples, and the rest after the rate is set: each write to the full FIFO then waits for a sample to be played. At the end, the FIFO runs empty and the flag is set.

## 13. Sprites

The sprites are 128 movable images of 32×32 pixels, which a system draws over the screen in each of its modes (§1.1, §1.10, §1.12, §1.13), in the spirit of the sprites of QNICE-FPGA. Each pixel has 4 bits, an index into the sprite's own palette of 16 colors of 24 bits, or, by a bit of the sprite, 8 bits, an index into the 256 colors of the palette of the bitmap mode (§1.12). Index 0 is transparent in both. The images are in 128 bitmaps that the sprites share, one for an image of 4 bits a pixel and two for one of 8, so a sprite that shows another bitmap, for an animation or for one image many times, needs one store.

### 13.1 Memory

The sprites are in the block for video (§1.12):

| Address | Words | What |
|---|---|---|
| `0xFFFD0000` + 2n | 128 | Sprite n's position: x in bits 15..0, y in bits 31..16, both signed. |
| `0xFFFD0001` + 2n | 128 | Sprite n's control word: bit 31 shows the sprite, bits 27..8 are the fields and the bits of the table below, and bits 6..0 are the number of its bitmap. |
| `0xFFFD1000` + 16n + i | 2048 | Color i of sprite n's palette, `0x00RRGGBB`, as the palette of §1.12. Word 0 of each palette is not used, as index 0 is transparent. |
| `0xFFFD4000` + 128b + 4r + w | 16384 | Word w of row r of bitmap b: 8 pixels of 4 bits, the leftmost in bits 31..28. |
| `0xFFFD4000` + 256k + 8r + w | 16384 | The same words as images of 8 bits a pixel: word w of row r of the image in bitmaps 2k and 2k + 1, 4 pixels, the leftmost in bits 7..0. |

The bits of a control word:

| Bit | Name | What |
|---|---|---|
| 31 | Show | The sprite is shown. |
| 27..21 | Height | 0: 32 rows, or 64 with magnify y. 1 to 127: the rows of the grid that the sprite covers (§13.2). |
| 20..14 | Width | 0: 32 columns, or 64 with magnify x. 1 to 127: the columns of the grid that the sprite covers. |
| 13 | 8 bits a pixel | The image is two bitmaps, with the colors of the palette of the bitmap mode. |
| 12 | Behind | The sprite is behind the foreground of the screen (§13.2). |
| 11 | Magnify y | A pixel of the sprite is 2 rows of the grid high. Ignored with a height. |
| 10 | Magnify x | A pixel of the sprite is 2 columns of the grid wide. Ignored with a width. |
| 9 | Mirror y | The bitmap's rows are shown bottom to top. |
| 8 | Mirror x | The bitmap's columns are shown right to left. |
| 6..0 | Bitmap | The number of the sprite's bitmap. With 8 bits a pixel, bit 0 is ignored. |

The fields and the bits are independent, and each of their combinations is valid: a sprite may have a width and no height, with magnify y or without it, and a height and no width.

- **What a write keeps.** A position and a bitmap word keep all 32 bits. A control word keeps bits 31, 27..8, and 6..0, so bits 30..28 and bit 7 read 0, and a palette word keeps bits 23..0, so bits 31..24 read 0, as the palette of §1.12 does.
- **Reads.** The words read back what a write kept, so that `ADD @pos, @pos, 1` moves a sprite, and the debug link shows the sprites as they are. They are memory to every access, as the palette of §1.12 is: an instruction fetch reads them as a data read does, and `--dump` and the debug link read and write them.
- **The bitmaps.** Row r of a bitmap is its 4 words from 4r, row 0 the top. Pixel c of the row, 0 the leftmost, is bits `31−4(c mod 8)..28−4(c mod 8)` of word c/8, so the leftmost pixel of a word is in its top bits, as in a glyph of the font (§1.8). The bitmap mode has its leftmost pixel in the low byte of a word instead (§1.12), for the arrays of bytes of C, and so has an image of 8 bits a pixel. The high-resolution mode has it in the low 4 bits (§1.13), so 8 pixels of a bitmap in a word and the same 8 of a picture in that mode mirror each other: a program that copies one to the other reverses the 4-bit parts of each word.
- **8 bits a pixel.** With bit 13, the sprite's image is 32×32 bytes, 256 words, the room of two bitmaps: bitmaps 2k and 2k + 1, for a bitmap number of 2k or 2k + 1. The control word keeps bit 0 of the number as it was written, and only the drawing ignores it. Row r of the image is its 8 words from 8r, row 0 the top. Pixel c of the row is bits `8(c mod 4)+7..8(c mod 4)` of word c/4, so an array of bytes in the memory of a C program copies word by word, as to the bitmap mode. A pixel of value v, 1 to 255, has the color of the word at `0xFFFD2000` + v (§1.12), in every mode of the screen, and the sprite's own palette is not used. Value 0 is transparent, so such a sprite cannot show color 0 of the palette: a program that wants black there, where `nice_palette_default` has it, makes a second color black. The 16384 words hold 64 such images, or any mix of both kinds. In the text and the chunky mode the screen does not use that palette, so a program loads it for its sprites, and the high-resolution mode uses only its first 16 colors, or with bit 10 of the mode word those of the palettes that its rows have (§1.13).
- **Start and clear.** The words are 0 at the start of a run, and the debug link's clear makes them 0 ([DEBUG.md §6](DEBUG.md#6-the-debug-registers)), as it does the font RAM. So every sprite is hidden then.
- **Reserved.** `0xFFFD0100`–`0xFFFD0FFF`, `0xFFFD1800`–`0xFFFD1FFF`, `0xFFFD2100`–`0xFFFD2FFF`, and `0xFFFD3200`–`0xFFFD3FFF` are reserved for video. In the emulator they are ordinary memory.

`--no-screen-mode` makes the sprites' words ordinary memory, as it does the mode word and the palettes (§1.12), for comparing traces with an FPGA core.

### 13.2 Showing them

Bit 8 of the mode word (§1.10) shows the sprites, and bit 31 of a sprite's control word shows that sprite.

- **The grid.** A pixel of a sprite is a block of 2×2 pixels of the window (§1.3), and a position is on a grid of 640×512 over its 1280×1024. So a sprite covers 64×64 of the window's pixels, 4×2 characters, a pixel of the chunky mode is 4×4 pixels of a sprite, a pixel of the bitmap mode 2×2, and a pixel of the high-resolution mode is one pixel of a sprite. With `-2004` the grid is 640×400, over its 25 rows, and the memory stays where it is.
- **The position** is that of the sprite's top left pixel. A sprite at x = −8 shows its 24 right columns at the left edge, and one partly past the right or the bottom edge shows the part that is on the grid, so a sprite moves in or out a pixel at a time. One position word holds both coordinates, so a single store moves a sprite, and the display never shows half of a move.
- **Mirror and magnify.** Let (x0, y0) be the sprite's position, and mx and my 2 if it is magnified in x and in y, or else 1. The sprite covers the columns x0 to x0 + 32·mx − 1 of the grid, and the rows y0 to y0 + 32·my − 1. Column g and row h of them show the image's pixel in column c and row r, with c = (g − x0) / mx, or 31 − (g − x0) / mx with mirror x, and r = (h − y0) / my, or 31 − (h − y0) / my with mirror y. So mirror turns the image over in its own place, and one bitmap serves a figure that faces left and right. Magnify x makes the sprite 64 columns wide, and magnify y 64 rows high. With both, a pixel of the sprite is 4×4 pixels of the window, the size of a pixel of the bitmap mode, and the sprite covers 8×4 characters. The position stays that of the top left corner of what is shown, and a sprite partly off the grid shows the part on it, also one half of a magnified pixel.
- **Width and height.** A sprite with a width W, 1 to 127, covers the columns x0 to x0 + W − 1 of the grid, whether or not it has magnify x. Column x0 + k shows the image's column c(k) = ⌊32k / W⌋, or c(W − 1 − k) with mirror x. So mirror turns over what is shown, in its place. A height does the same for the rows, with magnify y and mirror y. A width of 32 shows the sprite as it is without one, and a width of 64 as magnify x does. Each pixel shown is the nearest one of the image, with no smoothing: a narrow sprite drops columns of its image, so a pattern such as a checkerboard does not hold, and a wide one repeats them. An object of several sprites has no gaps at any size if the program rounds the edges of its tiles, and gives each tile the difference of its two edges.
- **Order.** A sprite with a lower number is in front of one with a higher number, where both have a pixel that is not transparent. At each pixel of the window, the sprite in front is the one with the lowest number whose pixel there is not transparent. A sprite without the bit behind is in front of the screen there: the text with its cursor, or the pixels of another mode. A sprite with it is in front of the screen's backdrop, and behind its foreground, which is in the text mode the pixels of each character's glyph, and with the attributes of §1.1 those of its underline, and none of a blinking cell in the off half of the blink, in the chunky mode the pixels whose color, bits 31..20 of the word, is not 0, in the bitmap mode the pixels whose byte is not 0, and in the high-resolution mode the pixels whose 4 bits are not 0. The cursor (§1.4) swaps the two colors of its character, and does not change which pixels are the glyph's, so under it they still hide such a sprite. Where the foreground hides the sprite in front, the screen shows, and so the sprites behind that sprite do not show either, also those without the bit, as on QNICE-FPGA. A board's debugger overlay is in front of the sprites (§8).
- **The limit of a row.** All 128 sprites may be shown at once. The sprites without a width may all be on the same rows, also when all are magnified, have 8 bits a pixel, or have a height, and also on a row with sprites that have a width. The widths of the sprites on a row that have one may sum to 2048 columns, some three times the width of the grid. A sprite counts there if it is shown and covers the row, with its whole width, also where part of it is off the grid. What a row past 2048 shows of its sprites is not defined. So a program does not show a sprite that is wholly off the grid. The emulator shows every sprite, and its option `--sprites` tells the most columns that a row had in a run ([emulator README](../emulator/README.md#usage)).
- **The window** draws the sprites over the screen at each redraw, and `--snap` and `--frames` write them in their frames (§1.3). `--screen` and `--color` print the screen without them.

The frame counter of §1.11 counts at the start of each vertical blank, so a program that changes its sprites right after a count has the display show no frame half changed.

### 13.3 Programs

A program finds out whether the system has the sprites from the mode word: it writes its mode with bit 8 set and reads it back. Bit 8 set means that the system has them. A word of 0 means that it has not, and the program writes its mode alone again. A system without the sprites has no value with bit 8, so a write of one writes 0 there (§1.10, §8).

To show sprite 0 at (100, 50) with bitmap 5, in the text mode, after its palette and bitmap are written:

                    MOVE    @0xFFFD0000, 0x00320064 ; y = 50, x = 100
                    MOVE    @0xFFFD0001, 0x80000005 ; shown, bitmap 5
                    MOVE    @0xFFFFFF87, 0x100      ; text, with the sprites
                    MOVE    R1, @0xFFFFFF87
                    CMP     R1, 0x100
            ?!Z     JMP     no_sprites

A system has all five bits 12..8 of §13.1, or none of them. One that has bit 13 has those five too, and the palette at `0xFFFD2000`, also if it has no bitmap mode. One that has the width has the height, and bits 13..8 too. So a program finds out what it has in the same way: it writes a control word with a width, with bit 13, or with one of the five, and reads it back. To show sprite 0 with bitmap 5 mirrored in x, where the system has the bits:

                    MOVE    @0xFFFD0001, 0x80000105 ; shown, mirror x, bitmap 5
                    MOVE    R1, @0xFFFD0001
                    CMP     R1, 0x80000105
            ?!Z     JMP     no_bits

The runtime's `nice_sprites_on` finds out whether the system has the sprites, and its `nice_sprite_move`, `nice_sprite_show`, `nice_sprite_hide`, `nice_sprite_bitmap`, and `nice_sprite_palette` write the sprites' words ([runtime README](../runtime/README.md#device-routines)). `nice_sprite_show` takes the fields and the bits ORed into the number of the bitmap. The runtime has no routine that finds out whether the system has them: a program reads the control word back with `nice_peek`.

## 14. Keys held down, and joysticks

The keyboard of the console (§1.5, §8) gives a program bytes, as a terminal sends them: a key when it is pressed, again when it repeats, and nothing when it is released. So a program cannot tell from them how long a key is held, or which keys are held at once, as a game needs to. A system may have a bitmap of the keys held down beside them, which a program reads, once a frame, after the frame counter of §1.11 changes. It may have two joysticks too, which a program reads as two words in the same way.

### 14.1 Memory

The bitmap and the joysticks are in a block for input, below the block for video (§1.12):

| Address | Words | What |
|---|---|---|
| `0xFFFC0000`–`0xFFFC0007` | 8 | The keys held down: bit `n mod 32` of word `n / 32` is set while key `n` is held. |
| `0xFFFC0008` | 1 | The signature, `0x4B455953`, "KEYS" in ASCII. |
| `0xFFFC0009`–`0xFFFC000F` | 7 | Reserved for input. In the emulator they are ordinary memory. |
| `0xFFFC0010`, `0xFFFC0011` | 2 | Joystick 1, and joystick 2: bit 0 up, bit 1 down, bit 2 left, bit 3 right, and bit 4 fire, each 1 while it is held. Bits 31..5 read 0. |
| `0xFFFC0012` | 1 | The signature of the joysticks, `0x4A4F5953`, "JOYS" in ASCII. |
| `0xFFFC0013`–`0xFFFC00FF` | 237 | Reserved for input. In the emulator they are ordinary memory. |

- **The key numbers** are the USB HID usage IDs of the keyboard page, 0x07. A number names a key by its place on the keyboard, not by what it types, so `A` is 0x04 on every layout. The modifiers, 0xE0 to 0xE7, are in the last word.
- **One key, one bit.** A key sets the bit of its own ID, and only it. A key that a keyboard has on its own, such as the MEGA65's CRSR← and CRSR↑, sets 0x50 or 0x52, and not the bits of Shift and of another key, so that a program that reads Left does not see Right held too.
- **The console is not changed.** The keys still type into the console as before, and the bits do not depend on it: a key held while its bytes wait for room is shown, and a key that types nothing, such as Shift, Ctrl, or F13, has its bit too.
- **Reads and writes.** The 9 words of the keys and the 3 of the joysticks are read-only to a program: its write is ignored. They are memory to every access: an instruction fetch reads them as a data read does, and `--dump` and the debug link read them. A read has no side effect.
- **Keys from the host.** A host on the debug link ([DEBUG.md](DEBUG.md)) holds keys of its own, so that a script can play a game. Its write to `0xFFFC0000`–`0xFFFC0007` replaces the 32 keys of that word that the host holds, and its write to `0xFFFC0010` or `0xFFFC0011` replaces what it holds of that joystick, bits 4..0 alone. One to a signature is ignored. Every read, the host's included, returns the keyboard's keys, or the joystick's switches, ORed with the host's. What follows holds for the host's joysticks as for its keys. As for every device, the host writes while the processor is paused, held, or halted (DEBUG.md §3). A hold, a start, and a clear keep the host's keys. A reset of the system releases them all, and so does a host's connection to the emulator over TCP, so after every `b` the host holds none. On another system a new connection may leave them (DEBUG.md §7.1), and a UART has none, so there a host releases its keys before it leaves. They test a program, not a keyboard.
- **What is not promised.** A keyboard may not show every combination of keys held at once: a matrix may ghost, and a PS/2 or USB keyboard has a limit of its own, so two players choose keys that the keyboard shows together. A program that reads the bitmap once a frame may miss a tap shorter than a frame, whose bytes still reach the console.

Of the joysticks:

- **What is held.** A word shows each switch as it is. The stick of a joystick does not close up and down at once, but a game controller, a host, and the file of `--keys` (§14.2) may, and then both bits are 1. The program decides what that means.
- **Bits 31..5 are reserved.** A later button would have one of them. So a program tests the bits that it knows, and does not compare the whole word.
- **The console and the keys are not changed.** A joystick types nothing, and sets no bit of the keys.
- **Bounce.** A switch bounces for some milliseconds as it closes and as it opens, and a system may show that. A frame is longer, so a program that reads the words once a frame sees each change once. One that reads them more often may see a change several times. A program that reads once a frame may miss a tap shorter than a frame.

A keyboard that has the bitmap gives at least these keys:

| Keys | IDs |
|---|---|
| `A` to `Z` | 0x04 to 0x1D |
| `1` to `9`, `0` | 0x1E to 0x26, 0x27 |
| Return | 0x28 |
| Esc | 0x29 |
| Space | 0x2C |
| Right, Left, Down, Up | 0x4F, 0x50, 0x51, 0x52 |
| Left Ctrl | 0xE0 |
| Left Shift, Right Shift | 0xE1, 0xE5 |

A keyboard with one Ctrl gives 0xE0 for it. The IDs of the other keys are those of the USB HID Usage Tables.

### 14.2 The emulator

With `--window`, the window keeps the bitmap from the key events of SDL, whose scancodes are the HID IDs. A key down sets the key's bit, and a key up clears it. A repeat of a key changes nothing, and a scancode above 0xFF has no bit. When the window loses the focus, it clears the bitmap, as it gets no key up for a key released then. The bitmap follows the keys also while the processor is held, paused, or halted, and a reset and the debug link's clear leave it. Without the window, no key is held, but those of `--keys` and, with `--link`, those of the host (§14.1), which are a bitmap of their own too: the window's loss of the focus leaves them.

With `--step-time`, the option `--keys FILE` holds and releases keys at the frames of the frame counter (§1.11) that FILE names, so that a run that repeats can drive a program that reads the bitmap ([emulator README](../emulator/README.md#keys-held-down)). Before each step, the emulator applies every event whose frame the counter has reached, so a program that reads the count N and then the bitmap sees the events of frame N. The file's keys are a bitmap of their own, and a read returns it ORed with the window's, so the window's loss of the focus leaves them. An event sets or clears a bit only, and types nothing into the console. The file holds and releases the switches of the joysticks too, apart from those of the controllers.

With `--window`, the joysticks are game controllers that SDL knows. The first controller that SDL reports is joystick 1, and the second is joystick 2. A controller plugged in later is the first joystick that has none, and one that is unplugged releases its joystick. The d-pad gives the directions, and so does the left stick past half of its way, and the south button, A or Cross, is fire. Without the focus, SDL gives the window no press of a controller, but it still gives the releases, so the window does not release the joysticks when it loses the focus. If SDL cannot start its controllers, the window says so and goes on without them.

The emulator has the signatures with and without the window. `--no-keys` makes the 9 words of the keys and the 3 of the joysticks ordinary memory, for comparing traces with an FPGA core, whose simulation has no keyboard.

### 14.3 Programs

A program finds out whether the system has the bitmap from the signature: it writes 0 there and reads it back. `0x4B455953` means that the system has the bitmap. A system without it may have RAM there (§8), which keeps the 0, or nothing, which reads 0. A system without a keyboard may have the bitmap, with no key ever held.

To find the bitmap, and then to test the key Left, 0x50, bit 16 of word 2:

                    MOVE    @0xFFFC0008, 0
                    SUB[M]  R0, @0xFFFC0008, 0x4B455953
            ?!Z     JMP     no_keys
                    ...
                    AND[M]  R0, @0xFFFC0002, 0x10000
            ?!Z     JMP     left_held

The runtime's `nice_keys_present` and `nice_key_down` do this, and `nice_joys_present` and `nice_joy` the same for the joysticks ([runtime README](../runtime/README.md#device-routines)).

A program finds the joysticks in the same way, from their own signature, as a system may have the keys and no joysticks: it writes 0 to `0xFFFC0012` and reads it back, and `0x4A4F5953` means that the system has the words. It does not mean that a joystick is plugged in: with none, the word reads 0. So a program takes the keys too. A game for one player ORs the two words, so that either joystick will do:

                    MOVE    @0xFFFC0012, 0
                    SUB[M]  R0, @0xFFFC0012, 0x4A4F5953
            ?!Z     JMP     no_joysticks
                    ...
                    OR      R1, @0xFFFC0010, @0xFFFC0011
                    AND[M]  R0, R1, 0x10
            ?!Z     JMP     fire_held

A host on the debug link finds the bitmap, and the joysticks, from the signature too, but without the write of 0, which would change the RAM of a paused program on a system without the bitmap. Then it writes its keys, or its switches, and reads them back. A system that takes them from the host shows them, and one that does not shows the keyboard's and the joysticks' alone.

To play a game, a host stops it once a frame: with a write watchpoint (DEBUG.md §6) on a word that the game writes once a frame, such as the position of a sprite. At each stop it reads what it needs, writes its keys, and goes on. With `--step-time`, and a host that acts only at the stops, they come at the same steps in each run, however long the host takes. A game that polls the console, as a BASIC program of NiceMonMEGA65 does, needs `--input FILE` for that, with the text that starts it, as a console read of the link waits for the host's bytes (DEBUG.md §7.2).

## 15. Random numbers

The emulator and the FPGA implementation map a word of random numbers at `0xFFFFFF52`, inside the block of the performance counters (§3). A program reads it for a number that it cannot predict, and nor can anyone else: a sequence number of TCP, the ID of a DNS query, a port, a salt, or a seed. The microsecond counter (§3) is no such number, as anyone who knows about when the program started can guess it.

| Address | Name | A data read returns | A write |
|---|---|---|---|
| `0xFFFFFF52` | `RANDOM` | 32 bits that cannot be predicted, never 0 | is ignored |
| `0xFFFFFF53` | `NOISE` | the raw sample of the system's source of noise, or 0 without one | is ignored |

- **A read has no side effect.** The generator runs on its own, as a counter does, and a read only looks at it. So the debug link reads the word as the processor does ([DEBUG.md §3](DEBUG.md#3-requests-and-answers)), and a paused program that the host inspected goes on as it would have.
- **Two reads give two words** that share no bits of the generator, however close the reads are. That holds for the two reads of one instruction too, as in `CMP @RANDOM, @RANDOM`.
- **Never 0.** A word of the generator that would be 0 reads as 1. The word reads 0 on every system without the generator that runs the programs of this release (§8), so a 0 tells a program that the system has none, and it falls back to the clock.
- **Nothing resets it.** The generator runs from the load of the FPGA, or from the start of the emulator. A start of the processor leaves it, as it leaves the clock of §10, so a program that is started again sees other numbers. A reset of the system leaves it too.
- **A write is ignored.** A program that wants to add what it knows to the word hashes the two in software.
- **`NOISE` shows the source.** The words of `RANDOM` look random whatever the source does, so `NOISE` is the only way to see that a source works. A test reads it, and so does a tool that estimates the source's entropy. The system's documents say what the word holds (§8). A read has no side effect. The emulator has no source, and its `NOISE` reads 0.

**What it promises.** A word fit for a sequence number, a transaction ID, a port, a salt, and a seed: a peer on the network, and a program that has read earlier words, cannot guess the next. The second half holds because the FPGA implementation's generator is a cipher, and the emulator's source is the host's. The generator promises no more than the system feeds it. Its initial state is in the bitstream, so right after the load a word is only as hard to guess as the input so far, and a board's own documents say what feeds it (§8). A board's documents give a measurement of its source of noise. On NiceMonMEGA65 that is its `doc/SYSTEM.md`, "Random numbers": bits 7..1 of a reading, which the generator takes (bit 0 is always 0), have a min-entropy of 5.13 bits on the MEGA65 R6 and 3.70 bits on the Nexys4DDR, by NIST's `ea_non_iid` of SP 800-90B on 2^20 readings. A measurement is no proof, so the word does not promise the quality that a key of a cipher needs.

**The FPGA implementation** has the generator in `hdl/src/random.vhd`, built beside the core ([hdl/README.md](../hdl/README.md#the-word-of-random-numbers)). It is Trivium, the stream cipher of eSTREAM's hardware portfolio, which takes 32 steps in every cycle from the load of the FPGA. The word is the 32 bits of the key stream of the cycle. The system feeds the times of its events, and the noise of a source, into the state of the cipher, a bit of each in every cycle.

**The emulator** takes the word from the host's own source of random numbers.

- With `--step-time`, the word is instead a function of a fixed seed, of the steps since the emulator started, and of the data reads of its instruction before it. So a run reads the same each time, a start over the debug link does not repeat the numbers, and the two reads of one instruction differ. A wait step of a skip (§3) is a step. The function is the emulator's own, and a program must not count on its values.
- With `--no-cycle-counter`, the word is ordinary memory, as the words of the cycle counter, the microsecond counter, the clock, and the frame counter are, for comparing traces with an FPGA core, whose generator gives other numbers.

To take a seed, with the clock where the system has no generator:

                    MOVE    R1, @RANDOM
                    CMP     R1, 0
            ?Z      MOVE    R1, @TIME_LO

The C library's `nice_random()` and `getentropy()` read the word ([runtime README](../runtime/README.md#c-library)).
