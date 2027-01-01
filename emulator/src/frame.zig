//! The frame of the window (doc/DEVICES.md §1): the character screen drawn
//! with the font that the font base selects, in the colors of its words,
//! with the cursor, the 160×128 pixels of the chunky mode (§1.10), the
//! 320×256 of the bitmap mode (§1.12), or the 640×512 of the
//! high-resolution mode (§1.13), and the sprites over it (§13). It needs
//! no SDL, so its tests run in every build.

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

/// The high-resolution mode (doc/DEVICES.md §1.13): 640×512 pixels of 4
/// bits, 8 to a word, row by row, the leftmost in bits 3..0, each a block
/// of 2×2 pixels of the frame. A row has as many words as the bitmap
/// mode's.
pub const hires_cols = 640;
pub const hires_rows = 512;
pub const hires_row_words = hires_cols / 8;
pub const hires_words = hires_row_words * hires_rows;
pub const hires_block = width / hires_cols;
comptime {
    std.debug.assert(block * pixel_cols == width and block * pixel_rows == height);
    std.debug.assert(block * size_2004.pixel_rows == size_2004.height());
    std.debug.assert(bitmap_block * bitmap_cols == width and bitmap_block * bitmap_rows == height);
    std.debug.assert(bitmap_block * size_2004.bitmap_rows == size_2004.height());
    std.debug.assert(bitmap_row_words * bitmap_rows == pixels);
    std.debug.assert(bitmap_row_words == hires_row_words);
    std.debug.assert(hires_block * hires_cols == width and hires_block * hires_rows == height);
    std.debug.assert(hires_rows == cpu_.row_palettes_words);
    std.debug.assert(hires_block * size_2004.hires_rows == size_2004.height());
}

/// The rows of the screen that a run shows, of text and of pixels: all of
/// them, or with `-2004` the 25 rows of text of the 2004 emulator, whose
/// screen at 0x400 cannot grow into the code after it (doc/DEVICES.md
/// §1.1), and the 100 rows of the chunky mode, the 200 of the bitmap mode,
/// and the 400 of the high-resolution mode that cover them. The frame and
/// the words of the rows after these are not shown.
pub const Size = struct {
    rows: usize,
    pixel_rows: usize,
    bitmap_rows: usize,
    hires_rows: usize,

    /// The lines of the frame that it shows.
    pub fn height(self: Size) usize {
        return self.rows * font.height;
    }
};
pub const size_full: Size = .{ .rows = rows, .pixel_rows = pixel_rows, .bitmap_rows = bitmap_rows, .hires_rows = hires_rows };
pub const size_2004: Size = .{ .rows = 25, .pixel_rows = 100, .bitmap_rows = 200, .hires_rows = 400 };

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
    /// The palette of the bitmap mode, the colors of the sprites of 8 bits
    /// a pixel in every mode. It is here so that a write to it alone draws
    /// them again.
    colors: [cpu_.palette_words]u32,

    /// The sprites' words in the memory of `cpu`.
    pub fn of(cpu: *const Cpu, out: *Sprites) void {
        cpu.mem.peekWords(cpu_.sprites, &out.regs);
        cpu.mem.peekWords(cpu_.sprite_palettes, &out.palettes);
        cpu.mem.peekWords(cpu_.sprite_bitmaps, &out.bitmaps);
        cpu.mem.peekWords(cpu_.palette, &out.colors);
    }

    /// The color of the pixel in column `c` and row `r` of the image of
    /// sprite `n`, or null where it is transparent, its value 0. With 8
    /// bits a pixel, the image is the two bitmaps from the sprite's with
    /// bit 0 cleared, 8 words a row, the leftmost pixel of a word in bits
    /// 7..0.
    fn color(self: *const Sprites, n: usize, r: usize, c: usize) ?Rgb {
        const ctl = self.regs[2 * n + 1];
        const b = ctl & cpu_.sprite_bitmap_mask;
        if (ctl & cpu_.sprite_8bit != 0) {
            const v: u8 = @truncate(self.bitmaps[128 * (b & ~@as(u32, 1)) + 8 * r + c / 4] >> @intCast(8 * (c % 4)));
            return if (v == 0) null else paletteColor(self.colors[v]);
        }
        const v: u4 = @truncate(self.bitmaps[128 * b + 4 * r + c / 8] >> @intCast(28 - 4 * (c % 8)));
        return if (v == 0) null else paletteColor(self.palettes[16 * n + v]);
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

/// How a sprite shows the columns of its image, or its rows, by its
/// control word (doc/DEVICES.md §13.2).
const Axis = struct {
    /// The columns or rows of the grid that it covers: its width or
    /// height, or 32, or 64 when it is magnified.
    extent: u32,
    mirror: bool,

    fn columns(ctl: u32) Axis {
        return of(ctl >> cpu_.sprite_width_shift, ctl & cpu_.sprite_magnify_x != 0, ctl & cpu_.sprite_mirror_x != 0);
    }

    fn rows(ctl: u32) Axis {
        return of(ctl >> cpu_.sprite_height_shift, ctl & cpu_.sprite_magnify_y != 0, ctl & cpu_.sprite_mirror_y != 0);
    }

    fn of(field: u32, magnify: bool, mirror: bool) Axis {
        const size = field & 0x7F;
        return .{ .extent = if (size != 0) size else if (magnify) 2 * sprite_size else sprite_size, .mirror = mirror };
    }

    /// The column or row of the image that column or row `k` shows.
    fn at(self: Axis, k: u32) u32 {
        const j = if (self.mirror) self.extent - 1 - k else k;
        return j * sprite_size / self.extent;
    }
};

/// The most columns that the sprites with a width cover on a row of the
/// grid, and the first row that has them (doc/DEVICES.md §13.2).
pub const RowColumns = struct { columns: u32 = 0, row: u32 = 0 };

/// The `RowColumns` of the sprites that `cpu` shows now, on a grid of
/// `grid_rows` rows. A sprite counts with its whole width, also where part
/// of it is off the grid.
pub fn mostColumns(cpu: *const Cpu, grid_rows: u32) RowColumns {
    if (!cpu_.spritesShown(cpu.peek(cpu_.screen_mode))) return .{};
    var regs: [cpu_.sprite_regs_words]u32 = undefined;
    cpu.mem.peekWords(cpu_.sprites, &regs);
    var sums: [hires_rows]u32 = @splat(0);
    for (0..cpu_.sprite_count) |n| {
        const ctl = regs[2 * n + 1];
        const w = ctl >> cpu_.sprite_width_shift & 0x7F;
        if (ctl & cpu_.sprite_show == 0 or w == 0) continue;
        const y0: i32 = @as(i16, @bitCast(@as(u16, @truncate(regs[2 * n] >> 16))));
        const end = y0 + @as(i32, @intCast(Axis.rows(ctl).extent));
        var y = @max(y0, 0);
        while (y < @min(end, @as(i32, @intCast(grid_rows)))) : (y += 1) sums[@intCast(y)] += w;
    }
    var most: RowColumns = .{};
    for (sums[0..grid_rows], 0..) |sum, y| {
        if (sum > most.columns) most = .{ .columns = sum, .row = @intCast(y) };
    }
    return most;
}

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

/// The attributes of a screen word while bit 9 of the mode word turns
/// them on, in the text (doc/DEVICES.md §1.1): bit 8, the lowest bit of
/// the foreground's blue, underlines the character, and bit 20, the
/// lowest bit of the background's blue, makes it blink.
pub const attr_underline: u32 = 1 << 8;
pub const attr_blink: u32 = 1 << 20;

/// The rows of a cell that the underline covers, those of Spleen's `_`.
const underline_first = 28;
const underline_last = 29;

/// A screen word with the colors that it shows with the attributes on:
/// the blue of each color is its top 3 bits b, made 4 bits again as
/// `b<<1 | b>>2`, so that 0xE and 0xF both show as 0xF. `background` and
/// `foreground` then give its colors, the foreground inverted after this.
pub fn attrColors(w: u32) u32 {
    return w & ~@as(u32, 0x00F0_0F00) | blue3(w >> 20) << 20 | blue3(w >> 8) << 8;
}

fn blue3(n: u32) u32 {
    const b = n >> 1 & 7;
    return b << 1 | b >> 2;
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

/// The color of pixel `x` of a row of the high-resolution mode, whose
/// words are `row`, from the 16 colors of the palette `pal` that the row's
/// word `p` of `rowPalettes` selects.
pub fn hiresColor(row: []const u32, x: usize, pal: *const [256]u32, p: u4) Rgb {
    const v: u4 = @truncate(row[x / 8] >> @intCast(4 * (x % 8)));
    return paletteColor(pal[16 * @as(usize, p) + v]);
}

/// The palette of each row of the high-resolution mode (doc/DEVICES.md
/// §1.13).
pub const RowPalettes = [hires_rows]u4;

/// The palettes of the rows of `size` in the memory of `cpu`, while bit 10
/// of the mode word turns them on, and 0 for the others and without it.
/// With `--no-screen-mode` the words may hold any value, of which the low
/// 4 bits count.
pub fn rowPalettes(cpu: *const Cpu, size: Size) RowPalettes {
    var out: RowPalettes = @splat(0);
    if (!cpu_.rowPalettesShown(cpu.peek(cpu_.screen_mode))) return out;
    var words: [hires_rows]u32 = undefined;
    cpu.mem.peekWords(cpu_.row_palettes, words[0..size.hires_rows]);
    for (out[0..size.hires_rows], words[0..size.hires_rows]) |*p, w| p.* = @truncate(w);
    return out;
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

/// How a cell shows the attributes (doc/DEVICES.md §1.1): whether they are
/// on, and whether the cell is in the off half of its blink, where it
/// shows only its background.
const Style = packed struct(u2) { attrs: bool, hidden: bool };

/// What the frame shows: nothing yet, or a mode of the mode word.
const Shown = enum { none, text, chunky, bitmap, hires };

pub const Frame = struct {
    /// The pixels of the window, `width` per line, the top line first.
    pixels: []u32,
    /// Whether each of `pixels` is foreground, which hides a sprite with
    /// the bit behind (doc/DEVICES.md §13.2): a pixel of a glyph in the
    /// text, and a pixel whose color, byte, or 4 bits are not 0 in the
    /// chunky, the bitmap, and the high-resolution mode.
    fg: []bool,
    /// Invert the foreground, as `--invert-fg` does.
    invert: bool,
    /// The mode that the frame shows. A draw of another draws everything.
    mode: Shown,
    /// What each cell shows: its word, the look of the cursor in bits
    /// 33..32, and its style in bits 35..34. All ones before the first draw
    /// of the text, which no cell can show.
    shown: [cells]u64,
    /// The font of the last draw.
    glyphs: Glyphs,
    /// In the chunky mode, the color of each pixel, bits 31..20 of its
    /// word, shifted down, and all ones before its first draw. In the
    /// bitmap and the high-resolution mode, each word that it shows.
    shown_pixels: [hires_words]u32,
    /// The palette at the last draw of the bitmap or the high-resolution
    /// mode, and the palette of each row of the latter. A change of a color
    /// that a row may use, all 256 in the bitmap mode and the 16 of its
    /// palette in the other, draws the row.
    shown_palette: [256]u32,
    shown_rows: RowPalettes,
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
        const fg = try gpa.alloc(bool, width * height);
        errdefer gpa.free(fg);
        @memset(fg, false);
        const composed_px = try gpa.alloc(u32, width * height);
        errdefer gpa.free(composed_px);
        return .{
            .pixels = frame_px,
            .fg = fg,
            .invert = invert,
            .mode = .none,
            .shown = @splat(std.math.maxInt(u64)),
            .glyphs = font.glyphs,
            .shown_pixels = @splat(std.math.maxInt(u32)),
            .shown_palette = @splat(0),
            .shown_rows = @splat(0),
            .composed = composed_px,
            .sprites_on = false,
            .shown_sprites = try gpa.create(Sprites),
        };
    }

    pub fn deinit(self: *Frame, gpa: std.mem.Allocator) void {
        gpa.free(self.pixels);
        gpa.free(self.fg);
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
    /// (doc/DEVICES.md §1.10, §1.12, §1.13), with the font that the font base
    /// selects and the cursor in text, and the sprites over them when its
    /// bit 8 is set (§13). Only the rows of `size` are read; the frame after
    /// them stays black. Returns whether the pixels shown changed.
    /// With bit 9 of the mode word, in the text, the attributes of §1.1
    /// show, and `blink_on` blinks the cells with the bit blink as it does
    /// the cursor.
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
        const mode_word = cpu.peek(cpu_.screen_mode);
        const mode = cpu_.modeOf(mode_word);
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
        if (mode == cpu_.mode_hires) {
            var px: [hires_words]u32 = @splat(0);
            cpu.mem.peekWords(base, px[0 .. size.hires_rows * hires_row_words]);
            var pal: [cpu_.palette_words]u32 = undefined;
            cpu.mem.peekWords(cpu_.palette, &pal);
            const row_pals = rowPalettes(cpu, size);
            return self.drawHires(&px, &pal, &row_pals);
        }
        var glyphs: Glyphs = undefined;
        var words: [cells]u32 = @splat(0);
        for (words[0 .. size.rows * cols], 0..) |*w, i| w.* = cpu.peek(base +% @as(u32, @intCast(i)));
        const cursor: Cursor = .{
            .state = cpu.peek(cursor_base),
            .col = cpu.peek(cursor_base + 1),
            .row = cpu.peek(cursor_base + 2),
        };
        return self.draw(&words, fontOf(cpu, &glyphs), cursor, blink_on, cpu_.attrsShown(mode_word));
    }

    /// Draw the sprites `sp` over the frame, or none when null, and return
    /// whether the pixels shown changed. `changed` tells that the frame
    /// under them did. Only the first `lines` of the frame are drawn, half
    /// as many rows of the grid. Sprite 127 is drawn first, so that a
    /// lower number is in front, and a pixel of value 0 is
    /// transparent (doc/DEVICES.md §13). A sprite mirrored shows its
    /// bitmap's columns or rows the other way, one magnified covers 2
    /// columns or rows of the grid with each pixel, and one with a width or
    /// a height covers as many. Where a sprite with
    /// the bit behind covers a pixel of the foreground, the frame's pixel
    /// is drawn again, so that it hides the sprites behind too.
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
            const across = Axis.columns(ctl);
            const down = Axis.rows(ctl);
            const behind = ctl & cpu_.sprite_behind != 0;
            for (0..down.extent) |h| {
                const gy = y0 + @as(i32, @intCast(h));
                if (gy < 0 or gy >= grid_rows) continue;
                const r = down.at(@intCast(h));
                for (0..across.extent) |g| {
                    const gx = x0 + @as(i32, @intCast(g));
                    if (gx < 0 or gx >= sprite_cols) continue;
                    const c = across.at(@intCast(g));
                    const p = pixel(s.color(n, r, c) orelse continue);
                    const px: usize = @intCast(gx * sprite_block);
                    const py: usize = @intCast(gy * sprite_block);
                    for (0..sprite_block) |y| {
                        const at_ = (py + y) * width + px;
                        for (self.composed[at_..][0..sprite_block], self.pixels[at_..][0..sprite_block], self.fg[at_..][0..sprite_block]) |*o, under, f| {
                            o.* = if (behind and f) under else p;
                        }
                    }
                }
            }
        }
        return true;
    }

    /// Draw the cells whose word, cursor, or glyph in `glyphs` has changed
    /// since the last draw, or whose look did with `attrs` or the blink,
    /// and return whether any had. With `attrs`, the cells show the
    /// attributes of doc/DEVICES.md §1.1, and a blinking cell shows only
    /// its background while `blink_on` is false.
    pub fn draw(self: *Frame, words: *const [cells]u32, glyphs: *const Glyphs, cursor: Cursor, blink_on: bool, attrs: bool) bool {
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
            const style: Style = .{ .attrs = attrs, .hidden = attrs and w & attr_blink != 0 and !blink_on };
            const now = @as(u64, @backingInt(style)) << 34 | @as(u64, @backingInt(look)) << 32 | w;
            if (now == shown.* and !new_glyph[@as(u8, @truncate(w))]) continue;
            shown.* = now;
            self.drawCell(i, w, look, style);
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
        for (words, self.shown_pixels[0..pixels], 0..) |w, *shown, i| {
            const color = w >> 20;
            if (color == shown.*) continue;
            shown.* = color;
            const p = pixel(background(w));
            const x0 = i % pixel_cols * block;
            const y0 = i / pixel_cols * block;
            for (0..block) |y| {
                @memset(self.pixels[(y0 + y) * width + x0 ..][0..block], p);
                @memset(self.fg[(y0 + y) * width + x0 ..][0..block], color != 0);
            }
            changed = true;
        }
        return changed;
    }

    /// Draw the words of the bitmap mode that have changed since the last
    /// draw, all of them after a draw of another mode or a change of the
    /// palette `pal`, and return whether any had. Each byte of a word is a
    /// pixel, the leftmost in bits 7..0, in the color of its palette entry.
    pub fn drawBitmap(self: *Frame, words: *const [pixels]u32, pal: *const [256]u32) bool {
        return self.drawPacked(.bitmap, u8, words, pal, &@splat(0));
    }

    /// Draw the words of the high-resolution mode as `drawBitmap` does,
    /// with a pixel in each 4 bits, the leftmost in bits 3..0, in one of
    /// the 16 colors of the palette that `row_pals` gives its row. A change
    /// of a color draws the rows that have it, and no row for one that a
    /// program uses for its sprites alone.
    pub fn drawHires(self: *Frame, words: *const [hires_words]u32, pal: *const [256]u32, row_pals: *const RowPalettes) bool {
        return self.drawPacked(.hires, u4, words, pal, row_pals);
    }

    /// Draw the changed `words` of `mode`, whose pixels are each a `Value`,
    /// the number of a color of the row's part of `pal`, packed from bit 0
    /// up. `row_pals` gives the part of each row, 0 where a part is all of
    /// it.
    fn drawPacked(self: *Frame, mode: Shown, comptime Value: type, words: []const u32, pal: *const [256]u32, row_pals: *const RowPalettes) bool {
        const bits = @bitSizeOf(Value);
        const per_word = 32 / bits;
        const row_words = hires_row_words;
        const size = width / (row_words * per_word);
        const colors = 1 << bits;
        var changed = false;
        var all = false; // whether all of the row is drawn
        for (words, self.shown_pixels[0..words.len], 0..) |w, *shown, i| {
            const row = i / row_words;
            const row_pal = pal[colors * @as(usize, row_pals[row]) ..][0..colors];
            if (i % row_words == 0) {
                const was = self.shown_palette[colors * @as(usize, self.shown_rows[row]) ..][0..colors];
                all = self.mode != mode or !std.mem.eql(u32, row_pal, was);
            }
            if (!all and w == shown.*) continue;
            shown.* = w;
            const y0 = row * size;
            for (0..per_word) |k| {
                const v: Value = @truncate(w >> @intCast(bits * k));
                const p = pixel(paletteColor(row_pal[v]));
                const x0 = (i % row_words * per_word + k) * size;
                for (0..size) |y| {
                    @memset(self.pixels[(y0 + y) * width + x0 ..][0..size], p);
                    @memset(self.fg[(y0 + y) * width + x0 ..][0..size], v != 0);
                }
            }
            changed = true;
        }
        self.mode = mode;
        self.shown_palette = pal.*;
        self.shown_rows = row_pals.*;
        return changed;
    }

    /// Draw one cell. With the attributes, the underline adds to the
    /// glyph, and a cell in the off half of its blink has none. The cursor
    /// then swaps the colors of its lines, and the pixels of the glyph and
    /// the underline stay the foreground.
    fn drawCell(self: *Frame, i: usize, w: u32, look: Look, style: Style) void {
        const colors = if (style.attrs) attrColors(w) else w;
        const bg = pixel(background(colors));
        const fg = pixel(foreground(colors, self.invert));
        const glyph = &self.glyphs[@as(u8, @truncate(w))];
        const underline = style.attrs and w & attr_underline != 0;
        const x0 = i % cols * font.width;
        const y0 = i / cols * font.height;
        for (glyph, 0..) |row, y| {
            var bits = row;
            if (underline and y >= underline_first and y <= underline_last) bits = 0xFFFF;
            if (style.hidden) bits = 0;
            const swap = switch (look) {
                .none => false,
                .full => true,
                .small => y >= font.height - small_lines,
            };
            const on = if (swap) bg else fg;
            const off = if (swap) fg else bg;
            const line = self.pixels[(y0 + y) * width + x0 ..][0..font.width];
            const fg_line = self.fg[(y0 + y) * width + x0 ..][0..font.width];
            for (line, fg_line, 0..) |*p, *f, x| {
                f.* = bits & (@as(u16, 0x8000) >> @intCast(x)) != 0;
                p.* = if (f.*) on else off;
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
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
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
    _ = f.draw(&words, &font.glyphs, .{}, true, false);
    try testing.expectEqual(black, at(&f, 3, 6));
    try testing.expectEqual(white, at(&f, 4, 6));
}

test "the cursor swaps the colors, all lines or the bottom 4" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    // Spaces, white on black: with the cursor, a white cell.
    var words: [cells]u32 = @splat(0x000FFF20);
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show, .col = 1, .row = 2 }, true, false);
    try testing.expectEqual(black, at(&f, 15, 64));
    try testing.expectEqual(white, at(&f, 16, 64));
    try testing.expectEqual(white, at(&f, 31, 95));
    try testing.expectEqual(black, at(&f, 32, 95));
    // Small: lines 28 to 31 of the cell, y = 92 to 95.
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_small, .col = 1, .row = 2 }, true, false);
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
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
    try testing.expect(!f.draw(&words, &font.glyphs, .{}, true, false));
    // Mark a pixel of cell 0, then change cell 1: cell 0 is not redrawn.
    f.pixels[0] = 0x1234_5678;
    words[1] = 0xF00FFF41;
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
    try testing.expectEqual(0x1234_5678, f.pixels[0]);
    try testing.expectEqual(white, at(&f, 20, 6));
    // A cursor that moves onto a cell redraws it.
    try testing.expect(f.draw(&words, &font.glyphs, .{ .state = cursor_show }, true, false));
    try testing.expectEqual(black, f.pixels[0]);
    // The blink turns it off again.
    try testing.expect(f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_blink }, false, false));
    try testing.expect(!f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_blink }, false, false));
}

test "with the attributes, blue is 3 bits made 4 again (DEVICES §1.1)" {
    // b<<1 | b>>2 of the top 3 bits: 0xE and 0xF are 0xF, 2 and 3 are 2,
    // 9 is 9, 1 is 0, in both colors; the rest of the word stays.
    try testing.expectEqual(0xFFF0_0FFF, attrColors(0xFFE0_0EFF));
    try testing.expectEqual(0x1290_0234, attrColors(0x1290_0334));
    try testing.expectEqual(0x0000_0041, attrColors(0x0010_0141));
    for (0..16) |n| {
        const w: u32 = @intCast(n << 20 | n << 8);
        const b: u32 = @intCast(n >> 1);
        const want = (b << 1 | b >> 2) * 0x11;
        try testing.expectEqual(want, background(attrColors(w))[2]);
        try testing.expectEqual(want, foreground(attrColors(w), false)[2]);
    }
    // --invert-fg inverts after: 0xE is 0xF, and so 0 inverted.
    try testing.expectEqual(0, foreground(attrColors(0x0000_0E41), true)[2]);
    try testing.expectEqual(0x11, foreground(0x0000_0E41, true)[2]);
}

test "the underline is rows 28 and 29 of the foreground, with the attributes on" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    // A space, white on black, with bit 8; and one without, blue 0xE.
    words[0] = 0x000F_FF20;
    words[1] = 0x000F_FE20;
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
    try testing.expectEqual(black, at(&f, 0, 28));
    // Turning the attributes on redraws the cells whose words did not change.
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, true));
    for (0..16) |x| {
        try testing.expectEqual(black, at(&f, x, 27));
        try testing.expectEqual(white, at(&f, x, 28));
        try testing.expectEqual(white, at(&f, x, 29));
        try testing.expectEqual(black, at(&f, x, 30));
        try testing.expect(f.fg[28 * width + x] and f.fg[29 * width + x]);
        try testing.expect(!f.fg[30 * width + x]);
        try testing.expectEqual(black, at(&f, 16 + x, 28));
    }
    // It is drawn over the glyph: a white A on red, underlined.
    words[2] = 0xF00F_FF41;
    _ = f.draw(&words, &font.glyphs, .{}, true, true);
    try testing.expectEqual(white, at(&f, 36, 6));
    try testing.expectEqual(red, at(&f, 32, 6));
    try testing.expectEqual(white, at(&f, 32, 29));
    // And off again.
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
    try testing.expectEqual(black, at(&f, 0, 28));
}

test "a blinking cell shows only its background in the off half" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    // A white A on black with bit 20 (blue 1 shows as 0), underlined, and
    // a white A on black that does not blink.
    words[0] = 0x001F_FF41;
    words[1] = 0x000F_FE41;
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, true));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expectEqual(white, at(&f, 0, 28));
    // The off half: no glyph, no underline, and no foreground.
    f.pixels[16] = 0x1234_5678;
    try testing.expect(f.draw(&words, &font.glyphs, .{}, false, true));
    try testing.expectEqual(black, at(&f, 4, 6));
    try testing.expectEqual(black, at(&f, 0, 28));
    for (f.fg[0..16]) |b| try testing.expect(!b);
    try testing.expect(!f.fg[6 * width + 4]);
    // The cell that does not blink is not redrawn.
    try testing.expectEqual(0x1234_5678, f.pixels[16]);
    try testing.expect(!f.draw(&words, &font.glyphs, .{}, false, true));
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, true));
    try testing.expectEqual(white, at(&f, 4, 6));
    // Without the attributes, bit 20 is only blue.
    try testing.expect(f.draw(&words, &font.glyphs, .{}, false, false));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expectEqual(0xFF00_0011, at(&f, 0, 0));
}

test "the cursor swaps the colors after the blink (DEVICES §1.4)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    // An A, white on black, blinking, in the off half.
    var words: [cells]u32 = @splat(0x001F_FE41);
    // A steady cursor: a block of the foreground.
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show }, false, true);
    try testing.expectEqual(white, at(&f, 0, 0));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expectEqual(white, at(&f, 15, 31));
    try testing.expectEqual(black, at(&f, 16, 0));
    // A steady small cursor: the foreground in the bottom 4 lines.
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_small }, false, true);
    try testing.expectEqual(black, at(&f, 4, 6));
    try testing.expectEqual(black, at(&f, 0, 27));
    try testing.expectEqual(white, at(&f, 0, 28));
    // A blinking cursor is off too: only the background.
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_blink }, false, true);
    try testing.expectEqual(black, at(&f, 4, 6));
    try testing.expectEqual(black, at(&f, 0, 28));
    // In the on half, it swaps the glyph's colors.
    _ = f.draw(&words, &font.glyphs, .{ .state = cursor_show | cursor_blink }, true, true);
    try testing.expectEqual(white, at(&f, 0, 0));
    try testing.expectEqual(black, at(&f, 4, 6));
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
    try testing.expect(f.draw(&words, &g, .{}, true, false));
    try testing.expectEqual(white, at(&f, 0, 0));
    try testing.expectEqual(black, at(&f, 1, 0));
    try testing.expectEqual(white, at(&f, 15, 0));
    try testing.expectEqual(white, at(&f, 4, 6));
    try testing.expect(!f.draw(&words, &g, .{}, true, false));
    // A changed glyph redraws the cells that show it, and only those.
    f.pixels[16] = 0x1234_5678;
    g[0x41][0] = 0;
    try testing.expect(f.draw(&words, &g, .{}, true, false));
    try testing.expectEqual(black, at(&f, 0, 0));
    try testing.expectEqual(0x1234_5678, f.pixels[16]);
    // A glyph that no cell shows draws nothing.
    g[0x43][0] = 0xFFFF;
    try testing.expect(!f.draw(&words, &g, .{}, true, false));
    // A C in cell 2, drawn from the changed glyph, then from Spleen's.
    words[2] = 0x000FFF43;
    try testing.expect(f.draw(&words, &g, .{}, true, false));
    try testing.expectEqual(white, at(&f, 32, 0));
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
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
    _ = f.draw(&words, &font.glyphs, .{}, true, false);
    try testing.expectEqual(white, at(&f, 4, 6));
    // The pixels are black, as their first draw shows.
    try testing.expect(f.drawPixels(&px));
    try testing.expectEqual(black, at(&f, 4, 6));
    // Back to the same text: every cell is drawn again.
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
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
    try testing.expect(f.draw(&words, &font.glyphs, .{}, true, false));
    try testing.expect(f.drawBitmap(&px, &pal));
    // From the bitmap to the high-resolution mode, with the same words and
    // palette, and back.
    const hpx: [hires_words]u32 = @splat(0xFFF0_0000);
    try testing.expect(f.drawHires(&hpx, &pal, &@splat(0)));
    try testing.expect(!f.drawHires(&hpx, &pal, &@splat(0)));
    try testing.expect(f.drawBitmap(&px, &pal));
    try testing.expect(!f.drawBitmap(&px, &pal));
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

test "the high-resolution mode draws each 4 bits as a block of 2x2 in its palette color (DEVICES §1.13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [hires_words]u32 = @splat(0);
    const rp: RowPalettes = @splat(0);
    var pal: [256]u32 = @splat(0);
    pal[1] = 0x00FF_0000;
    pal[2] = 0x00FF_FFFF;
    // Bits 31..24 of an entry are ignored.
    pal[0xB] = 0xFF00_FF00;
    // Pixel 0 of row 0 is bits 3..0 of word 0, red, and pixel 2 bits
    // 11..8, white. Pixel 7 of row 1 is bits 31..28 of word 80, green. The
    // last pixel, (639, 511), is bits 31..28 of the last word, white.
    words[0] = 0x0000_0201;
    words[hires_row_words] = 0xB000_0000;
    words[hires_words - 1] = 0x2000_0000;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(red, at(&f, 0, 0));
    try testing.expectEqual(red, at(&f, 1, 1));
    try testing.expectEqual(black, at(&f, 2, 0));
    try testing.expectEqual(black, at(&f, 3, 1));
    try testing.expectEqual(white, at(&f, 4, 0));
    try testing.expectEqual(white, at(&f, 5, 1));
    try testing.expectEqual(black, at(&f, 6, 0));
    try testing.expectEqual(black, at(&f, 0, 2));
    try testing.expectEqual(black, at(&f, 13, 2));
    try testing.expectEqual(0xFF00_FF00, at(&f, 14, 2));
    try testing.expectEqual(0xFF00_FF00, at(&f, 15, 3));
    try testing.expectEqual(black, at(&f, 16, 2));
    try testing.expectEqual(black, at(&f, 14, 4));
    try testing.expectEqual(black, at(&f, width - 3, height - 1));
    try testing.expectEqual(black, at(&f, width - 1, height - 3));
    try testing.expectEqual(white, at(&f, width - 2, height - 2));
    try testing.expectEqual(white, at(&f, width - 1, height - 1));
    // Only a changed word draws: word 1, pixels 8 to 15 at x = 16 to 31.
    try testing.expect(!f.drawHires(&words, &pal, &rp));
    f.pixels[0] = 0x1234_5678;
    words[1] = 0x1000_0000;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(0x1234_5678, f.pixels[0]);
    try testing.expectEqual(black, at(&f, 29, 0));
    try testing.expectEqual(red, at(&f, 30, 1));
    // A change of the palette from color 16 on draws nothing, and one of
    // the first 16 colors every pixel.
    pal[16] = 0x0000_00FF;
    pal[255] = 0x0000_00FF;
    try testing.expect(!f.drawHires(&words, &pal, &rp));
    pal[1] = 0x0000_00FF;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(0xFF00_00FF, f.pixels[0]);
    try testing.expectEqual(0xFF00_00FF, at(&f, 31, 1));
    pal[15] = 0x0000_00FF;
    try testing.expect(f.drawHires(&words, &pal, &rp));
}

test "each row of the high-resolution mode has the 16 colors of its palette (DEVICES §1.13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [hires_words]u32 = @splat(0x1111_1111);
    // Value 1 is red in palette 0, white in palette 2, and blue in 15.
    var pal: [256]u32 = @splat(0);
    pal[0x01] = 0x00FF_0000;
    pal[0x21] = 0x00FF_FFFF;
    pal[0xF1] = 0x0000_00FF;
    var rp: RowPalettes = @splat(0);
    rp[1] = 2;
    rp[511] = 15;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(red, at(&f, 0, 1));
    try testing.expectEqual(white, at(&f, 0, 2));
    try testing.expectEqual(white, at(&f, width - 1, 3));
    try testing.expectEqual(red, at(&f, 0, 4));
    try testing.expectEqual(red, at(&f, 0, 1021));
    try testing.expectEqual(blue, at(&f, width - 1, 1022));
    try testing.expect(!f.drawHires(&words, &pal, &rp));
    // A row that gets another palette is drawn, and no other.
    f.pixels[0] = 0x1234_5678;
    f.pixels[2 * width] = 0x1234_5678;
    rp[1] = 15;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(0x1234_5678, at(&f, 0, 0));
    try testing.expectEqual(blue, at(&f, 0, 2));
    // A change of a color draws the rows of its palette alone, and one of
    // a palette that no row has draws nothing.
    pal[0xF1] = 0x00FF_FFFF;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(0x1234_5678, at(&f, 0, 0));
    try testing.expectEqual(white, at(&f, 0, 2));
    try testing.expectEqual(white, at(&f, 0, 1023));
    pal[0x21] = 0;
    try testing.expect(!f.drawHires(&words, &pal, &rp));
    // Another palette with the same 16 colors changes nothing.
    @memcpy(pal[0x30..0x40], pal[0xF0..0x100]);
    rp[1] = 3;
    try testing.expect(!f.drawHires(&words, &pal, &rp));
    pal[0x31] = 0x00FF_0000;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(red, at(&f, 0, 2));
    // The foreground is the values that are not 0, whatever their color.
    words[80] = 0x0000_0010;
    pal[0x30] = 0x00FF_FFFF;
    try testing.expect(f.drawHires(&words, &pal, &rp));
    try testing.expectEqual(white, at(&f, 0, 2));
    try testing.expect(!f.fg[2 * width]);
    try testing.expect(f.fg[2 * width + 2]);
}

test "bit 10 of the mode word turns on the palettes of the rows of the size (DEVICES §1.13)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    for (0..hires_rows) |y| try cpu.write(cpu_.row_palettes + @as(u32, @intCast(y)), @intCast(y % 16));
    const none: RowPalettes = @splat(0);
    for ([_]u32{ 0x003, 0x103, 0x203, 0x400, 0x401, 0x402 }) |mode| {
        try cpu.write(cpu_.screen_mode, mode);
        try testing.expectEqual(none, rowPalettes(&cpu, size_full));
    }
    for ([_]u32{ 0x403, 0x503, 0x603, 0x703 }) |mode| {
        try cpu.write(cpu_.screen_mode, mode);
        const full = rowPalettes(&cpu, size_full);
        for (full, 0..) |p, y| try testing.expectEqual(y % 16, p);
        // With -2004, the first 400 words.
        const small = rowPalettes(&cpu, size_2004);
        for (small, 0..) |p, y| try testing.expectEqual(if (y < 400) y % 16 else 0, p);
    }
}

test "hiresColor reads the pixel's 4 bits and their palette entry" {
    var pal: [256]u32 = @splat(0);
    pal[0xC] = 0x0010_2030;
    const row = [_]u32{ 0xC000_0000, 0x0000_000C };
    try testing.expectEqual(Rgb{ 0x10, 0x20, 0x30 }, hiresColor(&row, 7, &pal, 0));
    try testing.expectEqual(Rgb{ 0x10, 0x20, 0x30 }, hiresColor(&row, 8, &pal, 0));
    try testing.expectEqual(Rgb{ 0, 0, 0 }, hiresColor(&row, 6, &pal, 0));
    // Palette 3 is the colors 0x30 to 0x3F.
    pal[0x3C] = 0x0040_5060;
    try testing.expectEqual(Rgb{ 0x40, 0x50, 0x60 }, hiresColor(&row, 7, &pal, 3));
    try testing.expectEqual(Rgb{ 0, 0, 0 }, hiresColor(&row, 7, &pal, 15));
}

/// Whether the first `lines` lines of the frame are all white, and those
/// after them all black.
fn whiteLines(f: *const Frame, lines: usize) bool {
    for (f.pixels, 0..) |p, i| {
        if (p != if (i / width < lines) white else black) return false;
    }
    return true;
}

test "each mode shows the rows of its size, and no word after them (DEVICES §1.3)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    // White on white in all the words of the full screen, at 0x400 as with
    // -2004: the colors of the text and of the chunky mode. The bytes of
    // those words are white in the bitmap mode too, and so are their 4
    // bits in the high-resolution mode. With -2004, the words after its
    // rows are the program's, and must not show: the frame after the rows
    // is color 0, black.
    const base: u32 = 0x400;
    for (0..hires_words) |i| try cpu.write(base + @as(u32, @intCast(i)), 0xFFFF_FF22);
    for ([_]u32{ 0x22, 0xFF, 0x2, 0xF }) |v| try cpu.write(cpu_.palette + v, 0x00FF_FFFF);
    for ([_]Size{ size_2004, size_full }, [_]usize{ 800, 1024 }) |size, lines| {
        var f = try Frame.init(testing.allocator, false);
        defer f.deinit(testing.allocator);
        for ([_]u32{ cpu_.mode_text, cpu_.mode_chunky, cpu_.mode_bitmap, cpu_.mode_hires }) |mode| {
            try cpu.write(cpu_.screen_mode, mode);
            try testing.expect(f.drawScreen(&cpu, base, size, true));
            try testing.expect(whiteLines(&f, lines));
        }
    }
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

/// Bitmap 3 of `sp`: in row 0, pixel 0 has color 1 and pixel 1 color 2,
/// and in row 1, pixel 0 has color 3. The rest are 0, transparent.
fn markedBitmap(sp: *Sprites) void {
    sp.bitmaps[128 * 3] = 0x1200_0000;
    sp.bitmaps[128 * 3 + 4] = 0x3000_0000;
}

test "a sprite is mirrored and magnified by the bits of its control word (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    try testing.expect(f.drawPixels(&px));
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    markedBitmap(sp);
    // Colors 1, 2, and 3 of sprites 0 to 4 are red, white, and blue.
    for (0..5) |n| {
        sp.palettes[16 * n + 1] = 0x00FF_0000;
        sp.palettes[16 * n + 2] = 0x00FF_FFFF;
        sp.palettes[16 * n + 3] = 0x0000_00FF;
    }
    // Sprite 0 at (10, 5), mirror x: c = 31 - (g - 10), so pixel 0 is at
    // column 41 of the grid, x = 82, and pixel 1 at column 40, x = 80.
    sp.regs[0] = 5 << 16 | 10;
    sp.regs[1] = cpu_.sprite_show | cpu_.sprite_mirror_x | 3;
    // Sprite 1 at (100, 5), mirror y: row 0 is at row 36 of the grid,
    // y = 72, and row 1 at row 35, y = 70.
    sp.regs[2] = 5 << 16 | 100;
    sp.regs[3] = cpu_.sprite_show | cpu_.sprite_mirror_y | 3;
    // Sprite 2 at (200, 5), magnify x: pixel 0 covers columns 200 and
    // 201 of the grid, x = 400..403, and pixel 1 x = 404..407.
    sp.regs[4] = 5 << 16 | 200;
    sp.regs[5] = cpu_.sprite_show | cpu_.sprite_magnify_x | 3;
    // Sprite 3 at (300, 5), magnify y: row 0 covers rows 5 and 6 of the
    // grid, y = 10..13, and row 1 y = 14..17.
    sp.regs[6] = 5 << 16 | 300;
    sp.regs[7] = cpu_.sprite_show | cpu_.sprite_magnify_y | 3;
    // Sprite 4 at (400, 5), all four: it covers columns 400 to 463 and
    // rows 5 to 68. c = 31 - (g - 400) / 2, so pixel 0 covers columns
    // 462 and 463, x = 924..927, and pixel 1 x = 920..923; r = 31 -
    // (h - 5) / 2, so row 0 covers rows 67 and 68, y = 134..137, and row
    // 1 y = 130..133.
    sp.regs[8] = 5 << 16 | 400;
    sp.regs[9] = cpu_.sprite_show | cpu_.sprite_mirror_x | cpu_.sprite_mirror_y | cpu_.sprite_magnify_x | cpu_.sprite_magnify_y | 3;
    try testing.expect(f.drawSprites(true, sp, height));

    try testing.expectEqual(red, shownAt(&f, 82, 10));
    try testing.expectEqual(red, shownAt(&f, 83, 11));
    try testing.expectEqual(white, shownAt(&f, 80, 10));
    try testing.expectEqual(blue, shownAt(&f, 82, 12));
    try testing.expectEqual(black, shownAt(&f, 84, 10));
    try testing.expectEqual(black, shownAt(&f, 20, 10));

    try testing.expectEqual(red, shownAt(&f, 200, 72));
    try testing.expectEqual(white, shownAt(&f, 202, 73));
    try testing.expectEqual(blue, shownAt(&f, 200, 70));
    try testing.expectEqual(black, shownAt(&f, 200, 74));
    try testing.expectEqual(black, shownAt(&f, 200, 10));

    try testing.expectEqual(red, shownAt(&f, 400, 10));
    try testing.expectEqual(red, shownAt(&f, 403, 11));
    try testing.expectEqual(white, shownAt(&f, 404, 10));
    try testing.expectEqual(white, shownAt(&f, 407, 11));
    try testing.expectEqual(black, shownAt(&f, 408, 10));
    try testing.expectEqual(blue, shownAt(&f, 403, 12));
    try testing.expectEqual(black, shownAt(&f, 400, 14));

    try testing.expectEqual(red, shownAt(&f, 600, 10));
    try testing.expectEqual(red, shownAt(&f, 601, 13));
    try testing.expectEqual(white, shownAt(&f, 602, 13));
    try testing.expectEqual(blue, shownAt(&f, 600, 14));
    try testing.expectEqual(blue, shownAt(&f, 601, 17));
    try testing.expectEqual(black, shownAt(&f, 602, 14));
    try testing.expectEqual(black, shownAt(&f, 600, 18));

    try testing.expectEqual(red, shownAt(&f, 924, 134));
    try testing.expectEqual(red, shownAt(&f, 927, 137));
    try testing.expectEqual(white, shownAt(&f, 920, 134));
    try testing.expectEqual(white, shownAt(&f, 923, 137));
    try testing.expectEqual(blue, shownAt(&f, 924, 130));
    try testing.expectEqual(blue, shownAt(&f, 927, 133));
    try testing.expectEqual(black, shownAt(&f, 919, 134));
    try testing.expectEqual(black, shownAt(&f, 928, 134));
    try testing.expectEqual(black, shownAt(&f, 924, 138));
    try testing.expectEqual(black, shownAt(&f, 920, 130));
    try testing.expectEqual(black, shownAt(&f, 800, 10));
}

/// The rule of doc/DEVICES.md §13.2 without a division: the column of the
/// image that column `k` of a sprite of `size` columns shows is the last
/// one that starts at or before k, where column c starts at c * size / 32.
fn sizedColumn(size: u32, k: u32, mirror: bool) u32 {
    const j = if (mirror) size - 1 - k else k;
    var c: u32 = 0;
    while (c < 31 and (c + 1) * size <= 32 * j) c += 1;
    return c;
}

test "a sprite has every width and height, mirrored or not (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    _ = f.drawPixels(&px);
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    // The image of bitmaps 2 and 3, 8 bits a pixel, has the value c + 1 in
    // column c of row 0, and r + 33 in column 0 of row r, 1 to 31. The
    // color of value v is v.
    for (&sp.colors, 0..) |*c, v| c.* = @intCast(v);
    for (0..32) |c| sp.bitmaps[256 + c / 4] |= @as(u32, @intCast(c + 1)) << @intCast(8 * (c % 4));
    for (1..32) |r| sp.bitmaps[256 + 8 * r] = @intCast(r + 33);
    const show = cpu_.sprite_show | cpu_.sprite_8bit | 2;
    // Magnify does nothing where a size is given, so half of the cases
    // have it.
    for (1..128) |size_| {
        const size: u32 = @intCast(size_);
        for ([_]bool{ false, true }) |mirror| {
            const magnify = size % 2 == 0;
            // A width, at (100, 50): row 50 shows row 0 of the image.
            sp.regs[0] = 50 << 16 | 100;
            sp.regs[1] = show | size << 14;
            if (mirror) sp.regs[1] |= cpu_.sprite_mirror_x;
            if (magnify) sp.regs[1] |= cpu_.sprite_magnify_x;
            _ = f.drawSprites(true, sp, height);
            for (0..size) |k| {
                const want = 0xFF00_0000 | (sizedColumn(size, @intCast(k), mirror) + 1);
                try testing.expectEqual(want, shownAt(&f, 2 * (100 + k), 100));
                try testing.expectEqual(want, shownAt(&f, 2 * (100 + k) + 1, 101));
            }
            try testing.expectEqual(black, shownAt(&f, 199, 100));
            try testing.expectEqual(black, shownAt(&f, 2 * (100 + size), 100));
            // 32 rows, as without a width: row 31 is at y = 162, and its
            // column 0 is at the one end or the other.
            const x0 = 2 * (100 + if (mirror) size - 1 else 0);
            try testing.expectEqual(0xFF00_0000 | 64, shownAt(&f, x0, 163));
            try testing.expectEqual(black, shownAt(&f, x0, 164));
            // A height: column 100 shows column 0 of the image, whose row 0
            // has the value 1.
            sp.regs[1] = show | size << 21;
            if (mirror) sp.regs[1] |= cpu_.sprite_mirror_y;
            if (magnify) sp.regs[1] |= cpu_.sprite_magnify_y;
            _ = f.drawSprites(true, sp, height);
            for (0..size) |k| {
                const r = sizedColumn(size, @intCast(k), mirror);
                const want = 0xFF00_0000 | (if (r == 0) 1 else r + 33);
                try testing.expectEqual(want, shownAt(&f, 200, 2 * (50 + k)));
                try testing.expectEqual(want, shownAt(&f, 201, 2 * (50 + k) + 1));
            }
            try testing.expectEqual(black, shownAt(&f, 200, 99));
            try testing.expectEqual(black, shownAt(&f, 200, 2 * (50 + size)));
            // And 32 columns.
            const y0 = 2 * (50 + if (mirror) size - 1 else 0);
            try testing.expectEqual(0xFF00_0000 | 32, shownAt(&f, 263, y0));
            try testing.expectEqual(black, shownAt(&f, 264, y0));
        }
    }
    // The 31 - c of a sprite without a width is the rule for 32 and 64.
    for (0..32) |k| try testing.expectEqual(31 - k, sizedColumn(32, @intCast(k), true));
    for (0..64) |k| try testing.expectEqual(31 - k / 2, sizedColumn(64, @intCast(k), true));
}

test "magnify counts in the dimension without a size (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    _ = f.drawPixels(&px);
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    for (sp.bitmaps[0..128]) |*w| w.* = 0x1111_1111;
    sp.palettes[1] = 0x00FF_0000;
    sp.palettes[16 + 1] = 0x0000_FF00;
    const both = cpu_.sprite_show | cpu_.sprite_magnify_x | cpu_.sprite_magnify_y;
    // Sprite 0 at (100, 50), magnified with a height of 127: 64 columns.
    sp.regs[0] = 50 << 16 | 100;
    sp.regs[1] = both | 127 << 21;
    // Sprite 1 at (300, 390), magnified with a width of 3: 64 rows, of
    // which 10 are on the grid of -2004.
    sp.regs[2] = 390 << 16 | 300;
    sp.regs[3] = both | 3 << 14;
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(red, shownAt(&f, 200, 100));
    try testing.expectEqual(red, shownAt(&f, 2 * 163 + 1, 2 * 176 + 1));
    try testing.expectEqual(black, shownAt(&f, 2 * 164, 100));
    try testing.expectEqual(black, shownAt(&f, 200, 2 * 177));
    try testing.expectEqual(green, shownAt(&f, 2 * 302 + 1, 2 * 453 + 1));
    try testing.expectEqual(black, shownAt(&f, 2 * 303, 780));
    try testing.expectEqual(black, shownAt(&f, 600, 2 * 454));
    try testing.expect(f.drawSprites(true, sp, size_2004.height()));
    try testing.expectEqual(green, shownAt(&f, 600, 799));
    try testing.expectEqual(black, shownAt(&f, 600, 800));
}

test "mostColumns sums the widths of the sprites on a row (DEVICES §13)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const regs = cpu_.sprites;
    const show = cpu_.sprite_show;
    try cpu.write(cpu_.screen_mode, cpu_.mode_sprites);
    try testing.expectEqual(RowColumns{}, mostColumns(&cpu, 512));
    // A height alone, and magnify x, are no width.
    try cpu.write(regs, 100 << 16);
    try cpu.write(regs + 1, show | 127 << 21 | cpu_.sprite_magnify_x);
    try testing.expectEqual(RowColumns{}, mostColumns(&cpu, 512));
    // Sprite 1: 100 columns on rows 100 to 131. Sprite 2: 27 on rows 131
    // to 194, magnified in y. Sprite 127: 1, off the left edge, on rows 190
    // to 199, by its height.
    try cpu.write(regs + 2, 100 << 16);
    try cpu.write(regs + 3, show | 100 << 14);
    try testing.expectEqual(RowColumns{ .columns = 100, .row = 100 }, mostColumns(&cpu, 512));
    try cpu.write(regs + 4, 131 << 16 | 630);
    try cpu.write(regs + 5, show | 27 << 14 | cpu_.sprite_magnify_y);
    try testing.expectEqual(RowColumns{ .columns = 127, .row = 131 }, mostColumns(&cpu, 512));
    try cpu.write(regs + 3, 100 << 14); // no longer shown
    try cpu.write(regs + 254, 190 << 16 | 0x8000);
    try cpu.write(regs + 255, show | 1 << 14 | 10 << 21);
    try testing.expectEqual(RowColumns{ .columns = 28, .row = 190 }, mostColumns(&cpu, 512));
    // A sprite partly above the grid or below it counts on the rows that
    // are on it: with -2004 those to 399.
    try cpu.write(regs + 5, 0);
    try cpu.write(regs + 255, 0);
    try cpu.write(regs + 2, 0xFFE1_0000); // y = -31
    try cpu.write(regs + 3, show | 127 << 14);
    try testing.expectEqual(RowColumns{ .columns = 127, .row = 0 }, mostColumns(&cpu, 512));
    try cpu.write(regs + 2, 0xFFE0_0000); // y = -32
    try testing.expectEqual(RowColumns{}, mostColumns(&cpu, 512));
    try cpu.write(regs + 2, 399 << 16);
    try testing.expectEqual(RowColumns{ .columns = 127, .row = 399 }, mostColumns(&cpu, 400));
    try cpu.write(regs + 2, 400 << 16);
    try testing.expectEqual(RowColumns{}, mostColumns(&cpu, 400));
    try testing.expectEqual(RowColumns{ .columns = 127, .row = 400 }, mostColumns(&cpu, 512));
    // All 128 sprites of 127 columns on one row.
    for (0..128) |n| {
        try cpu.write(regs + @as(u32, @intCast(2 * n)), 511 << 16);
        try cpu.write(regs + @as(u32, @intCast(2 * n + 1)), show | 127 << 14);
    }
    try testing.expectEqual(RowColumns{ .columns = 128 * 127, .row = 511 }, mostColumns(&cpu, 512));
    // Without the sprites in the mode word, none is shown.
    try cpu.write(cpu_.screen_mode, cpu_.mode_hires);
    try testing.expectEqual(RowColumns{}, mostColumns(&cpu, 512));
}

test "a magnified sprite at the edges of the grid is cut there (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    _ = f.drawPixels(&px);
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    markedBitmap(sp);
    for (sp.bitmaps[0..128]) |*w| w.* = 0x1111_1111;
    const both = cpu_.sprite_show | cpu_.sprite_magnify_x | cpu_.sprite_magnify_y;
    // Sprite 0 at (-1, -1), magnified, with bitmap 3: the right half of
    // its pixel 0, red, at x = 0..1, y = 0..1, its pixel 1, white, at x =
    // 2..5, and the lower half of row 1's pixel 0, blue, at y = 2..5.
    sp.regs[0] = 0xFFFF_FFFF;
    sp.regs[1] = both | 3;
    sp.palettes[1] = 0x00FF_0000;
    sp.palettes[2] = 0x00FF_FFFF;
    sp.palettes[3] = 0x0000_00FF;
    // Sprite 1 at (600, 480), magnified, all color 1, green: it covers
    // columns 600 to 663 and rows 480 to 543, of which those to 639 and
    // 511 show, to the last pixel of the frame.
    sp.regs[2] = 480 << 16 | 600;
    sp.regs[3] = both;
    sp.palettes[16 + 1] = 0x0000_FF00;
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(red, shownAt(&f, 0, 0));
    try testing.expectEqual(red, shownAt(&f, 1, 1));
    try testing.expectEqual(white, shownAt(&f, 2, 0));
    try testing.expectEqual(white, shownAt(&f, 5, 1));
    try testing.expectEqual(black, shownAt(&f, 6, 0));
    try testing.expectEqual(blue, shownAt(&f, 0, 2));
    try testing.expectEqual(blue, shownAt(&f, 1, 5));
    try testing.expectEqual(black, shownAt(&f, 0, 6));
    try testing.expectEqual(black, shownAt(&f, 1199, 960));
    try testing.expectEqual(green, shownAt(&f, 1200, 960));
    try testing.expectEqual(black, shownAt(&f, 1200, 959));
    try testing.expectEqual(green, shownAt(&f, width - 1, height - 1));
    // With -2004 the grid has 400 rows: at (600, 380) it covers rows 380
    // to 443, of which those to 399 show, to y = 799.
    sp.regs[2] = 380 << 16 | 600;
    try testing.expect(f.drawSprites(true, sp, size_2004.height()));
    try testing.expectEqual(green, shownAt(&f, 1279, 760));
    try testing.expectEqual(green, shownAt(&f, 1279, 799));
    try testing.expectEqual(black, shownAt(&f, 1279, 800));
    try testing.expectEqual(black, shownAt(&f, 1279, 759));
}

/// Sprites 0 and 1 of `sp` at (x, 0), (x + 8, 0), with bitmap 4, all of
/// color 1: sprite 0 magenta and behind, and sprite 1 yellow, in front.
const magenta: u32 = 0xFFFF_00FF;
const yellow: u32 = 0xFFFF_FF00;
fn behindSprites(sp: *Sprites, x: u32) void {
    sp.* = std.mem.zeroes(Sprites);
    for (sp.bitmaps[128 * 4 ..][0..128]) |*w| w.* = 0x1111_1111;
    sp.regs[0] = x;
    sp.regs[1] = cpu_.sprite_show | cpu_.sprite_behind | 4;
    sp.palettes[1] = 0x00FF_00FF;
    sp.regs[2] = x + 8;
    sp.regs[3] = cpu_.sprite_show | 4;
    sp.palettes[16 + 1] = 0x00FF_FF00;
}

test "a sprite behind is hidden by the text's glyphs, also under the cursor (DEVICES §13.2)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    var words: [cells]u32 = @splat(0);
    // Cell 0: a full block, white on red, all foreground. Cell 1: a blank,
    // on blue, all backdrop. Cell 2: an A, white on green; line 6 of its
    // glyph has pixels 4 to 11 set. Cell 3: a full block under the full
    // cursor, which swaps its colors. Cell 4: a full block, white on
    // black.
    words[0] = 0xF00F_FF88;
    words[1] = 0x00F0_0020;
    words[2] = 0x0F0F_FF41;
    words[3] = 0x000F_FF88;
    words[4] = 0x000F_FF88;
    try testing.expect(f.draw(&words, &font.glyphs, .{ .state = cursor_show, .col = 3 }, true, false));
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    // Sprite 0, behind, covers x = 0..63, y = 0..63, and sprite 1 behind
    // it x = 16..79.
    behindSprites(sp, 0);
    try testing.expect(f.drawSprites(true, sp, height));
    // The block hides sprite 0.
    try testing.expectEqual(white, shownAt(&f, 5, 5));
    // The blank shows sprite 0.
    try testing.expectEqual(magenta, shownAt(&f, 20, 5));
    // The A's pixels hide it, and so sprite 1 under it too, and its
    // backdrop shows it.
    try testing.expectEqual(white, shownAt(&f, 36, 6));
    try testing.expectEqual(white, shownAt(&f, 43, 6));
    try testing.expectEqual(magenta, shownAt(&f, 35, 6));
    try testing.expectEqual(magenta, shownAt(&f, 44, 6));
    // Under the cursor the block is black, and still hides the sprites.
    try testing.expectEqual(black, shownAt(&f, 53, 5));
    // Row 1, blanks on black, shows sprite 0.
    try testing.expectEqual(magenta, shownAt(&f, 5, 40));
    // Past sprite 0, sprite 1 is in front of the block, and past both,
    // cell 5 is a blank on black.
    try testing.expectEqual(yellow, shownAt(&f, 70, 5));
    try testing.expectEqual(black, shownAt(&f, 80, 5));
    // Without the bit, sprite 0 is in front of all.
    sp.regs[1] = cpu_.sprite_show | 4;
    try testing.expect(f.drawSprites(false, sp, height));
    try testing.expectEqual(magenta, shownAt(&f, 5, 5));
    try testing.expectEqual(magenta, shownAt(&f, 36, 6));
    try testing.expectEqual(magenta, shownAt(&f, 53, 5));
}

test "a sprite behind is hidden by the pixels of each mode of pixels that are not 0 (DEVICES §13.2)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    behindSprites(sp, 0);
    // The chunky mode: pixel 0 red, foreground, at x = 0..7, and pixel 1
    // of color 0, backdrop, at x = 8..15, whatever its other bits.
    var px: [pixels]u32 = @splat(0);
    px[0] = 0xF000_0000;
    px[1] = 0x000F_FFFF;
    try testing.expect(f.drawPixels(&px));
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(red, shownAt(&f, 0, 0));
    try testing.expectEqual(red, shownAt(&f, 7, 7));
    try testing.expectEqual(magenta, shownAt(&f, 8, 0));
    try testing.expectEqual(magenta, shownAt(&f, 0, 8));
    // The bitmap mode: pixel 0 of byte 0, blue in this palette, is the
    // backdrop, and pixel 1 of byte 1, red, the foreground, at x = 4..7.
    var pal: [256]u32 = @splat(0);
    pal[0] = 0x0000_00FF;
    pal[1] = 0x00FF_0000;
    px = @splat(0);
    px[0] = 0x0000_0100;
    try testing.expect(f.drawBitmap(&px, &pal));
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(magenta, shownAt(&f, 3, 3));
    try testing.expectEqual(red, shownAt(&f, 4, 0));
    try testing.expectEqual(red, shownAt(&f, 7, 3));
    try testing.expectEqual(magenta, shownAt(&f, 8, 0));
    try testing.expectEqual(magenta, shownAt(&f, 4, 4));
    // The high-resolution mode, with the same palette: pixel 1, of value
    // 1, red, is at x = 2..3.
    var hpx: [hires_words]u32 = @splat(0);
    hpx[0] = 0x0000_0010;
    try testing.expect(f.drawHires(&hpx, &pal, &@splat(0)));
    try testing.expect(f.drawSprites(true, sp, height));
    try testing.expectEqual(magenta, shownAt(&f, 1, 1));
    try testing.expectEqual(red, shownAt(&f, 2, 0));
    try testing.expectEqual(red, shownAt(&f, 3, 1));
    try testing.expectEqual(magenta, shownAt(&f, 4, 0));
    try testing.expectEqual(magenta, shownAt(&f, 2, 2));
}

/// An image of 8 bits a pixel in bitmaps 4 and 5 of `sp`: in row 0, pixels
/// 0 to 3 have the values 1, 0, 2, and 0xC8, in row 16, the first of
/// bitmap 5, pixel 4 has the value 3, and in row 31 pixel 31 has the value
/// 1. The rest are 0. Colors 1, 2, 3, and 0xC8 of the bitmap mode's palette
/// are red, white, blue, and green, and color 0 is yellow, which no sprite
/// shows.
fn image8(sp: *Sprites) void {
    sp.bitmaps[128 * 4] = 0xC802_0001;
    sp.bitmaps[128 * 4 + 8 * 16 + 1] = 0x0000_0003;
    sp.bitmaps[128 * 4 + 8 * 31 + 7] = 0x0100_0000;
    sp.colors[0] = 0x00FF_FF00;
    sp.colors[1] = 0x00FF_0000;
    sp.colors[2] = 0x00FF_FFFF;
    sp.colors[3] = 0x0000_00FF;
    sp.colors[0xC8] = 0x0000_FF00;
}

test "a sprite of 8 bits a pixel has the colors of the bitmap mode's palette (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    try testing.expect(f.drawPixels(&px));
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    image8(sp);
    // The sprites' own palettes, all yellow, are not used by the sprites
    // of 8 bits.
    for (&sp.palettes) |*w| w.* = 0x00FF_FF00;
    // Sprite 0 at (10, 5) with bitmap 4, and sprite 1 at (100, 5) with
    // bitmap 5: bit 0 of the number is ignored, so both show the image.
    sp.regs[0] = 5 << 16 | 10;
    sp.regs[1] = cpu_.sprite_show | cpu_.sprite_8bit | 4;
    sp.regs[2] = 5 << 16 | 100;
    sp.regs[3] = cpu_.sprite_show | cpu_.sprite_8bit | 5;
    // Sprite 2, of 4 bits, at (10, 5) behind sprite 0, all its color 1,
    // magenta, shows where sprite 0 has the value 0.
    sp.regs[4] = 5 << 16 | 10;
    sp.regs[5] = cpu_.sprite_show | 6;
    for (sp.bitmaps[128 * 6 ..][0..128]) |*w| w.* = 0x1111_1111;
    sp.palettes[16 * 2 + 1] = 0x00FF_00FF;
    try testing.expect(f.drawSprites(true, sp, height));
    for ([_]usize{ 20, 200 }, [_]u32{ magenta, black }) |x, under| {
        try testing.expectEqual(red, shownAt(&f, x, 10));
        try testing.expectEqual(red, shownAt(&f, x + 1, 11));
        try testing.expectEqual(under, shownAt(&f, x + 2, 10));
        try testing.expectEqual(white, shownAt(&f, x + 4, 10));
        try testing.expectEqual(green, shownAt(&f, x + 6, 10));
        try testing.expectEqual(under, shownAt(&f, x + 8, 10));
        // Row 16 is at row 21 of the grid, and row 31 at row 36.
        try testing.expectEqual(blue, shownAt(&f, x + 8, 42));
        try testing.expectEqual(under, shownAt(&f, x + 6, 42));
        try testing.expectEqual(under, shownAt(&f, x + 8, 44));
        try testing.expectEqual(red, shownAt(&f, x + 63, 73));
        try testing.expectEqual(black, shownAt(&f, x + 64, 73));
    }
    // The last image, of bitmaps 126 and 127, ends with the last word.
    sp.regs[1] = cpu_.sprite_show | cpu_.sprite_8bit | 127;
    sp.bitmaps[cpu_.sprite_bitmap_words - 1] = 0x0200_0000;
    try testing.expect(f.drawSprites(false, sp, height));
    try testing.expectEqual(white, shownAt(&f, 82, 72));
    try testing.expectEqual(magenta, shownAt(&f, 20, 10));
}

test "a sprite of 8 bits a pixel is mirrored and magnified (DEVICES §13)" {
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const px: [pixels]u32 = @splat(0);
    try testing.expect(f.drawPixels(&px));
    const sp = try testing.allocator.create(Sprites);
    defer testing.allocator.destroy(sp);
    sp.* = std.mem.zeroes(Sprites);
    image8(sp);
    const show = cpu_.sprite_show | cpu_.sprite_8bit | 4;
    // Sprite 0 at (10, 5), mirror x: pixel 0 is at column 41 of the grid,
    // x = 82, pixel 2 at x = 78, and pixel 3 at x = 76.
    sp.regs[0] = 5 << 16 | 10;
    sp.regs[1] = show | cpu_.sprite_mirror_x;
    // Sprite 1 at (100, 5), mirror y: row 0 is at row 36 of the grid,
    // y = 72, row 16 at row 20, y = 40, and row 31 at row 5.
    sp.regs[2] = 5 << 16 | 100;
    sp.regs[3] = show | cpu_.sprite_mirror_y;
    // Sprite 2 at (200, 5), magnify x: pixel 2 is at x = 408..411.
    sp.regs[4] = 5 << 16 | 200;
    sp.regs[5] = show | cpu_.sprite_magnify_x;
    // Sprite 3 at (300, 5), magnify y: row 0 is at y = 10..13, and row 16
    // at rows 37 and 38 of the grid, y = 74..77.
    sp.regs[6] = 5 << 16 | 300;
    sp.regs[7] = show | cpu_.sprite_magnify_y;
    // Sprite 4 at (400, 5), all four: pixel 2 covers columns 400 + 2 * 29
    // and the next, x = 916..919, row 0 rows 67 and 68, y = 134..137, and
    // pixel 31 of row 31 x = 800..803, y = 10..13.
    sp.regs[8] = 5 << 16 | 400;
    sp.regs[9] = show | cpu_.sprite_mirror_x | cpu_.sprite_mirror_y | cpu_.sprite_magnify_x | cpu_.sprite_magnify_y;
    try testing.expect(f.drawSprites(true, sp, height));

    try testing.expectEqual(red, shownAt(&f, 82, 10));
    try testing.expectEqual(black, shownAt(&f, 80, 10));
    try testing.expectEqual(white, shownAt(&f, 78, 10));
    try testing.expectEqual(green, shownAt(&f, 76, 10));
    try testing.expectEqual(red, shownAt(&f, 20, 72));

    try testing.expectEqual(red, shownAt(&f, 200, 72));
    try testing.expectEqual(white, shownAt(&f, 204, 73));
    try testing.expectEqual(blue, shownAt(&f, 208, 40));
    try testing.expectEqual(red, shownAt(&f, 262, 10));

    try testing.expectEqual(red, shownAt(&f, 403, 10));
    try testing.expectEqual(black, shownAt(&f, 404, 10));
    try testing.expectEqual(white, shownAt(&f, 408, 10));
    try testing.expectEqual(white, shownAt(&f, 411, 11));
    try testing.expectEqual(green, shownAt(&f, 412, 10));
    try testing.expectEqual(red, shownAt(&f, 527, 73));

    try testing.expectEqual(red, shownAt(&f, 600, 13));
    try testing.expectEqual(black, shownAt(&f, 600, 14));
    try testing.expectEqual(blue, shownAt(&f, 608, 74));
    try testing.expectEqual(blue, shownAt(&f, 609, 77));
    try testing.expectEqual(black, shownAt(&f, 608, 78));

    try testing.expectEqual(white, shownAt(&f, 916, 134));
    try testing.expectEqual(white, shownAt(&f, 919, 137));
    try testing.expectEqual(black, shownAt(&f, 920, 134));
    try testing.expectEqual(red, shownAt(&f, 924, 134));
    try testing.expectEqual(red, shownAt(&f, 800, 10));
    try testing.expectEqual(red, shownAt(&f, 803, 13));
    try testing.expectEqual(black, shownAt(&f, 804, 10));
}

test "a sprite of 8 bits a pixel in each mode, and a write to the palette alone (DEVICES §13.2)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    var f = try Frame.init(testing.allocator, false);
    defer f.deinit(testing.allocator);
    const screen: u32 = 0xFFFF_0000;
    // Sprite 0 at (0, 0), behind, with 8 bits a pixel and bitmap 0, every
    // byte of it 7, and color 7 red. The first word of the screen is
    // foreground in part in each mode: an A, white on black, whose line 6
    // has pixels 4 to 11 set, a chunky pixel, white, 8x8, a pixel of the
    // bitmap mode with the byte 9, white, at x = 4..7, and one of the
    // high-resolution mode with the value 9 at x = 4..5.
    try cpu.write(cpu_.sprites + 1, cpu_.sprite_show | cpu_.sprite_8bit | cpu_.sprite_behind);
    for (0..256) |i| try cpu.write(cpu_.sprite_bitmaps + @as(u32, @intCast(i)), 0x0707_0707);
    try cpu.write(cpu_.palette + 7, 0x00FF_0000);
    try cpu.write(cpu_.palette + 9, 0x00FF_FFFF);
    const modes = [_]u32{ cpu_.mode_text, cpu_.mode_chunky, cpu_.mode_bitmap, cpu_.mode_hires };
    const words = [_]u32{ 0x000F_FF41, 0xFFF0_0000, 0x0000_0900, 0x0000_0900 };
    const lines = [_]usize{ 6, 0, 0, 0 };
    for (modes, words, lines) |mode, word, y| {
        try cpu.write(cpu_.palette + 7, 0x00FF_0000);
        try cpu.write(screen, word);
        try cpu.write(cpu_.screen_mode, mode | cpu_.mode_sprites);
        try testing.expect(f.drawScreen(&cpu, screen, size_full, true));
        try testing.expectEqual(white, shownAt(&f, 5, y));
        try testing.expectEqual(red, shownAt(&f, 12, y));
        try testing.expectEqual(red, shownAt(&f, 63, 63));
        try testing.expectEqual(black, shownAt(&f, 64, 63));
        try testing.expect(!f.drawScreen(&cpu, screen, size_full, true));
        // A write to the palette alone draws the sprite again.
        try cpu.write(cpu_.palette + 7, 0x0000_00FF);
        try testing.expect(f.drawScreen(&cpu, screen, size_full, true));
        try testing.expectEqual(white, shownAt(&f, 5, y));
        try testing.expectEqual(blue, shownAt(&f, 12, y));
        try testing.expect(!f.drawScreen(&cpu, screen, size_full, true));
    }
}
