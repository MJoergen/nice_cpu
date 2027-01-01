// The device routines of nice.h, with "ab" as the console input. main
// returns the number of checks of the counters, the screen, the bitmap and
// the high-resolution mode, the sprites, the keys, and the square root that fail, 0. It does not wait for
// a frame, as the cores of hdl/, which run it too, have no frame counter.
#include <nice.h>
#include <stdio.h>
#include <stdlib.h>

int main(void)
{
    nice_print("Hi");
    nice_putc(0x10A); // only bits 7..0 count: a newline

    // 'a', 'b', then the end of the input: 97 98 -1 -1.
    int a = nice_getc();
    int b = nice_pollc();
    int c = nice_pollc();
    int d = nice_getc();
    printf("%d %d %d %d\n", a, b, c, d);

    // Each reading counts the instructions of the one before it, so the
    // counters grow. The emulator counts one cycle per instruction here,
    // as there are no interrupts, and the counts are far below 2^32.
    int fails = 0;
    unsigned long long i1 = nice_instructions();
    unsigned long long c1 = nice_cycles();
    unsigned long long i2 = nice_instructions();
    unsigned long long c2 = nice_cycles();
    fails += !(i1 > 0 && i2 > i1 && c2 > c1);
    fails += !(c1 > i1 && c2 > i2);
    fails += (i2 >> 32) != 0 || (c2 >> 32) != 0;

    // The screen is ordinary memory on the emulator, so it reads back.
    nice_screen_clear();
    nice_screen_put(0, 0, 'O');
    nice_screen_put(2, 1, 0xC80FF021);
    nice_screen_put(79, 31, 'Z');
    fails += nice_peek(NICE_SCREEN) != 'O';
    fails += nice_peek(NICE_SCREEN + 1) != NICE_SCREEN_BLANK;
    fails += nice_peek(NICE_SCREEN + 82) != 0xC80FF021;
    fails += nice_peek(NICE_SCREEN + 2239) != NICE_SCREEN_BLANK;
    fails += nice_peek(NICE_SCREEN + 2558) != NICE_SCREEN_BLANK;
    fails += nice_peek(NICE_SCREEN + 2559) != 'Z';

    // The palette of RGB 3-3-2: 0x6D is 011 011 01. And a frame, a byte a
    // pixel, from the heap, whose pixels (0, 0), (3, 0), and (319, 255)
    // are bytes 0, 3, and 3 of the first and the last word on the screen
    // (DEVICES.md §1.12). malloc's blocks are 8-aligned.
    nice_palette_default();
    fails += nice_peek(NICE_PALETTE) != 0;
    fails += nice_peek(NICE_PALETTE + 4) != 0x2400;
    fails += nice_peek(NICE_PALETTE + 0x6D) != 0x6D6D55;
    fails += nice_peek(NICE_PALETTE + 255) != 0xFFFFFF;
    unsigned char *frame = calloc(NICE_BITMAP_COLS * NICE_BITMAP_ROWS, 1);
    if (!frame)
        return 100;
    frame[0] = 1;
    frame[3] = 4;
    frame[NICE_BITMAP_COLS * NICE_BITMAP_ROWS - 1] = 0xDD;
    nice_bitmap_copy(frame);
    fails += nice_peek(NICE_SCREEN) != 0x04000001;
    fails += nice_peek(NICE_SCREEN + 1) != 0;
    fails += nice_peek(NICE_SCREEN + NICE_BITMAP_WORDS - 1) != 0xDD000000;
    free(frame);

    // The high-resolution mode (DEVICES.md §1.13): the palette's first 16
    // colors change to those of the mode, black, red, and orange among
    // them, and the others stay, the one after them too. And a frame, whose
    // pixels (0, 0), (7, 0), and (639, 511) are in the first and the last
    // word on the screen.
    nice_poke(NICE_PALETTE, 0xABCDEF);
    nice_poke(NICE_PALETTE + 16, 0x123456);
    nice_palette_hires();
    fails += nice_peek(NICE_PALETTE) != 0;
    fails += nice_peek(NICE_PALETTE + 1) != 0xFF0000;
    fails += nice_peek(NICE_PALETTE + 15) != 0xFF8800;
    fails += nice_peek(NICE_PALETTE + 16) != 0x123456;
    fails += nice_peek(NICE_PALETTE + 0x6D) != 0x6D6D55;
    unsigned *hires = malloc(NICE_HIRES_WORDS * sizeof *hires);
    if (!hires)
        return 101;
    hires[0] = 0x40000001;
    hires[NICE_HIRES_WORDS - 1] = 0xD0000000;
    nice_hires_copy(hires);
    fails += nice_peek(NICE_SCREEN) != 0x40000001;
    fails += nice_peek(NICE_SCREEN + NICE_HIRES_WORDS - 1) != 0xD0000000;
    free(hires);

    // The palettes of its rows: the first and the last of the table.
    static unsigned rows[NICE_HIRES_ROWS];
    rows[0] = 15;
    rows[NICE_HIRES_ROWS - 1] = 10;
    nice_row_palettes_copy(rows);
    fails += nice_peek(NICE_ROW_PALETTES) != 15;
    fails += nice_peek(NICE_ROW_PALETTES + 1) != 0;
    fails += nice_peek(NICE_ROW_PALETTES + NICE_HIRES_ROWS - 1) != 10;

    // The sprites, as runtime/test/sprites.nasm sets them, but with the
    // bits mirror x, behind, and 8 bits a pixel alone, 100 columns by 77
    // rows, and for a mode word that has no mode, which the cores of hdl/ keep.
    static unsigned bitmap[NICE_SPRITE_BITMAP_WORDS];
    static unsigned colors[16];
    bitmap[0] = 0x12345678;
    bitmap[NICE_SPRITE_BITMAP_WORDS - 1] = 0x9ABCDEF0;
    for (unsigned i = 0; i < 16; i++)
        colors[i] = i * 0x110000;
    fails += nice_sprites_on(NICE_MODE_TEXT) != 1;
    fails += nice_peek(NICE_SCREEN_MODE) != NICE_MODE_SPRITES;
    nice_sprite_bitmap(5, bitmap);
    nice_sprite_palette(127, colors);
    nice_sprite_move(127, -8, 511);
    nice_sprite_show(127, 5 | NICE_SPRITE_MIRROR_X | NICE_SPRITE_BEHIND | NICE_SPRITE_8BIT
                              | 100 * NICE_SPRITE_WIDTH | 77 * NICE_SPRITE_HEIGHT);
    nice_sprite_show(0, 1);
    nice_sprite_hide(0);
    fails += nice_peek(NICE_SPRITES + 254) != 0x01FFFFF8;
    fails += nice_peek(NICE_SPRITES + 255) != 0x89B93105;
    fails += nice_peek(NICE_SPRITES + 1) != 0;
    fails += nice_peek(NICE_SPRITE_PALETTES + 16 * 127 + 15) != 0xFF0000;
    fails += nice_peek(NICE_SPRITE_BITMAPS + 128 * 5) != 0x12345678;
    fails += nice_peek(NICE_SPRITE_BITMAPS + 128 * 5 + 127) != 0x9ABCDEF0;
    fails += nice_peek(NICE_SPRITE_BITMAPS + 128 * 6) != 0;

    // The keys held down (DEVICES.md §14): Left's bit is written, which
    // the emulator ignores, where the signature is there and no key is
    // held. On the cores of hdl/, and with --no-keys, the words are
    // memory, the signature keeps the 0, and Left reads held. Right is
    // held in neither.
    int present = nice_keys_present();
    nice_poke(NICE_KEYS + NICE_KEY_LEFT / 32, 1u << NICE_KEY_LEFT % 32);
    fails += nice_key_down(NICE_KEY_LEFT) != !present;
    fails += nice_key_down(NICE_KEY_RIGHT) != 0;

    // The joysticks, in the same way: fire of joystick 2 reads held where
    // the words are memory.
    present = nice_joys_present();
    nice_poke(NICE_JOYS, 0);
    nice_poke(NICE_JOYS + 1, NICE_JOY_FIRE);
    fails += nice_joy(1) != 0;
    fails += nice_joy(2) != (present ? 0 : NICE_JOY_FIRE);
    fails += nice_joy(0) != 0 || nice_joy(3) != 0 || nice_joy(-1) != 0;

    // The square root, with the math unit: 99 = 9^2 + 18, the largest
    // radicand, and 10^18 - 1, just below (10^9)^2.
    fails += nice_isqrt64(99) != 9;
    fails += nice_isqrt64(0xFFFFFFFFFFFFFFFFull) != 0xFFFFFFFFu;
    fails += nice_isqrt64(999999999999999999ull) != 999999999u;
    nice_print("done\n");
    return fails;
}
