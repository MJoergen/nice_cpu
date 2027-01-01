// Access to NICE memory and I/O devices from wasm code (WASM.md).
#ifndef _NICE_H
#define _NICE_H

// The device routines of ABI.md, with the same names and meanings as
// in the runtime library, but for nice_print, which takes the bytes of a
// C string, not one character per word. Programs use these, not the addresses below.

// Writes bits 7..0 of c to the console. Not defined in C: the translator
// turns this import into the assembly routine _nice_putc of lib.nasm
// (WASM.md), which goes through ___putc_vector, so that a program under a
// monitor prints on the monitor's output (ABI.md).
__attribute__((import_module("env"), import_name("nice_putc")))
void nice_putc(int c);

// Waits for the next input byte from the console and returns it, 0 to
// 255, or -1 once the line's input has ended. A keyboard's bytes may still
// come after that (DEVICES.md §1).
int nice_getc(void);

// Like nice_getc, but returns -2 at once if no byte is waiting.
int nice_pollc(void);

// Writes the bytes of s up to its first 0 to the console, with no newline.
void nice_print(const char *s);

// The performance counters (DEVICES.md §3): the clock cycles and the
// instructions since reset.
unsigned long long nice_cycles(void);
unsigned long long nice_instructions(void);

// floor(sqrt(x)), with the math unit's ISQRT64 (DEVICES.md §2), or in
// software on a system without it. Not defined in C: the translator turns
// this import into the routine _nice_isqrt64 of muldiv_mpu.nasm or
// muldiv_soft.nasm.
__attribute__((import_module("env"), import_name("nice_isqrt64")))
unsigned nice_isqrt64(unsigned long long x);

// The microseconds since reset, from the counter of DEVICES.md §3 that is
// exact on every board. There is no assembly routine for it: it is C
// only.
unsigned long long nice_micros(void);

// The clock of the time of day (DEVICES.md §10), C only as well.
// nice_clock returns the seconds since the Unix epoch, and stores the
// microseconds within the second in *usec if usec is not null.
// nice_clock_isset returns 1 if the clock holds a time, set by a program
// or the system, and 0 if not. nice_clock_set sets it to sec seconds and
// usec microseconds, 999999 at most.
unsigned long long nice_clock(unsigned *usec);
int nice_clock_isset(void);
void nice_clock_set(unsigned long long sec, unsigned usec);

// The word of random numbers (DEVICES.md §15), C only as well: 32 bits
// that cannot be predicted, never 0, or 0 on a system without the
// generator, where a program falls back to the clock. rand() does not
// seed itself from it: a program that wants other numbers on each run
// calls srand(nice_random()). getentropy() of unistd.h fills a buffer.
unsigned nice_random(void);

// The emulator's 80x32 character screen. nice_screen_put writes c, the
// character in bits 7..0 and its color above, to a column, 0 to 79, of a
// row, 0 to 31. nice_screen_clear writes NICE_SCREEN_BLANK, a blank in
// white on black, to every word.
void nice_screen_put(int col, int row, int c);
void nice_screen_clear(void);

// The frame counter and the bitmap mode (DEVICES.md §1.11, §1.12).
// nice_frame_wait waits for the frame counter to change, and returns its
// new count. nice_bitmap_copy copies the NICE_BITMAP_WORDS words of frame,
// a multiple of 4 bytes, 4 pixels to a word as a uint8_t[320 * 256] holds
// them, to the screen; a program that shows a frame without tearing calls
// nice_frame_wait first, and then nice_bitmap_copy at once.
// nice_palette_default loads the palette with the colors of RGB 3-3-2:
// pixel value v has the red of bits 7..5, the green of bits 4..2, and the
// blue of bits 1..0.
unsigned nice_frame_wait(void);
void nice_bitmap_copy(const void *frame);
void nice_palette_default(void);

// The high-resolution mode (DEVICES.md §1.13). nice_hires_copy copies the
// NICE_HIRES_WORDS words of frame, a multiple of 4 bytes, 8 pixels to a
// word, the leftmost in bits 3..0, to the screen, as nice_bitmap_copy
// does. nice_palette_hires loads the first 16 colors of the palette, those
// of the mode: 0 to 14 are the colors NICE_BG_BLACK to NICE_BG_DARK_BLUE
// below, in their order, and 15 is orange, 0xFF8800. The other colors stay
// as they are. nice_row_palettes_copy copies the NICE_HIRES_ROWS words of
// palettes, the palette of each row, 0 to 15, to NICE_ROW_PALETTES; a
// program calls it right after nice_frame_wait.
void nice_hires_copy(const void *frame);
void nice_palette_hires(void);
void nice_row_palettes_copy(const unsigned *palettes);

// The sprites (DEVICES.md §13). nice_sprites_on shows the screen in mode, one that the system
// has (find NICE_MODE_ATTRS first, §1.10), with the sprites, and returns 1, if the system has
// them; or else in mode alone, and returns 0. nice_sprite_move puts sprite n, 0 to 127, at
// x and y on the grid of 640x512, with one store; a position may be
// negative. nice_sprite_show shows it with bitmap b, 0 to 127, ORed with
// the bits NICE_SPRITE_MIRROR_X to NICE_SPRITE_8BIT, a width, and a
// height, which the system keeps if it has them, and nice_sprite_hide
// hides it. nice_sprite_bitmap copies the
// NICE_SPRITE_BITMAP_WORDS words of bitmap to bitmap b, 4 words a row,
// 8 pixels of 4 bits a word, the leftmost in bits 31..28. The image of a
// sprite with NICE_SPRITE_8BIT is two bitmaps, b even and b + 1, 8 words
// a row, 4 pixels of 8 bits a word, the leftmost in bits 7..0, so two
// calls copy it, the second with bitmap + NICE_SPRITE_BITMAP_WORDS.
// nice_sprite_palette copies the 16 colors of colors, 0x00RRGGBB, to the
// palette of sprite n; color 0 is transparent. A sprite with
// NICE_SPRITE_8BIT has the colors at NICE_PALETTE instead.
int nice_sprites_on(unsigned mode);
void nice_sprite_move(int n, int x, int y);
void nice_sprite_show(int n, int b);
void nice_sprite_hide(int n);
void nice_sprite_bitmap(int b, const unsigned *bitmap);
void nice_sprite_palette(int n, const unsigned *colors);

// The keys held down (DEVICES.md §14). nice_keys_present returns 1 if the
// system has them, or else 0: it writes 0 to their signature and reads it
// back. nice_key_down returns 1 while the key with the USB HID usage ID
// id, 0 to 255, is held, or else 0; NICE_KEY_* name the IDs of the keys
// that a keyboard gives at least.
int nice_keys_present(void);
int nice_key_down(int id);

// The joysticks (DEVICES.md §14). nice_joys_present returns 1 if the
// system has them, or else 0, as nice_keys_present does; a 1 does not mean
// that one is plugged in. nice_joy returns the word of joystick n, 1 or 2,
// the bits NICE_JOY_UP to NICE_JOY_FIRE of the switches that are held, and
// 0 for any other n. A game for one player takes
// nice_joy(1) | nice_joy(2), and the keys too.
int nice_joys_present(void);
unsigned nice_joy(int n);

#define NICE_SCREEN_COLS 80
#define NICE_SCREEN_ROWS 32
// The blank that nice_screen_clear writes: a space in white on black, the
// colors a board's monitor writes in, so that the cursor of DEVICES.md §1.4,
// which swaps the colors of its cell, shows on it. A blank of color 0 is
// black on black, and so is the cursor on it. Its white has no
// NICE_ATTR_UNDERLINE, so that the blank has no underline with the
// attributes of §1.1 on: its blue is 0xE, which shows as 0xF with them.
#define NICE_SCREEN_BLANK ((NICE_FG_WHITE & ~NICE_ATTR_UNDERLINE) | NICE_BG_BLACK | ' ')

// The colors of a screen word (DEVICES.md §1.1): NICE_FG_* in bits 19..8, the
// foreground, and NICE_BG_* in bits 31..20, the background. A color is a
// foreground, a background, and a character or-ed, and a color left out is
// black: NICE_FG_YELLOW | NICE_BG_BLUE | 'A'. runtime/colors.nasm, nice.zig, and
// nice.rs have the same colors.
#define NICE_FG_BLACK 0x00000000u
#define NICE_FG_RED 0x000F0000u
#define NICE_FG_GREEN 0x0000F000u
#define NICE_FG_YELLOW 0x000FF000u
#define NICE_FG_BLUE 0x00000F00u
#define NICE_FG_MAGENTA 0x000F0F00u
#define NICE_FG_CYAN 0x0000FF00u
#define NICE_FG_WHITE 0x000FFF00u
#define NICE_FG_GRAY 0x00088800u
#define NICE_FG_LIGHT_GRAY 0x000CCC00u
#define NICE_FG_LIGHT_RED 0x000F6600u
#define NICE_FG_LIGHT_GREEN 0x0008E800u
#define NICE_FG_LIGHT_BLUE 0x0000DF00u
#define NICE_FG_NAVY 0x00000A00u
#define NICE_FG_DARK_BLUE 0x00003600u
#define NICE_BG_BLACK 0x00000000u
#define NICE_BG_RED 0xF0000000u
#define NICE_BG_GREEN 0x0F000000u
#define NICE_BG_YELLOW 0xFF000000u
#define NICE_BG_BLUE 0x00F00000u
#define NICE_BG_MAGENTA 0xF0F00000u
#define NICE_BG_CYAN 0x0FF00000u
#define NICE_BG_WHITE 0xFFF00000u
#define NICE_BG_GRAY 0x88800000u
#define NICE_BG_LIGHT_GRAY 0xCCC00000u
#define NICE_BG_LIGHT_RED 0xF6600000u
#define NICE_BG_LIGHT_GREEN 0x8E800000u
#define NICE_BG_LIGHT_BLUE 0x0DF00000u
#define NICE_BG_NAVY 0x00A00000u
#define NICE_BG_DARK_BLUE 0x03600000u
// The attributes of a character, while NICE_MODE_ATTRS turns them on in the
// text (DEVICES.md §1.1, §1.10): the lowest bit of the foreground's blue
// underlines it, and that of the background's blue makes it blink. The
// colors above with a blue of 0xF have them set, so a program with the
// attributes on clears them where it wants neither, as in
// NICE_FG_WHITE & ~NICE_ATTR_MASK.
#define NICE_ATTR_UNDERLINE 0x00000100u
#define NICE_ATTR_BLINK 0x00100000u
#define NICE_ATTR_MASK 0x00100100u

// The devices' addresses and bits (DEVICES.md §1, §3, §10, §15), for nice.c. The
// console is read here; it is written through nice_putc.
#define NICE_CONSOLE 0xFFFFFF00u
#define NICE_CONSOLE_BYTE 0x100u
#define NICE_CONSOLE_END 0x200u
#define NICE_CYCLE_LO 0xFFFFFF40u
#define NICE_CYCLE_HI 0xFFFFFF41u
#define NICE_INSTR_LO 0xFFFFFF42u
#define NICE_INSTR_HI 0xFFFFFF43u
#define NICE_TIME_LO 0xFFFFFF44u
#define NICE_TIME_HI 0xFFFFFF45u
#define NICE_CLOCK_USEC 0xFFFFFF46u
#define NICE_CLOCK_SEC_LO 0xFFFFFF47u
#define NICE_CLOCK_SEC_HI 0xFFFFFF48u
#define NICE_CLOCK_STATUS 0xFFFFFF49u
#define NICE_RANDOM 0xFFFFFF52u
#define NICE_SCREEN 0xFFFF0000u
// The screen's mode word (DEVICES.md §1.10): write NICE_MODE_CHUNKY and read
// it back, to find out whether the system has 160x128 pixels, one word each
// at NICE_SCREEN + 160*y + x, colored as a NICE_BG_* color.
#define NICE_SCREEN_MODE 0xFFFFFF87u
#define NICE_MODE_TEXT 0u
#define NICE_MODE_CHUNKY 1u
#define NICE_PIXEL_COLS 160
#define NICE_PIXEL_ROWS 128
// Mode 2 is the bitmap of DEVICES.md §1.12: 320x256 pixels, a byte each,
// 4 to a word, the leftmost in bits 7..0, in the colors of the palette,
// 256 words of 0x00RRGGBB from NICE_PALETTE. The frame counter of §1.11
// is at NICE_FRAMES.
#define NICE_MODE_BITMAP 2u
#define NICE_BITMAP_COLS 320
#define NICE_BITMAP_ROWS 256
#define NICE_BITMAP_WORDS 20480
#define NICE_PALETTE 0xFFFD2000u
// Mode 3 is the high-resolution mode of DEVICES.md §1.13: 640x512 pixels
// of 4 bits, 8 to a word, the leftmost in bits 3..0, in the first 16
// colors of the palette. Pixel (x, y) is bits 4 * (x % 8) + 3 to
// 4 * (x % 8) of the word at NICE_SCREEN + 80 * y + x / 8.
#define NICE_MODE_HIRES 3u
#define NICE_HIRES_COLS 640
#define NICE_HIRES_ROWS 512
#define NICE_HIRES_WORDS 40960
// Bit 10 of the mode word gives each row of the mode a palette of its
// own: a pixel of value v in row y has the color at
// NICE_PALETTE + 16 * p + v, where p is bits 3..0 of the word at
// NICE_ROW_PALETTES + y. Poke NICE_MODE_HIRES | NICE_MODE_ROW_PALETTES and
// peek it back, to find out whether the system has them.
#define NICE_MODE_ROW_PALETTES 0x400u
#define NICE_ROW_PALETTES 0xFFFD3000u
#define NICE_FRAMES 0xFFFFFF10u
// Bit 8 of the mode word shows the sprites of DEVICES.md §13, in each
// mode. Sprite n's position is at NICE_SPRITES + 2n, x in bits 15..0 and
// y in bits 31..16, and its control word after it: NICE_SPRITE_SHOW, the
// bits of §13.1 from NICE_SPRITE_MIRROR_X to NICE_SPRITE_8BIT, a width
// and a height, and the number of its bitmap. A width w, 1 to 127 columns
// of the grid, is w * NICE_SPRITE_WIDTH, and a height h is
// h * NICE_SPRITE_HEIGHT; the widths on a row may sum to
// NICE_SPRITE_ROW_COLS (§13.2). Color i of its palette is at
// NICE_SPRITE_PALETTES + 16n + i, and row r of bitmap b at
// NICE_SPRITE_BITMAPS + 128b + 4r.
#define NICE_MODE_SPRITES 0x100u
// Bit 9 of the mode word turns on the attributes of the text (DEVICES.md
// §1.1): poke NICE_MODE_ATTRS and peek it back, to find out whether the
// system has them.
#define NICE_MODE_ATTRS 0x200u
#define NICE_SPRITES 0xFFFD0000u
#define NICE_SPRITE_PALETTES 0xFFFD1000u
#define NICE_SPRITE_BITMAPS 0xFFFD4000u
#define NICE_SPRITE_SHOW 0x80000000u
#define NICE_SPRITE_MIRROR_X 0x100u
#define NICE_SPRITE_MIRROR_Y 0x200u
#define NICE_SPRITE_MAGNIFY_X 0x400u
#define NICE_SPRITE_MAGNIFY_Y 0x800u
#define NICE_SPRITE_BEHIND 0x1000u
#define NICE_SPRITE_8BIT 0x2000u
#define NICE_SPRITE_WIDTH 0x4000u
#define NICE_SPRITE_HEIGHT 0x200000u
#define NICE_SPRITE_COUNT 128
#define NICE_SPRITE_SIZE 32
#define NICE_SPRITE_BITMAP_WORDS 128
#define NICE_SPRITE_COLS 640
#define NICE_SPRITE_ROWS 512
#define NICE_SPRITE_ROW_COLS 2048
// The keys held down of DEVICES.md §14: bit id % 32 of the word at
// NICE_KEYS + id / 32 is set while the key with the USB HID usage ID id is
// held, and NICE_KEYS_SIGNATURE reads NICE_KEYS_ID where the system has
// them. The letters follow NICE_KEY_A in order, to 0x1D for Z, and the
// digits 1 to 9 NICE_KEY_1, to 0x26; 0 is NICE_KEY_0.
#define NICE_KEYS 0xFFFC0000u
#define NICE_KEYS_SIGNATURE 0xFFFC0008u
#define NICE_KEYS_ID 0x4B455953u
#define NICE_KEY_A 0x04u
#define NICE_KEY_1 0x1Eu
#define NICE_KEY_0 0x27u
#define NICE_KEY_RETURN 0x28u
#define NICE_KEY_ESC 0x29u
#define NICE_KEY_SPACE 0x2Cu
#define NICE_KEY_RIGHT 0x4Fu
#define NICE_KEY_LEFT 0x50u
#define NICE_KEY_DOWN 0x51u
#define NICE_KEY_UP 0x52u
#define NICE_KEY_LCTRL 0xE0u
#define NICE_KEY_LSHIFT 0xE1u
#define NICE_KEY_RSHIFT 0xE5u
// The joysticks of DEVICES.md §14: joystick n, 1 or 2, is the word at
// NICE_JOYS + n - 1, with the bits below, each 1 while the switch is held.
// Its other bits are reserved, so a program tests the bits that it knows.
// NICE_JOYS_SIGNATURE reads NICE_JOYS_ID where the system has them.
#define NICE_JOYS 0xFFFC0010u
#define NICE_JOYS_SIGNATURE 0xFFFC0012u
#define NICE_JOYS_ID 0x4A4F5953u
#define NICE_JOY_UP 0x01u
#define NICE_JOY_DOWN 0x02u
#define NICE_JOY_LEFT 0x04u
#define NICE_JOY_RIGHT 0x08u
#define NICE_JOY_FIRE 0x10u

// Reads the NICE word at a word address.
__attribute__((import_module("nice"), import_name("peek")))
unsigned nice_peek(unsigned addr);

// Writes val to the NICE word at a word address.
__attribute__((import_module("nice"), import_name("poke")))
void nice_poke(unsigned addr, unsigned val);

// The end of the linear memory in bytes, also where only its start is
// reserved, which has no page count (WASM.md, Linear memory).
__attribute__((import_module("nice"), import_name("heap_end")))
unsigned nice_heap_end(void);

// memory.grow by pages: the old size in pages, or -1. Where only the
// start of the memory is reserved, always -1.
__attribute__((import_module("nice"), import_name("grow")))
int nice_grow(int pages);

// The word address of byte 0 of the linear memory, MEMBASE (WASM.md, The
// module nice). The word that holds the byte at p, a multiple of 4, is
// nice_base() + (uintptr_t)p / 4, for a routine in assembly or a device
// that takes a word address.
__attribute__((import_module("nice"), import_name("base")))
unsigned nice_base(void);

#endif
