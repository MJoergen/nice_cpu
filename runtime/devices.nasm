; The names of the devices of DEVICES.md that a program for the screen
; uses, as .EQU names, with the values of nice.h, nice.zig, and nice.rs. It
; has no code, and a program joins it with cat, before or after itself.
;
; The mode word of the screen (§1.10), its four modes, and the bits that go
; with them: the sprites (§13), the attributes of the text (§1.1), and the
; palettes of the rows of the high-resolution mode (§1.13).
NICE_SCREEN_MODE .EQU   0xFFFFFF87
NICE_MODE_TEXT  .EQU    0
NICE_MODE_CHUNKY .EQU   1
NICE_MODE_BITMAP .EQU   2
NICE_MODE_HIRES .EQU    3
NICE_MODE_SPRITES .EQU  0x100
NICE_MODE_ATTRS .EQU    0x200
NICE_MODE_ROW_PALETTES .EQU 0x400

; The sizes of the modes in pixels, and in words, the palette (§1.12), the
; palette of each row (§1.13), and the frame counter (§1.11).
NICE_PIXEL_COLS .EQU    160
NICE_PIXEL_ROWS .EQU    128
NICE_BITMAP_COLS .EQU   320
NICE_BITMAP_ROWS .EQU   256
NICE_BITMAP_WORDS .EQU  20480
NICE_HIRES_COLS .EQU    640
NICE_HIRES_ROWS .EQU    512
NICE_HIRES_WORDS .EQU   40960
NICE_PALETTE    .EQU    0xFFFD2000
NICE_ROW_PALETTES .EQU  0xFFFD3000
NICE_FRAMES     .EQU    0xFFFFFF10

; The sprites (§13): the addresses of the positions and control words, of
; the palettes, and of the bitmaps, and the parts of a control word. A
; width w, 1 to 127, is w * NICE_SPRITE_WIDTH, and a height h is
; h * NICE_SPRITE_HEIGHT.
NICE_SPRITES    .EQU    0xFFFD0000
NICE_SPRITE_PALETTES .EQU 0xFFFD1000
NICE_SPRITE_BITMAPS .EQU 0xFFFD4000
NICE_SPRITE_SHOW .EQU   0x80000000
NICE_SPRITE_MIRROR_X .EQU 0x100
NICE_SPRITE_MIRROR_Y .EQU 0x200
NICE_SPRITE_MAGNIFY_X .EQU 0x400
NICE_SPRITE_MAGNIFY_Y .EQU 0x800
NICE_SPRITE_BEHIND .EQU 0x1000
NICE_SPRITE_8BIT .EQU   0x2000
NICE_SPRITE_WIDTH .EQU  0x4000
NICE_SPRITE_HEIGHT .EQU 0x200000
NICE_SPRITE_COUNT .EQU  128
NICE_SPRITE_SIZE .EQU   32
NICE_SPRITE_BITMAP_WORDS .EQU 128
NICE_SPRITE_COLS .EQU   640
NICE_SPRITE_ROWS .EQU   512
NICE_SPRITE_ROW_COLS .EQU 2048

; The keys held down (§14): their words, their signature and its value, and
; the USB HID usage IDs of some keys.
NICE_KEYS       .EQU    0xFFFC0000
NICE_KEYS_SIGNATURE .EQU 0xFFFC0008
NICE_KEYS_ID    .EQU    0x4B455953
NICE_KEY_A      .EQU    0x04
NICE_KEY_1      .EQU    0x1E
NICE_KEY_0      .EQU    0x27
NICE_KEY_RETURN .EQU    0x28
NICE_KEY_ESC    .EQU    0x29
NICE_KEY_SPACE  .EQU    0x2C
NICE_KEY_RIGHT  .EQU    0x4F
NICE_KEY_LEFT   .EQU    0x50
NICE_KEY_DOWN   .EQU    0x51
NICE_KEY_UP     .EQU    0x52
NICE_KEY_LCTRL  .EQU    0xE0
NICE_KEY_LSHIFT .EQU    0xE1
NICE_KEY_RSHIFT .EQU    0xE5

; The joysticks (§14): their words, their signature and its value, and the
; bits of a word.
NICE_JOYS       .EQU    0xFFFC0010
NICE_JOYS_SIGNATURE .EQU 0xFFFC0012
NICE_JOYS_ID    .EQU    0x4A4F5953
NICE_JOY_UP     .EQU    0x01
NICE_JOY_DOWN   .EQU    0x02
NICE_JOY_LEFT   .EQU    0x04
NICE_JOY_RIGHT  .EQU    0x08
NICE_JOY_FIRE   .EQU    0x10
