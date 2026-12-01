// A raycaster on the bitmap mode of DEVICES.md §1.12, to measure the
// frames a second (README.md, The raycaster).
//
// A camera circles in a room of 16 by 16 cells, and turns as it goes. Each
// frame casts one ray for each of the 320 columns through the grid, with
// the DDA of Amanatides and Woo, and draws a column of a textured wall
// between a ceiling and a floor, a byte a pixel, into a frame in memory.
// nice_bitmap_copy then copies the frame to the screen. All arithmetic is
// in integers and fixed point, so the frames are the same everywhere.
//
// The camera's place and direction in view g are those of g steps of 8 and
// of 16 of 1024 parts of a turn: in 64 views the camera turns once, and in
// 128 it goes once round its circle. The console gives the number of
// frames, whether to wait for the frame counter before each copy, and the
// views to step by from one frame to the next: "8 0 16" for example, which
// shows views 0, 16, ..., 112. Without input, those, and no wait, as on a
// core in simulation, which has no frame counter. 0 frames runs on and on,
// for niceemu --window, at "0 1 1". main prints a line per frame: the
// cycles of its drawing and of its copy, the cycle counter's (DEVICES.md
// §3), and an FNV-1a hash of its words, which rayexpected.py checks. Then
// the average cycles of a frame, and the frames a second they make at 100
// MHz. On the emulator a cycle is a step. "make native" runs the same C on
// the host, with no counters and no screen.

#include <stdint.h>
#include <stdio.h>

#define W 320 // the columns
#define H 256 // the rows
#define TEX 32 // the size of a texture, TEX by TEX texels
#define TYPES 4 // the kinds of wall, 1 to 4 in the map
#define MAPN 16 // the map's cells a side
#define FOV 10813 // the camera plane's half width, 0.66 in Q14

#ifdef __wasm__
#include <nice.h>
#else
// The native build has no counters and no screen. It checks the hashes
// only.
#define NICE_SCREEN_MODE 0
#define NICE_MODE_BITMAP 2
static unsigned long long nice_cycles(void) { return 0; }
static void nice_poke(unsigned addr, unsigned value) { (void)addr, (void)value; }
static unsigned nice_frame_wait(void) { return 0; }
static void nice_bitmap_copy(const void *frame) { (void)frame; }
static void nice_palette_default(void) {}
#endif

// The map, a row a string, '0' an empty cell and '1' to '4' a wall.
static const char map[MAPN][MAPN + 1] = {
    "1111111111111111",
    "1000000000000002",
    "1000000000000002",
    "1003000000040002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1004000000030002",
    "1000000000000002",
    "1000000000000002",
    "3333333333333332",
};

static int32_t sintab[1024]; // sin of 2πa/1024, in Q14
static int32_t camx[W]; // a column's place on the camera plane, -1 to 1 in Q14
static uint8_t sky[H]; // the colors of the ceiling and the floor by row
// The textures by kind and side, a column of texels at a time: texel (u,
// v) of kind t, lit or dark, is tex[t][dark][u * TEX + v].
static uint8_t tex[TYPES][2][TEX * TEX];
static uint32_t frame[W * H / 4]; // the frame, 4 pixels to a word

// sin in Q14, by Bhaskara I's approximation, p = h(512 - h) over a half
// turn of 512: 4p / (5 * 512² / 4 - p), which is exact at 0, 1/2, and 1.
static int32_t bhaskara(int a)
{
    int h = a & 511;
    uint64_t p = (uint64_t)h * (uint64_t)(512 - h);
    int32_t s = (int32_t)((p << 16) / (327680 - p));
    return a & 512 ? -s : s;
}

// A color of RGB 3-3-2 at half its brightness in each channel.
static uint8_t dark(uint8_t c) { return (uint8_t)((c >> 1) & 0x6D); }

static uint8_t texel(int t, int u, int v)
{
    switch (t) {
    case 0: // red bricks of 16 by 8 in gray mortar, each row shifted by 8
        return v % 8 == 0 || (u + (v / 8 % 2) * 8) % 16 == 0 ? 0x92 : 0xC4;
    case 1: // green and yellow stripes
        return u / 4 % 2 ? 0x1C : 0xF8;
    case 2: // a blue and white checker of 8
        return (u / 8 + v / 8) % 2 ? 0x03 : 0xFF;
    default: // a pattern of xor
        return (uint8_t)((((u ^ v) << 3) & 0xE0) | 0x13);
    }
}

static void setup(void)
{
    for (int a = 0; a < 1024; a++)
        sintab[a] = bhaskara(a);
    for (int x = 0; x < W; x++)
        camx[x] = ((2 * x - W) << 14) / W;
    for (int y = 0; y < H; y++) {
        int l = y < H / 2 ? y >> 5 : (y - H / 2) >> 5; // 0 to 3
        sky[y] = y < H / 2 ? (uint8_t)(0x02 | l << 2) : (uint8_t)(l << 5 | l << 2 | l >> 1);
    }
    for (int t = 0; t < TYPES; t++)
        for (int u = 0; u < TEX; u++)
            for (int v = 0; v < TEX; v++) {
                tex[t][0][u * TEX + v] = texel(t, u, v);
                tex[t][1][u * TEX + v] = dark(texel(t, u, v));
            }
}

// Draws the view from (px, py), in Q16 cells, looking at angle a.
static void draw(int32_t px, int32_t py, int a)
{
    uint8_t *pixels = (uint8_t *)frame;
    int32_t dx = sintab[(a + 256) & 1023], dy = sintab[a & 1023];
    int32_t planex = -dy * FOV >> 14, planey = dx * FOV >> 14;
    for (int x = 0; x < W; x++) {
        int32_t rx = dx + (planex * camx[x] >> 14), ry = dy + (planey * camx[x] >> 14);
        // The distances along the ray between two lines of the grid, Q16.
        int32_t ax = rx < 0 ? -rx : rx, ay = ry < 0 ? -ry : ry;
        int32_t deltax = ax < 64 ? 1 << 24 : (1 << 30) / ax;
        int32_t deltay = ay < 64 ? 1 << 24 : (1 << 30) / ay;
        int mx = px >> 16, my = py >> 16, stepx, stepy, side;
        int32_t fx = px & 0xFFFF, fy = py & 0xFFFF, sidex, sidey;
        if (rx < 0)
            stepx = -1, sidex = (int32_t)((int64_t)fx * deltax >> 16);
        else
            stepx = 1, sidex = (int32_t)((int64_t)(0x10000 - fx) * deltax >> 16);
        if (ry < 0)
            stepy = -1, sidey = (int32_t)((int64_t)fy * deltay >> 16);
        else
            stepy = 1, sidey = (int32_t)((int64_t)(0x10000 - fy) * deltay >> 16);
        for (;;) {
            if (sidex < sidey)
                sidex += deltax, mx += stepx, side = 0;
            else
                sidey += deltay, my += stepy, side = 1;
            if (map[my][mx] != '0')
                break;
        }
        int32_t perp = side == 0 ? sidex - deltax : sidey - deltay;
        if (perp < 1 << 10)
            perp = 1 << 10;
        // The column of the texture: where the ray hits the wall.
        int32_t hit = side == 0 ? py + (int32_t)((int64_t)perp * ry >> 14)
                                : px + (int32_t)((int64_t)perp * rx >> 14);
        int u = (hit & 0xFFFF) >> 11;
        if ((side == 0 && rx > 0) || (side == 1 && ry < 0))
            u = TEX - 1 - u;
        const uint8_t *col = &tex[map[my][mx] - '1'][side][u * TEX];
        int32_t height = (H << 16) / perp;
        int32_t top = (H - height) / 2;
        int32_t step = (TEX << 16) / height;
        int y0 = top < 0 ? 0 : top, y1 = top + height > H ? H : top + height;
        int32_t v = (y0 - top) * step;
        uint8_t *p = pixels + x;
        int y = 0;
        for (; y < y0; y++, p += W)
            *p = sky[y];
        for (; y < y1; y++, p += W, v += step)
            *p = col[(v >> 16) & (TEX - 1)];
        for (; y < H; y++, p += W)
            *p = sky[y];
    }
}

static uint32_t hash(void)
{
    uint32_t h = 0x811C9DC5u;
    for (int i = 0; i < W * H / 4; i++)
        h = (h ^ frame[i]) * 16777619u;
    return h;
}

// Reads a number from the console, or returns -1 when the input ends
// first.
static long number(void)
{
    int c;
    long n = 0;
    while ((c = getchar()) == ' ' || c == '\n')
        ;
    if (c < '0' || c > '9')
        return -1;
    for (; c >= '0' && c <= '9'; c = getchar())
        n = n * 10 + (c - '0');
    return n;
}

int main(void)
{
    long frames = number(), wait = 0, step = 16;
    if (frames < 0)
        frames = 8;
    else
        wait = number() > 0, step = number();
    if (step < 0)
        step = 16;
    setup();
    nice_palette_default();
    nice_poke(NICE_SCREEN_MODE, NICE_MODE_BITMAP);
    unsigned long long draws = 0, copies = 0;
    for (long f = 0; frames == 0 || f < frames; f++) {
        int g = (int)(f * step), b = g * 8;
        int32_t px = (8 << 16) + (sintab[(b + 256) & 1023] << 3);
        int32_t py = (8 << 16) + (sintab[b & 1023] << 3);
        unsigned long long c0 = nice_cycles();
        draw(px, py, g * 16);
        unsigned long long c1 = nice_cycles();
        if (wait)
            nice_frame_wait();
        unsigned long long c2 = nice_cycles();
        nice_bitmap_copy(frame);
        unsigned long long c3 = nice_cycles();
        draws += c1 - c0;
        copies += c3 - c2;
        if (frames)
            printf("frame %ld: draw %llu, copy %llu, hash %08X\n", f, c1 - c0, c3 - c2,
                   (unsigned)hash());
    }
    unsigned long long each = (draws + copies) / (unsigned long long)frames;
    printf("average: draw %llu, copy %llu cycles\n", draws / (unsigned long long)frames,
           copies / (unsigned long long)frames);
    if (each)
        printf("%llu.%llu frames a second at 100 MHz\n", 100000000ull / each,
               1000000000ull / each % 10);
    return 0;
}
