//! Support for Zig code that reaches NICE through wasm: the device routines
//! of ABI.md, which are imports from env and so the routines of
//! lib.nasm, and the `nice` imports of WASM.md. It is the Zig
//! counterpart of the C library's nice.h, with a console writer for
//! std.fmt, and a heap, `nice.heap`, a std.mem.Allocator. Build with
//! `--dep nice -Mroot=prog.zig -Mnice=nice.zig` and
//! `const nice = @import("nice");`.
const std = @import("std");

/// Reads the NICE word at a word address.
pub extern "nice" fn peek(addr: u32) u32;
/// Writes val to the NICE word at a word address.
pub extern "nice" fn poke(addr: u32, val: u32) void;
/// The word address of byte 0 of the linear memory, MEMBASE (WASM.md).
/// The word that holds the byte at p, a multiple of 4, is
/// `base() + @intFromPtr(p) / 4`.
pub extern "nice" fn base() u32;
// The end of the linear memory in bytes, and memory.grow, also where only
// its start is reserved, which has no page count (WASM.md). The heap uses
// them.
extern "nice" fn heap_end() u32;
extern "nice" fn grow(pages: i32) i32;

// The device routines of ABI.md. nice_print is left out: it takes a
// string of one character per word, and wasm strings are bytes.
extern "env" fn nice_putc(c: i32) void;
extern "env" fn nice_getc() i32;
extern "env" fn nice_pollc() i32;
extern "env" fn nice_cycles() u64;
extern "env" fn nice_instructions() u64;
extern "env" fn nice_screen_put(col: i32, row: i32, c: i32) void;
extern "env" fn nice_frame_wait() u32;
extern "env" fn nice_palette_default() void;
extern "env" fn nice_palette_hires() void;
extern "env" fn nice_screen_clear() void;
// Take the frame's word address.
extern "env" fn nice_bitmap_copy(frame: u32) void;
extern "env" fn nice_hires_copy(frame: u32) void;
// Takes the palettes' word address.
extern "env" fn nice_row_palettes_copy(palettes: u32) void;
extern "env" fn nice_sprites_on(mode: u32) i32;
extern "env" fn nice_sprite_move(n: i32, x: i32, y: i32) void;
extern "env" fn nice_sprite_show(n: i32, b: i32) void;
extern "env" fn nice_sprite_hide(n: i32) void;
// Take the words' word address.
extern "env" fn nice_sprite_bitmap(b: i32, bitmap: u32) void;
extern "env" fn nice_sprite_palette(n: i32, colors: u32) void;
extern "env" fn nice_keys_present() i32;
extern "env" fn nice_key_down(id: i32) i32;
extern "env" fn nice_joys_present() i32;
extern "env" fn nice_joy(n: i32) u32;

/// Writes c to the console.
pub fn putc(c: u8) void {
    nice_putc(c);
}

/// Writes the bytes of s to the console.
pub fn write(s: []const u8) void {
    for (s) |c| nice_putc(c);
}

/// Waits for the next input byte. Returns null once the line's input has
/// ended: the emulator's stdin or the host of the debug link. A keyboard's
/// bytes may still come after that (DEVICES.md §1).
pub fn getc() ?u8 {
    const c = nice_getc();
    return if (c < 0) null else @intCast(c);
}

/// What pollc found: a byte, no byte yet, or the end of the input.
pub const Poll = union(enum) { byte: u8, empty, end };

/// Reads the console once, without waiting.
pub fn pollc() Poll {
    const c = nice_pollc();
    if (c >= 0) return .{ .byte = @intCast(c) };
    return if (c == -2) .empty else .end;
}

/// Whether the last line that readLine read ended at a "\r", whose "\n",
/// if one comes, the next call drops.
var after_cr = false;

/// Reads a line of console input into buf and returns it, without its end:
/// "\n", "\r", the Enter key (DEVICES.md §1), or "\r\n". A line longer
/// than buf is cut off: its first buf.len bytes are returned, and the rest
/// is read and dropped. A last line with no end before the end of the
/// input is returned too. Returns null once the input has ended with no
/// byte read. After a "\r" it does not wait for a "\n", which a keyboard
/// never sends: the next call drops it.
pub fn readLine(buf: []u8) ?[]u8 {
    var n: usize = 0;
    var cut = false;
    var next = getc();
    if (after_cr and next != null and next.? == '\n') next = getc();
    after_cr = false;
    while (next) |c| : (next = getc()) {
        if (c == '\n') break;
        if (c == '\r') {
            after_cr = true;
            break;
        }
        if (n < buf.len) {
            buf[n] = c;
            n += 1;
        } else cut = true;
    } else if (n == 0 and !cut) return null;
    return buf[0..n];
}

/// The performance counters of DEVICES.md §3: the clock cycles and the
/// instructions since reset.
pub fn cycles() u64 {
    return nice_cycles();
}

pub fn instructions() u64 {
    return nice_instructions();
}

/// The word of random numbers (doc/DEVICES.md §15): 32 bits that cannot
/// be predicted, never 0, or 0 on a system without the generator.
pub const random_word: u32 = 0xFFFFFF52;

pub fn random() u32 {
    return peek(random_word);
}

/// The emulator's character screen.
pub const screen_cols = 80;
pub const screen_rows = 32;
/// The blank that screenClear writes: a space in white on black, the
/// colors a board's monitor writes in, so that a cursor, which swaps the
/// colors of its cell, shows on it (doc/DEVICES.md §1.4). Its white has
/// no attr_underline, so that the blank has no underline with the
/// attributes of §1.1 on.
pub const screen_blank: u32 = fg_white & ~attr_underline | bg_black | ' ';

/// The screen's mode word (doc/DEVICES.md §1.10): poke mode_chunky to it
/// and peek it back, to find out whether the system has 160x128 pixels,
/// one word each at 0xFFFF0000 + 160 * y + x, colored as a bg_* color.
pub const screen_mode: u32 = 0xFFFFFF87;
pub const mode_text: u32 = 0;
pub const mode_chunky: u32 = 1;
pub const pixel_cols = 160;
pub const pixel_rows = 128;
/// Mode 2 is the bitmap of doc/DEVICES.md §1.12: 320x256 pixels, a byte
/// each, 4 to a word, the leftmost in bits 7..0, in the colors of the
/// palette, 256 words of 0x00RRGGBB from `palette`. The frame counter of
/// §1.11 is at `frames`.
pub const mode_bitmap: u32 = 2;
pub const bitmap_cols = 320;
pub const bitmap_rows = 256;
pub const bitmap_words = 20480;
pub const palette: u32 = 0xFFFD2000;
/// Mode 3 is the high-resolution mode of doc/DEVICES.md §1.13: 640x512
/// pixels of 4 bits, 8 to a word, the leftmost in bits 3..0, in the first
/// 16 colors of the palette. Pixel (x, y) is bits 4 * (x % 8) + 3 to
/// 4 * (x % 8) of the word at 0xFFFF0000 + 80 * y + x / 8.
pub const mode_hires: u32 = 3;
pub const hires_cols = 640;
pub const hires_rows = 512;
pub const hires_words = 40960;
/// Bit 10 of the mode word gives each row of the mode a palette of its
/// own: a pixel of value v in row y has the color at `palette` + 16 * p + v,
/// where p is bits 3..0 of the word at `row_palettes` + y. Poke
/// mode_hires | mode_row_palettes and peek it back, to find out whether
/// the system has them.
pub const mode_row_palettes: u32 = 0x400;
pub const row_palettes: u32 = 0xFFFD3000;
pub const frames: u32 = 0xFFFFFF10;
/// Bit 8 of the mode word shows the sprites of doc/DEVICES.md §13, in
/// each mode. Sprite n's position is at `sprites` + 2n, x in bits 15..0
/// and y in bits 31..16, and its control word after it: `sprite_show`, the
/// bits of §13.1 from `sprite_mirror_x` to `sprite_8bit`, a width and a
/// height, and the number of its bitmap. A width w, 1 to 127 columns of
/// the grid, is w * `sprite_width`, and a height h is h * `sprite_height`;
/// the widths on a row may sum to `sprite_row_cols` (§13.2). Color i of its palette is at
/// `sprite_palettes` + 16n + i, and row r of bitmap b at
/// `sprite_bitmaps` + 128b + 4r.
pub const mode_sprites: u32 = 0x100;
/// Bit 9 of the mode word turns on the attributes of the text
/// (doc/DEVICES.md §1.1): poke mode_attrs and peek it back, to find out
/// whether the system has them.
pub const mode_attrs: u32 = 0x200;
pub const sprites: u32 = 0xFFFD0000;
pub const sprite_palettes: u32 = 0xFFFD1000;
pub const sprite_bitmaps: u32 = 0xFFFD4000;
pub const sprite_show: u32 = 0x80000000;
pub const sprite_mirror_x: u32 = 0x100;
pub const sprite_mirror_y: u32 = 0x200;
pub const sprite_magnify_x: u32 = 0x400;
pub const sprite_magnify_y: u32 = 0x800;
pub const sprite_behind: u32 = 0x1000;
pub const sprite_8bit: u32 = 0x2000;
pub const sprite_width: u32 = 0x4000;
pub const sprite_height: u32 = 0x200000;
pub const sprite_count = 128;
pub const sprite_size = 32;
pub const sprite_bitmap_words = 128;
pub const sprite_cols = 640;
pub const sprite_rows = 512;
pub const sprite_row_cols = 2048;
/// The keys held down of doc/DEVICES.md §14: bit id % 32 of the word at
/// `keys` + id / 32 is set while the key with the USB HID usage ID id is
/// held, and `keys_signature` reads `keys_id` where the system has them.
/// The letters follow `key_a` in order, to 0x1D for Z, and the digits 1 to
/// 9 `key_1`, to 0x26; 0 is `key_0`.
pub const keys: u32 = 0xFFFC0000;
pub const keys_signature: u32 = 0xFFFC0008;
pub const keys_id: u32 = 0x4B455953;
pub const key_a: u32 = 0x04;
pub const key_1: u32 = 0x1E;
pub const key_0: u32 = 0x27;
pub const key_return: u32 = 0x28;
pub const key_esc: u32 = 0x29;
pub const key_space: u32 = 0x2C;
pub const key_right: u32 = 0x4F;
pub const key_left: u32 = 0x50;
pub const key_down: u32 = 0x51;
pub const key_up: u32 = 0x52;
pub const key_lctrl: u32 = 0xE0;
pub const key_lshift: u32 = 0xE1;
pub const key_rshift: u32 = 0xE5;
/// The joysticks of doc/DEVICES.md §14: joystick n, 1 or 2, is the word at
/// `joys` + n - 1, with the bits below, each 1 while the switch is held. Its
/// other bits are reserved, so a program tests the bits that it knows.
/// `joys_signature` reads `joys_id` where the system has them.
pub const joys: u32 = 0xFFFC0010;
pub const joys_signature: u32 = 0xFFFC0012;
pub const joys_id: u32 = 0x4A4F5953;
pub const joy_up: u32 = 0x01;
pub const joy_down: u32 = 0x02;
pub const joy_left: u32 = 0x04;
pub const joy_right: u32 = 0x08;
pub const joy_fire: u32 = 0x10;

/// The colors of a screen word (doc/DEVICES.md §1.1): fg_* in bits 19..8, the
/// foreground, and bg_* in bits 31..20, the background. A color is a
/// foreground, a background, and a character or-ed, and a color left out is
/// black: fg_yellow | bg_blue | 'A'. nice.h, nice.rs, and colors.nasm have
/// the same colors.
pub const fg_black: u32 = 0x00000000;
pub const fg_red: u32 = 0x000F0000;
pub const fg_green: u32 = 0x0000F000;
pub const fg_yellow: u32 = 0x000FF000;
pub const fg_blue: u32 = 0x00000F00;
pub const fg_magenta: u32 = 0x000F0F00;
pub const fg_cyan: u32 = 0x0000FF00;
pub const fg_white: u32 = 0x000FFF00;
pub const fg_gray: u32 = 0x00088800;
pub const fg_light_gray: u32 = 0x000CCC00;
pub const fg_light_red: u32 = 0x000F6600;
pub const fg_light_green: u32 = 0x0008E800;
pub const fg_light_blue: u32 = 0x0000DF00;
pub const fg_navy: u32 = 0x00000A00;
pub const fg_dark_blue: u32 = 0x00003600;
pub const bg_black: u32 = 0x00000000;
pub const bg_red: u32 = 0xF0000000;
pub const bg_green: u32 = 0x0F000000;
pub const bg_yellow: u32 = 0xFF000000;
pub const bg_blue: u32 = 0x00F00000;
pub const bg_magenta: u32 = 0xF0F00000;
pub const bg_cyan: u32 = 0x0FF00000;
pub const bg_white: u32 = 0xFFF00000;
pub const bg_gray: u32 = 0x88800000;
pub const bg_light_gray: u32 = 0xCCC00000;
pub const bg_light_red: u32 = 0xF6600000;
pub const bg_light_green: u32 = 0x8E800000;
pub const bg_light_blue: u32 = 0x0DF00000;
pub const bg_navy: u32 = 0x00A00000;
pub const bg_dark_blue: u32 = 0x03600000;
/// The attributes of a character, while mode_attrs turns them on in the
/// text (doc/DEVICES.md §1.1, §1.10): the lowest bit of the foreground's
/// blue underlines it, and that of the background's blue makes it blink.
/// The colors above with a blue of 0xF have them set, so a program with
/// the attributes on clears them where it wants neither, as in
/// `fg_white & ~attr_mask`.
pub const attr_underline: u32 = 0x00000100;
pub const attr_blink: u32 = 0x00100000;
pub const attr_mask: u32 = 0x00100100;

/// Writes c, the character in bits 7..0 and its colors above (doc/DEVICES.md
/// §1), to a column, 0 to 79, of a row, 0 to 31.
pub fn screenPut(col: u32, row: u32, c: u32) void {
    nice_screen_put(@bitCast(col), @bitCast(row), @bitCast(c));
}

/// Writes screen_blank, a blank in white on black, to every word of the
/// screen.
pub fn screenClear() void {
    nice_screen_clear();
}

/// Waits for the frame counter to change, and returns its new count
/// (doc/DEVICES.md §1.11).
pub fn frameWait() u32 {
    return nice_frame_wait();
}

/// Copies a frame of the bitmap mode to the screen (doc/DEVICES.md
/// §1.12). A program that shows it without tearing calls frameWait first,
/// and then this at once.
pub fn bitmapCopy(frame: *const [bitmap_words]u32) void {
    nice_bitmap_copy(base() + @intFromPtr(frame) / 4);
}

/// Loads the palette with the colors of RGB 3-3-2: pixel value v has the
/// red of bits 7..5, the green of bits 4..2, and the blue of bits 1..0.
pub fn paletteDefault() void {
    nice_palette_default();
}

/// Copies a frame of the high-resolution mode to the screen (doc/DEVICES.md
/// §1.13), as bitmapCopy does.
pub fn hiresCopy(frame: *const [hires_words]u32) void {
    nice_hires_copy(base() + @intFromPtr(frame) / 4);
}

/// Loads the first 16 colors of the palette, those of the high-resolution
/// mode: 0 to 14 are the colors bg_black to bg_dark_blue, in their order,
/// and 15 is orange, 0xFF8800. The other colors stay as they are.
pub fn paletteHires() void {
    nice_palette_hires();
}

/// Copies the palette of each row of the high-resolution mode, 0 to 15, to
/// `row_palettes` (doc/DEVICES.md §1.13). A program calls it right after
/// frameWait.
pub fn rowPalettesCopy(palettes: *const [hires_rows]u32) void {
    nice_row_palettes_copy(base() + @intFromPtr(palettes) / 4);
}

/// Shows the screen in `mode`, one that the system has (find `mode_attrs`
/// first, doc/DEVICES.md §1.10), with the sprites, and returns true, if the
/// system has them (§13); or else in `mode` alone, and returns false.
pub fn spritesOn(mode: u32) bool {
    return nice_sprites_on(mode) != 0;
}

/// Puts sprite n, 0 to 127, at x and y on the grid of 640x512, with one
/// store.
pub fn spriteMove(n: u32, x: i32, y: i32) void {
    nice_sprite_move(@intCast(n), x, y);
}

/// Shows sprite n with bitmap b, 0 to 127, ORed with the bits from
/// `sprite_mirror_x` to `sprite_8bit`, a width, and a height, which the
/// system keeps if it has them.
pub fn spriteShow(n: u32, b: u32) void {
    nice_sprite_show(@intCast(n), @intCast(b));
}

/// Hides sprite n.
pub fn spriteHide(n: u32) void {
    nice_sprite_hide(@intCast(n));
}

/// Copies the 32 rows of 4 words of `bitmap` to bitmap b, 8 pixels of 4
/// bits a word, the leftmost in bits 31..28. The image of a sprite with
/// `sprite_8bit` is two bitmaps, b even and b + 1, 8 words a row, 4 pixels
/// of 8 bits a word, the leftmost in bits 7..0, so two calls copy it.
pub fn spriteBitmap(b: u32, bitmap: *const [sprite_bitmap_words]u32) void {
    nice_sprite_bitmap(@intCast(b), base() + @intFromPtr(bitmap) / 4);
}

/// Copies 16 colors, 0x00RRGGBB, to the palette of sprite n. Color 0 is
/// transparent. A sprite with `sprite_8bit` has the colors at `palette`
/// instead.
pub fn spritePalette(n: u32, colors: *const [16]u32) void {
    nice_sprite_palette(@intCast(n), base() + @intFromPtr(colors) / 4);
}

/// Whether the system has the keys held down (doc/DEVICES.md §14). It
/// writes 0 to their signature and reads it back.
pub fn keysPresent() bool {
    return nice_keys_present() != 0;
}

/// Whether the key with the USB HID usage ID `id` is held, such as
/// `key_left`.
pub fn keyDown(id: u8) bool {
    return nice_key_down(id) != 0;
}

/// Whether the system has the joysticks (doc/DEVICES.md §14), plugged in
/// or not. It writes 0 to their signature and reads it back.
pub fn joysPresent() bool {
    return nice_joys_present() != 0;
}

/// The switches held of joystick n, 1 or 2, the bits `joy_up` to
/// `joy_fire`, or 0 for any other n. A game for one player takes
/// joy(1) | joy(2), and the keys too.
pub fn joy(n: u32) u32 {
    return nice_joy(@bitCast(n));
}

fn drain(w: *std.Io.Writer, data: []const []const u8, splat: usize) std.Io.Writer.Error!usize {
    write(w.buffered());
    w.end = 0;
    var n: usize = 0;
    for (data[0 .. data.len - 1]) |d| {
        write(d);
        n += d.len;
    }
    const last = data[data.len - 1];
    for (0..splat) |_| write(last);
    return n + last.len * splat;
}

/// A writer for the console, with no buffer, so that std.fmt can print
/// through it, as print does.
pub var writer: std.Io.Writer = .{ .vtable = &.{ .drain = drain }, .buffer = &.{} };

/// Prints on the console with std.fmt.
pub fn print(comptime fmt: []const u8, args: anytype) void {
    writer.print(fmt, args) catch {};
}

// The heap: first fit, as the C library's malloc.c. It starts at
// __heap_base, which the linker puts after the stack and the data, and
// ends at nice.heap_end. It grows with nice.grow, which works as
// memory.grow, up to nicewasm's --memory-pages, where the memory can grow,
// and fails where only its start is reserved. Each block has an 8-byte
// header, and its address and size are multiples of 8. Free
// blocks are kept in a list sorted by address, and neighbors are merged
// when a block is freed. NICE has no threads.
const Block = extern struct {
    size: usize, // of the whole block, a multiple of 8
    next: ?*Block, // the next free block; unused when allocated
};

const header = @sizeOf(Block);
const page = 65536;

extern var __heap_base: u8;

var free_list: ?*Block = null;
var brk: usize = 0;
var end: usize = 0;

// size bytes of new heap, or null if the memory cannot grow.
fn more(size: usize) ?*Block {
    if (brk == 0) {
        brk = std.mem.alignForward(usize, @intFromPtr(&__heap_base), 8);
        // A reserved part that ends before the heap leaves it empty.
        end = @max(heap_end(), brk);
    }
    if (size > end - brk) {
        const need = size - (end - brk);
        // The page count would wrap: more than all of memory
        if (need > std.math.maxInt(usize) - (page - 1)) return null;
        const pages = (need + page - 1) / page;
        if (grow(@intCast(pages)) == -1) return null;
        end += pages * page;
    }
    const b: *Block = @ptrFromInt(brk);
    brk += size;
    b.size = size;
    return b;
}

// The block of n bytes, or null.
fn heapAlloc(n: usize) ?*Block {
    if (n > std.math.maxInt(usize) - header - 7) return null;
    const size = (n + header + 7) & ~@as(usize, 7);
    var pp: *?*Block = &free_list;
    while (pp.*) |b| : (pp = &b.next) {
        if (b.size < size) continue;
        if (b.size - size >= 2 * header) {
            const rest: *Block = @ptrFromInt(@intFromPtr(b) + size);
            rest.size = b.size - size;
            rest.next = b.next;
            pp.* = rest;
            b.size = size;
        } else {
            pp.* = b.next;
        }
        return b;
    }
    return more(size);
}

fn heapFree(b: *Block) void {
    var prev: ?*Block = null;
    var next = free_list;
    while (next) |n| {
        if (@intFromPtr(n) > @intFromPtr(b)) break;
        prev = n;
        next = n.next;
    }
    if (next) |n| {
        if (@intFromPtr(b) + b.size == @intFromPtr(n)) {
            b.size += n.size;
            b.next = n.next;
        } else b.next = n;
    } else b.next = null;
    if (prev) |p| {
        if (@intFromPtr(p) + p.size == @intFromPtr(b)) {
            p.size += b.size;
            p.next = b.next;
        } else p.next = b;
    } else free_list = b;
}

// The block of the bytes at p that the heap gave out with alignment a.
// Above 8, the word before p holds the address of the block.
fn blockOf(p: [*]u8, a: std.mem.Alignment) *Block {
    if (a.toByteUnits() <= 8) return @ptrFromInt(@intFromPtr(p) - header);
    return @ptrFromInt(@as(*const usize, @ptrFromInt(@intFromPtr(p) - @sizeOf(usize))).*);
}

fn alloc(_: *anyopaque, len: usize, a: std.mem.Alignment, _: usize) ?[*]u8 {
    const align_ = a.toByteUnits();
    if (align_ <= 8) {
        const b = heapAlloc(len) orelse return null;
        return @ptrFromInt(@intFromPtr(b) + header);
    }
    if (len > std.math.maxInt(usize) - align_) return null;
    const b = heapAlloc(len + align_) orelse return null;
    // The bytes start 8-aligned and align_ is at least 16, so p is at
    // least 8 bytes past them and at most align_, and the block holds
    // len bytes from p.
    const q = @intFromPtr(b) + header;
    const p = std.mem.alignForward(usize, q + @sizeOf(usize), align_);
    @as(*usize, @ptrFromInt(p - @sizeOf(usize))).* = @intFromPtr(b);
    return @ptrFromInt(p);
}

// A new length that fits the block keeps it, a smaller one included, as
// the C library's realloc does.
fn resize(_: *anyopaque, memory: []u8, a: std.mem.Alignment, new_len: usize, _: usize) bool {
    const b = blockOf(memory.ptr, a);
    return new_len <= @intFromPtr(b) + b.size - @intFromPtr(memory.ptr);
}

fn remap(ctx: *anyopaque, memory: []u8, a: std.mem.Alignment, new_len: usize, ra: usize) ?[*]u8 {
    return if (resize(ctx, memory, a, new_len, ra)) memory.ptr else null;
}

fn free(_: *anyopaque, memory: []u8, a: std.mem.Alignment, _: usize) void {
    heapFree(blockOf(memory.ptr, a));
}

/// The heap. Blocks are 8-aligned. A larger alignment costs the alignment
/// in extra bytes.
pub const heap: std.mem.Allocator = .{
    .ptr = undefined,
    .vtable = &.{ .alloc = alloc, .resize = resize, .remap = remap, .free = free },
};
