//! Support for Rust code that reaches NICE through wasm: the device routines
//! of ABI.md, which are imports from env and so the routines of
//! lib.nasm, and the `nice` imports of WASM.md. It is the Rust
//! counterpart of the C library's nice.h, with a `core::fmt::Write`
//! console and `print!` and `println!`, for `#![no_std]` programs, and a
//! heap for the `alloc` crate. Mount it at the crate root as `nice`, so
//! that `print!` and `println!` find it:
//!
//!     #[path = "runtime/nice.rs"]
//!     mod nice;
//!
//! A program that uses `alloc` names the heap as its allocator:
//!
//!     extern crate alloc;
//!     #[global_allocator]
//!     static HEAP: nice::Heap = nice::Heap;
//!
//! A program that takes square roots, sines, and the like brings in the
//! `Float` trait, whose methods have the names of std's:
//!
//!     use nice::Float;
//!     let r = (x * x + y * y).sqrt();

// A program uses only some of these.
#![allow(dead_code)]

#[link(wasm_import_module = "nice")]
extern "C" {
    #[link_name = "peek"]
    fn nice_peek(addr: u32) -> u32;
    #[link_name = "poke"]
    fn nice_poke(addr: u32, val: u32);
    #[link_name = "heap_end"]
    fn nice_heap_end() -> u32;
    #[link_name = "grow"]
    fn nice_grow(pages: i32) -> i32;
    #[link_name = "base"]
    fn nice_base() -> u32;
}

// The device routines of ABI.md. nice_print is left out: it takes a
// string of one character per word, and Rust strings are bytes.
#[link(wasm_import_module = "env")]
extern "C" {
    fn nice_putc(c: i32);
    fn nice_getc() -> i32;
    fn nice_pollc() -> i32;
    fn nice_cycles() -> u64;
    fn nice_instructions() -> u64;
    fn nice_screen_put(col: i32, row: i32, c: i32);
    fn nice_screen_clear();
    fn nice_frame_wait() -> u32;
    fn nice_palette_default();
    fn nice_palette_hires();
    // Take the frame's word address.
    fn nice_bitmap_copy(frame: u32);
    fn nice_hires_copy(frame: u32);
    // Takes the palettes' word address.
    fn nice_row_palettes_copy(palettes: u32);
    fn nice_sprites_on(mode: u32) -> i32;
    fn nice_sprite_move(n: i32, x: i32, y: i32);
    fn nice_sprite_show(n: i32, b: i32);
    fn nice_sprite_hide(n: i32);
    // Take the words' word address.
    fn nice_sprite_bitmap(b: i32, bitmap: u32);
    fn nice_sprite_palette(n: i32, colors: u32);
    fn nice_keys_present() -> i32;
    fn nice_key_down(id: i32) -> i32;
    fn nice_joys_present() -> i32;
    fn nice_joy(n: i32) -> u32;
}

/// Reads the NICE word at a word address.
pub fn peek(addr: u32) -> u32 {
    unsafe { nice_peek(addr) }
}

/// Writes val to the NICE word at a word address.
pub fn poke(addr: u32, val: u32) {
    unsafe { nice_poke(addr, val) }
}

/// The word address of byte 0 of the linear memory, MEMBASE (WASM.md).
/// The word that holds the byte at p, a multiple of 4, is
/// `base() + p as u32 / 4`.
pub fn base() -> u32 {
    unsafe { nice_base() }
}

/// Writes c to the console.
pub fn putc(c: u8) {
    unsafe { nice_putc(c as i32) }
}

/// Writes the bytes of s to the console.
pub fn write(s: &[u8]) {
    for &c in s {
        putc(c);
    }
}

/// Waits for the next input byte. Returns None once the line's input has
/// ended: the emulator's stdin or the host of the debug link. A keyboard's
/// bytes may still come after that (DEVICES.md §1).
pub fn getc() -> Option<u8> {
    let c = unsafe { nice_getc() };
    if c < 0 { None } else { Some(c as u8) }
}

/// What pollc found: a byte, no byte yet, or the end of the input.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Poll {
    Byte(u8),
    Empty,
    End,
}

/// Reads the console once, without waiting.
pub fn pollc() -> Poll {
    match unsafe { nice_pollc() } {
        c if c >= 0 => Poll::Byte(c as u8),
        -2 => Poll::Empty,
        _ => Poll::End,
    }
}

/// Whether the last line that read_line read ended at a "\r", whose "\n",
/// if one comes, the next call drops.
static AFTER_CR: core::sync::atomic::AtomicBool = core::sync::atomic::AtomicBool::new(false);

/// Reads a line of console input into buf and returns it, without its end:
/// "\n", "\r", the Enter key (DEVICES.md §1), or "\r\n". A line longer
/// than buf is cut off: its first buf.len() bytes are kept, and the rest
/// is read and dropped. Bytes that are not UTF-8, as a character cut in
/// two, end the string at the last whole character. A last line with no
/// end before the end of the input is returned too. Returns None once the
/// input has ended with no byte read. After a "\r" it does not wait for a
/// "\n", which a keyboard never sends: the next call drops it.
pub fn read_line(buf: &mut [u8]) -> Option<&str> {
    use core::sync::atomic::Ordering::Relaxed;
    let mut n = 0;
    let mut cut = false;
    let mut next = getc();
    if AFTER_CR.swap(false, Relaxed) && next == Some(b'\n') {
        next = getc();
    }
    loop {
        match next {
            Some(b'\n') => break,
            Some(b'\r') => {
                AFTER_CR.store(true, Relaxed);
                break;
            }
            Some(c) => {
                if n < buf.len() {
                    buf[n] = c;
                    n += 1;
                } else {
                    cut = true;
                }
            }
            None if n == 0 && !cut => return None,
            None => break,
        }
        next = getc();
    }
    let line = &buf[..n];
    Some(match core::str::from_utf8(line) {
        Ok(s) => s,
        // The prefix is valid UTF-8, so the second call cannot fail.
        Err(e) => core::str::from_utf8(&line[..e.valid_up_to()]).unwrap_or(""),
    })
}

/// The performance counters of DEVICES.md §3: the clock cycles and the
/// instructions since reset.
pub fn cycles() -> u64 {
    unsafe { nice_cycles() }
}

pub fn instructions() -> u64 {
    unsafe { nice_instructions() }
}

/// The word of random numbers (doc/DEVICES.md §15): 32 bits that cannot
/// be predicted, never 0, or 0 on a system without the generator.
pub const RANDOM: u32 = 0xFFFF_FF52;

pub fn random() -> u32 {
    peek(RANDOM)
}

/// The emulator's character screen.
pub const SCREEN_COLS: u32 = 80;
pub const SCREEN_ROWS: u32 = 32;
/// The blank that screen_clear writes: a space in white on black, the
/// colors a board's monitor writes in, so that a cursor, which swaps the
/// colors of its cell, shows on it (doc/DEVICES.md §1.4). Its white has
/// no ATTR_UNDERLINE, so that the blank has no underline with the
/// attributes of §1.1 on.
pub const SCREEN_BLANK: u32 = FG_WHITE & !ATTR_UNDERLINE | BG_BLACK | ' ' as u32;

/// The screen's mode word (doc/DEVICES.md §1.10): poke MODE_CHUNKY to it
/// and peek it back, to find out whether the system has 160x128 pixels,
/// one word each at 0xFFFF0000 + 160 * y + x, colored as a BG_* color.
pub const SCREEN_MODE: u32 = 0xFFFF_FF87;
pub const MODE_TEXT: u32 = 0;
pub const MODE_CHUNKY: u32 = 1;
pub const PIXEL_COLS: u32 = 160;
pub const PIXEL_ROWS: u32 = 128;
/// Mode 2 is the bitmap of doc/DEVICES.md §1.12: 320x256 pixels, a byte
/// each, 4 to a word, the leftmost in bits 7..0, in the colors of the
/// palette, 256 words of 0x00RRGGBB from PALETTE. The frame counter of
/// §1.11 is at FRAMES.
pub const MODE_BITMAP: u32 = 2;
pub const BITMAP_COLS: u32 = 320;
pub const BITMAP_ROWS: u32 = 256;
pub const BITMAP_WORDS: u32 = 20480;
pub const PALETTE: u32 = 0xFFFD_2000;
/// Mode 3 is the high-resolution mode of doc/DEVICES.md §1.13: 640x512
/// pixels of 4 bits, 8 to a word, the leftmost in bits 3..0, in the first
/// 16 colors of the palette. Pixel (x, y) is bits 4 * (x % 8) + 3 to
/// 4 * (x % 8) of the word at 0xFFFF0000 + 80 * y + x / 8.
pub const MODE_HIRES: u32 = 3;
pub const HIRES_COLS: u32 = 640;
pub const HIRES_ROWS: u32 = 512;
pub const HIRES_WORDS: u32 = 40960;
/// Bit 10 of the mode word gives each row of the mode a palette of its
/// own: a pixel of value v in row y has the color at PALETTE + 16 * p + v,
/// where p is bits 3..0 of the word at ROW_PALETTES + y. Poke
/// MODE_HIRES | MODE_ROW_PALETTES and peek it back, to find out whether
/// the system has them.
pub const MODE_ROW_PALETTES: u32 = 0x400;
pub const ROW_PALETTES: u32 = 0xFFFD_3000;
pub const FRAMES: u32 = 0xFFFF_FF10;
/// Bit 8 of the mode word shows the sprites of doc/DEVICES.md §13, in
/// each mode. Sprite n's position is at SPRITES + 2n, x in bits 15..0 and
/// y in bits 31..16, and its control word after it: SPRITE_SHOW, the bits
/// of §13.1 from SPRITE_MIRROR_X to SPRITE_8BIT, a width and a height, and
/// the number of its bitmap. A width w, 1 to 127 columns of the grid, is
/// w * SPRITE_WIDTH, and a height h is h * SPRITE_HEIGHT; the widths on a
/// row may sum to SPRITE_ROW_COLS (§13.2). Color i of its palette is at
/// SPRITE_PALETTES + 16n + i, and row r of bitmap b at
/// SPRITE_BITMAPS + 128b + 4r.
pub const MODE_SPRITES: u32 = 0x100;
/// Bit 9 of the mode word turns on the attributes of the text
/// (doc/DEVICES.md §1.1): poke MODE_ATTRS and peek it back, to find out
/// whether the system has them.
pub const MODE_ATTRS: u32 = 0x200;
pub const SPRITES: u32 = 0xFFFD_0000;
pub const SPRITE_PALETTES: u32 = 0xFFFD_1000;
pub const SPRITE_BITMAPS: u32 = 0xFFFD_4000;
pub const SPRITE_SHOW: u32 = 0x8000_0000;
pub const SPRITE_MIRROR_X: u32 = 0x100;
pub const SPRITE_MIRROR_Y: u32 = 0x200;
pub const SPRITE_MAGNIFY_X: u32 = 0x400;
pub const SPRITE_MAGNIFY_Y: u32 = 0x800;
pub const SPRITE_BEHIND: u32 = 0x1000;
pub const SPRITE_8BIT: u32 = 0x2000;
pub const SPRITE_WIDTH: u32 = 0x4000;
pub const SPRITE_HEIGHT: u32 = 0x20_0000;
pub const SPRITE_COUNT: u32 = 128;
pub const SPRITE_SIZE: u32 = 32;
pub const SPRITE_BITMAP_WORDS: u32 = 128;
pub const SPRITE_COLS: u32 = 640;
pub const SPRITE_ROWS: u32 = 512;
pub const SPRITE_ROW_COLS: u32 = 2048;
/// The keys held down of doc/DEVICES.md §14: bit id % 32 of the word at
/// KEYS + id / 32 is set while the key with the USB HID usage ID id is
/// held, and KEYS_SIGNATURE reads KEYS_ID where the system has them.
/// The letters follow KEY_A in order, to 0x1D for Z, and the digits 1 to
/// 9 KEY_1, to 0x26; 0 is KEY_0.
pub const KEYS: u32 = 0xFFFC_0000;
pub const KEYS_SIGNATURE: u32 = 0xFFFC_0008;
pub const KEYS_ID: u32 = 0x4B45_5953;
pub const KEY_A: u32 = 0x04;
pub const KEY_1: u32 = 0x1E;
pub const KEY_0: u32 = 0x27;
pub const KEY_RETURN: u32 = 0x28;
pub const KEY_ESC: u32 = 0x29;
pub const KEY_SPACE: u32 = 0x2C;
pub const KEY_RIGHT: u32 = 0x4F;
pub const KEY_LEFT: u32 = 0x50;
pub const KEY_DOWN: u32 = 0x51;
pub const KEY_UP: u32 = 0x52;
pub const KEY_LCTRL: u32 = 0xE0;
pub const KEY_LSHIFT: u32 = 0xE1;
pub const KEY_RSHIFT: u32 = 0xE5;
/// The joysticks of doc/DEVICES.md §14: joystick n, 1 or 2, is the word at
/// JOYS + n - 1, with the bits below, each 1 while the switch is held. Its
/// other bits are reserved, so a program tests the bits that it knows.
/// JOYS_SIGNATURE reads JOYS_ID where the system has them.
pub const JOYS: u32 = 0xFFFC_0010;
pub const JOYS_SIGNATURE: u32 = 0xFFFC_0012;
pub const JOYS_ID: u32 = 0x4A4F_5953;
pub const JOY_UP: u32 = 0x01;
pub const JOY_DOWN: u32 = 0x02;
pub const JOY_LEFT: u32 = 0x04;
pub const JOY_RIGHT: u32 = 0x08;
pub const JOY_FIRE: u32 = 0x10;

/// The colors of a screen word (doc/DEVICES.md §1.1): FG_* in bits 19..8, the
/// foreground, and BG_* in bits 31..20, the background. A color is a
/// foreground, a background, and a character or-ed, and a color left out is
/// black: FG_YELLOW | BG_BLUE | 'A' as u32. nice.h, nice.zig, and
/// colors.nasm have the same colors.
pub const FG_BLACK: u32 = 0x0000_0000;
pub const FG_RED: u32 = 0x000F_0000;
pub const FG_GREEN: u32 = 0x0000_F000;
pub const FG_YELLOW: u32 = 0x000F_F000;
pub const FG_BLUE: u32 = 0x0000_0F00;
pub const FG_MAGENTA: u32 = 0x000F_0F00;
pub const FG_CYAN: u32 = 0x0000_FF00;
pub const FG_WHITE: u32 = 0x000F_FF00;
pub const FG_GRAY: u32 = 0x0008_8800;
pub const FG_LIGHT_GRAY: u32 = 0x000C_CC00;
pub const FG_LIGHT_RED: u32 = 0x000F_6600;
pub const FG_LIGHT_GREEN: u32 = 0x0008_E800;
pub const FG_LIGHT_BLUE: u32 = 0x0000_DF00;
pub const FG_NAVY: u32 = 0x0000_0A00;
pub const FG_DARK_BLUE: u32 = 0x0000_3600;
pub const BG_BLACK: u32 = 0x0000_0000;
pub const BG_RED: u32 = 0xF000_0000;
pub const BG_GREEN: u32 = 0x0F00_0000;
pub const BG_YELLOW: u32 = 0xFF00_0000;
pub const BG_BLUE: u32 = 0x00F0_0000;
pub const BG_MAGENTA: u32 = 0xF0F0_0000;
pub const BG_CYAN: u32 = 0x0FF0_0000;
pub const BG_WHITE: u32 = 0xFFF0_0000;
pub const BG_GRAY: u32 = 0x8880_0000;
pub const BG_LIGHT_GRAY: u32 = 0xCCC0_0000;
pub const BG_LIGHT_RED: u32 = 0xF660_0000;
pub const BG_LIGHT_GREEN: u32 = 0x8E80_0000;
pub const BG_LIGHT_BLUE: u32 = 0x0DF0_0000;
pub const BG_NAVY: u32 = 0x00A0_0000;
pub const BG_DARK_BLUE: u32 = 0x0360_0000;
/// The attributes of a character, while MODE_ATTRS turns them on in the
/// text (doc/DEVICES.md §1.1, §1.10): the lowest bit of the foreground's
/// blue underlines it, and that of the background's blue makes it blink.
/// The colors above with a blue of 0xF have them set, so a program with
/// the attributes on clears them where it wants neither, as in
/// `FG_WHITE & !ATTR_MASK`.
pub const ATTR_UNDERLINE: u32 = 0x0000_0100;
pub const ATTR_BLINK: u32 = 0x0010_0000;
pub const ATTR_MASK: u32 = 0x0010_0100;

/// Writes c, the character in bits 7..0 and its color above, to a column,
/// 0 to 79, of a row, 0 to 31.
pub fn screen_put(col: u32, row: u32, c: u32) {
    unsafe { nice_screen_put(col as i32, row as i32, c as i32) }
}

/// Writes SCREEN_BLANK, a blank in white on black, to every word of the
/// screen.
pub fn screen_clear() {
    unsafe { nice_screen_clear() }
}

/// Waits for the frame counter to change, and returns its new count
/// (doc/DEVICES.md §1.11).
pub fn frame_wait() -> u32 {
    unsafe { nice_frame_wait() }
}

/// Copies a frame of the bitmap mode to the screen (doc/DEVICES.md
/// §1.12). A program that shows it without tearing calls frame_wait
/// first, and then this at once.
pub fn bitmap_copy(frame: &[u32; BITMAP_WORDS as usize]) {
    unsafe { nice_bitmap_copy(nice_base() + frame.as_ptr() as u32 / 4) }
}

/// Loads the palette with the colors of RGB 3-3-2: pixel value v has the
/// red of bits 7..5, the green of bits 4..2, and the blue of bits 1..0.
pub fn palette_default() {
    unsafe { nice_palette_default() }
}

/// Copies a frame of the high-resolution mode to the screen (doc/DEVICES.md
/// §1.13), as bitmap_copy does.
pub fn hires_copy(frame: &[u32; HIRES_WORDS as usize]) {
    unsafe { nice_hires_copy(nice_base() + frame.as_ptr() as u32 / 4) }
}

/// Loads the first 16 colors of the palette, those of the high-resolution
/// mode: 0 to 14 are the colors BG_BLACK to BG_DARK_BLUE, in their order,
/// and 15 is orange, 0xFF8800. The other colors stay as they are.
pub fn palette_hires() {
    unsafe { nice_palette_hires() }
}

/// Copies the palette of each row of the high-resolution mode, 0 to 15, to
/// ROW_PALETTES (doc/DEVICES.md §1.13). A program calls it right after
/// frame_wait.
pub fn row_palettes_copy(palettes: &[u32; HIRES_ROWS as usize]) {
    unsafe { nice_row_palettes_copy(nice_base() + palettes.as_ptr() as u32 / 4) }
}

/// Shows the screen in `mode`, one that the system has (find `MODE_ATTRS`
/// first, doc/DEVICES.md §1.10), with the sprites, and returns true, if the
/// system has them (§13); or else in `mode` alone, and returns false.
pub fn sprites_on(mode: u32) -> bool {
    unsafe { nice_sprites_on(mode) != 0 }
}

/// Puts sprite n, 0 to 127, at x and y on the grid of 640x512, with one
/// store.
pub fn sprite_move(n: u32, x: i32, y: i32) {
    unsafe { nice_sprite_move(n as i32, x, y) }
}

/// Shows sprite n with bitmap b, 0 to 127, ORed with the bits from
/// SPRITE_MIRROR_X to SPRITE_8BIT, a width, and a height, which the system
/// keeps if it has them.
pub fn sprite_show(n: u32, b: u32) {
    unsafe { nice_sprite_show(n as i32, b as i32) }
}

/// Hides sprite n.
pub fn sprite_hide(n: u32) {
    unsafe { nice_sprite_hide(n as i32) }
}

/// Copies the 32 rows of 4 words of `bitmap` to bitmap b, 8 pixels of 4
/// bits a word, the leftmost in bits 31..28. The image of a sprite with
/// SPRITE_8BIT is two bitmaps, b even and b + 1, 8 words a row, 4 pixels
/// of 8 bits a word, the leftmost in bits 7..0, so two calls copy it.
pub fn sprite_bitmap(b: u32, bitmap: &[u32; SPRITE_BITMAP_WORDS as usize]) {
    unsafe { nice_sprite_bitmap(b as i32, nice_base() + bitmap.as_ptr() as u32 / 4) }
}

/// Copies 16 colors, 0x00RRGGBB, to the palette of sprite n. Color 0 is
/// transparent. A sprite with SPRITE_8BIT has the colors at PALETTE
/// instead.
pub fn sprite_palette(n: u32, colors: &[u32; 16]) {
    unsafe { nice_sprite_palette(n as i32, nice_base() + colors.as_ptr() as u32 / 4) }
}

/// Whether the system has the keys held down (doc/DEVICES.md §14). It
/// writes 0 to their signature and reads it back.
pub fn keys_present() -> bool {
    unsafe { nice_keys_present() != 0 }
}

/// Whether the key with the USB HID usage ID `id` is held, such as
/// KEY_LEFT.
pub fn key_down(id: u8) -> bool {
    unsafe { nice_key_down(id as i32) != 0 }
}

/// Whether the system has the joysticks (doc/DEVICES.md §14), plugged in
/// or not. It writes 0 to their signature and reads it back.
pub fn joys_present() -> bool {
    unsafe { nice_joys_present() != 0 }
}

/// The switches held of joystick n, 1 or 2, the bits JOY_UP to JOY_FIRE,
/// or 0 for any other n. A game for one player takes joy(1) | joy(2), and
/// the keys too.
pub fn joy(n: u32) -> u32 {
    unsafe { nice_joy(n as i32) }
}

// The heap: first fit, as the C library's malloc.c. It starts at
// __heap_base, which wasm-ld puts after the stack and the data, and ends
// at nice.heap_end. It grows with nice.grow, which works as memory.grow,
// up to nicewasm's --memory-pages, where the memory can grow, and fails
// where only its start is reserved (WASM.md). Each block has an
// 8-byte header, and its address and size are multiples of 8. Free blocks
// are kept in a list sorted by address, and neighbors are merged when a
// block is freed. NICE has no threads.
#[repr(C)]
struct Block {
    size: usize,      // of the whole block, a multiple of 8
    next: *mut Block, // the next free block; unused when allocated
}

const HEADER: usize = core::mem::size_of::<Block>();
const PAGE: usize = 65536;

extern "C" {
    static __heap_base: u8;
}

static mut FREE_LIST: *mut Block = core::ptr::null_mut();
static mut BRK: usize = 0;
static mut HEAP_END: usize = 0;

// size bytes of new heap, or null if the memory cannot grow.
unsafe fn more(size: usize) -> *mut Block {
    if BRK == 0 {
        BRK = (core::ptr::addr_of!(__heap_base) as usize + 7) & !7;
        // A reserved part that ends before the heap leaves it empty.
        HEAP_END = core::cmp::max(nice_heap_end() as usize, BRK);
    }
    if size > HEAP_END - BRK {
        let need = size - (HEAP_END - BRK);
        // The page count would wrap: more than all of memory
        if need > usize::MAX - (PAGE - 1) {
            return core::ptr::null_mut();
        }
        let pages = (need + PAGE - 1) / PAGE;
        if nice_grow(pages as i32) == -1 {
            return core::ptr::null_mut();
        }
        HEAP_END += pages * PAGE;
    }
    let b = BRK as *mut Block;
    BRK += size;
    (*b).size = size;
    b
}

// n bytes, 8-aligned, or null.
unsafe fn heap_alloc(n: usize) -> *mut u8 {
    if n > usize::MAX - HEADER - 7 {
        return core::ptr::null_mut();
    }
    let size = (n + HEADER + 7) & !7;
    let mut pp = core::ptr::addr_of_mut!(FREE_LIST);
    while !(*pp).is_null() {
        let b = *pp;
        if (*b).size >= size {
            if (*b).size - size >= 2 * HEADER {
                let rest = (b as *mut u8).add(size) as *mut Block;
                (*rest).size = (*b).size - size;
                (*rest).next = (*b).next;
                *pp = rest;
                (*b).size = size;
            } else {
                *pp = (*b).next;
            }
            return b.add(1) as *mut u8;
        }
        pp = core::ptr::addr_of_mut!((*b).next);
    }
    let b = more(size);
    if b.is_null() { core::ptr::null_mut() } else { b.add(1) as *mut u8 }
}

unsafe fn heap_free(p: *mut u8) {
    let b = (p as *mut Block).sub(1);
    let mut prev: *mut Block = core::ptr::null_mut();
    let mut next = FREE_LIST;
    while !next.is_null() && next < b {
        prev = next;
        next = (*next).next;
    }
    if !next.is_null() && (b as *mut u8).add((*b).size) == next as *mut u8 {
        (*b).size += (*next).size;
        (*b).next = (*next).next;
    } else {
        (*b).next = next;
    }
    if !prev.is_null() && (prev as *mut u8).add((*prev).size) == b as *mut u8 {
        (*prev).size += (*b).size;
        (*prev).next = (*b).next;
    } else if !prev.is_null() {
        (*prev).next = b;
    } else {
        FREE_LIST = b;
    }
}

/// The heap, for `#[global_allocator]`. Blocks are 8-aligned. A larger
/// alignment costs the alignment in extra bytes, and the word before the
/// block holds the address that the heap gave out.
pub struct Heap;

unsafe impl core::alloc::GlobalAlloc for Heap {
    unsafe fn alloc(&self, layout: core::alloc::Layout) -> *mut u8 {
        let align = layout.align();
        if align <= 8 {
            return heap_alloc(layout.size());
        }
        if layout.size() > usize::MAX - align {
            return core::ptr::null_mut();
        }
        let q = heap_alloc(layout.size() + align);
        if q.is_null() {
            return q;
        }
        // q is 8-aligned and align at least 16, so p is at least 8 bytes
        // past q and at most align, and the block holds the size from p.
        let p = ((q as usize + 4 + align - 1) & !(align - 1)) as *mut u8;
        *(p as *mut usize).sub(1) = q as usize;
        p
    }

    unsafe fn dealloc(&self, p: *mut u8, layout: core::alloc::Layout) {
        if layout.align() <= 8 {
            heap_free(p);
        } else {
            heap_free(*(p as *mut usize).sub(1) as *mut u8);
        }
    }

    // A smaller size, as one that still fits the block, keeps the block,
    // as the C library's realloc does.
    unsafe fn realloc(&self, p: *mut u8, layout: core::alloc::Layout, new_size: usize) -> *mut u8 {
        if layout.align() <= 8 && new_size <= (*(p as *mut Block).sub(1)).size - HEADER {
            return p;
        }
        let new_layout = core::alloc::Layout::from_size_align_unchecked(new_size, layout.align());
        let q = self.alloc(new_layout);
        if !q.is_null() {
            core::ptr::copy_nonoverlapping(p, q, core::cmp::min(layout.size(), new_size));
            self.dealloc(p, layout);
        }
        q
    }
}

/// The console, for core::fmt, as print! and println! use it.
pub struct Console;

impl core::fmt::Write for Console {
    fn write_str(&mut self, s: &str) -> core::fmt::Result {
        write(s.as_bytes());
        Ok(())
    }
}

/// Prints on the console with core::fmt.
#[macro_export]
macro_rules! print {
    ($($arg:tt)*) => {{
        let _ = core::fmt::Write::write_fmt(&mut $crate::nice::Console, format_args!($($arg)*));
    }};
}

/// Prints on the console with core::fmt, and then a newline.
#[macro_export]
macro_rules! println {
    () => { $crate::print!("\n") };
    ($($arg:tt)*) => {{
        $crate::print!($($arg)*);
        $crate::print!("\n");
    }};
}

// The math functions of C. rustc links its compiler_builtins into every
// wasm32 module, and that has musl's, ported to Rust, so these are no
// imports. sqrt, fabs, floor, ceil, trunc, rint, and copysign are wasm
// instructions in it, which nicewasm turns into calls of the float
// library or bit operations, as it does for + and *.
extern "C" {
    fn fabs(x: f64) -> f64;
    fn floor(x: f64) -> f64;
    fn ceil(x: f64) -> f64;
    fn trunc(x: f64) -> f64;
    fn round(x: f64) -> f64;
    fn rint(x: f64) -> f64;
    fn sqrt(x: f64) -> f64;
    fn cbrt(x: f64) -> f64;
    fn sin(x: f64) -> f64;
    fn cos(x: f64) -> f64;
    fn tan(x: f64) -> f64;
    fn asin(x: f64) -> f64;
    fn acos(x: f64) -> f64;
    fn atan(x: f64) -> f64;
    fn sinh(x: f64) -> f64;
    fn cosh(x: f64) -> f64;
    fn tanh(x: f64) -> f64;
    fn exp(x: f64) -> f64;
    fn exp2(x: f64) -> f64;
    fn log(x: f64) -> f64;
    fn log10(x: f64) -> f64;
    fn log2(x: f64) -> f64;
    fn atan2(y: f64, x: f64) -> f64;
    fn pow(x: f64, y: f64) -> f64;
    fn hypot(x: f64, y: f64) -> f64;
    fn copysign(x: f64, y: f64) -> f64;
    fn fabsf(x: f32) -> f32;
    fn floorf(x: f32) -> f32;
    fn ceilf(x: f32) -> f32;
    fn truncf(x: f32) -> f32;
    fn roundf(x: f32) -> f32;
    fn rintf(x: f32) -> f32;
    fn sqrtf(x: f32) -> f32;
    fn cbrtf(x: f32) -> f32;
    fn sinf(x: f32) -> f32;
    fn cosf(x: f32) -> f32;
    fn tanf(x: f32) -> f32;
    fn asinf(x: f32) -> f32;
    fn acosf(x: f32) -> f32;
    fn atanf(x: f32) -> f32;
    fn sinhf(x: f32) -> f32;
    fn coshf(x: f32) -> f32;
    fn tanhf(x: f32) -> f32;
    fn expf(x: f32) -> f32;
    fn exp2f(x: f32) -> f32;
    fn logf(x: f32) -> f32;
    fn log10f(x: f32) -> f32;
    fn log2f(x: f32) -> f32;
    fn atan2f(y: f32, x: f32) -> f32;
    fn powf(x: f32, y: f32) -> f32;
    fn hypotf(x: f32, y: f32) -> f32;
    fn copysignf(x: f32, y: f32) -> f32;
}

/// The math methods of std's f64 and f32, which a `#![no_std]` program
/// lacks, by the C functions of the same meaning. `round` rounds half away
/// from 0, and `round_ties_even` to even, as in std.
pub trait Float: Sized {
    fn abs(self) -> Self;
    fn floor(self) -> Self;
    fn ceil(self) -> Self;
    fn trunc(self) -> Self;
    fn round(self) -> Self;
    fn round_ties_even(self) -> Self;
    fn sqrt(self) -> Self;
    fn cbrt(self) -> Self;
    fn sin(self) -> Self;
    fn cos(self) -> Self;
    fn tan(self) -> Self;
    fn asin(self) -> Self;
    fn acos(self) -> Self;
    fn atan(self) -> Self;
    fn sinh(self) -> Self;
    fn cosh(self) -> Self;
    fn tanh(self) -> Self;
    fn exp(self) -> Self;
    fn exp2(self) -> Self;
    fn ln(self) -> Self;
    fn log10(self) -> Self;
    fn log2(self) -> Self;
    fn atan2(self, other: Self) -> Self;
    fn powf(self, n: Self) -> Self;
    fn hypot(self, other: Self) -> Self;
    fn copysign(self, sign: Self) -> Self;
}

macro_rules! float_impl {
    ($t:ty; $($m:ident => $c:ident),*; $($m2:ident => $c2:ident),*) => {
        impl Float for $t {
            $(fn $m(self) -> $t {
                unsafe { $c(self) }
            })*
            $(fn $m2(self, y: $t) -> $t {
                unsafe { $c2(self, y) }
            })*
        }
    };
}

float_impl!(f64;
    abs => fabs, floor => floor, ceil => ceil, trunc => trunc, round => round,
    round_ties_even => rint, sqrt => sqrt, cbrt => cbrt, sin => sin, cos => cos, tan => tan,
    asin => asin, acos => acos, atan => atan, sinh => sinh, cosh => cosh, tanh => tanh,
    exp => exp, exp2 => exp2, ln => log, log10 => log10, log2 => log2;
    atan2 => atan2, powf => pow, hypot => hypot, copysign => copysign);
float_impl!(f32;
    abs => fabsf, floor => floorf, ceil => ceilf, trunc => truncf, round => roundf,
    round_ties_even => rintf, sqrt => sqrtf, cbrt => cbrtf, sin => sinf, cos => cosf,
    tan => tanf, asin => asinf, acos => acosf, atan => atanf, sinh => sinhf, cosh => coshf,
    tanh => tanhf, exp => expf, exp2 => exp2f, ln => logf, log10 => log10f, log2 => log2f;
    atan2 => atan2f, powf => powf, hypot => hypotf, copysign => copysignf);
