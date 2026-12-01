// The device routines of nice.h, with "ab" as the console input. main
// returns the number of checks of the counters, the screen, the bitmap
// mode, and the square root that fail, 0. It does not wait for a frame,
// as the cores of hdl/, which run it too, have no frame counter.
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

    // The square root, with the math unit: 99 = 9^2 + 18, the largest
    // radicand, and 10^18 - 1, just below (10^9)^2.
    fails += nice_isqrt64(99) != 9;
    fails += nice_isqrt64(0xFFFFFFFFFFFFFFFFull) != 0xFFFFFFFFu;
    fails += nice_isqrt64(999999999999999999ull) != 999999999u;
    nice_print("done\n");
    return fails;
}
