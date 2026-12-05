//! The frame of the window (doc/DEVICES.md §1): the character screen drawn
//! with the font that the font base selects, in the colors of its words,
//! with the cursor, the 160×128 pixels of the chunky mode (§1.10), or the
//! 320×256 of the bitmap mode (§1.12), and the sprites over it (§13). It
//! needs no SDL, so its tests run in every build.

const std = @import("std");
const font = @import("font.zig");
const cpu_ = @import("cpu.zig");
const Cpu = cpu_.Cpu;

/// The character screen (doc/DEVICES.md §1), in characters and in pixels.
pub const cols = 80;
pub const rows = 32;
pub const cells = cols * rows;
pub const width = cols * font.width;
pub const height = rows * font.height;

/// The chunky mode (doc/DEVICES.md §1.10): 160×128 pixels, one word each,
/// each a block of 8×8 pixels of the frame, which they cover as the text
/// does.
pub const pixel_cols = 160;
pub const pixel_rows = 128;
pub const pixels = pixel_cols * pixel_rows;
pub const block = width / pixel_cols;

/// The bitmap mode (doc/DEVICES.md §1.12): 320×256 pixels of 8 bits, 4 to
/// a word, row by row, the leftmost in bits 7..0, each a block of 4×4
/// pixels of the frame. Its words are as many as the chunky mode's.
pub const bitmap_cols = 320;
pub const bitmap_rows = 256;
pub const bitmap_row_words = bitmap_cols / 4;
pub const bitmap_block = width / bitmap_cols;
comptime {
    std.debug.assert(block * pixel_cols == width and block * pixel_rows == height);
    std.debug.assert(block * size_2004.pixel_rows == size_2004.height());
    std.debug.assert(bitmap_block * bitmap_cols == width and bitmap_block * bitmap_rows == height);
    std.debug.assert(bitmap_block * size_2004.bitmap_rows == size_2004.height());
    std.debug.assert(bitmap_row_words * bitmap_rows == pixels);
}

/// The rows of the screen that a run shows, of text and of pixels: all of
/// them, or with `-2004` the 25 rows of text of the 2004 emulator, whose
/// screen at 0x400 cannot grow into the code after it (doc/DEVICES.md
/// §1.1), and the 100 rows of the chunky mode and the 200 of the bitmap
/// that cover them. The frame and the words of the rows after these are
/// not shown.
pub const Size = struct {
    rows: usize,
    pixel_rows: usize,
    bitmap_rows: usize,

    /// The lines of the frame that it shows.
    pub fn height(self: Size) usize {
        return self.rows * font.height;
    }
};
pub const size_full: Size = .{ .rows = rows, .pixel_rows = pixel_rows, .bitmap_rows = bitmap_rows };
pub const size_2004: Size = .{ .rows = 25, .pixel_rows = 100, .bitmap_rows = 200 };

/// The sprites (doc/DEVICES.md §13): 32×32 pixels each, each pixel a
/// block of 2×2 pixels of the frame, at positions on a grid of 640 by the
/// frame's lines / 2.
pub const sprite_size = 32;
pub const sprite_block = 2;
pub const sprite_cols = width / sprite_block;

/// The words of the sprites, as the memory holds them (doc/DEVICES.md §13).
pub const Sprites = struct {
    /// The position and the control word of each sprite.
    regs: [cpu_.sprite_regs_words]u32,
    /// The 16 colors of each sprite's palette, 0x00RRGGBB.
    palettes: [cpu_.sprite_palette_words]u32,
    /// The 128 bitmaps, 4 words a row, 8 pixels of 4 bits a word, the
    /// leftmost in bits 31..28.
    bitmaps: [cpu_.sprite_bitmap_words]u32,

    /// The sprites' words in the memory of `cpu`.
    pub fn of(cpu: *const Cpu, out: *Sprites) void {
        cpu.mem.peekWords(cpu_.sprites, &out.regs);
        cpu.mem.peekWords(cpu_.sprite_palettes, &out.palettes);
        cpu.mem.peekWords(cpu_.sprite_bitmaps, &out.bitmaps);
    }

    /// Whether any sprite is shown, by bit 31 of its control word.
    pub fn any(self: *const Sprites) bool {
        var i: usize = 1;
        while (i < self.regs.len) : (i += 2) {
            if (self.regs[i] & cpu_.sprite_show != 0) return true;
        }
        return false;
    }
};

/// A color as 8-bit R, G, and B.
pub const Rgb = [3]u8;

/// The background color of a screen word, from bits 31..20. Each 4-bit
/// component n becomes the byte n * 0x11, so 0xF is full intensity.
pub fn background(w: u32) Rgb {
    return .{ nibble(w, 28), nibble(w, 24), nibble(w, 20) };
}

/// The foreground color of a screen word, from bits 19..8. The 2004 IDE
/// inverts these components, so that 0x0 is full intensity; `invert` does the
/// same. Without it, 0xF is full intensity.
pub fn foreground(w: u32, invert: bool) Rgb {
    const x: u32 = if (invert) 0xFFF00 else 0;
    return .{ nibble(w ^ x, 16), nibble(w ^ x, 12), nibble(w ^ x, 8) };
}

fn nibble(w: u32, shift: u5) u8 {
    return @as(u8, @as(u4, @truncate(w >> shift))) * 0x11;
}

/// A color as a pixel of SDL's ARGB8888, opaque.
fn pixel(c: Rgb) u32 {
    return 0xFF00_0000 | @as(u32, c[0]) << 16 | @as(u32, c[1]) << 8 | c[2];
}

/// A color of the palette, 0x00RRGGBB (doc/DEVICES.md §1.12), as 8-bit R,
/// G, and B. Bits 31..24 are ignored.
pub fn paletteColor(w: u32) Rgb {
    return .{ @truncate(w >> 16), @truncate(w >> 8), @truncate(w) };
}

/// The color of pixel `x` of a row of the bitmap mode, whose words are
/// `row`, from the palette `pal`.
pub fn bitmapColor(row: []const u32, x: usize, pal: *const [256]u32) Rgb {
    const b: u8 = @truncate(row[x / 4] >> @intCast(8 * (x % 4)));
    return paletteColor(pal[b]);
}

/// The cursor's registers (doc/DEVICES.md §1): the state, the column, and
/// the row, from `cursor_base`.
pub const cursor_base: u32 = 0xFFFF_FF80;
pub const cursor_show: u32 = 1 << 6;
pub const cursor_blink: u32 = 1 << 5;
pub const cursor_small: u32 = 1 << 4;

/// A font: 256 glyphs of `font.height` rows, the top row first, with the
/// leftmost pixel of a row in bit 15.
pub const Glyphs = [256][font.height]u16;

/// The font that the font base selects (doc/DEVICES.md §1.8): the font RAM
/// when the base is `font_ram`, read into `buf`, and the character ROM,
/// Spleen, for any other value.
pub fn fontOf(cpu: *const Cpu, buf: *Glyphs) *const Glyphs {
    if (cpu.peek(cpu_.font_base) != cpu_.font_ram) return &font.glyphs;
    var words: [cpu_.font_words]u32 = undefined;
    cpu.mem.peekWords(cpu_.font_ram, &words);
    for (buf, 0..) |*glyph, c| {
        for (glyph, words[c * font.height ..][0..font.height]) |*row, w| row.* = @truncate(w);
    }
    return buf;
}

/// The lines of the character that a small cursor covers, at its bottom.
const small_lines = 4;

pub const Cursor = struct {
    state: u32 = 0,
    col: u32 = 0,
    row: u32 = 0,

    /// The cell of the cursor and its look, or null when it is not shown:
    /// it is off, it blinks and `blink_on` is false, or it is out of range.
    fn at(self: Cursor, blink_on: bool) ?struct { cell: usize, look: Look } {
        if (self.state & cursor_show == 0) return null;
        if (self.state & cursor_blink != 0 and !blink_on) return null;
        if (self.col >= cols or self.row >= rows) return null;
        return .{
            .cell = self.row * cols + self.col,
            .look = if (self.state & cursor_small != 0) .small else .full,
        };
    }
};

/// How a cell shows the cursor.
const Look = enum(u2) { none, full, small };

/// What the frame shows: nothing yet, or a mode of the mode word.
const Shown = enum { none, text, chunky, bitmap };

pub const Frame = struct {
    /// The pixels of the window, `width` per line, the top line first.
    pixels: []u32,
    /// Invert the foreground, as `--invert-fg` does.
    invert: bool,
    /// The mode that the frame shows. A draw of another draws everything.
    mode: Shown,
    /// What each cell shows: its word, and the look of the cursor in bits
    /// 33..32. All ones before the first draw of the text, which no cell
    /// can show.
    shown: [cells]u64,
    /// The font of the last draw.
    glyphs: Glyphs,
    /// In the chunky mode, the color of each pixel, bits 31..20 of its
    /// word, shifted down, and all ones before its first draw. In the
    /// bitmap mode, each word that it shows.
    shown_pixels: [pixels]u32,
    /// The palette of the last draw of the bitmap mode. A change draws
    /// every pixel.
    shown_palette: [256]u32,
    /// The frame with the sprites over it, while any is shown.
    composed: []u32,
    /// Whether `composed` is what the window shows, and the sprites that
    /// it was drawn with.
    sprites_on: bool,
    shown_sprites: *Sprites,

    pub fn init(gpa: std.mem.Allocator, invert: bool) !Frame {
        // An allocation that fails frees those before it.
        const frame_px = try gpa.alloc(u32, width * height);
        errdefer gpa.free(frame_px);
        const composed_px = try gpa.alloc(u32, width * height);
        errdefer gpa.free(composed_px);
        return .{
            .pixels = frame_px,
            .invert = invert,
            .mode = .none,
            .shown = @splat(std.math.maxInt(u64)),
            .glyphs = font.glyphs,
            .shown_pixels = @splat(std.math.maxInt(u32)),
            .shown_palette = @splat(0),
            .composed = composed_px,
            .sprites_on = false,
            .shown_sprites = try gpa.create(Sprites),
        };
    }

    pub fn deinit(self: *Frame, gpa: std.mem.Allocator) void {
        gpa.free(self.pixels);
        gpa.free(self.composed);
        gpa.destroy(self.shown_sprites);
    }

    /// The pixels that the window shows: the frame, or the frame with the
    /// sprites over it.
    pub fn shownPixels(self: *const Frame) []const u32 {
        return if (self.sprites_on) self.composed else self.pixels;
    }

    /// Draw the screen at `base` in the memory of `cpu` as the window shows
    /// it: the cells or the pixels that changed, as the mode word selects
    /// (doc/DEVICES.md §1.10, §1.12), with the font that the font base
    /// selects and the cursor in text, and the sprites over them when its
    /// bit 8 is set (§13). Only the rows of `size` are read; the frame after
    /// them stays black. Returns whether the pixels shown changed.
    pub fn drawScreen(self: *Frame, cpu: *const Cpu, base: u32, size: Size, blink_on: bool) bool {
        const changed = self.drawMode(cpu, base, size, blink_on);
        var sp: Sprites = undefined;
        const on = cpu_.spritesShown(cpu.peek(cpu_.screen_mode));
        if (on) Sprites.of(cpu, &sp);
        return self.drawSprites(changed, if (on) &sp else null, size.height());
    }

    /// Draw the frame under the sprites in the mode of the mode word, and
    /// return whether it changed.
    fn drawMode(self: *Frame, cpu: *const Cpu, base: u32, size: Size, blink_on: bool) bool {
        const mode = cpu_.modeOf(cpu.peek(cpu_.screen_mode));
        if (mode == cpu_.mode_chunky) {
            var px: [pixels]u32 = @splat(0);
            cpu.mem.peekWords(base, px[0 .. size.pixel_rows * pixel_cols]);
            return self.drawPixels(&px);
        }
        if (mode == cpu_.mode_bitmap) {
            var px: [pixels]u32 = @splat(0);
            cpu.mem.peekWords(base, px[0 .. size.bitmap_rows * bitmap_row_words]);
            var pal: [cpu_.palette_words]u32 = undefined;
            cpu.mem.peekWords(cpu_.palette, &pal);
            return self.drawBitmap(&px, &pal);
        }
        var glyphs: Glyphs = undefined;
        var words: [cells]u32 = @splat(0);
        for (words[0 .. size.rows * cols], 0..) |*w, i| w.* = cpu.peek(base +% @as(u32, @intCast(i)));
        const cursor: Cursor = .{
            .state = cpu.peek(cursor_base),
            .col = cpu.peek(cursor_base + 1),
            .row = cpu.peek(cursor_base + 2),
        };
        return self.draw(&words, fontOf(cpu, &glyphs), cursor, blink_on);
    }

    /// Draw the sprites `sp` over the frame, or none when null, and return
    /// whether the pixels shown changed. `changed` tells that the frame
    /// under them did. Only the first `lines` of the frame are drawn, half
    /// as many rows of the grid. Sprite 127 is drawn first, so that a
    /// lower number is in front, and a pixel of color index 0 is
    /// transparent (doc/DEVICES.md §13).
    pub fn drawSprites(self: *Frame, changed: bool, sp: ?*const Sprites, lines: usize) bool {
        const s = sp orelse {
            const was = self.sprites_on;
            self.sprites_on = false;
            return changed or was;
        };
        if (!s.any()) return self.drawSprites(changed, null, lines);
        if (!changed and self.sprites_on and std.mem.eql(u8, std.mem.asBytes(s), std.mem.asBytes(self.shown_sprites))) return false;
        self.shown_sprites.* = s.*;
        self.sprites_on = true;
        @memcpy(self.composed, self.pixels);
        const grid_rows: i32 = @intCast(lines / sprite_block);
        var n: usize = cpu_.sprite_count;
        while (n > 0) {
            n -= 1;
            const ctl = s.regs[2 * n + 1];
            if (ctl & cpu_.sprite_show == 0) continue;
            const pos = s.regs[2 * n];
            const x0: i32 = @as(i16, @bitCast(@as(u16, @truncate(pos))));
            const y0: i32 = @as(i16, @bitCast(@as(u16, @truncate(pos >> 16))));
            const pal = s.palettes[16 * n ..][0..16];
            const bmp = s.bitmaps[128 * (ctl & 0x7F) ..][0..128];
            for (0..sprite_size) |r| {
                const gy = y0 + @as(i32, @intCast(r));
                if (gy < 0 or gy >= grid_rows) continue;
                for (0..sprite_size) |c| {
                    const idx: u4 = @truncate(bmp[4 * r + c / 8] >> @intCast(28 - 4 * (c % 8)));
                    if (idx == 0) continue;
                    const gx = x0 + @as(i32, @intCast(c));
                    if (gx < 0 or gx >= sprite_cols) continue;
                    const p = pixel(paletteColor(pal[idx]));
                    const px: usize = @intCast(gx * sprite_block);
                    const py: usize = @intCast(gy * sprite_block);
                    for (0..sprite_block) |y| @memset(self.composed[(py + y) * width + px ..][0..sprite_block], p);
                }
            }
        }
        return true;
    }

    /// Draw the cells whose word, cursor, or glyph in `glyphs` has changed
    /// since the last draw, and return whether any had.
    pub fn draw(self: *Frame, words: *const [cells]u32, glyphs: *const Glyphs, cursor: Cursor, blink_on: bool) bool {
        var new_glyph: [256]bool = undefined;
        for (&new_glyph, glyphs, &self.glyphs) |*new, *g, *old| {
            new.* = !std.mem.eql(u16, g, old);
            if (new.*) old.* = g.*;
        }
        const cur = cursor.at(blink_on);
        var changed = false;
        if (self.mode != .text) {
            // From another mode: every cell is drawn again.
            self.mode = .text;
            self.shown = @splat(std.math.maxInt(u64));
        }
        for (words, &self.shown, 0..) |w, *shown, i| {
            const look: Look = if (cur != null and cur.?.cell == i) cur.?.look else .none;
            const now = @as(u64, @backingInt(look)) << 32 | w;
            if (now == shown.* and !new_glyph[@as(u8, @truncate(w))]) continue;
            shown.* = now;
            self.drawCell(i, w, look);
            changed = true;
        }
        return changed;
    }

    /// Draw the pixels of the chunky mode whose color has changed since the
    /// last draw, all of them after a draw of the text, and return whether
    /// any had. A pixel is the background color of its word.
    pub fn drawPixels(self: *Frame, words: *const [pixels]u32) bool {
        if (self.mode != .chunky) {
            self.mode = .chunky;
            self.shown_pixels = @splat(std.math.maxInt(u32));
        }
        var changed = false;
        for (words, &self.shown_pixels, 0..) |w, *shown, i| {
            const color = w >> 20;
            if (color == shown.*) continue;
            shown.* = color;
            const p = pixel(background(w));
            const x0 = i % pixel_cols * block;
            const y0 = i / pixel_cols * block;
            for (0..block) |y| @memset(self.pixels[(y0 + y) * width + x0 ..][0..block], p);
            changed = true;
        }
        return changed;
    }

    /// Draw the words of the bitmap mode that have changed since the last
    /// draw, all of them after a draw of another mode or a change of the
    /// palette `pal`, and return whether any had. Each byte of a word is a
    /// pixel, the leftmost in bits 7..0, in the color of its palette entry.
    pub fn drawBitmap(self: *Frame, words: *const [pixels]u32, pal: *const [256]u32) bool {
        const all = self.mode != .bitmap or !std.mem.eql(u32, pal, &self.shown_palette);
        self.mode = .bitmap;
        self.shown_palette = pal.*;
        var changed = false;
        for (words, &self.shown_pixels, 0..) |w, *shown, i| {
            if (!all and w == shown.*) continue;
            shown.* = w;
            const y0 = i / bitmap_row_words * bitmap_block;
            for (0..4) |b| {
                const p = pixel(paletteColor(pal[@as(u8, @truncate(w >> @intCast(8 * b)))]));
                const x0 = (i % bitmap_row_words * 4 + b) * bitmap_block;
                for (0..bitmap_block) |y| @memset(self.pixels[(y0 + y) * width + x0 ..][0..bitmap_block], p);
            }
            changed = true;
        }
        return changed;
    }

    /// Draw one cell. The cursor swaps the colors of its lines.
    fn drawCell(self: *Frame, i: usize, w: u32, look: Look) void {
        const bg = pixel(background(w));
        const fg = pixel(foreground(w, self.invert));
        const glyph = &self.glyphs[@as(u8, @truncate(w))];
        const x0 = i % cols * font.width;
        const y0 = i / cols * font.height;
        for (glyph, 0..) |bits, y| {
            const swap = switch (look) {
                .none => false,
                .full => true,
                .small => y >= font.height - small_lines,
            };
            const on = if (swap) bg else fg;
            const off = if (swap) fg else bg;
            const line = self.pixels[(y0 + y) * width + x0 ..][0..font.width];
            for (line, 0..) |*p, x| {
                p.* = if (bits & (@as(u16, 0x8000) >> @intCast(x)) != 0) on else off;
            }
        }
    }
};

const testing = std.testing;

const red: u32 = 0xFFFF_0000;
const white: u32 = 0xFFFF_FFFF;
const black: u32 = 0xFF00_0000;

fn at(f: *const Frame, x: usize, y: usize) u32 {
    return f.pixels[y * width + x];
}

test "screen colors" {
    // No inversion: 0 is no intensity, 0xF is full.
    try testing.expectEqual(Rgb{ 0, 0, 0 }, background(0x000FFF41));
    try testing.expectEqual(Rgb{ 0xFF, 0xFF, 0xFF }, foreground(0x000FFF41, false));
    try testing.expectEqual(Rgb{ 0x11, 0x22, 0xEE }, background(0x12E00000));
    try testing.expectEqual(Rgb{ 0x00, 0x77, 0xAA }, foreground(0x00007A41, false));
    // Inverted, the foreground is 0xF - n, and the rest of the word is not
    // touched.
    try testing.expectEqual(Rgb{ 0xFF, 0x88, 0x55 }, foreground(0x00007A41, true));
    try testing.expectEqual(Rgb{ 0, 0, 0 }, foreground(0x000FFF41, true));
    try testing.expectEqual(0xFF11_22EE, pixel(background(0x12E00000)));
}

fn initAndFree(gpa: std.mem.Allocator) !void {
    var f = try Frame.init(gpa, false);
    f.deinit(gpa);
}

test "init leaves nothing behind when an allocation fails" {
    // Each of its allocations fails in turn, and what the ones before it
    // took must be free again.
    try testing.checkAllAllocationFailures(testing.allocator, initAndFree, .{});
}

test "a character is drawn in its colors" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    // A white A on red at the top left, and a white B on black at row 1,
    // column 2, as in NiceMonMEGA65's SYSTEM.md.
    words[0] = 0xF00FFF41;
    words[cols + 2] = 0x000FFF42;
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true));
    // Line 6 of Spleen's A is 0x0FF0: pixels 4 to 11 are set.
    try testing.expectEqual(red, at(&f, 0, 0));
    try testing.expectEqual(red, at(&f, 3, 6));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expectEqual(white, at(&f, 11, 6));
    try testing.expectEqual(red, at(&f, 12, 6));
    // Line 6 of B is 0x3FF0: pixels 2 to 11, here from x = 32, y = 32.
    try testing.expectEqual(black, at(&f, 33, 38));
    try testing.expectEqual(white, at(&f, 34, 38));
    // The cell between them, word 0, is black on black.
    try testing.expectEqual(black, at(&f, 16, 6));
    // The last pixel of the frame.
    try testing.expectEqual(black, at(&f, width - 1, height - 1));
}

test "the foreground is inverted with invert" {
    var f = try Frame.init(testing.allocator, true);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    // In the 2004 layout, 0x41 alone is white on black.
    words[0] = 0x41;
    _ = f.draw(&words, &font.glyphs, .{}, true);
    try testing.expectEqual(black, at(&f, 3, 6));
    try testing.expectEqual(white, at(&f, 4, 6));
}

test "the cursor swaps the colors, all lines or the bottom 4" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    // Spaces, white on black: with the cursor, a white cell.
    var words: [cells]u32 = @splat(0x000FFF20);
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show, .col = 1, .row = 2 }, true);
    try testing.expectEqual(black, at(&f, 15, 64));
    try testing.expectEqual(white, at(&f, 16, 64));
    try testing.expectEqual(white, at(&f, 31, 95));
    try testing.expectEqual(black, at(&f, 32, 95));
    // Small: lines 28 to 31 of the cell, y = 92 to 95.
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_small, .col = 1, .row = 2 }, true);
    try testing.expectEqual(black, at(&f, 16, 64));
    try testing.expectEqual(black, at(&f, 16, 91));
    try testing.expectEqual(white, at(&f, 16, 92));
    try testing.expectEqual(white, at(&f, 31, 95));
}

test "the cursor is not shown when off, in a blink, or out of range" {
    const c: Cursor = .{ .state = cursor_show, .col = 79, .row = 31 };
    try testing.expect(c.at(false) != null);
    try testing.expectEqual(cells - 1, c.at(false).?.cell);
    try testing.expect((Cursor{ .state = 0xFFFF_FFBF, .col = 0, .row = 0 }).at(true) == null);
    try testing.expect((Cursor{ .state = cursor_show | cursor_blink }).at(false) == null);
    try testing.expect((Cursor{ .state = cursor_show | cursor_blink }).at(true) != null);
    try testing.expect((Cursor{ .state = cursor_show, .col = 80, .row = 0 }).at(true) == null);
    try testing.expect((Cursor{ .state = cursor_show, .col = 0, .row = 32 }).at(true) == null);
}

test "a draw redraws only the cells that changed" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true));
    try testing.expect(!f.draw(&words, &font.glyphs, .{}, true));
    // Mark a pixel of cell 0, then change cell 1: cell 0 is not redrawn.
    f.pixels[0] = 0x1234_5678;
    words[1] = 0xF00FFF41;
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true));
    try testing.expectEqual(0x1234_5678, f.pixels[0]);
    try testing.expectEqual(white, at(&f, 20, 6));
    // A cursor that moves onto a cell redraws it.
    try testing.expect(f.draw(&words, &font.glyphs, .{ .state = cursor_show }, true));
    try testing.expectEqual(black, f.pixels[0]);
    // The blink turns it off again.
    try testing.expect(f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_blink }, false));
    try testing.expect(!f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_blink }, false));
}

test "a cell is drawn from the font it is given, and redrawn when its glyph changes" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    // White on black: an A in cell 0, a B in cell 1.
    words[0] = 0x000FFF41;
    words[1] = 0x000FFF42;
    var g = font.glyphs;
    g[0x41][0] = 0x8001;
    try testing.expect(f.draw(&words, &g, .{}, true));
    try testing.expectEqual(white, at(&f, 0, 0));
    try testing.expectEqual(black, at(&f, 1, 0));
    try testing.expectEqual(white, at(&f, 15, 0));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expect(!f.draw(&words, &g, .{}, true));
    // A changed glyph redraws the cells that show it, and only those.
    f.pixels[16] = 0x1234_5678;
    g[0x41][0] = 0;
    try testing.expect(f.draw(&words, &g, .{}, true));
    try testing.expectEqual(black, at(&f, 0, 0));
    try testing.expectEqual(0x1234_5678, f.pixels[16]);
    // A glyph that no cell shows draws nothing.
    g[0x43][0] = 0xFFFF;
    try testing.expect(!f.draw(&words, &g, .{}, true));
    // A C in cell 2, drawn from the changed glyph, then from Spleen's.
    words[2] = 0x000FFF43;
    try testing.expect(f.draw(&words, &g, .{}, true));
    try testing.expectEqual(white, at(&f, 32, 0));
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true));
    try testing.expectEqual(black, at(&f, 32, 0));
}

test "the font base selects the font RAM or the ROM (DEVICES §1.8)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    var buf: Glyphs = undefined;
    // Row 0 of A in the font RAM; the base is 0 at the start.
    try cpu.write(cpu_.font_ram + 32 * 0x41, 0xFFFF_8001);
    try cpu.write(cpu_.font_ram + cpu_.font_words - 1, 0x00FF);
    try testing.expectEqual(&font.glyphs, fontOf(&cpu, &buf));
    try cpu.write(cpu_.font_base, cpu_.font_ram);
    const g = fontOf(&cpu, &buf);
    try testing.expectEqual(&buf, g);
    try testing.expectEqual(0x8001, g[0x41][0]);
    try testing.expectEqual(0, g[0x41][6]);
    try testing.expectEqual(0x00FF, g[0xFF][31]);
    // Every other value, the ROM's address included, shows the ROM.
    for ([_]u32{ cpu_.font_rom, cpu_.font_ram + 1, 1, 0xFFFF_FFFF }) |v| {
        try cpu.write(cpu_.font_base, v);
        try testing.expectEqual(&font.glyphs, fontOf(&cpu, &buf));
    }
}

test "the chunky mode draws each word as a block of 8x8 in its background (DEVICES §1.10)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var px: [pixels]u32 = @splat(0);
    // Red at (0, 0), and white at (159, 127), the last pixel; bits 19..0 do
    // not count, so the last is white whatever its character.
    px[0] = 0xF000_0000;
    px[pixels - 1] = 0xFFF_FFF41;
    try testing.expect(f.drawPixels(&px));
    try testing.expectEqual(red, at(&f, 0, 0));
    try testing.expectEqual(red, at(&f, 7, 7));
    try testing.expectEqual(black, at(&f, 8, 0));
    try testing.expectEqual(black, at(&f, 0, 8));
    try testing.expectEqual(black, at(&f, width - 9, height - 1));
    try testing.expectEqual(white, at(&f, width - 8, height - 8));
    try testing.expectEqual(white, at(&f, width - 1, height - 1));
    // Only a change of the color draws: pixel (1, 0) at x = 8.
    try testing.expect(!f.drawPixels(&px));
    px[0] = 0xF00F_FF41;
    try testing.expect(!f.drawPixels(&px));
    f.pixels[0] = 0x1234_5678;
    px[1] = 0x0F00_0000;
    try testing.expect(f.drawPixels(&px));
    try testing.expectEqual(0x1234_5678, f.pixels[0]);
    try testing.expectEqual(0xFF00_FF00, at(&f, 8, 7));
}

test "a change of the mode draws the whole frame again" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0x000F_FF41);
    var px: [pixels]u32 = @splat(0);
    _ = f.draw(&words, &font.glyphs, .{}, true);
    try testing.expectEqual(white, at(&f, 4, 6));
    // The pixels are black, as their first draw shows.
    try testing.expect(f.drawPixels(&px));
    try testing.expectEqual(black, at(&f, 4, 6));
    // Back to the same text: every cell is drawn again.
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expectEqual(white, at(&f, width - 12, height - 26));
    // And to the same pixels again.
    try testing.expect(f.drawPixels(&px));
    try testing.expectEqual(black, at(&f, 4, 6));
    try testing.expectEqual(black, at(&f, width - 12, height - 26));
    // To the bitmap, whose words are 0, the black of its palette: all of
    // it is drawn, and back to the chunky mode and the text again.
    const pal: [256]u32 = @splat(0);
    px = @splat(0x000F_FF41);
    try testing.expect(f.drawBitmap(&px, &pal));
    try testing.expectEqual(black, at(&f, 4, 6));
    try testing.expect(!f.drawBitmap(&px, &pal));
    px = @splat(0xFFF0_0000);
    try testing.expect(f.drawPixels(&px));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true));
    try testing.expect(f.drawBitmap(&px, &pal));
}

test "the bitmap mode draws each byte as a block of 4x4 in its palette color (DEVICES §1.12)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [pixels]u32 = @splat(0);
    var pal: [256]u32 = @splat(0);
    pal[1] = 0x00FF_0000;
    pal[2] = 0x00FF_FFFF;
    // Bits 31..24 of an entry are ignored.
    pal[0xAB] = 0xFF00_FF00;
    // Pixel 0 of row 0 is bits 7..0 of word 0, red, and pixel 2 bits
    // 23..16, white. Pixel 3 of row 1 is bits 31..24 of word 80, green.
    // The last pixel, (319, 255), is bits 31..24 of the last word, white.
    words[0] = 0x0002_0001;
    words[bitmap_row_words] = 0xAB00_0000;
    words[pixels - 1] = 0x0200_0000;
    try testing.expect(f.drawBitmap(&words, &pal));
    try testing.expectEqual(red, at(&f, 0, 0));
    try testing.expectEqual(red, at(&f, 3, 3));
    try testing.expectEqual(black, at(&f, 4, 0));
    try testing.expectEqual(black, at(&f, 7, 3));
    try testing.expectEqual(white, at(&f, 8, 0));
    try testing.expectEqual(white, at(&f, 11, 3));
    try testing.expectEqual(black, at(&f, 12, 0));
    try testing.expectEqual(black, at(&f, 0, 4));
    try testing.expectEqual(0xFF00_FF00, at(&f, 12, 4));
    try testing.expectEqual(0xFF00_FF00, at(&f, 15, 7));
    try testing.expectEqual(black, at(&f, 16, 4));
    try testing.expectEqual(black, at(&f, width - 5, height - 1));
    try testing.expectEqual(white, at(&f, width - 4, height - 4));
    try testing.expectEqual(white, at(&f, width - 1, height - 1));
    // Only a changed word draws: word 1, pixels 4 to 7 at x = 16 to 31.
    try testing.expect(!f.drawBitmap(&words, &pal));
    f.pixels[0] = 0x1234_5678;
    words[1] = 0x0100_0000;
    try testing.expect(f.drawBitmap(&words, &pal));
    try testing.expectEqual(0x1234_5678, f.pixels[0]);
    try testing.expectEqual(black, at(&f, 27, 0));
    try testing.expectEqual(red, at(&f, 28, 3));
    // A change of the palette draws every pixel in its new color.
    pal[1] = 0x0000_00FF;
    try testing.expect(f.drawBitmap(&words, &pal));
    try testing.expectEqual(0xFF00_00FF, f.pixels[0]);
    try testing.expectEqual(0xFF00_00FF, at(&f, 31, 3));
}

test "bitmapColor reads the pixel's byte and its palette entry" {
    var pal: [256]u32 = @splat(0);
    pal[0x12] = 0x0010_2030;
    const row = [_]u32{ 0x1200_0000, 0x0000_0012 };
    try testing.expectEqual(Rgb{ 0x10, 0x20, 0x30 }, bitmapColor(&row, 3, &pal));
    try testing.expectEqual(Rgb{ 0x10, 0x20, 0x30 }, bitmapColor(&row, 4, &pal));
    try testing.expectEqual(Rgb{ 0, 0, 0 }, bitmapColor(&row, 2, &pal));
}

fn shownAt(f: *const Frame, x: usize, y: usize) u32 {
    return f.shownPixels()[y * width + x];
}

const blue: u32 = 0xFF00_00FF;
const green: u32 = 0xFF00_FF00;

test "the sprites are drawn over the frame, the lower number in front (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    try testing.expect(f.drawPixels(&px));
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    // Sprite 0 at (10, 5) of the grid, with bitmap 3: in row 0, pixel 0
    // has color 1, red, and pixel 1 color 2, white, and the rest are 0,
    // transparent. In row 31, pixel 31 has color 1. Bits 31..24 of a
    // palette word are ignored.
    sp.regs[0] = 5 << 16 | 10;
    sp.regs[1] = cpu_.sprite_show | 3;
    sp.palettes[1] = 0xAAFF_0000;
    sp.palettes[2] = 0x00FF_FFFF;
    sp.bitmaps[128 * 3] = 0x1200_0000;
    sp.bitmaps[128 * 3 + 4 * 31 + 3] = 0x0000_0001;
    // Sprite 1 at (11, 5), one to the right, with the same bitmap, color 1
    // green and color 2 blue. Its pixel 0 lies under sprite 0's pixel 1,
    // and its pixel 1 where sprite 0 is transparent.
    sp.regs[2] = 5 << 16 | 11;
    sp.regs[3] = cpu_.sprite_show | 3;
    sp.palettes[16 + 1] = 0x0000_FF00;
    sp.palettes[16 + 2] = 0x0000_00FF;
    // Sprite 4, not shown, at (100, 100), with bitmap 4, all color 1.
    sp.regs[8] = 100 << 16 | 100;
    sp.regs[9] = 4;
    sp.palettes[16 * 4 + 1] = 0x00FF_FFFF;
    for (sp.bitmaps[128 * 4 ..][0..128]) |*w| w.* = 0x1111_1111;
    try testing.expect(f.drawSprites(true, sp, height));
    // Each pixel of a sprite is 2x2 of the frame: sprite 0's pixel 0 at
    // x = 20..21, y = 10..11.
    try testing.expectEqual(black, shownAt(&f, 19, 10));
    try testing.expectEqual(red, shownAt(&f, 20, 10));
    try testing.expectEqual(red, shownAt(&f, 21, 11));
    try testing.expectEqual(black, shownAt(&f, 20, 12));
    // Sprite 0's pixel 1 is in front of sprite 1's pixel 0.
    try testing.expectEqual(white, shownAt(&f, 22, 10));
    try testing.expectEqual(white, shownAt(&f, 23, 11));
    // Sprite 1's pixel 1 shows where sprite 0 is transparent.
    try testing.expectEqual(blue, shownAt(&f, 24, 10));
    try testing.expectEqual(blue, shownAt(&f, 25, 11));
    try testing.expectEqual(black, shownAt(&f, 26, 10));
    // Sprite 0's pixel (31, 31), at x = 2 * 41, y = 2 * 36, and sprite
    // 1's beside it.
    try testing.expectEqual(red, shownAt(&f, 82, 72));
    try testing.expectEqual(green, shownAt(&f, 84, 73));
    // Sprite 4 is not shown, and the frame under the sprites is unchanged.
    try testing.expectEqual(black, shownAt(&f, 200, 200));
    try testing.expectEqual(black, at(&f, 20, 10));
    // Nothing changed: nothing is drawn.
    try testing.expect(!f.drawSprites(false, sp, height));
    // A move draws again: sprite 1 to the left of sprite 0, where its
    // pixel 1 lies under sprite 0's pixel 0.
    sp.regs[2] = 5 << 16 | 9;
    try testing.expect(f.drawSprites(false, sp, height));
    try testing.expectEqual(red, shownAt(&f, 20, 10));
    try testing.expectEqual(green, shownAt(&f, 18, 10));
    try testing.expectEqual(black, shownAt(&f, 24, 10));
    // A change of the frame under them draws again, with the sprites.
    const px2: [pixels]u32 = @splat(0xF000_0000);
    try testing.expect(f.drawPixels(&px2));
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(red, shownAt(&f, 26, 10));
    try testing.expectEqual(red, shownAt(&f, 20, 10));
    // Without the sprites, the frame shows alone, drawn once.
    try testing.expect(f.drawSprites(false, null, height));
    try testing.expectEqual(f.pixels.ptr, f.shownPixels().ptr);
    try testing.expect(!f.drawSprites(false, null, height));
    // And so it does when none is shown.
    try testing.expect(f.drawSprites(false, sp, height));
    sp.regs[1] = 3;
    sp.regs[3] = 3;
    try testing.expect(f.drawSprites(false, sp, height));
    try testing.expectEqual(f.pixels.ptr, f.shownPixels().ptr);
}

test "a sprite at the edges of the grid is cut there (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    _ = f.drawPixels(&px);
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    for (sp.bitmaps[0..128]) |*w| w.* = 0x1111_1111;
    // Sprite 5 at (-1, -1): its pixels 1..31 of rows 1..31 show, at
    // 0..61 of the frame in x and in y.
    sp.regs[10] = 0xFFFF_FFFF;
    sp.regs[11] = cpu_.sprite_show;
    sp.palettes[16 * 5 + 1] = 0x00FF_FFFF;
    // Sprite 127 at (630, 500): its first 10 columns and 12 rows show, to
    // the last pixel of the frame.
    sp.regs[254] = 500 << 16 | 630;
    sp.regs[255] = cpu_.sprite_show;
    sp.palettes[16 * 127 + 1] = 0x00FF_0000;
    // Sprite 6 far off the right edge, at (32767, 0), and sprite 7 off the
    // top, at (0, -32), show nothing: in green, they would show at (62, 0).
    sp.palettes[16 * 6 + 1] = 0x0000_FF00;
    sp.palettes[16 * 7 + 1] = 0x0000_FF00;
    sp.regs[12] = 0x7FFF;
    sp.regs[13] = cpu_.sprite_show;
    sp.regs[14] = 0xFFE0_0000;
    sp.regs[15] = cpu_.sprite_show;
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(white, shownAt(&f, 0, 0));
    try testing.expectEqual(white, shownAt(&f, 61, 61));
    try testing.expectEqual(black, shownAt(&f, 62, 0));
    try testing.expectEqual(black, shownAt(&f, 0, 62));
    try testing.expectEqual(black, shownAt(&f, 1259, 1023));
    try testing.expectEqual(red, shownAt(&f, 1260, 1000));
    try testing.expectEqual(black, shownAt(&f, 1260, 999));
    try testing.expectEqual(red, shownAt(&f, width - 1, height - 1));
    // With -2004 the grid has 400 rows, and sprite 127 is below them.
    try testing.expect(f.drawSprites(true, sp, size_2004.height()));
    try testing.expectEqual(black, shownAt(&f, width - 1, height - 1));
    try testing.expectEqual(white, shownAt(&f, 0, 0));
}
