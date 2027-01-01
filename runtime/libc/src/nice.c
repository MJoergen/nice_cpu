// The device routines of ABI.md, the only part of the library that
// touches hardware. nice_putc is not here: it is an import from env, the
// routine _nice_putc of lib.nasm (nice.h), so that the output follows
// ___putc_vector.
#include <nice.h>
#include <stdint.h>

// The routines _nice_bitmap_copy, _nice_hires_copy, and
// _nice_row_palettes_copy of lib.nasm, which take the word address of the
// frame or the palettes, where the functions of nice.h take its byte
// address.
__attribute__((import_module("env"), import_name("nice_bitmap_copy")))
void __nice_bitmap_copy_words(unsigned frame);
__attribute__((import_module("env"), import_name("nice_hires_copy")))
void __nice_hires_copy_words(unsigned frame);
__attribute__((import_module("env"), import_name("nice_row_palettes_copy")))
void __nice_row_palettes_copy_words(unsigned palettes);

// The routines _nice_sprite_bitmap and _nice_sprite_palette of lib.nasm,
// which take the words' word address.
__attribute__((import_module("env"), import_name("nice_sprite_bitmap")))
void __nice_sprite_bitmap_words(int b, unsigned bitmap);
__attribute__((import_module("env"), import_name("nice_sprite_palette")))
void __nice_sprite_palette_words(int n, unsigned colors);

// A console read returns the byte with NICE_CONSOLE_BYTE set, 0 while no
// byte is there yet, or NICE_CONSOLE_END once the line's input has ended.
int nice_pollc(void)
{
    unsigned v = nice_peek(NICE_CONSOLE);
    if (v & NICE_CONSOLE_BYTE)
        return (unsigned char)v;
    if (v & NICE_CONSOLE_END)
        return -1;
    return -2;
}

int nice_getc(void)
{
    int c;
    while ((c = nice_pollc()) == -2)
        ;
    return c;
}

void nice_print(const char *s)
{
    while (*s)
        nice_putc(*s++);
}

// The read of the low word takes the snapshot that the read of the high
// word returns (DEVICES.md §3). nice_peek is never reordered.
unsigned long long nice_cycles(void)
{
    unsigned lo = nice_peek(NICE_CYCLE_LO);
    unsigned hi = nice_peek(NICE_CYCLE_HI);
    return (unsigned long long)hi << 32 | lo;
}

unsigned long long nice_instructions(void)
{
    unsigned lo = nice_peek(NICE_INSTR_LO);
    unsigned hi = nice_peek(NICE_INSTR_HI);
    return (unsigned long long)hi << 32 | lo;
}

unsigned long long nice_micros(void)
{
    unsigned lo = nice_peek(NICE_TIME_LO);
    unsigned hi = nice_peek(NICE_TIME_HI);
    return (unsigned long long)hi << 32 | lo;
}

// The read of CLOCK_USEC takes the snapshot of the seconds, so it comes
// first. The writes of the seconds stage them, and the write of CLOCK_USEC
// sets the clock to all three at once.
unsigned long long nice_clock(unsigned *usec)
{
    unsigned us = nice_peek(NICE_CLOCK_USEC);
    unsigned lo = nice_peek(NICE_CLOCK_SEC_LO);
    unsigned hi = nice_peek(NICE_CLOCK_SEC_HI);
    if (usec)
        *usec = us;
    return (unsigned long long)hi << 32 | lo;
}

int nice_clock_isset(void)
{
    return nice_peek(NICE_CLOCK_STATUS) & 1;
}

void nice_clock_set(unsigned long long sec, unsigned usec)
{
    nice_poke(NICE_CLOCK_SEC_LO, (unsigned)sec);
    nice_poke(NICE_CLOCK_SEC_HI, (unsigned)(sec >> 32));
    nice_poke(NICE_CLOCK_USEC, usec);
}

// A read of RANDOM has no side effect, so it needs no order.
unsigned nice_random(void)
{
    return nice_peek(NICE_RANDOM);
}

void nice_screen_put(int col, int row, int c)
{
    nice_poke(NICE_SCREEN + (unsigned)row * NICE_SCREEN_COLS + (unsigned)col, (unsigned)c);
}

void nice_screen_clear(void)
{
    for (unsigned i = 0; i < NICE_SCREEN_COLS * NICE_SCREEN_ROWS; i++)
        nice_poke(NICE_SCREEN + i, NICE_SCREEN_BLANK);
}

unsigned nice_frame_wait(void)
{
    unsigned last = nice_peek(NICE_FRAMES);
    unsigned now;
    while ((now = nice_peek(NICE_FRAMES)) == last)
        ;
    return now;
}

void nice_bitmap_copy(const void *frame)
{
    __nice_bitmap_copy_words(nice_base() + (uintptr_t)frame / 4);
}

void nice_hires_copy(const void *frame)
{
    __nice_hires_copy_words(nice_base() + (uintptr_t)frame / 4);
}

void nice_row_palettes_copy(const unsigned *palettes)
{
    __nice_row_palettes_copy_words(nice_base() + (uintptr_t)palettes / 4);
}

// The bytes of 3 bits and of 2: n * 255 / 7, rounded, and n * 85.
static const unsigned char level3[8] = {0, 36, 73, 109, 146, 182, 219, 255};
static const unsigned char level2[4] = {0, 85, 170, 255};

void nice_palette_default(void)
{
    for (unsigned v = 0; v < 256; v++)
        nice_poke(NICE_PALETTE + v,
                  (unsigned)level3[v >> 5] << 16 | (unsigned)level3[v >> 2 & 7] << 8 | level2[v & 3]);
}

// The colors of nice.h in their order, and orange.
static const unsigned colors16[16] = {
    0x000000, 0xFF0000, 0x00FF00, 0xFFFF00, // black, red, green, yellow
    0x0000FF, 0xFF00FF, 0x00FFFF, 0xFFFFFF, // blue, magenta, cyan, white
    0x888888, 0xCCCCCC, 0xFF6666, 0x88EE88, // gray, light gray, light red, light green
    0x00DDFF, 0x0000AA, 0x003366, 0xFF8800, // light blue, navy, dark blue, orange
};

void nice_palette_hires(void)
{
    for (unsigned v = 0; v < 16; v++)
        nice_poke(NICE_PALETTE + v, colors16[v]);
}

int nice_sprites_on(unsigned mode)
{
    nice_poke(NICE_SCREEN_MODE, mode | NICE_MODE_SPRITES);
    if (nice_peek(NICE_SCREEN_MODE) == (mode | NICE_MODE_SPRITES))
        return 1;
    nice_poke(NICE_SCREEN_MODE, mode);
    return 0;
}

void nice_sprite_move(int n, int x, int y)
{
    nice_poke(NICE_SPRITES + 2 * n, (unsigned)y << 16 | ((unsigned)x & 0xFFFF));
}

void nice_sprite_show(int n, int b)
{
    nice_poke(NICE_SPRITES + 2 * n + 1, NICE_SPRITE_SHOW | (unsigned)b);
}

void nice_sprite_hide(int n)
{
    nice_poke(NICE_SPRITES + 2 * n + 1, 0);
}

void nice_sprite_bitmap(int b, const unsigned *bitmap)
{
    __nice_sprite_bitmap_words(b, nice_base() + (uintptr_t)bitmap / 4);
}

void nice_sprite_palette(int n, const unsigned *colors)
{
    __nice_sprite_palette_words(n, nice_base() + (uintptr_t)colors / 4);
}

int nice_keys_present(void)
{
    nice_poke(NICE_KEYS_SIGNATURE, 0);
    return nice_peek(NICE_KEYS_SIGNATURE) == NICE_KEYS_ID;
}

int nice_key_down(int id)
{
    unsigned n = (unsigned)id & 0xFF;
    return nice_peek(NICE_KEYS + n / 32) >> (n % 32) & 1;
}

int nice_joys_present(void)
{
    nice_poke(NICE_JOYS_SIGNATURE, 0);
    return nice_peek(NICE_JOYS_SIGNATURE) == NICE_JOYS_ID;
}

unsigned nice_joy(int n)
{
    return n == 1 || n == 2 ? nice_peek(NICE_JOYS + (unsigned)n - 1) : 0;
}
