//! The NICE processor, as specified in doc/ISA.md. Section numbers (§) refer
//! to that document.

const std = @import("std");
const builtin = @import("builtin");
const font = @import("font.zig");
const eth_zig = @import("eth.zig");
const fpu_zig = @import("fpu.zig");
const opm_zig = @import("opm.zig");
const pcm_zig = @import("pcm.zig");

/// SR bit numbers (§1.3). F1 and F0, bits 31 and 30, are storage that
/// software reads and writes, with no meaning to the processor.
pub const sr_f1: u5 = 31;
pub const sr_f0: u5 = 30;
pub const sr_v: u5 = 29;
pub const sr_n: u5 = 28;
pub const sr_z: u5 = 27;
pub const sr_c: u5 = 26;
pub const sr_x: u5 = 25;
pub const sr_one: u5 = 24;

const one_bit: u32 = 1 << sr_one;
/// The flags an instruction with M = 1 rewrites (§6).
const flag_mask: u32 = 0x3E00_0000;

pub const HaltReason = enum {
    /// Not halted.
    none,
    /// A `HALT` instruction.
    halt,
    /// A reserved control word (§5.3).
    reserved,

    pub fn describe(self: HaltReason) []const u8 {
        return switch (self) {
            .none => "running",
            .halt => "HALT",
            .reserved => "reserved control instruction",
        };
    }
};

/// The font of the window (doc/DEVICES.md §1.8): the font RAM, which keeps
/// bits 15..0 of a write, the character ROM, which holds Spleen and drops a
/// write, and the font base, which selects the font shown.
pub const font_ram: u32 = 0xFFFE_0000;
pub const font_rom: u32 = 0xFFFE_2000;
pub const font_words: u32 = font.glyphs.len * font.height;
pub const font_base: u32 = 0xFFFF_FF86;

/// The screen's mode word (doc/DEVICES.md §1.10): 0 for the text of §1.1,
/// 1 for 160×128 pixels, or 160×100 with `-2004`, 2 for the bitmap of
/// 320×256 pixels, or 320×200 (§1.12), and 3 for the high-resolution mode
/// of 640×512, or 640×400 (§1.13). Bit 8 shows the sprites (§13) in
/// each of them, bit 9 turns on the attributes of the text, underline
/// and blink (§1.1), and bit 10 the palettes of the rows of the
/// high-resolution mode (§1.13). A write of another value writes 0, so
/// that a program finds out which modes there are by reading back what it
/// wrote.
pub const screen_mode: u32 = 0xFFFF_FF87;
pub const mode_text: u32 = 0;
pub const mode_chunky: u32 = 1;
pub const mode_bitmap: u32 = 2;
pub const mode_hires: u32 = 3;
pub const mode_sprites: u32 = 0x100;
pub const mode_attrs: u32 = 0x200;
pub const mode_row_palettes: u32 = 0x400;

/// Whether a mode word is one that the word keeps: a mode, with or
/// without the sprites, the attributes, and the palettes of the rows. With
/// `--no-screen-mode` the word may hold any value.
fn isMode(word: u32) bool {
    return word & ~(mode_sprites | mode_attrs | mode_row_palettes) <= mode_hires;
}

/// The mode of a mode word, bits 7..0, or the text for a word that is no
/// mode.
pub fn modeOf(word: u32) u32 {
    return if (isMode(word)) word & 0xFF else mode_text;
}

/// Whether a mode word shows the sprites, by its bit 8.
pub fn spritesShown(word: u32) bool {
    return isMode(word) and word & mode_sprites != 0;
}

/// Whether a mode word shows the attributes of the text, by its bit 9 in
/// the text mode (doc/DEVICES.md §1.1).
pub fn attrsShown(word: u32) bool {
    return isMode(word) and word & mode_attrs != 0 and word & 0xFF == mode_text;
}

/// Whether a mode word gives each row of the high-resolution mode a
/// palette of its own, by its bit 10 in that mode (doc/DEVICES.md §1.13).
pub fn rowPalettesShown(word: u32) bool {
    return isMode(word) and word & mode_row_palettes != 0 and word & 0xFF == mode_hires;
}

/// The palette of the bitmap mode (doc/DEVICES.md §1.12): 256 colors of
/// 24 bits, 0x00RRGGBB, of which the high-resolution mode has the first 16,
/// or 16 for each row (§1.13). A write keeps bits 23..0.
pub const palette: u32 = 0xFFFD_2000;
pub const palette_words: u32 = 256;

/// The palettes of the rows of the high-resolution mode (doc/DEVICES.md
/// §1.13), a word a row: row y has the 16 colors from word 16p of the
/// palette on, with p the word's bits 3..0, which are all a write keeps.
pub const row_palettes: u32 = 0xFFFD_3000;
pub const row_palettes_words: u32 = 512;
pub const row_palette_mask: u32 = 0xF;

/// The sprites (doc/DEVICES.md §13), in the block for video: the position
/// and the control word of each, its palette of 16 colors of 24 bits, and
/// the bitmaps of 32×32 pixels of 4 bits that they share, of which two
/// hold an image of 8 bits a pixel. A control word keeps bits 31, 27..8,
/// and 6..0 of a write: show, the height and the width, 7 bits each, 8
/// bits a pixel, behind, magnify y and x, mirror y and x, and the bitmap.
/// A palette word keeps bits 23..0.
pub const sprites: u32 = 0xFFFD_0000;
pub const sprite_count: u32 = 128;
pub const sprite_regs_words: u32 = 2 * sprite_count;
pub const sprite_show: u32 = 1 << 31;
pub const sprite_height_shift = 21;
pub const sprite_width_shift = 14;
pub const sprite_8bit: u32 = 1 << 13;
pub const sprite_behind: u32 = 1 << 12;
pub const sprite_magnify_y: u32 = 1 << 11;
pub const sprite_magnify_x: u32 = 1 << 10;
pub const sprite_mirror_y: u32 = 1 << 9;
pub const sprite_mirror_x: u32 = 1 << 8;
pub const sprite_bitmap_mask: u32 = 0x7F;
pub const sprite_ctl_mask: u32 = sprite_show | 0x0FFF_FF00 | sprite_bitmap_mask;
pub const sprite_palettes: u32 = 0xFFFD_1000;
pub const sprite_palette_words: u32 = 16 * sprite_count;
pub const sprite_bitmaps: u32 = 0xFFFD_4000;
pub const sprite_bitmap_words: u32 = 128 * 128;

/// Row `i % 32` of glyph `i / 32` of the character ROM.
fn romRow(i: u32) u32 {
    return font.glyphs[i / font.height][i % font.height];
}

/// The full 2³² words of memory (§1.1), held sparsely: a page is allocated
/// on its first write of a nonzero word, and a word never written reads 0.
/// A page is found by its number in a table of two levels, with no search,
/// as every access of a program looks for one.
/// The character ROM is part of it: a write there is dropped, so its pages
/// are never allocated, and a read of an unallocated page looks there.
/// Without `fonts` (`--no-font`), the font RAM and the character ROM are
/// ordinary memory, and without `screen_mode_word` (`--no-screen-mode`), the
/// screen's mode word, the palette of the bitmap mode, the palettes of the
/// rows, and the sprites.
pub const Memory = struct {
    const page_bits = 12;
    const Page = [1 << page_bits]u32;
    const offset_mask: u32 = (1 << page_bits) - 1;

    /// A directory holds the pages of one value of the high 10 bits of
    /// their number, by its low 10.
    const dir_bits = 10;
    const Dir = [1 << dir_bits]?*Page;
    const dir_mask: u20 = (1 << dir_bits) - 1;

    gpa: std.mem.Allocator,
    /// The directories, by the high 10 bits of a page's number. One is
    /// allocated with its first page.
    dirs: [1 << dir_bits]?*Dir = @splat(null),
    /// The pages allocated.
    count: usize = 0,
    fonts: bool = true,
    screen_mode_word: bool = true,

    pub fn init(gpa: std.mem.Allocator) Memory {
        return .{ .gpa = gpa };
    }

    pub fn deinit(self: *Memory) void {
        for (self.dirs) |dir| if (dir) |d| {
            for (d) |page| if (page) |pg| self.gpa.destroy(pg);
            self.gpa.destroy(d);
        };
    }

    pub inline fn read(self: *const Memory, addr: u32) u32 {
        const page = self.lookup(@truncate(addr >> page_bits)) orelse return self.unallocated(addr);
        return page[addr & offset_mask];
    }

    /// `out.len` words from `addr` on, as `read` reads them, a page at a
    /// time.
    pub fn peekWords(self: *const Memory, addr: u32, out: []u32) void {
        var i: usize = 0;
        while (i < out.len) {
            const a = addr +% @as(u32, @intCast(i));
            const off = a & offset_mask;
            const n = @min(out.len - i, (1 << page_bits) - off);
            if (self.lookup(@truncate(a >> page_bits))) |page| {
                @memcpy(out[i..][0..n], page[off..][0..n]);
            } else {
                for (out[i..][0..n], 0..) |*w, j| w.* = self.unallocated(a +% @as(u32, @intCast(j)));
            }
            i += n;
        }
    }

    /// The word at `addr` while its page is not allocated: a row of the
    /// character ROM, or 0.
    fn unallocated(self: *const Memory, addr: u32) u32 {
        const i = addr -% font_rom;
        return if (self.fonts and i < font_words) romRow(i) else 0;
    }

    pub inline fn write(self: *Memory, addr: u32, word: u32) error{OutOfMemory}!void {
        var value = word;
        // The words that keep only some bits of a write, or none, are the
        // mode word and those from the sprites to the character ROM: no
        // other write is tested for each of them.
        if (addr == screen_mode or addr -% sprites < font_rom + font_words - sprites) {
            const f = addr -% font_ram;
            if (self.fonts and f < 2 * font_words) {
                if (f >= font_words) return;
                value &= 0xFFFF;
            }
            if (self.screen_mode_word) {
                if (addr == screen_mode and !isMode(value)) value = mode_text;
                if (addr -% palette < palette_words) value &= 0x00FF_FFFF;
                if (addr -% row_palettes < row_palettes_words) value &= row_palette_mask;
                if (addr -% sprites < sprite_regs_words and addr & 1 == 1) value &= sprite_ctl_mask;
                if (addr -% sprite_palettes < sprite_palette_words) value &= 0x00FF_FFFF;
            }
        }
        const n: u20 = @truncate(addr >> page_bits);
        if (self.lookup(n)) |page| {
            page[addr & offset_mask] = value;
        } else if (value != 0) {
            // A directory whose page cannot be allocated stays, empty.
            const slot = &self.dirs[n >> dir_bits];
            if (slot.* == null) {
                const dir = try self.gpa.create(Dir);
                dir.* = @splat(null);
                slot.* = dir;
            }
            const page = try self.gpa.create(Page);
            page.* = @splat(0);
            page[addr & offset_mask] = value;
            slot.*.?[n & dir_mask] = page;
            self.count += 1;
        }
    }

    /// The page `n`, if it is allocated: two loads, and no search.
    inline fn lookup(self: *const Memory, n: u20) ?*Page {
        const dir = self.dirs[n >> dir_bits] orelse return null;
        return dir[n & dir_mask];
    }
};

pub const Error = std.Io.Writer.Error || error{OutOfMemory};

/// The addresses below this one are memory to every access: the byte
/// windows start here (DEVICES §9), and every device, and every block of
/// one, lies above them. `read`, `write`, and `fetch` test it first, as
/// nearly every access is below it.
const plain_end: u32 = 0x1000_0000;

comptime {
    // What `Cpu.read`, `Cpu.write`, and `Memory.write` take for granted:
    // the two blocks of devices lie below the I/O range, every other
    // device lies in it, and the words that a write masks lie from the
    // sprites to the end of the character ROM, but for the mode word.
    std.debug.assert(sd_block < keys_base and joys_base + joy_words < io_base);
    for ([_]u32{ console_addr, counter_addr, frame_addr, mpu_base, perf_base, fpu_base, sd_base, net_base, eth_zig.base, opm_zig.base }) |a| {
        std.debug.assert(a >= io_base);
    }
    const masked_end = font_rom + font_words;
    for ([_][2]u32{
        .{ sprites, sprite_regs_words },
        .{ sprite_palettes, sprite_palette_words },
        .{ palette, palette_words },
        .{ row_palettes, row_palettes_words },
        .{ font_ram, 2 * font_words },
    }) |r| {
        std.debug.assert(r[0] >= sprites and r[0] + r[1] <= masked_end);
    }
}

/// The byte windows of DEVICES §9: the top four bits of a data address,
/// 1 to 5, if it is in one.
pub fn window(addr: u32) ?u3 {
    const n = addr >> 28;
    return if (n >= 1 and n <= 5) @intCast(n) else null;
}

/// The word that the address `addr` of a byte window reaches (DEVICES §9).
fn windowWord(addr: u32) u32 {
    return (addr >> 2) & 0x03FF_FFFF;
}

/// What a read through window `n` at `addr` returns of `word`, the word it
/// reaches (DEVICES §9).
pub fn windowRead(n: u3, addr: u32, word: u32) u32 {
    const byte: u8 = @truncate(word >> @as(u5, @intCast(8 * (addr & 3))));
    const half: u16 = @truncate(word >> @as(u5, @intCast(16 * ((addr >> 1) & 1))));
    return switch (n) {
        2 => byte,
        3 => @bitCast(@as(i32, @as(i8, @bitCast(byte)))),
        4 => half,
        5 => @bitCast(@as(i32, @as(i16, @bitCast(half)))),
        else => word,
    };
}

/// `word`, the word that a write of `value` through window `n` at `addr`
/// reaches, after the write (DEVICES §9).
pub fn windowWrite(n: u3, addr: u32, word: u32, value: u32) u32 {
    const mask: u32, const at: u5 = switch (n) {
        2, 3 => .{ 0xFF, @intCast(8 * (addr & 3)) },
        4, 5 => .{ 0xFFFF, @intCast(16 * ((addr >> 1) & 1)) },
        else => return value,
    };
    return (word & ~(mask << at)) | ((value & mask) << at);
}

/// The first address of the I/O range (§8.3).
pub const io_base: u32 = 0xFFFF_FF00;

/// The emulator's console: the first I/O address (DEVICES §1).
pub const console_addr: u32 = io_base;

/// Bits of a console read when there is input (DEVICES §1): bit 8 says that bits
/// 7..0 hold the next input byte, and bit 9 that the input has ended.
pub const console_byte: u32 = 0x100;
pub const console_end: u32 = 0x200;

/// The console's input. A read of a reader waits for the next byte or the
/// end, and the window's input can have no byte now (DEVICES §1).
pub const Input = struct {
    ctx: *anyopaque,
    next_fn: *const fn (ctx: *anyopaque) Next,

    pub const Next = union(enum) { byte: u8, none, end };

    pub fn next(self: Input) Next {
        return self.next_fn(self.ctx);
    }

    /// The bytes of `r`, then the end. An error of `r` ends the input too.
    pub fn fromReader(r: *std.Io.Reader) Input {
        return .{ .ctx = r, .next_fn = nextOfReader };
    }

    fn nextOfReader(ctx: *anyopaque) Next {
        const r: *std.Io.Reader = @ptrCast(@alignCast(ctx));
        const b = r.takeByte() catch return .end;
        return .{ .byte = b };
    }
};

/// The emulator's read counter (DEVICES §1): a data read returns the number of
/// data reads of it since the last write, and then counts itself. A write
/// sets the count. It lets tests see the data reads of §8.2.
pub const counter_addr: u32 = io_base + 1;

/// The first of the 32 words of the math unit (DEVICES §2).
pub const mpu_base: u32 = io_base + 0x20;

/// The math unit (DEVICES §2). It computes each result when it is read, so a
/// read never waits.
pub const Mpu = struct {
    a: u32 = 0,
    b: u32 = 0,
    c: u64 = 0,
    d: u64 = 0,

    /// The value a data read of word `i` returns.
    pub fn read(self: Mpu, i: u5) u32 {
        if (i >= 16) {
            const w = self.read64(@truncate(i / 2 - 8));
            return @truncate(if (i % 2 == 0) w else w >> 32);
        }
        const sa: i64 = @as(i32, @bitCast(self.a));
        const sb: i64 = @as(i32, @bitCast(self.b));
        const sp: u64 = @bitCast(sa * sb);
        const up: u64 = @as(u64, self.a) * self.b;
        return switch (i) {
            0 => self.a,
            1 => self.b,
            2 => @truncate(sp),
            3 => @truncate(sp >> 32),
            4 => @truncate(up),
            5 => @truncate(up >> 32),
            6, 7 => {
                // Division by zero, and -2^31 / -1, which overflows.
                if (self.b == 0) return if (i == 6) 0xFFFF_FFFF else self.a;
                if (self.a == 0x8000_0000 and self.b == 0xFFFF_FFFF) return if (i == 6) 0x8000_0000 else 0;
                const a: i32 = @bitCast(self.a);
                const b: i32 = @bitCast(self.b);
                return @bitCast(if (i == 6) @divTrunc(a, b) else @rem(a, b));
            },
            8 => if (self.b == 0) 0xFFFF_FFFF else self.a / self.b,
            9 => if (self.b == 0) self.a else self.a % self.b,
            10 => @clz(self.a),
            11 => @ctz(self.a),
            12 => @popCount(self.a),
            else => 0,
        };
    }

    /// floor(sqrt(C)) and the remainder C - Q^2, which is at most 2Q.
    fn isqrt64(self: Mpu) struct { q: u32, r: u64 } {
        const q: u32 = std.math.sqrt(self.c);
        return .{ .q = q, .r = self.c - @as(u64, q) * q };
    }

    /// The 64-bit value of the word pair 16 + 2k, 17 + 2k: C, D, the
    /// signed quotient and remainder, the unsigned ones, and the square
    /// root, which is 32 bits, with the low word of its remainder in the
    /// high word. Word 30 is the remainder's high word, and 31 is spare.
    fn read64(self: Mpu, k: u3) u64 {
        return switch (k) {
            0 => self.c,
            1 => self.d,
            2, 3 => {
                // Division by zero, and -2^63 / -1, which overflows.
                if (self.d == 0) return if (k == 2) ~@as(u64, 0) else self.c;
                if (self.c == 1 << 63 and self.d == ~@as(u64, 0)) return if (k == 2) 1 << 63 else 0;
                const c: i64 = @bitCast(self.c);
                const d: i64 = @bitCast(self.d);
                return @bitCast(if (k == 2) @divTrunc(c, d) else @rem(c, d));
            },
            4 => if (self.d == 0) ~@as(u64, 0) else self.c / self.d,
            5 => if (self.d == 0) self.c else self.c % self.d,
            6 => {
                const s = self.isqrt64();
                return @as(u64, @as(u32, @truncate(s.r))) << 32 | s.q;
            },
            7 => self.isqrt64().r >> 32,
        };
    }

    /// A write of `value` to word `i`. Only the operands can be written.
    pub fn write(self: *Mpu, i: u5, value: u32) void {
        const lo: u64 = value;
        const hi: u64 = lo << 32;
        switch (i) {
            0 => self.a = value,
            1 => self.b = value,
            16 => self.c = (self.c & 0xFFFF_FFFF_0000_0000) | lo,
            17 => self.c = (self.c & 0xFFFF_FFFF) | hi,
            18 => self.d = (self.d & 0xFFFF_FFFF_0000_0000) | lo,
            19 => self.d = (self.d & 0xFFFF_FFFF) | hi,
            else => {},
        }
    }
};

/// The word of the math unit that `addr` names, if it names one.
fn mpuWord(addr: u32) ?u5 {
    return if (addr -% mpu_base < 32) @truncate(addr -% mpu_base) else null;
}

/// The first of the eight words of the floating-point unit (DEVICES §11).
pub const fpu_base: u32 = io_base + 0x88;

/// The first of the 64 words of the performance counters (DEVICES §3).
pub const perf_base: u32 = io_base + 0x40;

/// The performance counters (DEVICES §3). Each 64-bit counter has a snapshot,
/// which a read of its low word fills and a read of its high word returns.
/// The event counters, at words 0x0A-0x13, count what the program does, as
/// every FPGA core counts it. The fetch statistics of the pipelined FPGA
/// core, at words 0x20-0x3F, read 0 here.
pub const Perf = struct {
    /// One per step: per instruction, and per wait step of a skip of
    /// `TIME_SKIP`. The emulator has no clock, so this stands in for the
    /// clock cycles.
    cycles: u64 = 0,
    cycles_snap: u64 = 0,
    /// The microseconds of the steps, when the Cpu has no `clock`: after C
    /// cycles at `Cpu.step_rate` N, C·10⁶ / N, rounded down. With one, a
    /// read of `TIME_LO` sets it from the clock.
    micros: u64 = 0,
    micros_snap: u64 = 0,
    /// C·10⁶ mod N, the part of a microsecond that the cycles have counted
    /// toward the next.
    micros_part: u64 = 0,
    instrs: u64 = 0,
    instrs_snap: u64 = 0,
    /// The events: data reads, stores, skipped instructions, and jumps. A
    /// data read counts once it returns, so a read of READ_LO counts the
    /// reads before it.
    reads: u64 = 0,
    reads_snap: u64 = 0,
    stores: u64 = 0,
    stores_snap: u64 = 0,
    skips: u64 = 0,
    skips_snap: u64 = 0,
    jumps: u64 = 0,
    jumps_snap: u64 = 0,

    /// The value a data read of word `i` returns, with its side effect.
    pub fn read(self: *Perf, i: u6) u32 {
        switch (i) {
            0 => self.cycles_snap = self.cycles,
            2 => self.instrs_snap = self.instrs,
            4 => self.micros_snap = self.micros,
            0x0A => self.reads_snap = self.reads,
            0x0C => self.stores_snap = self.stores,
            0x0E => self.skips_snap = self.skips,
            0x10 => self.jumps_snap = self.jumps,
            else => {},
        }
        return self.peek(i);
    }

    /// The value of word `i`, without the side effect of a read.
    pub fn peek(self: Perf, i: u6) u32 {
        return switch (i) {
            0 => @truncate(self.cycles),
            1 => @truncate(self.cycles_snap >> 32),
            2 => @truncate(self.instrs),
            3 => @truncate(self.instrs_snap >> 32),
            4 => @truncate(self.micros),
            5 => @truncate(self.micros_snap >> 32),
            0x0A => @truncate(self.reads),
            0x0B => @truncate(self.reads_snap >> 32),
            0x0C => @truncate(self.stores),
            0x0D => @truncate(self.stores_snap >> 32),
            0x0E => @truncate(self.skips),
            0x0F => @truncate(self.skips_snap >> 32),
            0x10 => @truncate(self.jumps),
            0x11 => @truncate(self.jumps_snap >> 32),
            else => 0,
        };
    }
};

/// Whether the instruction `iw` writes R15 when it runs (DEVICES §3, the jump
/// counter): a field of register 15 whose mode writes the register, the
/// destination in mode 000, 001, 010, 101, or 110, a source in mode 001,
/// 010, 101, or 110 (ISA §4), or the one-word JMP, JMPR, or CALL (ISA
/// §5.3), commands 4 to 6. No other control instruction writes it. A quick
/// instruction (ISA §5.4) writes it as the one it stands for.
pub fn writesR15(iw: u32) bool {
    if ((iw >> 26) & 0b11 == 0b11) {
        if (quick(iw)) |q| return fieldsWriteR15(q.iw);
        return isShort(iw);
    }
    return fieldsWriteR15(iw);
}

/// Whether a field of the ALU or SHIFT instruction `iw` writes R15, as
/// writesR15 says.
inline fn fieldsWriteR15(iw: u32) bool {
    // No field names R15, the usual case: each register number, with the
    // bits above it clear, carries out of its four bits when 1 is added
    // only if it is 15.
    if (((iw & 0x0003_C78F) + 0x0000_4081) & 0x0004_0810 == 0) return false;
    for ([3]u5{ 14, 7, 0 }, 0..) |shift_by, i| {
        const f = (iw >> shift_by) & 0x7F;
        if (f & 0xF != 15) continue;
        switch (f >> 4) {
            0b001, 0b010, 0b101, 0b110 => return true,
            0b000 => if (i == 0) return true,
            else => {},
        }
    }
    return false;
}

/// Whether `iw` is a one-word JMP, JMPR, or CALL: a control word with the
/// command 4, 5, or 6 (ISA §5.3).
pub fn isShort(iw: u32) bool {
    const cmd = (iw >> 21) & 0x1F;
    return (iw >> 26) & 0b11 == 0b11 and cmd >= 4 and cmd <= 6;
}

/// The signed distance of a one-word jump or call, bits 20..0 of `iw`, as
/// a 32-bit word to add to the address of the next instruction.
pub fn shortDistance(iw: u32) u32 {
    const d: u21 = @truncate(iw);
    return @bitCast(@as(i32, @as(i21, @bitCast(d))));
}

/// What a quick instruction stands for (ISA §5.4): the word of the ALU or
/// SHIFT instruction, with the condition, and the constant of its field
/// `field`, 0 for dest, 1 for s0, and 2 for s1.
pub const Quick = struct { iw: u32, field: u2, c: u32 };

/// The quick instruction in the word `iw`, or null if it is none: a control
/// word with the command 8 to 13 or 16 to 20.
pub inline fn quick(iw: u32) ?Quick {
    if ((iw >> 26) & 0b11 != 0b11) return null;
    const cmd: u5 = @truncate(iw >> 21);
    const x = (iw >> 17) & 0xF;
    const y = (iw >> 13) & 0xF;
    const c17: u32 = @bitCast(@as(i32, @as(i17, @bitCast(@as(u17, @truncate(iw))))));
    const c13: u32 = @bitCast(@as(i32, @as(i13, @bitCast(@as(u13, @truncate(iw))))));
    const cond = iw & 0xF000_0000;
    const m: u32 = 1 << 25;
    const sub_op: u32 = 0b0001 << 21;
    const add_op: u32 = 0b0011 << 21;
    const and_op: u32 = 0b1101 << 21;
    const imm_mode: u32 = 0x30; // c[R0]
    const mem_mode: u32 = 0x70; // @c[R0]
    return switch (cmd) {
        8 => .{ .iw = cond | x << 14 | imm_mode << 7, .field = 1, .c = c17 }, // MOVE Rx, c
        9 => .{ .iw = cond | m | sub_op | x << 7 | imm_mode, .field = 2, .c = c17 }, // SUB[M] R0, Rx, c
        10 => .{ .iw = cond | mem_mode << 14 | x << 7, .field = 0, .c = c17 }, // MOVE @c, Rx
        11 => .{ .iw = cond | x << 14 | mem_mode << 7, .field = 1, .c = c17 }, // MOVE Rx, @c
        12 => .{ .iw = cond | m | x << 14 | mem_mode << 7, .field = 1, .c = c17 }, // MOVE[M] Rx, @c
        13 => .{ .iw = cond | m | and_op | x << 7 | imm_mode, .field = 2, .c = c17 }, // AND[M] R0, Rx, c
        16 => .{ .iw = cond | add_op | x << 14 | y << 7 | imm_mode, .field = 2, .c = c13 }, // ADD Rx, Ry, c
        17 => .{ .iw = cond | and_op | x << 14 | y << 7 | imm_mode, .field = 2, .c = c13 }, // AND Rx, Ry, c
        18 => .{ .iw = cond | (mem_mode | y) << 14 | x << 7, .field = 0, .c = c13 }, // MOVE @c[Ry], Rx
        19 => .{ .iw = cond | x << 14 | (mem_mode | y) << 7, .field = 1, .c = c13 }, // MOVE Rx, @c[Ry]
        20 => .{ // a shift of Rx, Ry by the count in bits 7..0
            .iw = cond | 0b10 << 26 | ((iw >> 8) & 1) << 25 | ((iw >> 9) & 0xF) << 21 |
                x << 14 | y << 7 | imm_mode,
            .field = 2,
            .c = iw & 0xFF,
        },
        else => null,
    };
}

/// The host's clock for the microsecond counter (DEVICES §3): the host's
/// monotonic time, without its sleep, while the processor runs. The run
/// loop starts it and stops it, `Cpu.step` stops it at a halt, and
/// `Cpu.reset` sets it to 0 and stops it.
pub const Clock = struct {
    io: std.Io,
    /// The nanoseconds counted before `since`.
    ns: u64 = 0,
    /// The host's time from which the clock counts on, or null while it
    /// is stopped.
    since: ?i96 = null,

    fn hostNs(self: *const Clock) i96 {
        return std.Io.Timestamp.now(self.io, .awake).toNanoseconds();
    }

    /// Count on from now, if stopped.
    pub fn start(self: *Clock) void {
        if (self.since == null) self.since = self.hostNs();
    }

    /// Stop counting, if counting.
    pub fn stop(self: *Clock) void {
        if (self.since) |t| self.ns +%= elapsed(t, self.hostNs());
        self.since = null;
    }

    pub fn reset(self: *Clock) void {
        self.ns = 0;
        self.since = null;
    }

    /// The microseconds counted until now.
    pub fn micros(self: *const Clock) u64 {
        const ns = if (self.since) |t| self.ns +% elapsed(t, self.hostNs()) else self.ns;
        return ns / std.time.ns_per_us;
    }

    /// The nanoseconds from `t` to `now`, 0 if the host's clock went back.
    fn elapsed(t: i96, now: i96) u64 {
        return if (now > t) @truncate(@as(u96, @intCast(now - t))) else 0;
    }
};

/// The clock of the time of day (DEVICES §10), at words 6-9 of the
/// performance counters. `Cpu.reset`, the reset of a start, leaves it:
/// only the start of the emulator, the reset of the system, sets it.
pub const Tod = struct {
    /// The host's clock of the time of day, or null to count one
    /// microsecond per step (`--step-time`, and the unit tests).
    io: ?std.Io = null,
    /// Without the host's clock, the microseconds since the epoch. With
    /// it, what to add to the host's time to get them.
    us: i128 = 0,
    set: bool = false,
    /// The seconds at the last read of `CLOCK_USEC`.
    snap: u64 = 0,
    /// The seconds that the next write of `CLOCK_USEC` sets.
    stage: u64 = 0,

    /// The microseconds in 2^64 seconds, at which the clock wraps.
    const wrap: i128 = (@as(i128, 1) << 64) * std.time.us_per_s;

    /// Read the host's clock, which knows the time, so "set" is 1.
    pub fn useHost(self: *Tod, io: std.Io) void {
        self.io = io;
        self.us = 0;
        self.set = true;
    }

    fn hostUs(io: std.Io) i128 {
        return @divFloor(@as(i128, std.Io.Timestamp.now(io, .real).toNanoseconds()), std.time.ns_per_us);
    }

    /// The microseconds since the epoch, modulo 2^64 seconds.
    fn now(self: Tod) u128 {
        const t = if (self.io) |io| hostUs(io) + self.us else self.us;
        return @intCast(@mod(t, wrap));
    }

    /// Count `n` steps, as microseconds, without the host's clock. `now`
    /// wraps the sum, so a step spends no division here.
    pub fn tick(self: *Tod, n: u64) void {
        if (self.io == null) self.us += n;
    }

    /// The value a data read of word `i` returns, with its side effect: a
    /// read of word 0 takes the time once, so the microseconds it returns
    /// and the seconds it snapshots are of one instant (DEVICES §10).
    pub fn read(self: *Tod, i: u2) u32 {
        if (i != 0) return self.peek(i);
        const t = self.now();
        self.snap = @truncate(t / std.time.us_per_s);
        return @intCast(t % std.time.us_per_s);
    }

    /// The value of word `i`, without the side effect of a read.
    pub fn peek(self: Tod, i: u2) u32 {
        return switch (i) {
            0 => @intCast(self.now() % std.time.us_per_s),
            1 => @truncate(self.snap),
            2 => @truncate(self.snap >> 32),
            3 => @intFromBool(self.set),
        };
    }

    pub fn write(self: *Tod, i: u2, value: u32) void {
        switch (i) {
            0 => {
                const t = @as(i128, self.stage) * std.time.us_per_s + @min(value, 999_999);
                self.us = if (self.io) |io| t - hostUs(io) else t;
                self.set = true;
            },
            1 => self.stage = (self.stage & 0xFFFFFFFF_00000000) | value,
            2 => self.stage = (@as(u64, value) << 32) | (self.stage & 0xFFFFFFFF),
            3 => self.set = false,
        }
    }
};

/// The word of the clock of the time of day that `addr` names, if it
/// names one.
fn todWord(addr: u32) ?u2 {
    return if (addr -% perf_base -% 6 < 4) @truncate(addr -% perf_base -% 6) else null;
}

/// The word of the performance counters that `addr` names, if it names one.
fn perfWord(addr: u32) ?u6 {
    return if (addr -% perf_base < 64) @truncate(addr -% perf_base) else null;
}

/// The frame counter (DEVICES §1.11), at the first of the words kept for
/// video.
pub const frame_addr: u32 = io_base + 0x10;

/// The steps a second of `--step-time` without `--step-rate`, one a
/// microsecond (DEVICES §3).
pub const default_step_rate: u32 = 1_000_000;

/// The microseconds of a frame, when the frame counter counts them.
pub const frame_us = 16667;

/// The keys held down (DEVICES §14), in the block for input below the
/// block for video: 8 words of 32 keys each, by USB HID usage ID, and the
/// signature after them. All 9 words are read-only.
pub const keys_base: u32 = 0xFFFC_0000;
pub const key_words = 8;
pub const keys_signature: u32 = 0x4B45_5953;

/// The two joysticks (DEVICES §14), a word each in the block for input,
/// with a bit for each of the 5 switches that is held: up, down, left,
/// right, and fire. The signature is after them. All 3 are read-only.
pub const joys_base: u32 = keys_base + 0x10;
pub const joy_words = 2;
pub const joys_signature: u32 = 0x4A4F_5953;
pub const joy_mask: u32 = 0x1F;
pub const joy_up: u32 = 1 << 0;
pub const joy_down: u32 = 1 << 1;
pub const joy_left: u32 = 1 << 2;
pub const joy_right: u32 = 1 << 3;
pub const joy_fire: u32 = 1 << 4;

/// A word of the block for input that is a device.
const InputWord = union(enum) {
    keys: u3,
    keys_signature,
    joy: u1,
    joys_signature,

    /// The one that `addr` names, if it names one.
    fn of(addr: u32) ?InputWord {
        return switch (addr -% keys_base) {
            0...key_words - 1 => |i| .{ .keys = @intCast(i) },
            key_words => .keys_signature,
            joys_base - keys_base...joys_base - keys_base + joy_words - 1 => |i| .{ .joy = @intCast(i - (joys_base - keys_base)) },
            joys_base - keys_base + joy_words => .joys_signature,
            else => null,
        };
    }
};

/// The word of the performance counters of `TIME_SKIP`, 0xFFFFFF5F (DEVICES §3).
const time_skip_word: u6 = 0x1F;

/// Whether word `i` of the performance counters belongs to a clock-driven
/// counter, the cycle counter, the microsecond counter, or the clock of
/// the time of day, or is `RANDOM`, which `--no-cycle-counter` turns into
/// memory.
fn clockWord(i: u6) bool {
    return i < 2 or (i >= 4 and i <= 9) or i == random_word;
}

/// The word of the performance counters of `RANDOM`, 0xFFFFFF52 (DEVICES §15).
const random_word: u6 = 0x12;
pub const random_addr: u32 = perf_base + random_word;

/// The seed of the words of `RANDOM` with `--step-time`, "NICERAND".
pub const random_seed: u64 = 0x4E49_4345_5241_4E44;

/// The word of `RANDOM` with `--step-time` (DEVICES §15): a function of the
/// steps since the emulator started and of the data reads of the step
/// before the read, k. SplitMix64's mixer of seed + (16·steps + k)·γ, its
/// low 32 bits, and 1 for 0. emulator/test/randomword.py computes the same.
pub fn stepRandom(steps: u64, k: u8) u32 {
    var z = random_seed +% (steps *% 16 +% k) *% 0x9E37_79B9_7F4A_7C15;
    z = (z ^ (z >> 30)) *% 0xBF58_476D_1CE4_E5B9;
    z = (z ^ (z >> 27)) *% 0x94D0_49BB_1331_11EB;
    z ^= z >> 31;
    const w: u32 = @truncate(z);
    return if (w == 0) 1 else w;
}

/// The first of the 16 words of the SD card controller (DEVICES §5).
pub const sd_base: u32 = io_base + 0xA0;

/// The block of the SD card's buffer (DEVICES §5): its 128 words, in the
/// block for storage outside the I/O range. `SD_BUFFER` reads the address.
pub const sd_block: u32 = 0xFFFB_0000;

/// The bytes of a sector.
pub const sector_bytes = 512;

/// A card's image: its sectors, which the host reads and writes. A read or
/// write returns false if the host failed.
pub const Image = struct {
    ctx: *anyopaque,
    /// The number of the last sector, as `SD_LAST` reads it, so that 2^32
    /// sectors fit.
    last: u32,
    write_protected: bool,
    read_fn: *const fn (ctx: *anyopaque, lba: u32, bytes: *[sector_bytes]u8) bool,
    write_fn: *const fn (ctx: *anyopaque, lba: u32, bytes: *const [sector_bytes]u8) bool,
};

/// The SD card controller (DEVICES §5), with 2 slots, as the MEGA65 has. A
/// command ends in the write that starts it, so busy never reads 1.
pub const Sd = struct {
    pub const slots = 2;

    images: [slots]?Image = @splat(null),
    lba: u32 = 0,
    chunk: u4 = 0,
    err: u32 = 0,
    select: u4 = 0,
    /// Whether the selected slot's card has been started up by Init. One
    /// for the controller: a change of slot clears it.
    ready: bool = false,
    /// `SD_LAST` of the card that Init started up.
    last: u32 = 0,
    changed: [slots]bool = @splat(false),
    /// The buffer, 4 bytes of the sector in each word, little-endian.
    buf: [128]u32 = @splat(0),

    const err_no_card = 1;
    const err_not_ready = 2;
    const err_card = 5;
    const err_protected = 6;
    const err_range = 7;

    /// Put the card `image` into `slot`, which sets "changed".
    pub fn insert(self: *Sd, slot: u1, image: Image) void {
        self.images[slot] = image;
        self.changed[slot] = true;
    }

    /// Reset (DEVICES §5). The cards stay, and the buffer keeps what it had,
    /// one of the values that "not defined" allows.
    pub fn reset(self: *Sd) void {
        self.lba = 0;
        self.chunk = 0;
        self.err = 0;
        self.select = 0;
        self.ready = false;
        self.last = 0;
        for (&self.changed, self.images) |*c, im| c.* = im != null;
    }

    /// The card in the selected slot, if any.
    fn card(self: Sd) ?Image {
        return if (self.select < slots) self.images[self.select] else null;
    }

    fn status(self: Sd) u32 {
        const c = self.card() orelse return @as(u32, @intFromBool(self.err != 0)) << 1;
        var st: u32 = 1 << 2;
        if (self.err != 0) st |= 1 << 1;
        if (self.ready) st |= 1 << 3 | 2 << 8;
        if (self.changed[self.select]) st |= 1 << 4;
        if (c.write_protected) st |= 1 << 5;
        return st;
    }

    /// The value a data read of word `i` returns. Reads have no side effect.
    pub fn read(self: Sd, i: u4) u32 {
        return switch (i) {
            0 => self.status(),
            1 => self.lba,
            2 => self.chunk,
            3 => self.err,
            4 => self.select,
            5 => if (self.ready) self.last else 0,
            6 => slots,
            7 => sd_block,
            else => self.buf[@as(u7, self.chunk) * 8 + (i - 8)],
        };
    }

    /// A write of `value` to word `i`.
    pub fn write(self: *Sd, i: u4, value: u32) void {
        switch (i) {
            0 => self.command(@truncate(value)),
            1 => self.lba = value,
            2 => self.chunk = @truncate(value),
            4 => {
                const s: u4 = @truncate(value);
                if (s != self.select) self.ready = false;
                self.select = s;
            },
            3, 5, 6, 7 => {},
            else => self.buf[@as(u7, self.chunk) * 8 + (i - 8)] = value,
        }
    }

    /// Run command `cmd` to its end, with the checks in the order of DEVICES §5.
    fn command(self: *Sd, cmd: u4) void {
        if (cmd > 2) return;
        const c = self.card() orelse {
            self.err = err_no_card;
            return;
        };
        if (cmd == 0) {
            self.changed[self.select] = false;
            self.ready = true;
            self.last = c.last;
            self.err = 0;
            return;
        }
        if (!self.ready) {
            self.err = err_not_ready;
            return;
        }
        if (self.lba > self.last) {
            self.err = err_range;
            return;
        }
        var bytes: [sector_bytes]u8 = undefined;
        if (cmd == 1) {
            if (!c.read_fn(c.ctx, self.lba, &bytes)) {
                self.err = err_card;
                return;
            }
            for (&self.buf, 0..) |*w, n| w.* = std.mem.readInt(u32, bytes[4 * n ..][0..4], .little);
        } else {
            if (c.write_protected) {
                self.err = err_protected;
                return;
            }
            for (self.buf, 0..) |w, n| std.mem.writeInt(u32, bytes[4 * n ..][0..4], w, .little);
            if (!c.write_fn(c.ctx, self.lba, &bytes)) {
                self.err = err_card;
                return;
            }
        }
        self.err = 0;
    }
};

/// The word of the SD card controller that `addr` names, if it names one.
fn sdWord(addr: u32) ?u4 {
    return if (addr -% sd_base < 16) @truncate(addr -% sd_base) else null;
}

/// The word of the SD card's buffer that `addr` names in its block, if it
/// names one. A command ends in the write that starts it, so the block is
/// never written while busy.
fn sdBlockWord(addr: u32) ?u7 {
    return if (addr -% sd_block < 128) @truncate(addr -% sd_block) else null;
}

/// The first of the 16 words of the network station (DEVICES §6).
pub const net_base: u32 = io_base + 0xB0;

/// The network station (DEVICES §6). The emulator has no Ethernet: the
/// addresses are registers that keep what a program writes, the counts
/// read 0, and the debug link sets the status word. Only a reset of the
/// system sets the addresses, and the emulator's is its launch, so a
/// start of the processor leaves the station as it is.
pub const Net = struct {
    ip: u32 = 0,
    /// The MAC address 02:4E:49:43:45:00, the first two bytes here.
    mac_hi: u16 = 0x024E,
    mac_lo: u32 = 0x4943_4500,
    /// `NET_STATUS`: bit 31 while a host is connected to the link, and
    /// the link's TCP port in bits 15..0. 0 without --link.
    status: u32 = 0,

    pub const connected: u32 = 1 << 31;

    /// The value a data read of word `i` returns. Reads have no side effect.
    pub fn read(self: Net, i: u4) u32 {
        return switch (i) {
            0 => self.ip,
            1 => self.mac_hi,
            2 => self.mac_lo,
            6 => self.status,
            else => 0, // the counts, and the unused words
        };
    }

    /// A write of `value` to word `i`. The other words ignore it.
    pub fn write(self: *Net, i: u4, value: u32) void {
        switch (i) {
            0 => self.ip = value,
            1 => self.mac_hi = @truncate(value),
            2 => self.mac_lo = value,
            else => {},
        }
    }
};

/// The word of the network station that `addr` names, if it names one.
fn netWord(addr: u32) ?u4 {
    return if (addr -% net_base < 16) @truncate(addr -% net_base) else null;
}

/// The word of the port for Ethernet frames (DEVICES §7) that `addr`
/// names, if it names one.
fn ethWord(addr: u32) ?u4 {
    return if (addr -% eth_zig.base < 16) @truncate(addr -% eth_zig.base) else null;
}

/// The watchpoints of the debug link (doc/DEBUG.md §6). The link sets the
/// enable bits and the addresses. Each data access of a step (§8.2) is
/// checked against them, and the link stops the processor after a step
/// that hit one.
pub const Watch = struct {
    pub const count = 4;
    /// Bit 2i enables the reads of watchpoint i, and bit 2i + 1 its writes.
    en: u32 = 0,
    addr: [count]u32 = @splat(0),
    /// The watchpoints that the current step hit, a bit each.
    hits: u4 = 0,
    /// R15 at the start of the current step: the address of its
    /// instruction.
    pc: u32 = 0,

    fn check(self: *Watch, addr: u32, write: bool) void {
        if (self.en == 0) return;
        for (self.addr, 0..) |a, i| {
            const bit: u5 = @intCast(2 * i + @intFromBool(write));
            if (self.en >> bit & 1 == 1 and a == addr) self.hits |= @as(u4, 1) << @intCast(i);
        }
    }

    /// The lowest watchpoint that the step hit, if any.
    pub fn lowest(self: Watch) ?u8 {
        if (self.hits == 0) return null;
        return @ctz(self.hits);
    }
};

pub const Cpu = struct {
    /// R0..R15. Write them through `setReg`, which applies the rules for R0
    /// and R14 (§4.3), so that a read needs none: R0 holds 0, and bit 24
    /// of R14 is 1. `reset` sets them so, and only R15 is written beside
    /// `setReg`.
    regs: [16]u32,
    mem: Memory,

    /// The hidden state of §1.4: `halted`, with the reason.
    halt_reason: HaltReason,
    /// The wait steps that a write of `TIME_SKIP` left to count, without a
    /// clock (`--step-time`, DEVICES §3). Not hidden state of §1.4: a
    /// board has no such write.
    time_skip: u64,
    /// The steps a second of the steps' time, without a clock: the
    /// microsecond counter counts 10⁶ / `step_rate` a step (`--step-rate`,
    /// DEVICES §3). Not 0, and 32 bits, so that the wait steps of every
    /// skip fit 64 bits.
    step_rate: u32,

    /// When set, `step` writes one line per instruction here.
    trace: ?*std.Io.Writer,
    /// The last memory write, for the trace.
    last_write: ?struct { addr: u32, value: u32 },
    /// The read counter at `counter_addr`.
    read_count: u32,
    /// When set, a write to `console_addr` writes its low byte here
    /// instead of to memory. This device belongs to the emulator, not to
    /// the ISA (§8.3).
    console: ?*std.Io.Writer,
    /// Flush `console` after each byte, so that a terminal shows the output
    /// at once and a Ctrl-C does not lose it.
    console_flush: bool,
    /// When set, a data read of `console_addr` takes the next byte from
    /// here and returns it with `console_byte`, returns 0 while no byte is
    /// waiting, or returns `console_end` once the input has ended. Unset, as
    /// in most unit tests, the read falls through to memory, like any other
    /// word.
    input: ?Input,
    /// The math unit at `mpu_base`.
    mpu: Mpu,
    /// The floating-point unit at `fpu_base`.
    fpu: fpu_zig.Fpu,
    /// When false, the eight words of the FPU are ordinary memory
    /// (`--no-fpu`).
    fpu_enabled: bool,
    /// The sound at `opm_zig.base` (DEVICES §12).
    sound: opm_zig.Sound,
    /// The sample player among the sound's words (DEVICES §12.7).
    pcm: pcm_zig.Player,
    /// When false, the eight words of the sound are ordinary memory
    /// (`--no-sound`).
    sound_enabled: bool,
    /// The host's time for the sound, which runs while the processor is
    /// held, paused, or halted, or null to take the microseconds of the
    /// steps (`--step-time`, and the unit tests).
    sound_io: ?std.Io,
    sound_start_ns: i96,
    /// The time, in microseconds, up to which the sound has computed its
    /// samples.
    sound_us: u64,
    /// The frames that the window has drawn, which the frame counter
    /// reads when `window_frames` is set (DEVICES §1.11).
    frames: u32,
    /// The keys held down (DEVICES §14), which the window keeps, bit
    /// `n mod 32` of word `n / 32` for key n. A reset leaves them.
    keys: [key_words]u32,
    /// The keys held down by the file of `--keys`, or with `--link` by the
    /// host, apart from the window's, so that the window's loss of the
    /// focus leaves them. A read returns both, ORed (DEVICES §14.2).
    host_keys: [key_words]u32,
    /// The switches of the joysticks that are held (DEVICES §14), which
    /// the window keeps from the game controllers. A reset leaves them.
    joys: [joy_words]u32,
    /// The switches held by the file of `--keys`, or with `--link` by the
    /// host. A read returns both, ORed.
    host_joys: [joy_words]u32,
    /// When false, the keys, the joysticks, and their signatures are
    /// ordinary memory (`--no-keys`).
    keys_enabled: bool,
    /// Whether the frame counter counts the window's frames, with
    /// `--window` and the host's time, or the microsecond counter's time.
    window_frames: bool,
    /// The performance counters at `perf_base`.
    perf: Perf,
    /// The clock of the time of day, inside them, which `reset` leaves alone.
    tod: Tod,
    /// The host's source of random numbers for `RANDOM`, or null for the
    /// words of `stepRandom` (`--step-time`, and the unit tests).
    random_io: ?std.Io,
    /// The steps since the emulator started, a wait step of a skip
    /// included, for `stepRandom`. `reset` leaves them (DEVICES §15).
    random_steps: u64,
    /// The data reads of the current step so far.
    step_reads: u8,
    /// The SD card controller at `sd_base`.
    sd: Sd,
    /// The network station at `net_base`, which `reset` leaves alone.
    net: Net,
    /// The port for Ethernet frames at `eth_zig.base`.
    eth: eth_zig.Eth,
    /// The host's clock for the microsecond counter, or null to count one
    /// microsecond per step (`--step-time`, and the unit tests).
    clock: ?*Clock,
    /// When false, `CYCLE_LO` and `CYCLE_HI` are ordinary memory
    /// (`--no-cycle-counter`). The emulator counts steps where an FPGA core
    /// counts clock cycles, so a comparison of their traces must leave the
    /// cycle counter out. The instruction counter stays.
    cycle_counter: bool,
    /// Set by the debug link when a hold, a start, or a pause request ends
    /// a console read that waits (DEBUG.md §6, §7). The rest of the step
    /// then writes no memory and no trace line. The run loop clears it
    /// after the step.
    stopped: bool,
    /// The watchpoints of the debug link, and what the current step hit.
    watch: Watch,
    /// The idle reads so far: console reads that found no byte, and reads
    /// of `TIME_LO` and of the frame counter. A program that makes them in
    /// a loop waits for a key or for a time, and the run loop of the window
    /// sleeps in such a loop (DEVICES §1.6). Only the differences of the
    /// counts matter, so a reset leaves them.
    idle_reads: u64,
    /// The reads of `TIME_LO` and of the frame counter among the idle
    /// reads: a loop that makes them waits for a time, which a long sleep
    /// would miss.
    time_reads: u64,
    /// The writes to a full FIFO of the sound or of its sample player that
    /// have waited for a sample so far (DEVICES §12.3, §12.7), and the
    /// cycles that they waited with the steps' time, which are no steps
    /// (§3). A run loop that keeps the pace of `--speed` looks after each:
    /// it counts the cycles as it counts steps, and a wait in the host's
    /// time tells it that the run is not behind. Only the differences
    /// matter, so a reset leaves them.
    waits: u64,
    wait_cycles: u64,
    /// The stack (`--stack`): R13 after the first step that changed it,
    /// or null before one, and the lowest value it has had since. R13 is
    /// SP by software convention only (§9.1), and 0 after reset, so the
    /// count starts at its first change. Tracking costs a compare per
    /// step, about what a test of the option would, so it is always on.
    sp_first: ?u32,
    sp_low: u32,

    /// A processor after reset (§8.1), with empty memory allocated from `gpa`.
    pub fn init(gpa: std.mem.Allocator) Cpu {
        var cpu: Cpu = .{
            .regs = undefined,
            .mem = .init(gpa),
            .halt_reason = .none,
            .time_skip = 0,
            .step_rate = default_step_rate,
            .trace = null,
            .last_write = null,
            .read_count = 0,
            .console = null,
            .console_flush = false,
            .input = null,
            .mpu = .{},
            .fpu = .{},
            .fpu_enabled = true,
            .sound = .{},
            .pcm = .{},
            .sound_enabled = true,
            .sound_io = null,
            .sound_start_ns = 0,
            .sound_us = 0,
            .frames = 0,
            .keys = @splat(0),
            .host_keys = @splat(0),
            .joys = @splat(0),
            .host_joys = @splat(0),
            .keys_enabled = true,
            .window_frames = false,
            .perf = .{},
            .tod = .{},
            .random_io = null,
            .random_steps = 0,
            .step_reads = 0,
            .sd = .{},
            .net = .{},
            .eth = .{},
            .clock = null,
            .cycle_counter = true,
            .stopped = false,
            .watch = .{},
            .idle_reads = 0,
            .time_reads = 0,
            .waits = 0,
            .wait_cycles = 0,
            .sp_first = null,
            .sp_low = 0,
        };
        cpu.reset();
        return cpu;
    }

    pub fn deinit(self: *Cpu) void {
        self.mem.deinit();
    }

    /// What the station of the Ethernet frames needs of its registers
    /// (DEVICES §6, §7).
    pub fn station(self: *const Cpu) eth_zig.Station {
        return .{
            .ip = self.net.ip,
            .mac = @as(u48, self.net.mac_hi) << 32 | self.net.mac_lo,
            .tcp_port = @truncate(self.net.status),
        };
    }

    /// A frame from the host, from a UDP socket, arrives at the station.
    pub fn receiveFrame(self: *Cpu, frame: []const u8) void {
        self.eth.receive(frame, self.station());
    }

    pub fn reset(self: *Cpu) void {
        self.regs = @splat(0);
        self.regs[14] = one_bit;
        self.halt_reason = .none;
        self.time_skip = 0;
        self.mpu = .{};
        self.fpu = .{};
        self.perf = .{};
        self.sound.reset();
        self.pcm.reset();
        self.sound_us = self.soundNow();
        self.sp_first = null;
        self.sp_low = 0;
        self.sd.reset();
        self.eth.reset();
        if (self.clock) |c| c.reset();
    }

    pub fn halted(self: *const Cpu) bool {
        return self.halt_reason != .none;
    }

    /// Take the sound's time from the host's monotonic clock, from now
    /// (DEVICES §12.3).
    pub fn useHostSound(self: *Cpu, io: std.Io) void {
        self.sound_io = io;
        self.sound_start_ns = std.Io.Timestamp.now(io, .awake).toNanoseconds();
        self.sound_us = 0;
    }

    /// The sound's time in microseconds: the host's since `useHostSound`,
    /// or that of the steps.
    fn soundNow(self: *const Cpu) u64 {
        const io = self.sound_io orelse return self.perf.micros;
        const ns = std.Io.Timestamp.now(io, .awake).toNanoseconds() - self.sound_start_ns;
        return if (ns > 0) @intCast(@divFloor(ns, std.time.ns_per_us)) else 0;
    }

    /// Compute the samples of the sound, and play those of the sample
    /// player, up to now (DEVICES §12.3, §12.7).
    pub fn syncSound(self: *Cpu) void {
        const now = self.soundNow();
        if (now > self.sound_us) {
            self.sound.advance(now - self.sound_us);
            self.pcm.advance(now - self.sound_us);
        }
        self.sound_us = now;
    }

    /// Count `k` cycles of the steps' time in the microsecond counter, and
    /// in the clock of the time of day: at `step_rate` N, the counter reads
    /// C·10⁶ / N after C cycles, rounded down (DEVICES §3). `k` is 1, or
    /// the steps of a skip or of a wait at a full FIFO, those of less than
    /// 2³² microseconds, so its microseconds fit 64 bits.
    fn countMicros(self: *Cpu, k: u64) void {
        if (self.step_rate == default_step_rate) {
            self.perf.micros +%= k;
            self.tod.tick(k);
            return;
        }
        const t = @as(u128, self.perf.micros_part) + @as(u128, k) * std.time.us_per_s;
        const us: u64 = @intCast(t / self.step_rate);
        self.perf.micros_part = @intCast(t % self.step_rate);
        self.perf.micros +%= us;
        self.tod.tick(us);
    }

    /// Count the cycle of a step, as `countMicros(1)` does. At a rate
    /// above 10⁶ a cycle is at most one microsecond, so the count needs
    /// no division, of 128 bits there, which is long beside a step.
    inline fn countCycle(self: *Cpu) void {
        if (self.step_rate == default_step_rate) {
            self.perf.micros +%= 1;
            self.tod.tick(1);
        } else if (self.step_rate > default_step_rate) {
            const part = self.perf.micros_part + std.time.us_per_s;
            if (part >= self.step_rate) {
                self.perf.micros_part = part - self.step_rate;
                self.perf.micros +%= 1;
                self.tod.tick(1);
            } else {
                self.perf.micros_part = part;
            }
        } else {
            self.countMicros(1);
        }
    }

    /// The wait steps of a write of M to `TIME_SKIP`: those of M
    /// microseconds at `step_rate`, M·N / 10⁶, rounded up (DEVICES §3).
    /// M and N are below 2³², so M·N + 10⁶ is below 2⁶⁴.
    pub fn skipSteps(self: *const Cpu, m: u32) u64 {
        return (@as(u64, m) * self.step_rate + std.time.us_per_s - 1) / std.time.us_per_s;
    }

    /// With the steps' time, wait cycles until the microsecond counter has
    /// counted `k` more, as those of a skip of `TIME_SKIP` (§3): k at a
    /// rate of 10⁶, and k·N / 10⁶ at a rate N, less what the counter has
    /// counted toward the next.
    fn waitSteps(self: *Cpu, k: u64) void {
        if (k == 0) return;
        const need = @as(u128, k) * self.step_rate - self.perf.micros_part;
        const c: u64 = @intCast((need + std.time.us_per_s - 1) / std.time.us_per_s);
        self.perf.cycles +%= c;
        self.wait_cycles +%= c;
        self.countMicros(c);
    }

    /// A write to the sound's FIFO when it is full waits for the next
    /// sample (DEVICES §12.3). With the steps' time, the wait is wait
    /// steps, as those of a skip of `TIME_SKIP` (§3); with the host's,
    /// it is the host's time. Either is counted for a run loop that keeps
    /// a pace (`waits`).
    fn waitForSound(self: *Cpu) void {
        self.syncSound();
        if (!self.sound.full()) return;
        self.waits +%= 1;
        while (self.sound.full()) {
            if (self.sound_io == null) self.waitSteps(self.sound.microsToSample());
            self.syncSound();
        }
    }

    /// The same for the sample player's FIFO, while it plays (DEVICES
    /// §12.7). A write to its full FIFO while it is stopped is dropped.
    fn waitForPcm(self: *Cpu) void {
        self.syncSound();
        if (!self.pcm.holds()) return;
        self.waits +%= 1;
        while (self.pcm.holds()) {
            if (self.sound_io == null) self.waitSteps(self.pcm.microsToSample());
            self.syncSound();
        }
    }

    /// The sound's word `i`, read: the synthesizer's or the player's.
    fn readSound(self: *const Cpu, i: u3) u32 {
        return switch (i) {
            2...4 => self.pcm.read(@intCast(i - 2)),
            else => self.sound.read(i),
        };
    }

    /// The word of the keys or the joysticks that `addr` names, if it
    /// names one and they are a device, not memory (`--no-keys`).
    fn inputDevice(self: *const Cpu, addr: u32) ?InputWord {
        return if (self.keys_enabled) InputWord.of(addr) else null;
    }

    /// A write of the debug link to `addr`: whether it set a word of the
    /// keys or a joystick that the host holds (DEVICES §14.1). A program's
    /// write there is ignored, and so is one of the link to a signature.
    pub fn writeHostKeys(self: *Cpu, addr: u32, value: u32) bool {
        switch (self.inputDevice(addr) orelse return false) {
            .keys => |i| self.host_keys[i] = value,
            .joy => |i| self.host_joys[i] = value & joy_mask,
            .keys_signature, .joys_signature => return false,
        }
        return true;
    }

    /// Release the keys and the joysticks that the host holds.
    pub fn releaseHostKeys(self: *Cpu) void {
        self.host_keys = @splat(0);
        self.host_joys = @splat(0);
    }

    /// A word of the keys or the joysticks, or a signature (DEVICES
    /// §14.1).
    fn inputRead(self: *const Cpu, word: InputWord) u32 {
        return switch (word) {
            .keys => |i| self.keys[i] | self.host_keys[i],
            .keys_signature => keys_signature,
            .joy => |i| self.joys[i] | self.host_joys[i],
            .joys_signature => joys_signature,
        };
    }

    /// The word of the sound that `addr` names, if it names one and the
    /// sound is a device, not memory (`--no-sound`).
    fn soundDevice(self: *const Cpu, addr: u32) ?u3 {
        return if (self.sound_enabled and addr -% opm_zig.base < 8) @truncate(addr -% opm_zig.base) else null;
    }

    pub inline fn getReg(self: *const Cpu, r: u4) u32 {
        return self.regs[r];
    }

    pub inline fn setReg(self: *Cpu, r: u4, value: u32) void {
        switch (r) {
            0 => {},
            14 => self.regs[14] = value | one_bit,
            else => self.regs[r] = value,
        }
    }

    /// A data read by the processor (§8.2). The tests are in the order of
    /// how often a program reads there: the memory below the byte windows,
    /// a byte window, and the memory below the I/O range, where the screen
    /// is, and in it the two blocks of the devices.
    pub fn read(self: *Cpu, addr: u32) u32 {
        if (addr < plain_end) return self.mem.read(addr);
        if (window(addr)) |n| return windowRead(n, addr, self.mem.read(windowWord(addr)));
        if (addr >= io_base) return self.readIo(addr);
        if (sdBlockWord(addr)) |i| return self.sd.buf[i];
        if (self.inputDevice(addr)) |w| return self.inputRead(w);
        return self.mem.read(addr);
    }

    /// A data read of the I/O range (§8.3): of a device, or of a word
    /// that is memory.
    fn readIo(self: *Cpu, addr: u32) u32 {
        if (addr == console_addr) {
            if (self.input) |in| {
                // Show a prompt before waiting for the input that answers it.
                if (self.console) |w| w.flush() catch {};
                switch (in.next()) {
                    .byte => |b| return console_byte | b,
                    .none => {
                        self.idle_reads +%= 1;
                        return 0;
                    },
                    .end => return console_end,
                }
            }
        }
        if (addr == counter_addr) {
            const n = self.read_count;
            self.read_count +%= 1;
            return n;
        }
        if (mpuWord(addr)) |i| return self.mpu.read(i);
        if (self.fpuDevice(addr)) |i| return self.fpu.read(i);
        if (self.soundDevice(addr)) |i| {
            self.syncSound();
            return self.readSound(i);
        }
        if (self.todDevice(addr)) |i| return self.tod.read(i);
        if (self.randomDevice(addr)) return self.randomRead(self.step_reads);
        if (self.frameDevice(addr)) {
            self.idle_reads +%= 1;
            self.time_reads +%= 1;
            return self.frameCount();
        }
        if (self.perfDevice(addr)) |i| {
            if (i == 4) {
                self.idle_reads +%= 1;
                self.time_reads +%= 1;
                if (self.clock) |c| self.perf.micros = c.micros();
            }
            return self.perf.read(i);
        }
        if (sdWord(addr)) |i| return self.sd.read(i);
        if (netWord(addr)) |i| return self.net.read(i);
        if (ethWord(addr)) |i| return self.eth.read(i);
        return self.mem.read(addr);
    }

    /// The word of the FPU that `addr` names, if it names one and the FPU
    /// is a device, not memory (`--no-fpu`).
    fn fpuDevice(self: *const Cpu, addr: u32) ?u3 {
        return if (self.fpu_enabled and addr -% fpu_base < 8) @truncate(addr -% fpu_base) else null;
    }

    /// The word of the clock of the time of day that `addr` names, if it
    /// names one and it is a device, not memory (`--no-cycle-counter`).
    fn todDevice(self: *const Cpu, addr: u32) ?u2 {
        return if (self.cycle_counter) todWord(addr) else null;
    }

    /// Whether `addr` is `RANDOM`, and it is a device, not memory
    /// (`--no-cycle-counter`).
    fn randomDevice(self: *const Cpu, addr: u32) bool {
        return self.cycle_counter and addr == random_addr;
    }

    /// A word of `RANDOM` (DEVICES §15): from the host's source, or with
    /// `--step-time` that of the current step after `k` data reads.
    fn randomRead(self: *const Cpu, k: u8) u32 {
        const io = self.random_io orelse return stepRandom(self.random_steps, k);
        while (true) {
            var b: [4]u8 = undefined;
            io.random(&b);
            const w = std.mem.readInt(u32, &b, .little);
            if (w != 0) return w;
        }
    }

    /// Whether `addr` is the frame counter, and it is a device: it counts
    /// with the clock, which `--no-cycle-counter` turns into memory.
    fn frameDevice(self: *const Cpu, addr: u32) bool {
        return self.cycle_counter and addr == frame_addr;
    }

    /// The frames of the microsecond counter that `--step-time` counts, as
    /// the frame counter reads them without the window's frames (DEVICES
    /// §1.11), but not wrapped. `--no-cycle-counter` does not change it.
    pub fn stepFrames(self: *const Cpu) u64 {
        return self.perf.micros / frame_us;
    }

    /// The frame counter (DEVICES §1.11): the frames the window has drawn,
    /// or one each `frame_us` of the microsecond counter, read from the
    /// clock without the snapshot of a read of `TIME_LO`.
    fn frameCount(self: *const Cpu) u32 {
        if (self.window_frames) return self.frames;
        const us = if (self.clock) |c| c.micros() else self.perf.micros;
        return @truncate(us / frame_us);
    }

    /// The word of the performance counters that `addr` names, if it names
    /// one that is a device: not a word of the cycle counter or the
    /// microsecond counter when those are switched off.
    fn perfDevice(self: *const Cpu, addr: u32) ?u6 {
        const i = perfWord(addr) orelse return null;
        return if (self.cycle_counter or !clockWord(i)) i else null;
    }

    /// A look at memory from outside the processor, for dumps and tests.
    /// Unlike `read`, it is not an access in the sense of §8.2, so once
    /// devices are mapped it must not trigger their side effects.
    pub fn peek(self: *const Cpu, addr: u32) u32 {
        if (addr == counter_addr) return self.read_count;
        if (mpuWord(addr)) |i| return self.mpu.read(i);
        // A read of the FPU has no side effect, so it is its own peek.
        if (self.fpuDevice(addr)) |i| return self.fpu.read(i);
        // The sound as far as it has computed: a peek takes no time.
        if (self.soundDevice(addr)) |i| return self.readSound(i);
        if (self.todDevice(addr)) |i| return self.tod.peek(i);
        // A read of RANDOM has no side effect, so it is its own peek.
        if (self.randomDevice(addr)) return self.randomRead(0);
        if (self.frameDevice(addr)) return self.frameCount();
        if (self.perfDevice(addr)) |i| {
            var p = self.perf;
            if (self.clock) |c| p.micros = c.micros();
            return p.peek(i);
        }
        if (sdWord(addr)) |i| return self.sd.read(i);
        if (sdBlockWord(addr)) |i| return self.sd.buf[i];
        if (netWord(addr)) |i| return self.net.read(i);
        if (ethWord(addr)) |i| return self.eth.read(i);
        if (self.inputDevice(addr)) |w| return self.inputRead(w);
        if (window(addr)) |n| return windowRead(n, addr, self.mem.read(windowWord(addr)));
        return self.mem.read(addr);
    }

    /// A memory write by the processor (§8.2), with the tests in the order
    /// of `read`.
    pub fn write(self: *Cpu, addr: u32, value: u32) Error!void {
        if (self.stopped) return;
        if (addr < plain_end) {
            try self.mem.write(addr, value);
        } else if (window(addr)) |n| {
            const w = windowWord(addr);
            try self.mem.write(w, windowWrite(n, addr, self.mem.read(w), value));
        } else if (addr >= io_base) {
            try self.writeIo(addr, value);
        } else if (sdBlockWord(addr)) |i| {
            self.sd.buf[i] = value;
        } else if (self.inputDevice(addr) == null) {
            // A program cannot write the keys, the joysticks, or a
            // signature.
            try self.mem.write(addr, value);
        }
        self.last_write = .{ .addr = addr, .value = value };
    }

    /// A write to the I/O range (§8.3): to a device, or to a word that is
    /// memory.
    fn writeIo(self: *Cpu, addr: u32, value: u32) Error!void {
        if (addr == console_addr) {
            if (self.console) |w| {
                try w.writeByte(@truncate(value));
                if (self.console_flush) try w.flush();
            }
        }
        if (addr == counter_addr) {
            self.read_count = value;
        } else if (mpuWord(addr)) |i| {
            self.mpu.write(i, value);
        } else if (self.fpuDevice(addr)) |i| {
            self.fpu.write(i, value);
        } else if (self.soundDevice(addr)) |i| {
            // The time up to the write passes at the rate before it.
            self.syncSound();
            switch (i) {
                0 => {
                    self.waitForSound();
                    self.sound.write(i, value);
                },
                2...4 => {
                    if (i == 2) self.waitForPcm();
                    self.pcm.write(@intCast(i - 2), value);
                },
                else => self.sound.write(i, value),
            }
        } else if (self.todDevice(addr)) |i| {
            self.tod.write(i, value);
        } else if (self.frameDevice(addr)) {
            // The frame counter cannot be written.
        } else if (self.perfDevice(addr)) |i| {
            // The counters cannot be written. Without a clock, a write of
            // `TIME_SKIP` skips wait steps (DEVICES §3).
            if (i == time_skip_word and self.clock == null) self.time_skip = self.skipSteps(value);
        } else if (sdWord(addr)) |i| {
            self.sd.write(i, value);
        } else if (netWord(addr)) |i| {
            self.net.write(i, value);
        } else if (ethWord(addr)) |i| {
            self.eth.write(i, value, self.station());
        } else if (addr != console_addr or self.console == null) {
            try self.mem.write(addr, value);
        }
    }

    fn flag(self: *const Cpu, bit: u5) u1 {
        return @truncate(self.getReg(14) >> bit);
    }

    /// Run one instruction, or one wait step of a skip of `TIME_SKIP`. Does
    /// nothing once the processor has halted. Each step counts as one cycle,
    /// and as one microsecond without a clock (DEVICES §3). A halt stops
    /// the clock.
    pub fn step(self: *Cpu) Error!void {
        if (self.halted()) return;
        try self.one();
    }

    /// Make up to `max` steps, each as `step` makes it, and return how
    /// many. They are fewer when the processor halts, and where a run loop
    /// looks at the processor between two steps: after a step that made
    /// an idle read, as the window sleeps in a wait loop (DEVICES §1.6),
    /// after a step that leaves a wait step of a skip due, as a run
    /// counts those at once (`skipWait`), and after a step that waited at
    /// a full FIFO, as the pace of `--speed` looks after each (`waits`).
    /// Not for the debug link when a console read may stop a step, which
    /// then does not count.
    pub fn run(self: *Cpu, max: u64) Error!u64 {
        const idle = self.idle_reads;
        const waits = self.waits;
        var n: u64 = 0;
        while (n < max and !self.halted()) {
            try self.one();
            n += 1;
            if (self.idle_reads != idle or self.time_skip != 0 or self.waits != waits) break;
        }
        return n;
    }

    /// A step of a processor that has not halted, inline in `step` and in
    /// the loop of `run`.
    inline fn one(self: *Cpu) Error!void {
        self.step_reads = 0;
        defer {
            self.perf.cycles +%= 1;
            self.random_steps +%= 1;
            if (self.clock) |c| {
                if (self.halted()) c.stop();
                self.tod.tick(1);
            } else {
                self.countCycle();
            }
        }
        // The registers before the step, all of which only the trace needs.
        var before: [16]u32 = undefined;
        if (self.trace != null) before = self.regs;
        const sp_before = self.regs[13];
        self.last_write = null;
        self.watch.hits = 0;
        self.watch.pc = self.regs[15];

        // DEVICES §3: the rest of a skip of `TIME_SKIP`, a wait step each.
        if (self.time_skip != 0) {
            self.time_skip -= 1;
            return;
        }

        const pc = self.regs[15];
        const ex = try self.execute();
        if (self.stopped) return;
        if (self.regs[13] != sp_before) self.noteSp(self.regs[13]);
        self.perf.instrs +%= 1;
        // The unit tests, built for debugging, check at each step that
        // `execute` tells a jump as `writesR15` does.
        if (builtin.mode == .debug) std.debug.assert(ex.jump == writesR15(ex.iw));
        if (!ex.executed) {
            self.perf.skips +%= 1;
        } else if (ex.jump and !self.halted()) {
            self.perf.jumps +%= 1;
        }
        if (self.trace) |w| try self.traceInstruction(w, pc, ex.iw, ex.executed, before);
    }

    /// Note a new value of R13 for the lowest SP.
    fn noteSp(self: *Cpu, sp: u32) void {
        if (self.sp_first == null) {
            self.sp_first = sp;
            self.sp_low = sp;
        } else if (sp < self.sp_low) {
            self.sp_low = sp;
        }
    }

    /// What a step may change before a console read that waits, with the
    /// counters, which it changes at its end. The debug link
    /// saves it before each step, and puts it back when a pause request
    /// undoes the step (DEBUG.md §7), and puts back the console bytes that
    /// the step took. A step writes no memory and no device before its
    /// reads.
    pub const Saved = struct {
        regs: [16]u32,
        time_skip: u64,
        read_count: u32,
        perf: Perf,
        tod: Tod,
        random_steps: u64,
    };

    pub fn save(self: *const Cpu) Saved {
        return .{
            .regs = self.regs,
            .time_skip = self.time_skip,
            .read_count = self.read_count,
            .perf = self.perf,
            .tod = self.tod,
            .random_steps = self.random_steps,
        };
    }

    pub fn putBack(self: *Cpu, s: Saved) void {
        self.regs = s.regs;
        self.time_skip = s.time_skip;
        self.read_count = s.read_count;
        self.perf = s.perf;
        self.tod = s.tod;
        self.random_steps = s.random_steps;
    }

    /// Whether the next step is a wait step of a skip of `TIME_SKIP`
    /// (DEVICES §3): a skip has steps left.
    pub fn skipStepDue(self: *const Cpu) bool {
        return !self.halted() and self.time_skip != 0;
    }

    /// Run `n` wait steps at once, with the same result as `n` calls of
    /// `step` while `skipStepDue`, no more than the skip has left (DEVICES
    /// §3).
    pub fn skipWait(self: *Cpu, n: u64) void {
        const k = @min(n, self.time_skip);
        self.time_skip -= @intCast(k);
        self.perf.cycles +%= k;
        self.random_steps +%= k;
        if (self.clock == null) self.countMicros(k) else self.tod.tick(k);
    }

    /// A data read of an instruction, which the data read counter counts
    /// once it has returned (DEVICES §3).
    inline fn dataRead(self: *Cpu, addr: u32) u32 {
        const v = self.read(addr);
        self.perf.reads +%= 1;
        self.step_reads +%= 1;
        if (!self.stopped) self.watch.check(addr, false);
        return v;
    }

    /// A destination write, which the store counter counts (DEVICES §3).
    inline fn dataWrite(self: *Cpu, addr: u32, value: u32) Error!void {
        try self.write(addr, value);
        self.perf.stores +%= 1;
        self.watch.check(addr, true);
    }

    /// Fetch and run one instruction (§5). Returns the instruction word, so
    /// that the trace need not read it a second time, whether the
    /// condition was true, and whether the instruction writes R15 when it
    /// runs, as `writesR15` says of the word.
    inline fn execute(self: *Cpu) Error!struct { iw: u32, executed: bool, jump: bool } {
        // 1. Fetch. A quick instruction (§5.4) runs as the one it stands
        // for, `iw`, with its constant.
        const word = self.fetch();
        var iw = word;
        var control_word = false;

        // 2. Constants, in the order dest, s0, s1.
        var consts: [3]u32 = @splat(0);
        if ((word >> 26) & 0b11 == 0b11) {
            if (quick(word)) |q| {
                iw = q.iw;
                consts[q.field] = q.c;
            } else {
                control_word = true;
            }
        } else {
            if ((word >> 14) & 0x30 == 0x30) consts[0] = self.fetch();
            if ((word >> 7) & 0x30 == 0x30) consts[1] = self.fetch();
            if (word & 0x30 == 0x30) consts[2] = self.fetch();
        }

        const neg: u1 = @truncate(iw >> 31);
        const sel: u3 = @truncate(iw >> 28);
        const class: u2 = @truncate(iw >> 26);
        const m = (iw >> 25) & 1 == 1;
        const op: u4 = @truncate(iw >> 21);
        const fields = [3]u7{ @truncate(iw >> 14), @truncate(iw >> 7), @truncate(iw) };
        const jump = if (control_word) isShort(iw) else fieldsWriteR15(iw);

        // 3. Condition, tested against SR as it was before the instruction.
        if (self.flag(@as(u5, sr_one) + sel) ^ neg == 0) return .{ .iw = word, .executed = false, .jump = jump };

        // 4. Control.
        if (control_word) {
            try self.control(iw);
            return .{ .iw = word, .executed = true, .jump = jump };
        }

        // 5. Sources.
        const s0 = self.source(fields[1], consts[1]);
        const s1 = self.source(fields[2], consts[2]);

        // 6. Operation.
        const res = if (class == 0b10)
            shift(op, s0, s1, self.flag(sr_c))
        else
            alu(op, s0, s1, if ((iw >> 26) & 1 == 1) self.flag(sr_c) else 0);

        // 7. Destination.
        try self.destination(fields[0], consts[0], res.r);

        // 8. Flags (§6).
        const dmode: u3 = @truncate(fields[0] >> 4);
        const dreg: u4 = @truncate(fields[0]);
        if (m and !(dreg == 14 and dmode <= 0b010)) {
            var sr = self.getReg(14) & ~flag_mask;
            if (res.r == 0xFFFF_FFFF) sr |= 1 << sr_x;
            if (res.r == 0) sr |= 1 << sr_z;
            sr |= (res.r >> 31) << sr_n;
            sr |= @as(u32, res.c) << sr_c;
            sr |= @as(u32, res.v) << sr_v;
            self.setReg(14, sr);
        }
        return .{ .iw = word, .executed = true, .jump = jump };
    }

    /// An instruction fetch (§8.2). It never reaches the I/O range, where
    /// it reads 0 (§8.3), nor the byte windows or the block of the SD
    /// card's buffer, where it reads 0 too (DEVICES §9, §5). The keys and
    /// the joysticks are memory to it, as to a data read (DEVICES §14.1).
    inline fn fetch(self: *Cpu) u32 {
        const pc = self.regs[15];
        const word = if (pc < plain_end)
            self.mem.read(pc)
        else if (pc >= io_base or window(pc) != null or sdBlockWord(pc) != null)
            0
        else if (self.inputDevice(pc)) |w|
            self.inputRead(w)
        else
            self.mem.read(pc);
        self.regs[15] +%= 1;
        return word;
    }

    /// §4.1: evaluate a source operand, including its side effect.
    inline fn source(self: *Cpu, field: u7, c: u32) u32 {
        const r: u4 = @truncate(field);
        return switch (@as(u3, @truncate(field >> 4))) {
            0b000 => self.getReg(r),
            0b001 => blk: {
                self.setReg(r, self.getReg(r) -% 1);
                break :blk self.getReg(r);
            },
            0b010 => blk: {
                const v = self.getReg(r);
                self.setReg(r, v +% 1);
                break :blk v;
            },
            0b011 => self.getReg(r) +% c,
            0b100 => self.dataRead(self.getReg(r)),
            0b101 => blk: {
                self.setReg(r, self.getReg(r) -% 1);
                break :blk self.dataRead(self.getReg(r));
            },
            0b110 => blk: {
                const v = self.dataRead(self.getReg(r));
                self.setReg(r, self.getReg(r) +% 1);
                break :blk v;
            },
            0b111 => self.dataRead(self.getReg(r) +% c),
        };
    }

    /// §4.2: write the result to the destination and apply its side effect.
    inline fn destination(self: *Cpu, field: u7, c: u32, res: u32) Error!void {
        const r: u4 = @truncate(field);
        switch (@as(u3, @truncate(field >> 4))) {
            0b000 => self.setReg(r, res),
            0b001 => {
                self.setReg(r, res);
                self.setReg(r, self.getReg(r) -% 1);
            },
            0b010 => {
                self.setReg(r, res);
                self.setReg(r, self.getReg(r) +% 1);
            },
            0b011, 0b111 => try self.dataWrite(self.getReg(r) +% c, res),
            0b100 => try self.dataWrite(self.getReg(r), res),
            0b101 => {
                self.setReg(r, self.getReg(r) -% 1);
                try self.dataWrite(self.getReg(r), res);
            },
            0b110 => {
                try self.dataWrite(self.getReg(r), res);
                self.setReg(r, self.getReg(r) +% 1);
            },
        }
    }

    /// §5.3: HALT, the one-word JMP, JMPR, and CALL (commands 4 to 6), and
    /// the reserved commands, which halt too. HALT's bits 20..0 must be 0.
    fn control(self: *Cpu, iw: u32) Error!void {
        if (isShort(iw)) {
            // R15 is the address of the next instruction. A call pushes it
            // through R13, one data write, before the jump.
            const next = self.getReg(15);
            if ((iw >> 21) & 0x1F == 6) {
                self.setReg(13, self.getReg(13) -% 1);
                try self.dataWrite(self.getReg(13), next);
            }
            self.setReg(15, next +% shortDistance(iw));
            return;
        }
        self.halt_reason = if (iw & 0x03FF_FFFF == 0) .halt else .reserved;
    }

    fn traceInstruction(self: *const Cpu, w: *std.Io.Writer, pc: u32, iw: u32, executed: bool, before: [16]u32) std.Io.Writer.Error!void {
        try w.print("{x:0>8} {x:0>8}", .{ pc, iw });
        if (!executed) return w.writeAll(" skipped\n");
        // PC is listed only when it differs from the address after the
        // instruction's last constant word, that is, on a jump.
        try self.traceChanges(w, before, nextPc(pc, iw));
    }

    /// The address after the instruction `iw` at `pc` and its constant words.
    fn nextPc(pc: u32, iw: u32) u32 {
        var n: u32 = 1;
        if ((iw >> 26) & 0b11 != 0b11) {
            for ([3]u5{ 14, 7, 0 }) |shift_by| {
                if ((iw >> shift_by) & 0x30 == 0x30) n += 1;
            }
        }
        return pc +% n;
    }

    fn traceChanges(self: *const Cpu, w: *std.Io.Writer, before: [16]u32, next_pc: ?u32) std.Io.Writer.Error!void {
        for (0..15) |i| {
            if (self.regs[i] != before[i]) try w.print(" R{d}={x:0>8}", .{ i, self.regs[i] });
        }
        if (next_pc == null or self.regs[15] != next_pc.?) try w.print(" R15={x:0>8}", .{self.regs[15]});
        if (self.last_write) |lw| try w.print(" [{x:0>8}]={x:0>8}", .{ lw.addr, lw.value });
        if (self.halted()) try w.print(" {s}", .{self.halt_reason.describe()});
        try w.writeByte('\n');
    }
};

/// The result of an operation: the value, plus C and V for the flag update.
const Result = struct { r: u32, c: u1 = 0, v: u1 = 0 };

fn add(a: u32, b: u32, cin: u1) Result {
    const sum = @as(u64, a) + b + cin;
    const r: u32 = @truncate(sum);
    return .{ .r = r, .c = @truncate(sum >> 32), .v = @truncate(((a ^ r) & (b ^ r)) >> 31) };
}

fn sub(a: u32, b: u32, cin: u1) Result {
    const r = a -% b -% cin;
    const borrow = @as(u64, a) < @as(u64, b) + cin;
    return .{ .r = r, .c = @intFromBool(borrow), .v = @truncate(((a ^ b) & (a ^ r)) >> 31) };
}

/// §5.1. `cin` is already 0 if the instruction's C bit is clear.
inline fn alu(op: u4, s0: u32, s1: u32, cin: u1) Result {
    return switch (op) {
        0b0000 => .{ .r = s0 },
        0b0001 => sub(s0, s1, cin),
        0b0010 => add(s0, s0 & s1, cin),
        0b0011 => add(s0, s1, cin),
        0b0100 => add(s0, s0, cin),
        0b0101 => sub(s0, 1, 0),
        0b0110 => .{ .r = ~s0 },
        0b0111 => .{ .r = ~(s0 | s1) },
        0b1000 => .{ .r = ~s0 & s1 },
        0b1001 => .{ .r = ~(s0 & s1) },
        0b1010 => .{ .r = s0 ^ s1 },
        0b1011 => .{ .r = ~s0 | s1 },
        0b1100 => .{ .r = ~(s0 ^ s1) },
        0b1101 => .{ .r = s0 & s1 },
        0b1110 => .{ .r = 1 },
        0b1111 => .{ .r = s0 | s1 },
    };
}

/// §5.2. Bit 3 of `op` is the direction; bits 2..0 pick the fill bit and
/// whether the bit shifted out goes to C, the same way in both directions.
/// The loop of §5.2 is in closed forms here, which give its result and
/// its C for every count, with no step for each bit.
fn shift(op: u4, s0: u32, count: u32, c_in: u1) Result {
    const right = op & 0b1000 != 0;
    const kind: u3 = @truncate(op);
    switch (kind) {
        // A fixed fill bit: 0, 1, or C, which no step changes here. Each
        // step after the 32nd shifts out the fill bit and leaves the fill.
        0, 1, 2, 3, 4 => {
            const fill: u1 = switch (kind) {
                0, 3 => 0,
                1, 4 => 1,
                else => c_in,
            };
            const to_c = kind >= 3;
            if (count == 0) return .{ .r = s0, .c = if (to_c) c_in else 0 };
            const ones: u64 = if (fill == 1) 0xFFFF_FFFF else 0;
            if (count > 32) return .{ .r = @truncate(ones), .c = if (to_c) fill else 0 };
            const n: u6 = @intCast(count);
            if (right) {
                // With the fill above the word, bit n - 1 is the last out.
                const z = ones << 32 | s0;
                return .{ .r = @truncate(z >> n), .c = if (to_c) @truncate(z >> (n - 1)) else 0 };
            }
            // With the fill below the word, bit 32 is the last out.
            const z = @as(u64, s0) << n | ones >> (32 - n);
            return .{ .r = @truncate(z), .c = if (to_c) @truncate(z >> 32) else 0 };
        },
        // `C<C` and `C>C` rotate the 33 bits of C and the word, so only
        // the count mod 33 matters.
        5 => {
            const n: u6 = @intCast(count % 33);
            const mask: u64 = (1 << 33) - 1;
            const v = @as(u64, c_in) << 32 | s0;
            const w = if (n == 0) v else if (right) (v >> n | v << (33 - n)) & mask else (v << n | v >> (33 - n)) & mask;
            return .{ .r = @truncate(w), .c = @truncate(w >> 32) };
        },
        // The rotations of the word, by the count mod 32. `C<<` and `>>C`
        // copy the last bit rotated to C, which is then bit 0 to the left
        // and bit 31 to the right, and leave C at a count of 0.
        6, 7 => {
            if (count == 0) return .{ .r = s0, .c = if (kind == 7) c_in else 0 };
            const r = if (right) std.math.rotr(u32, s0, count) else std.math.rotl(u32, s0, count);
            const last: u1 = @truncate(if (right) r >> 31 else r);
            return .{ .r = r, .c = if (kind == 7) last else 0 };
        },
    }
}

// ---------------------------------------------------------------- tests ---

const testing = std.testing;

// Instruction encoders for the tests (§2).
const Cond = enum(u4) { always, x, c, z, n, v, e, i, never, nx, nc, nz, nn, nv, ne, ni };

fn alu_iw(cond: Cond, op: u4, cm: enum { none, m, c, cm }, d: u7, s0: u7, s1: u7) u32 {
    const bits: u32 = switch (cm) {
        .none => 0,
        .m => 0b001,
        .c => 0b010,
        .cm => 0b011,
    };
    return @as(u32, @backingInt(cond)) << 28 | bits << 25 | @as(u32, op) << 21 |
        @as(u32, d) << 14 | @as(u32, s0) << 7 | s1;
}

fn shift_iw(op: u4, m: bool, d: u7, s0: u7, s1: u7) u32 {
    return 0b10 << 26 | @as(u32, @intFromBool(m)) << 25 | @as(u32, op) << 21 |
        @as(u32, d) << 14 | @as(u32, s0) << 7 | s1;
}

// Operand fields (§2.2).
fn reg(r: u4) u7 {
    return r;
}
fn predec(r: u4) u7 {
    return 0x10 | @as(u7, r);
}
fn postdec(r: u4) u7 {
    return 0x10 | @as(u7, r);
}
fn postinc(r: u4) u7 {
    return 0x20 | @as(u7, r);
}
fn imm(r: u4) u7 {
    return 0x30 | @as(u7, r);
}
fn ind(r: u4) u7 {
    return 0x40 | @as(u7, r);
}
fn ind_predec(r: u4) u7 {
    return 0x50 | @as(u7, r);
}
fn ind_postinc(r: u4) u7 {
    return 0x60 | @as(u7, r);
}
fn ind_imm(r: u4) u7 {
    return 0x70 | @as(u7, r);
}

const MOVE = 0b0000;
const SUB = 0b0001;
const MDBL = 0b0010;
const ADD = 0b0011;
const DEC = 0b0101;
const NOT = 0b0110;
const NOR = 0b0111;
const IAND = 0b1000;
const NAND = 0b1001;
const XOR = 0b1010;
const IOR = 0b1011;
const XNOR = 0b1100;
const AND = 0b1101;
const ONE = 0b1110;
const OR = 0b1111;
const HALT = 0x0C00_0000;
/// RTI, INT 2, and WAIT of before #162, now reserved control words.
const OLD_RTI = 0x0C20_0000;
const OLD_INT2 = 0x0C40_0002;
const OLD_WAIT = 0x0C60_0000;

/// A processor with `words` loaded at `addr`.
fn load(cpu: *Cpu, addr: u32, words: []const u32) !void {
    for (words, 0..) |w, i| try cpu.mem.write(addr +% @as(u32, @intCast(i)), w);
}

fn runToHalt(cpu: *Cpu) !void {
    var steps: usize = 0;
    while (!cpu.halted()) : (steps += 1) {
        if (steps == 10_000) @panic("program did not halt");
        try cpu.step();
    }
}

/// Load `program` at address 0 and run it until it halts. The caller
/// deinits the result.
fn run(program: []const u32) !Cpu {
    var cpu = Cpu.init(testing.allocator);
    errdefer cpu.deinit();
    try load(&cpu, 0, program);
    try runToHalt(&cpu);
    return cpu;
}

fn flags(cpu: *const Cpu) u32 {
    return cpu.getReg(14) & flag_mask;
}

test "writesR15: the modes that write R15, and no control word (DEVICES §3)" {
    // The fields: dest at bits 20..14, s0 at 13..7, s1 at 6..0.
    try testing.expect(writesR15(0x0F << 14 | 0x01 << 7)); // MOVE R15, R1
    try testing.expect(writesR15(0x1F << 14 | 0x01 << 7)); // MOVE R15--, R1
    try testing.expect(writesR15(0x5F << 14 | 0x01 << 7)); // MOVE @--R15, R1
    try testing.expect(!writesR15(0x4F << 14 | 0x01 << 7)); // MOVE @R15, R1
    try testing.expect(!writesR15(0x3F << 14 | 0x01 << 7)); // MOVE @(R15 + c), R1
    try testing.expect(writesR15(0x01 << 14 | 0x6F << 7)); // MOVE R1, @R15++
    try testing.expect(writesR15(0x01 << 14 | 0x01 << 7 | 0x2F)); // s1 R15++, unused by MOVE
    try testing.expect(!writesR15(0x01 << 14 | 0x0F << 7)); // MOVE R1, R15
    try testing.expect(!writesR15(0x01 << 14 | 0x4F << 7)); // MOVE R1, @R15
    try testing.expect(!writesR15(OLD_RTI)); // reserved, was RTI
    try testing.expect(!writesR15(0x0C000000)); // HALT
    try testing.expect(writesR15(0x0C80_0000)); // JMP, command 4 (ISA §5.3)
    try testing.expect(writesR15(0x3CBF_FFFF)); // ?Z JMPR, command 5
    try testing.expect(writesR15(0x0CC0_0001)); // CALL, command 6
    try testing.expect(!writesR15(0x0CE0_0000)); // reserved, command 7
}

/// A quick instruction word (§5.4): the condition, the command, and bits
/// 20..0.
fn quick_iw(cond: Cond, cmd: u5, low: u21) u32 {
    return @as(u32, @backingInt(cond)) << 28 | 0x0C00_0000 | @as(u32, cmd) << 21 | low;
}

test "quick: what each command stands for (§5.4)" {
    // Rx = R9, Ry = R6, and bits 20..13 of both are 9 << 17 | 6 << 13. The
    // constant with one register is c17 = -2, and with two c13 = -3.
    const one: u21 = 9 << 17 | 0x1FFFE;
    const two: u21 = 9 << 17 | 6 << 13 | 0x1FFD;
    const c17: u32 = 0xFFFF_FFFE;
    const c13: u32 = 0xFFFF_FFFD;
    const cases = [_]struct { word: u32, want: Quick }{
        .{ .word = quick_iw(.always, 8, one), .want = .{ .iw = alu_iw(.always, MOVE, .none, reg(9), imm(0), reg(0)), .field = 1, .c = c17 } },
        .{ .word = quick_iw(.z, 9, one), .want = .{ .iw = alu_iw(.z, SUB, .m, reg(0), reg(9), imm(0)), .field = 2, .c = c17 } },
        .{ .word = quick_iw(.nz, 10, one), .want = .{ .iw = alu_iw(.nz, MOVE, .none, ind_imm(0), reg(9), reg(0)), .field = 0, .c = c17 } },
        .{ .word = quick_iw(.ni, 11, one), .want = .{ .iw = alu_iw(.ni, MOVE, .none, reg(9), ind_imm(0), reg(0)), .field = 1, .c = c17 } },
        .{ .word = quick_iw(.never, 12, one), .want = .{ .iw = alu_iw(.never, MOVE, .m, reg(9), ind_imm(0), reg(0)), .field = 1, .c = c17 } },
        .{ .word = quick_iw(.c, 13, one), .want = .{ .iw = alu_iw(.c, AND, .m, reg(0), reg(9), imm(0)), .field = 2, .c = c17 } },
        .{ .word = quick_iw(.always, 16, two), .want = .{ .iw = alu_iw(.always, ADD, .none, reg(9), reg(6), imm(0)), .field = 2, .c = c13 } },
        .{ .word = quick_iw(.v, 17, two), .want = .{ .iw = alu_iw(.v, AND, .none, reg(9), reg(6), imm(0)), .field = 2, .c = c13 } },
        .{ .word = quick_iw(.always, 18, two), .want = .{ .iw = alu_iw(.always, MOVE, .none, ind_imm(6), reg(9), reg(0)), .field = 0, .c = c13 } },
        .{ .word = quick_iw(.n, 19, two), .want = .{ .iw = alu_iw(.n, MOVE, .none, reg(9), ind_imm(6), reg(0)), .field = 1, .c = c13 } },
        // >>C[M] (1111) by 200, and 0<1 (0001) by 3
        .{ .word = quick_iw(.always, 20, 9 << 17 | 6 << 13 | 0xF << 9 | 1 << 8 | 200), .want = .{ .iw = shift_iw(0xF, true, reg(9), reg(6), imm(0)), .field = 2, .c = 200 } },
        .{ .word = quick_iw(.always, 20, 9 << 17 | 6 << 13 | 0x1 << 9 | 3), .want = .{ .iw = shift_iw(0x1, false, reg(9), reg(6), imm(0)), .field = 2, .c = 3 } },
    };
    for (cases) |c| try testing.expectEqual(c.want, quick(c.word).?);
    // The other 21 commands are none, nor is a word of another class.
    var n: usize = 0;
    for (0..32) |cmd| {
        if (quick(quick_iw(.always, @intCast(cmd), one)) == null) n += 1;
    }
    try testing.expectEqual(21, n);
    try testing.expectEqual(null, quick(0x0900_0000));
    // Those that jump: MOVE R15, c and ADD R15, R6, c, not MOVE @c, R15
    try testing.expect(writesR15(quick_iw(.always, 8, 15 << 17 | 5)));
    try testing.expect(writesR15(quick_iw(.always, 16, 15 << 17 | 6 << 13 | 5)));
    try testing.expect(!writesR15(quick_iw(.always, 10, 15 << 17 | 5)));
    try testing.expect(!writesR15(quick_iw(.always, 9, 15 << 17 | 5)));
}

test "a quick instruction reads R15 as the word after it (§5.4)" {
    // 0: ADD R1, R15, 7, so R1 = 8;  1: HALT
    var cpu = try run(&.{ quick_iw(.always, 16, 1 << 17 | 15 << 13 | 7), HALT });
    defer cpu.deinit();
    try testing.expectEqual(8, cpu.getReg(1));
}

test "source order of §5: MOVE @R1, R1++" {
    // MOVE R1, 0x40;  MOVE @R1, R1++;  HALT
    var cpu = try run(&.{
        alu_iw(.always, MOVE, .none, reg(1), imm(0), reg(0)), 0x40, // MOVE R1, 0x40
        alu_iw(.always, MOVE, .none, ind(1), postinc(1), reg(0)), // MOVE @R1, R1++
        HALT,
    });
    defer cpu.deinit();
    try testing.expectEqual(0x40, cpu.peek(0x41));
    try testing.expectEqual(0x41, cpu.getReg(1));
}

test "worked example of §11" {
    const iw = 0xB278C971;
    try testing.expectEqual(iw, alu_iw(.nz, ADD, .m, ind_postinc(3), predec(2), ind_imm(1)));
    // ?!Z ADD[M] @R3++, --R2, @0x12345678[R1], with R1 chosen so that the
    // operand address wraps to 0x60.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, reg(1), imm(0), reg(0)), @as(u32, 0x60) -% 0x12345678,
        alu_iw(.always, MOVE, .none, reg(2), imm(0), reg(0)), 5,
        alu_iw(.always, MOVE, .none, reg(3), imm(0), reg(0)), 0x80,
        iw,                                                   0x12345678,
        HALT,
    });
    try load(&cpu, 0x60, &.{10});
    try runToHalt(&cpu);
    try testing.expectEqual(4, cpu.getReg(2));
    try testing.expectEqual(14, cpu.peek(0x80));
    try testing.expectEqual(0x81, cpu.getReg(3));
    try testing.expectEqual(0, flags(&cpu));
}

test "R14 bit 24 and MOVE R1, --R14 (§4.3)" {
    var cpu = try run(&.{ alu_iw(.always, MOVE, .none, reg(1), predec(14), reg(0)), HALT });
    defer cpu.deinit();
    try testing.expectEqual(0x01FF_FFFF, cpu.getReg(1));
    try testing.expectEqual(0x01FF_FFFF, cpu.getReg(14));
}

test "MOVE R14--, 0: both writes set bit 24 (§4.2)" {
    var cpu = try run(&.{ alu_iw(.always, MOVE, .none, postdec(14), reg(0), reg(0)), HALT });
    defer cpu.deinit();
    try testing.expectEqual(0x01FF_FFFF, cpu.getReg(14));
}

test "R0 reads 0 in every mode (§4.3)" {
    // MOVE R1, --R0;  MOVE R2, @--R0  (reads word 0)
    var cpu = try run(&.{
        alu_iw(.always, MOVE, .none, reg(1), predec(0), reg(0)),
        alu_iw(.always, MOVE, .none, reg(2), ind_predec(0), reg(0)),
        HALT,
    });
    defer cpu.deinit();
    try testing.expectEqual(0, cpu.getReg(1));
    try testing.expectEqual(cpu.peek(0), cpu.getReg(2));
    try testing.expectEqual(0, cpu.getReg(0));
}

test "R15 reads as the next instruction; call and return (§9.1)" {
    // 0: MOVE R13, 0x80         ; SP
    // 2: ADD @--R13, 2, R15     ; push return address 6
    // 4: MOVE R15, 8            ; call
    // 6: HALT
    // 7: (unused)
    // 8: MOVE R1, 7
    // 10: MOVE R15, @R13++      ; return
    var cpu = try run(&.{
        alu_iw(.always, MOVE, .none, reg(13), imm(0), reg(0)), 0x80, // 0
        alu_iw(.always, ADD, .none, ind_predec(13), imm(0), reg(15)), 2, // 2
        alu_iw(.always, MOVE, .none, reg(15), imm(0), reg(0)), 8, // 4
        HALT, // 6
        0, // 7
        alu_iw(.always, MOVE, .none, reg(1), imm(0), reg(0)), 7, // 8
        alu_iw(.always, MOVE, .none, reg(15), ind_postinc(13), reg(0)), // 10
    });
    defer cpu.deinit();
    try testing.expectEqual(7, cpu.getReg(1));
    try testing.expectEqual(0x80, cpu.getReg(13));
    try testing.expectEqual(6, cpu.peek(0x7F));
    try testing.expectEqual(7, cpu.getReg(15));
}

test "skipped instruction consumes constants and has no effect (§3)" {
    // ?Z MOVE @0x50, R2++, @R3++  is skipped: Z = 0 after reset.
    var cpu = try run(&.{
        alu_iw(.z, MOVE, .none, imm(0), postinc(2), ind_postinc(3)), 0x50, // ?Z MOVE 0x50, R2++, @R3++
        alu_iw(.nz, MOVE, .none, reg(4), imm(0), reg(0)), 9, // ?!Z MOVE R4, 9
        HALT,
    });
    defer cpu.deinit();
    try testing.expectEqual(0, cpu.getReg(2));
    try testing.expectEqual(0, cpu.getReg(3));
    try testing.expectEqual(9, cpu.getReg(4));
    try testing.expectEqual(0, cpu.peek(0x50));
}

test "ALU carry, borrow and overflow (§5.1)" {
    try testing.expectEqual(Result{ .r = 0, .c = 1, .v = 0 }, add(0xFFFF_FFFF, 1, 0));
    try testing.expectEqual(Result{ .r = 0x8000_0000, .c = 0, .v = 1 }, add(0x7FFF_FFFF, 0, 1));
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 1, .v = 0 }, sub(0, 1, 0));
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 1, .v = 0 }, sub(5, 5, 1));
    try testing.expectEqual(Result{ .r = 0x7FFF_FFFF, .c = 0, .v = 1 }, alu(DEC, 0x8000_0000, 0, 0));
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 1, .v = 0 }, alu(DEC, 0, 0, 0));
    try testing.expectEqual(Result{ .r = 6 }, alu(MDBL, 3, 0xFFFF_FFFF, 0));
    try testing.expectEqual(Result{ .r = 3 }, alu(MDBL, 3, 0, 0));
    try testing.expectEqual(Result{ .r = 1 }, alu(ONE, 7, 7, 1));
    // DEC and MOVE ignore the carry input.
    try testing.expectEqual(Result{ .r = 4 }, alu(DEC, 5, 0, 1));
    try testing.expectEqual(Result{ .r = 5 }, alu(MOVE, 5, 0, 1));
}

test "logic operations (§5.1)" {
    const a = 0xF0F0_F0F0;
    const b = 0xFF00_FF00;
    try testing.expectEqual(0x0F0F_0F0F, alu(NOT, a, b, 1).r);
    try testing.expectEqual(0x000F_000F, alu(NOR, a, b, 1).r);
    try testing.expectEqual(0x0F00_0F00, alu(IAND, a, b, 1).r);
    try testing.expectEqual(0x0FFF_0FFF, alu(NAND, a, b, 1).r);
    try testing.expectEqual(0x0FF0_0FF0, alu(XOR, a, b, 1).r);
    try testing.expectEqual(0xFF0F_FF0F, alu(IOR, a, b, 1).r);
    try testing.expectEqual(0xF00F_F00F, alu(XNOR, a, b, 1).r);
    try testing.expectEqual(0xF000_F000, alu(AND, a, b, 1).r);
    try testing.expectEqual(0xFFF0_FFF0, alu(OR, a, b, 1).r);
}

test "flags with M (§6)" {
    // MOVE R1, 0xFFFFFFFF; ADD[M] R2, R1, 1 -> Z, C;  then ADD[CM] R3, R0, R0 -> 1
    var cpu = try run(&.{
        alu_iw(.always, MOVE, .none, reg(1), imm(0), reg(0)), 0xFFFF_FFFF, // MOVE R1, -1
        alu_iw(.always, ADD, .m, reg(2), reg(1), imm(0)), 1, // ADD[M] R2, R1, 1
        alu_iw(.always, ADD, .cm, reg(3), reg(0), reg(0)), // ADD[CM] R3, R0, R0
        HALT,
    });
    try testing.expectEqual(1, cpu.getReg(3));
    try testing.expectEqual(0, flags(&cpu));
    cpu.deinit();

    // MOVE[M] R1, -1 sets X and N; logic ops clear C.
    cpu = try run(&.{ alu_iw(.always, MOVE, .m, reg(1), imm(0), reg(0)), 0xFFFF_FFFF, HALT });
    try testing.expectEqual(1 << sr_x | 1 << sr_n, flags(&cpu));
    cpu.deinit();

    // Flags come from r, not from the value an Rx++ destination stores.
    cpu = try run(&.{ alu_iw(.always, MOVE, .m, postinc(1), reg(0), reg(0)), HALT });
    defer cpu.deinit();
    try testing.expectEqual(1, cpu.getReg(1));
    try testing.expectEqual(1 << sr_z, flags(&cpu));
}

test "explicit write to R14 beats the flag update (§6)" {
    var cpu = try run(&.{ alu_iw(.always, OR, .m, reg(14), reg(14), imm(0)), 0x4000_0000, HALT });
    defer cpu.deinit();
    try testing.expectEqual(0x4100_0000, cpu.getReg(14));
}

test "shifts (§5.2)" {
    // 0<0 and 0>0
    try testing.expectEqual(Result{ .r = 0x10 }, shift(0b0000, 1, 4, 0));
    try testing.expectEqual(Result{ .r = 0 }, shift(0b0000, 0xFFFF_FFFF, 0xFFFF_FFFF, 0));
    try testing.expectEqual(Result{ .r = 0x0800_0000 }, shift(0b1000, 0x8000_0000, 4, 0));
    // 1>0 fills ones from the top.
    try testing.expectEqual(Result{ .r = 0xF000_0000 }, shift(0b1001, 0, 4, 0));
    // C<0: C = last bit out; n = 32 gives bit 0, n > 32 gives the fill bit.
    try testing.expectEqual(Result{ .r = 0, .c = 1 }, shift(0b0011, 0x8000_0000, 1, 0));
    try testing.expectEqual(Result{ .r = 0, .c = 1 }, shift(0b0011, 1, 32, 0));
    try testing.expectEqual(Result{ .r = 0, .c = 0 }, shift(0b0011, 0xFFFF_FFFF, 33, 1));
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 1 }, shift(0b0100, 0, 1000, 0));
    // n = 0: C keeps its value for the shifts that write C, else 0.
    try testing.expectEqual(Result{ .r = 5, .c = 1 }, shift(0b0011, 5, 0, 1));
    try testing.expectEqual(Result{ .r = 5, .c = 0 }, shift(0b0000, 5, 0, 1));
    // Rotations.
    try testing.expectEqual(Result{ .r = 0x0000_0003 }, shift(0b0110, 0x8000_0001, 1, 0));
    try testing.expectEqual(Result{ .r = 0x8000_0001, .c = 1 }, shift(0b0111, 0x8000_0001, 32, 0));
    try testing.expectEqual(Result{ .r = 0x8000_0001, .c = 1 }, shift(0b1111, 0x8000_0001, 64, 0));
    try testing.expectEqual(Result{ .r = 1, .c = 0 }, shift(0b1111, 1, 64, 1));
    try testing.expectEqual(Result{ .r = 1, .c = 0 }, shift(0b1111, 2, 1, 1));
    try testing.expectEqual(Result{ .r = 0xC000_0000, .c = 1 }, shift(0b1111, 0x8000_0001, 1, 0));
    // 33-bit rotation through carry.
    try testing.expectEqual(Result{ .r = 1, .c = 1 }, shift(0b0101, 0x8000_0000, 1, 1));
    try testing.expectEqual(Result{ .r = 0x1234_5678, .c = 1 }, shift(0b0101, 0x1234_5678, 33 * 7, 1));
    try testing.expectEqual(Result{ .r = 0x8000_0000, .c = 1 }, shift(0b1101, 1, 1, 1));
    try testing.expectEqual(Result{ .r = 0x3000_0000, .c = 0 }, shift(0b1101, 0x8000_0000, 0xFFFF_FFFF, 1));
    // 0<C fills with the original C every step.
    try testing.expectEqual(Result{ .r = 0xF }, shift(0b0010, 0, 4, 1));
}

/// The loop of §5.2, run n times as written, with no reduction of the
/// count: the model that `shift` is compared with. Bit 3 of `op` is the
/// direction, and bits 2..0 pick the fill and whether the bit shifted out
/// goes to C, as in the table of §5.2.
fn shiftLoop(op: u4, s0: u32, n: u32, c_in: u1) Result {
    const right = op >= 8;
    const k = op & 7;
    var d = s0;
    var c = c_in;
    var i: u32 = 0;
    while (i < n) : (i += 1) {
        const out: u1 = @truncate(if (right) d else d >> 31);
        const fill: u1 = switch (k) {
            0, 3 => 0,
            1, 4 => 1,
            2, 5 => c,
            else => out,
        };
        d = if (right) (d >> 1) | (@as(u32, fill) << 31) else (d << 1) | fill;
        if (k == 3 or k == 4 or k == 5 or k == 7) c = out;
    }
    const to_c = k == 3 or k == 4 or k == 5 or k == 7;
    return .{ .r = d, .c = if (to_c) c else 0 };
}

test "every shift, with C = 0 and 1, for every count up to 99 (§5.2)" {
    const values = [_]u32{ 0, 0xFFFF_FFFF, 0x8000_0001, 0x9ABC_DEF1, 0x4000_0002 };
    for (0..16) |op| {
        for (values) |v| {
            for ([_]u1{ 0, 1 }) |c| {
                for (0..100) |count| {
                    const n: u32 = @intCast(count);
                    const want = shiftLoop(@intCast(op), v, n, c);
                    testing.expectEqual(want, shift(@intCast(op), v, n, c)) catch |err| {
                        std.debug.print("op {b:0>4}, s0 {x:0>8}, n {d}, C {d}\n", .{ op, v, n, c });
                        return err;
                    };
                }
                // n = 2^32 - 1 is too long to loop. By the closed forms of
                // §5.2 it is 31 steps for the 32-bit rotations (31 mod 32),
                // 3 for C<C and C>C (2^32 = 4 mod 33, as 2^10 = 1 mod 33),
                // and as any count above 32 for the shifts with a fixed fill.
                const k = op & 7;
                const same: u32 = if (k == 6 or k == 7) 31 else if (k == 5) 3 else 33;
                try testing.expectEqual(shiftLoop(@intCast(op), v, same, c), shift(@intCast(op), v, 0xFFFF_FFFF, c));
            }
        }
    }
}

test "shift results worked out by hand (§5.2)" {
    // n = 0: r = s0. C keeps its value where the bit shifted out goes to
    // C, and is 0 for the other shifts.
    for (0..16) |op| {
        const to_c = switch (op & 7) {
            3, 4, 5, 7 => true,
            else => false,
        };
        try testing.expectEqual(Result{ .r = 0x1234_5678, .c = @intFromBool(to_c) }, shift(@intCast(op), 0x1234_5678, 0, 1));
        try testing.expectEqual(Result{ .r = 0x1234_5678, .c = 0 }, shift(@intCast(op), 0x1234_5678, 0, 0));
    }
    // C<C and C>C by 33 and 66 rotate the 33 bits back into place.
    for ([_]u4{ 0b0101, 0b1101 }) |op| {
        for ([_]u32{ 33, 66 }) |n| {
            try testing.expectEqual(Result{ .r = 0x1234_5678, .c = 1 }, shift(op, 0x1234_5678, n, 1));
            try testing.expectEqual(Result{ .r = 0x1234_5678, .c = 0 }, shift(op, 0x1234_5678, n, 0));
        }
    }
    // C<C by 34 = 1 mod 33: C = 1 comes in, bit 31 = 0 goes out.
    try testing.expectEqual(Result{ .r = 0x2468_ACF1, .c = 0 }, shift(0b0101, 0x1234_5678, 34, 1));
    try testing.expectEqual(Result{ .r = 0x2468_ACF1, .c = 0 }, shift(0b0101, 0x1234_5678, 67, 1));
    // C<C by 2^32 - 1 = 3 mod 33, C = 1: 0x80000000 -> 1 (C = 1) -> 3
    // (C = 0) -> 6 (C = 0).
    try testing.expectEqual(Result{ .r = 6, .c = 0 }, shift(0b0101, 0x8000_0000, 0xFFFF_FFFF, 1));
    // C>C by 1: bit 0 = 0 goes to C, C = 1 comes in at the top.
    try testing.expectEqual(Result{ .r = 0x891A_2B3C, .c = 0 }, shift(0b1101, 0x1234_5678, 1, 1));
    // C<0 by 31, 32, 33 of 1: bit 0 is the last bit out at n = 32 only.
    try testing.expectEqual(Result{ .r = 0x8000_0000, .c = 0 }, shift(0b0011, 1, 31, 0));
    try testing.expectEqual(Result{ .r = 0, .c = 1 }, shift(0b0011, 1, 32, 0));
    try testing.expectEqual(Result{ .r = 0, .c = 0 }, shift(0b0011, 1, 33, 1));
    // 1>C by 32 and 33 of 0: C is bit 31 of s0, then the fill bit.
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 0 }, shift(0b1100, 0, 32, 1));
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 1 }, shift(0b1100, 0, 33, 0));
    // 0<C and C>0 fill with C for any count, and leave C = 0.
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 0 }, shift(0b0010, 0, 64, 1));
    try testing.expectEqual(Result{ .r = 0, .c = 0 }, shift(0b0010, 0xFFFF_FFFF, 64, 0));
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 0 }, shift(0b1010, 0, 0xFFFF_FFFF, 1));
    // 1>0 by 2^32 - 1: all ones, and C = 0.
    try testing.expectEqual(Result{ .r = 0xFFFF_FFFF, .c = 0 }, shift(0b1001, 0, 0xFFFF_FFFF, 1));
    // Rotations: by 32 and 64 r = s0, by 33 one step, by 2^32 - 1 one step
    // back. C<< and >>C copy the last bit rotated, bit 0 or bit 31 of r.
    try testing.expectEqual(Result{ .r = 0x8000_0001 }, shift(0b0110, 0x8000_0001, 64, 1));
    try testing.expectEqual(Result{ .r = 0x0000_0003 }, shift(0b0110, 0x8000_0001, 33, 0));
    try testing.expectEqual(Result{ .r = 0xC000_0000 }, shift(0b0110, 0x8000_0001, 0xFFFF_FFFF, 0));
    try testing.expectEqual(Result{ .r = 2, .c = 0 }, shift(0b0111, 2, 64, 1));
    try testing.expectEqual(Result{ .r = 0x8000_0002, .c = 1 }, shift(0b1111, 0x4000_0001, 0xFFFF_FFFF, 0));
    try testing.expectEqual(Result{ .r = 0xC000_0000, .c = 1 }, shift(0b1111, 0x8000_0001, 65, 0));
}

test "shifts write C only with M (§5.2)" {
    // C<1 R1, R2, 1 with R2 = 0x80000000, without and with M.
    var cpu = try run(&.{
        alu_iw(.always, MOVE, .none, reg(2), imm(0), reg(0)), 0x8000_0000, // MOVE R2, 0x80000000
        shift_iw(0b0100, false, reg(1), reg(2), imm(0)), 1, // C<1 R1, R2, 1
        HALT,
    });
    try testing.expectEqual(1, cpu.getReg(1));
    try testing.expectEqual(0, flags(&cpu));
    cpu.deinit();
    cpu = try run(&.{
        alu_iw(.always, MOVE, .none, reg(2), imm(0), reg(0)), 0x8000_0000, // MOVE R2, 0x80000000
        shift_iw(0b0100, true, reg(1), reg(2), imm(0)), 1, // C<1[M] R1, R2, 1
        HALT,
    });
    defer cpu.deinit();
    try testing.expectEqual(1 << sr_c, flags(&cpu));
}

test "a halted processor counts nothing (§5.3)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{HALT});
    try cpu.step();
    try testing.expectEqual(.halt, cpu.halt_reason);
    try cpu.step();
    try testing.expectEqual(1, cpu.regs[15]);
    try testing.expectEqual(1, cpu.perf.instrs);
    try testing.expectEqual(1, cpu.perf.cycles);
}

test "reserved control words halt, unless skipped (§5.3)" {
    var cpu = try run(&.{ 0x0C00_0001, HALT });
    try testing.expectEqual(.reserved, cpu.halt_reason);
    cpu.deinit();
    cpu = try run(&.{ 0x8CE0_0000, HALT }); // never-executed command 7
    try testing.expectEqual(.halt, cpu.halt_reason);
    try testing.expectEqual(2, cpu.regs[15]);
    cpu.deinit();
    // RTI, INT 2, and WAIT of before #162 halt as reserved words, with
    // R15 the address after them, SR unchanged, and no data access.
    for ([_]u32{ OLD_RTI, OLD_INT2, OLD_WAIT, 0x0C20_0001, 0x0FE0_0000 }) |w| {
        cpu = try run(&.{ w, HALT });
        try testing.expectEqual(.reserved, cpu.halt_reason);
        try testing.expectEqual(1, cpu.regs[15]);
        try testing.expectEqual(one_bit, cpu.getReg(14));
        try testing.expectEqual(0, cpu.perf.reads);
        cpu.deinit();
    }
    // The condition applies: a false one skips the word, as any other.
    cpu = try run(&.{ 0x3C60_0000, HALT }); // ?Z, Z = 0
    defer cpu.deinit();
    try testing.expectEqual(.halt, cpu.halt_reason);
    try testing.expectEqual(2, cpu.regs[15]);
}

test "TIME_SKIP: without a clock, a write skips wait steps (DEVICES §3)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const write = alu_iw(.always, MOVE, .none, ind(1), reg(2), reg(0)); // MOVE @R1, R2
    try load(&cpu, 0, &.{ write, write, HALT });
    cpu.regs[1] = 0xFFFF_FF5F;
    cpu.regs[2] = 3;
    try cpu.step(); // the write
    try testing.expectEqual(3, cpu.time_skip);
    try testing.expect(cpu.skipStepDue());
    try cpu.step();
    try cpu.step(); // two wait steps
    try testing.expectEqual(1, cpu.time_skip);
    try testing.expectEqual(1, cpu.regs[15]);
    try testing.expectEqual(3, cpu.perf.cycles);
    try testing.expectEqual(3, cpu.perf.micros);
    try testing.expectEqual(3, cpu.tod.us);
    try testing.expectEqual(1, cpu.perf.instrs);
    try cpu.step(); // the last wait step
    try testing.expect(!cpu.skipStepDue());
    try testing.expectEqual(1, cpu.regs[15]);
    try cpu.step(); // the second write, 3 again
    try testing.expectEqual(2, cpu.perf.instrs);
    try testing.expectEqual(3, cpu.time_skip);
    try runToHalt(&cpu); // three wait steps, and the HALT
    try testing.expectEqual(.halt, cpu.halt_reason);
    try testing.expectEqual(0, cpu.time_skip);
    try testing.expectEqual(3, cpu.perf.instrs);
    try testing.expectEqual(9, cpu.perf.cycles);
}

test "TIME_SKIP: skipWait counts the steps of a skip at once, and reset drops it (DEVICES §3)" {
    var a = Cpu.init(testing.allocator);
    defer a.deinit();
    var b = Cpu.init(testing.allocator);
    defer b.deinit();
    for ([_]*Cpu{ &a, &b }) |c| {
        try load(c, 0, &.{ alu_iw(.always, MOVE, .none, ind(1), reg(2), reg(0)), HALT });
        c.regs[1] = 0xFFFF_FF5F;
        c.regs[2] = 7;
        try c.step();
    }
    for (0..4) |_| try a.step();
    b.skipWait(4);
    try testing.expectEqual(a.perf.cycles, b.perf.cycles);
    try testing.expectEqual(a.perf.micros, b.perf.micros);
    try testing.expectEqual(a.tod.us, b.tod.us);
    try testing.expectEqual(3, b.time_skip);
    // No more than the skip has left: 3 of the 10 asked for.
    b.skipWait(10);
    try testing.expectEqual(0, b.time_skip);
    try testing.expectEqual(8, b.perf.cycles);
    b.reset();
    try testing.expectEqual(0, b.time_skip);
}

test "run makes the steps of step, and returns where a run loop looks (DEVICES §1.6, §3)" {
    // Four moves, a console read that finds no byte, a move, a write of 3
    // to TIME_SKIP, a move, a read of TIME_LO, and HALT. `a` makes each
    // step by itself, and `b` makes them in calls of `run`, which must
    // return after the steps that `want` lists and leave the same state.
    const move = alu_iw(.always, MOVE, .none, reg(3), reg(3), reg(0)); // MOVE R3, R3
    const read = alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)); // MOVE R1, @c
    const skip = alu_iw(.always, MOVE, .none, ind(5), reg(2), reg(0)); // MOVE @R5, R2
    const program = [_]u32{ move, move, move, move, read, console_addr, move, skip, move, read, perf_base + 4, HALT };
    const Script = struct {
        fn next(_: *anyopaque) Input.Next {
            return .none;
        }
    };
    var none: u8 = 0;
    var a = Cpu.init(testing.allocator);
    defer a.deinit();
    var b = Cpu.init(testing.allocator);
    defer b.deinit();
    for ([_]*Cpu{ &a, &b }) |c| {
        try load(c, 0, &program);
        c.input = .{ .ctx = &none, .next_fn = Script.next };
        c.setReg(2, 3);
        c.setReg(5, perf_base + time_skip_word);
    }
    // The steps asked for, and those that `run` makes: 3, the most asked
    // for; the fourth move and the console read, which is idle; the move
    // and the write, which leaves a skip; two wait steps, each of which
    // leaves one; the last wait step, the move, and the read of TIME_LO,
    // which is idle; the HALT; and none of a halted processor.
    const want = [_][2]u64{
        .{ 3, 3 },   .{ 100, 2 }, .{ 100, 2 }, .{ 100, 1 }, .{ 100, 1 },
        .{ 100, 3 }, .{ 100, 1 }, .{ 100, 0 }, .{ 0, 0 },
    };
    for (want) |w| {
        try testing.expectEqual(w[1], try b.run(w[0]));
        for (0..w[1]) |_| try a.step();
        try testing.expectEqual(a.save(), b.save());
        try testing.expectEqual(a.time_skip, b.time_skip);
        try testing.expectEqual(a.idle_reads, b.idle_reads);
        try testing.expectEqual(a.time_reads, b.time_reads);
        try testing.expectEqual(a.halt_reason, b.halt_reason);
    }
    try testing.expectEqual(.halt, b.halt_reason);
    try testing.expectEqual(13, b.perf.cycles);
    try testing.expectEqual(10, b.perf.instrs);
    try testing.expectEqual(2, b.idle_reads);
    try testing.expectEqual(1, b.time_reads);
    // The read of TIME_LO came after 3 wait steps and 8 instructions.
    try testing.expectEqual(11, b.regs[1]);
}

test "the whole address space exists and wraps (§1.1)" {
    // MOVE @1[R1], 5 with R1 = 0xFFFFFFFF writes address 0, which held the
    // instruction word; then HALT at 3.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{ alu_iw(.always, MOVE, .none, ind_imm(1), imm(0), reg(0)), 1, 5, HALT });
    try load(&cpu, 0xFFFF_FFFF, &.{7});
    cpu.regs[1] = 0xFFFF_FFFF;
    try runToHalt(&cpu);
    try testing.expectEqual(5, cpu.peek(0));
    try testing.expectEqual(7, cpu.peek(0xFFFF_FFFF));
    try testing.expectEqual(4, cpu.regs[15]);
    // Writing 0 to an untouched page allocates nothing.
    try cpu.mem.write(0x8000_0000, 0);
    try testing.expectEqual(2, cpu.mem.count);
}

test "the console takes the low byte of a write, and memory keeps nothing" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)), console_addr, 0x1234_5648, // MOVE @0xFFFFFF00, 0x12345648 ("H")
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)), console_addr, 0x69, // MOVE @0xFFFFFF00, 0x69 ("i")
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), console_addr, // MOVE R1, @0xFFFFFF00
        HALT,
    });
    var buf: [8]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    cpu.console = &w;
    cpu.regs[1] = 7;
    try runToHalt(&cpu);
    try testing.expectEqualStrings("Hi", w.buffered());
    try testing.expectEqual(0, cpu.regs[1]);
    try testing.expectEqual(1, cpu.mem.count); // only the program's page
}

test "with input, a console read returns the next byte, then the end" {
    // MOVE R1, @0xFFFFFF00 three times, into R1, R2, and R3, then HALT.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(2), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(3), ind_imm(0), reg(0)), console_addr,
        HALT,
    });
    var r: std.Io.Reader = .fixed("A\xff");
    cpu.input = .fromReader(&r);
    try runToHalt(&cpu);
    try testing.expectEqual(0x141, cpu.regs[1]);
    try testing.expectEqual(0x1ff, cpu.regs[2]);
    try testing.expectEqual(0x200, cpu.regs[3]);
    // A look from outside takes no byte.
    try testing.expectEqual(0, cpu.peek(console_addr));
}

test "with input that can have no byte, a console read returns 0 then" {
    // MOVE R1, @0xFFFFFF00 four times, into R1 to R4, then HALT.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(2), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(3), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(4), ind_imm(0), reg(0)), console_addr,
        HALT,
    });
    const Script = struct {
        answers: []const Input.Next,
        fn next(ctx: *anyopaque) Input.Next {
            const self: *@This() = @ptrCast(@alignCast(ctx));
            const a = self.answers[0];
            self.answers = self.answers[1..];
            return a;
        }
    };
    var script: Script = .{ .answers = &.{ .none, .{ .byte = 'A' }, .none, .end } };
    cpu.input = .{ .ctx = &script, .next_fn = Script.next };
    for (1..5) |r| cpu.regs[r] = 7;
    try runToHalt(&cpu);
    try testing.expectEqual(0, cpu.regs[1]);
    try testing.expectEqual(0x141, cpu.regs[2]);
    try testing.expectEqual(0, cpu.regs[3]);
    try testing.expectEqual(0x200, cpu.regs[4]);
    try testing.expectEqual(0, script.answers.len);
}

test "idle reads are the console reads that find no byte and the reads of TIME_LO (DEVICES §1.6)" {
    // MOVE R1, @CONSOLE twice, then MOVE R2, @TIME_LO, MOVE R3, @TIME_HI,
    // MOVE R4, @CYCLE_LO, and HALT. The first console read finds no byte
    // and the second a byte; of the counters, only TIME_LO is idle.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), console_addr,
        alu_iw(.always, MOVE, .none, reg(2), ind_imm(0), reg(0)), perf_base + 4,
        alu_iw(.always, MOVE, .none, reg(3), ind_imm(0), reg(0)), perf_base + 5,
        alu_iw(.always, MOVE, .none, reg(4), ind_imm(0), reg(0)), perf_base,
        HALT,
    });
    const Script = struct {
        answers: []const Input.Next,
        fn next(ctx: *anyopaque) Input.Next {
            const self: *@This() = @ptrCast(@alignCast(ctx));
            const a = self.answers[0];
            self.answers = self.answers[1..];
            return a;
        }
    };
    var script: Script = .{ .answers = &.{ .none, .{ .byte = 'A' } } };
    cpu.input = .{ .ctx = &script, .next_fn = Script.next };
    try cpu.step();
    try testing.expectEqual(1, cpu.idle_reads);
    try testing.expectEqual(0, cpu.time_reads);
    try cpu.step();
    try testing.expectEqual(1, cpu.idle_reads);
    try cpu.step();
    try testing.expectEqual(2, cpu.idle_reads);
    try testing.expectEqual(1, cpu.time_reads);
    try runToHalt(&cpu);
    try testing.expectEqual(2, cpu.idle_reads);
    try testing.expectEqual(1, cpu.time_reads);
    // A peek is no read, and with --no-cycle-counter TIME_LO is memory.
    _ = cpu.peek(perf_base + 4);
    cpu.cycle_counter = false;
    _ = cpu.read(perf_base + 4);
    try testing.expectEqual(2, cpu.idle_reads);
    try testing.expectEqual(1, cpu.time_reads);
    // A reset leaves the counts.
    cpu.reset();
    try testing.expectEqual(2, cpu.idle_reads);
    try testing.expectEqual(1, cpu.time_reads);
}

test "the joysticks are read-only, with their signature (DEVICES §14)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try testing.expectEqual(0xFFFC_0010, joys_base);
    for ([_]u32{ 0, 0, 0x4A4F5953 }, 0..) |want, i| {
        try testing.expectEqual(want, cpu.read(joys_base + @as(u32, @intCast(i))));
    }
    // The controllers' switches and the host's, ORed, each joystick its own.
    cpu.joys = .{ joy_up, joy_fire };
    cpu.host_joys = .{ joy_up | joy_left, 0 };
    try testing.expectEqual(0x05, cpu.read(joys_base));
    try testing.expectEqual(0x10, cpu.peek(joys_base + 1));
    // A program's write is ignored.
    for (0..3) |i| try cpu.write(joys_base + @as(u32, @intCast(i)), 0);
    try testing.expectEqual(0x05, cpu.read(joys_base));
    try testing.expectEqual(0x10, cpu.read(joys_base + 1));
    try testing.expectEqual(0x4A4F5953, cpu.read(joys_base + 2));
    // An instruction fetch reads them as a data read does.
    cpu.regs[15] = joys_base + 1;
    try testing.expectEqual(0x10, cpu.fetch());
    try testing.expectEqual(0x4A4F5953, cpu.fetch());
    // The host's write replaces bits 4..0 of its joystick, and sets no key.
    try testing.expect(cpu.writeHostKeys(joys_base, 0xFFFF_FFEA));
    try testing.expect(!cpu.writeHostKeys(joys_base + 2, 0));
    try testing.expectEqual(0x0B, cpu.read(joys_base));
    try testing.expectEqual(0x10, cpu.read(joys_base + 1));
    for (0..key_words) |i| try testing.expectEqual(0, cpu.read(keys_base + @as(u32, @intCast(i))));
    try testing.expect(cpu.writeHostKeys(keys_base + 7, 0x8000_0000));
    cpu.releaseHostKeys();
    try testing.expectEqual(0x01, cpu.read(joys_base));
    try testing.expectEqual(0, cpu.read(keys_base + 7));
    // The words beside them are memory.
    for ([_]u32{ joys_base - 1, joys_base + 3 }) |a| {
        try cpu.write(a, 0xFFFF_FFFF);
        try testing.expectEqual(0xFFFF_FFFF, cpu.read(a));
    }
    // With --no-keys, all 3 words are memory.
    cpu.keys_enabled = false;
    try testing.expect(!cpu.writeHostKeys(joys_base, 1));
    for (0..3) |i| {
        const a = joys_base + @as(u32, @intCast(i));
        try testing.expectEqual(0, cpu.read(a));
        try cpu.write(a, 0xFFFF_FFFF);
        try testing.expectEqual(0xFFFF_FFFF, cpu.read(a));
    }
}

test "the keys held down are read-only, with their signature (DEVICES §14)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    // No key is held, and the signature is "KEYS".
    for (0..key_words) |i| try testing.expectEqual(0, cpu.read(keys_base + @as(u32, @intCast(i))));
    try testing.expectEqual(0x4B455953, cpu.read(keys_base + 8));
    // A read and a peek give the words that the window keeps.
    cpu.keys[2] = 0x10000;
    cpu.keys[7] = 0x22;
    try testing.expectEqual(0x10000, cpu.read(keys_base + 2));
    try testing.expectEqual(0x22, cpu.peek(keys_base + 7));
    // The keys of --keys are ORed with the window's (DEVICES §14.2).
    cpu.host_keys[2] = 0x8;
    cpu.host_keys[7] = 0x22;
    try testing.expectEqual(0x10008, cpu.read(keys_base + 2));
    try testing.expectEqual(0x22, cpu.peek(keys_base + 7));
    cpu.keys = @splat(0);
    try testing.expectEqual(0x8, cpu.read(keys_base + 2));
    cpu.host_keys = @splat(0);
    cpu.keys[2] = 0x10000;
    cpu.keys[7] = 0x22;
    // A write is ignored, and writes no memory.
    try cpu.write(keys_base + 2, 0xFFFF_FFFF);
    try cpu.write(keys_base + 8, 0);
    try testing.expectEqual(0x10000, cpu.read(keys_base + 2));
    try testing.expectEqual(0x4B455953, cpu.read(keys_base + 8));
    try testing.expectEqual(0, cpu.mem.read(keys_base + 8));
    // An instruction fetch reads them as a data read does.
    cpu.regs[15] = keys_base + 8;
    try testing.expectEqual(0x4B455953, cpu.fetch());
    // A reset leaves them.
    cpu.reset();
    try testing.expectEqual(0x10000, cpu.read(keys_base + 2));
    // The words around them are memory.
    try cpu.write(keys_base + 9, 0x66);
    try testing.expectEqual(0x66, cpu.read(keys_base + 9));
    try cpu.write(keys_base -% 1, 0x77);
    try testing.expectEqual(0x77, cpu.read(keys_base -% 1));
    // With --no-keys, all 9 words are memory.
    cpu.keys_enabled = false;
    try testing.expectEqual(0, cpu.read(keys_base + 8));
    try cpu.write(keys_base + 8, 0x55);
    try testing.expectEqual(0x55, cpu.read(keys_base + 8));
    try cpu.write(keys_base + 2, 0x44);
    try testing.expectEqual(0x44, cpu.peek(keys_base + 2));
}

test "the frame counter counts frames of the microsecond counter, or of the window (DEVICES §1.11)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    // Without a clock, the microseconds are the steps'.
    cpu.perf.micros = frame_us - 1;
    try testing.expectEqual(0, cpu.read(frame_addr));
    cpu.perf.micros = frame_us;
    try testing.expectEqual(1, cpu.read(frame_addr));
    // A read is an idle read, and one of a time; a peek is neither.
    try testing.expectEqual(2, cpu.idle_reads);
    try testing.expectEqual(2, cpu.time_reads);
    try testing.expectEqual(1, cpu.peek(frame_addr));
    try testing.expectEqual(2, cpu.idle_reads);
    // It reads no snapshot of TIME_LO, and takes none.
    try testing.expectEqual(0, cpu.perf.micros_snap);
    // It wraps in 32 bits.
    cpu.perf.micros = (@as(u64, 1) << 32) * frame_us + 2 * frame_us;
    try testing.expectEqual(2, cpu.read(frame_addr));
    // A write is ignored.
    try cpu.write(frame_addr, 0x55);
    try testing.expectEqual(2, cpu.read(frame_addr));
    try testing.expectEqual(0, cpu.mem.read(frame_addr));
    // With the window's frames, it reads those.
    cpu.window_frames = true;
    cpu.frames = 7;
    try testing.expectEqual(7, cpu.read(frame_addr));
    try testing.expectEqual(7, cpu.peek(frame_addr));
    // With --no-cycle-counter it is memory, and its reads are not idle.
    cpu.cycle_counter = false;
    try cpu.write(frame_addr, 0x55);
    try testing.expectEqual(0x55, cpu.read(frame_addr));
    try testing.expectEqual(5, cpu.idle_reads);
    // The next word is memory.
    cpu.cycle_counter = true;
    try cpu.write(frame_addr + 1, 0x66);
    try testing.expectEqual(0x66, cpu.read(frame_addr + 1));
}

test "the read counter counts data reads, and a write sets it" {
    // MOVE @0xFFFFFF01, 5;  ADD R1, @0xFFFFFF01, @0xFFFFFF01;  HALT
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),        counter_addr, 5,
        alu_iw(.always, ADD, .none, reg(1), ind_imm(0), ind_imm(0)), counter_addr, counter_addr,
        HALT,
    });
    try runToHalt(&cpu);
    try testing.expectEqual(5 + 6, cpu.regs[1]);
    try testing.expectEqual(7, cpu.peek(counter_addr));
    try testing.expectEqual(7, cpu.read_count);
}

test "the math unit's results, with division by zero and overflow (DEVICES §2)" {
    // A, B, then SMUL_LO, SMUL_HI, UMUL_LO, UMUL_HI, SDIV_Q, SDIV_R, UDIV_Q, UDIV_R.
    const cases = [_][10]u32{
        .{ 7, 3, 21, 0, 21, 0, 2, 1, 2, 1 },
        // -7 * 2 = -14; 0xFFFFFFF9 * 2 = 0x1_FFFFFFF2; -7 / 2 = -3 rem -1.
        .{ 0xFFFF_FFF9, 2, 0xFFFF_FFF2, 0xFFFF_FFFF, 0xFFFF_FFF2, 1, 0xFFFF_FFFD, 0xFFFF_FFFF, 0x7FFF_FFFC, 1 },
        // -1 * -1 = 1; 0xFFFFFFFF^2 = 0xFFFFFFFE_00000001.
        .{ 0xFFFF_FFFF, 0xFFFF_FFFF, 1, 0, 1, 0xFFFF_FFFE, 1, 0, 1, 0 },
        // -2^31 * -1 = 2^31; 2^31 * (2^32 - 1) = 0x7FFFFFFF_80000000; -2^31 / -1 overflows.
        .{ 0x8000_0000, 0xFFFF_FFFF, 0x8000_0000, 0, 0x8000_0000, 0x7FFF_FFFF, 0x8000_0000, 0, 0, 0x8000_0000 },
        // -5 / 0 and 0xFFFFFFFB / 0.
        .{ 0xFFFF_FFFB, 0, 0, 0, 0, 0, 0xFFFF_FFFF, 0xFFFF_FFFB, 0xFFFF_FFFF, 0xFFFF_FFFB },
    };
    for (cases) |c| {
        const mpu: Mpu = .{ .a = c[0], .b = c[1] };
        for (0..10) |i| try testing.expectEqual(c[i], mpu.read(@intCast(i)));
        for (13..16) |i| try testing.expectEqual(0, mpu.read(@intCast(i)));
    }
}

test "the math unit's bit counts of A (DEVICES §2)" {
    // A, then CLZ, CTZ, and POPCNT.
    const cases = [_][4]u32{
        .{ 0, 32, 32, 0 },
        .{ 1, 31, 0, 1 },
        .{ 0x8000_0000, 0, 31, 1 },
        .{ 0xFFFF_FFFF, 0, 0, 32 },
        .{ 0x0001_0000, 15, 16, 1 },
        .{ 0x00F0_0F00, 8, 8, 8 },
        .{ 0x7FFF_FFFE, 1, 1, 30 },
    };
    for (cases) |c| {
        var mpu: Mpu = .{ .a = c[0], .b = 0x1234_5678 };
        for (0..3) |k| try testing.expectEqual(c[k + 1], mpu.read(@intCast(10 + k)));
        // They depend on A only.
        mpu.write(1, 0);
        for (0..3) |k| try testing.expectEqual(c[k + 1], mpu.read(@intCast(10 + k)));
    }
}

test "the math unit's square root of C (DEVICES §2)" {
    // C, then Q and the remainder C - Q^2.
    const cases = [_][3]u64{
        .{ 0, 0, 0 },
        .{ 1, 1, 0 },
        .{ 2, 1, 1 },
        .{ 3, 1, 2 },
        .{ 4, 2, 0 },
        .{ 99, 9, 18 },
        // 2^32 * 2^32 - 1 = (2^32 - 1)^2 + 2 * (2^32 - 1), the widest remainder.
        .{ 0xFFFF_FFFF_FFFF_FFFF, 0xFFFF_FFFF, 0x1_FFFF_FFFE },
        // (2^32 - 1)^2 = 0xFFFFFFFE_00000001.
        .{ 0xFFFF_FFFE_0000_0001, 0xFFFF_FFFF, 0 },
        .{ 0xFFFF_FFFE_0000_0000, 0xFFFF_FFFE, 0x1_FFFF_FFFC },
        // 2^62 = (2^31)^2.
        .{ 1 << 62, 1 << 31, 0 },
    };
    for (cases) |c| {
        var mpu: Mpu = .{ .d = 7 };
        mpu.write(16, @truncate(c[0]));
        mpu.write(17, @truncate(c[0] >> 32));
        try testing.expectEqual(@as(u32, @truncate(c[1])), mpu.read(28));
        try testing.expectEqual(@as(u32, @truncate(c[2])), mpu.read(29));
        try testing.expectEqual(@as(u32, @truncate(c[2] >> 32)), mpu.read(30));
        try testing.expectEqual(0, mpu.read(31));
    }
}

test "the math unit's 64-bit division, with division by zero and overflow (DEVICES §2)" {
    // C, D, then the signed quotient and remainder, and the unsigned ones.
    const cases = [_][6]u64{
        .{ 100, 7, 14, 2, 14, 2 },
        // -7 / 2 = -3 rem -1; 2^64 - 7 = 2 * 0x7FFFFFFF_FFFFFFFC + 1.
        .{ 0xFFFF_FFFF_FFFF_FFF9, 2, 0xFFFF_FFFF_FFFF_FFFD, 0xFFFF_FFFF_FFFF_FFFF, 0x7FFF_FFFF_FFFF_FFFC, 1 },
        // -2^63 / -1 overflows; unsigned, 2^63 / (2^64 - 1) = 0 rem 2^63.
        .{ 1 << 63, 0xFFFF_FFFF_FFFF_FFFF, 1 << 63, 0, 0, 1 << 63 },
        // -5 / 0.
        .{ 0xFFFF_FFFF_FFFF_FFFB, 0, 0xFFFF_FFFF_FFFF_FFFF, 0xFFFF_FFFF_FFFF_FFFB, 0xFFFF_FFFF_FFFF_FFFF, 0xFFFF_FFFF_FFFF_FFFB },
        // 2^40 + 3 = 2^20 * 2^20 + 3.
        .{ (1 << 40) + 3, 1 << 20, 1 << 20, 3, 1 << 20, 3 },
    };
    for (cases) |c| {
        var mpu: Mpu = .{};
        mpu.write(16, @truncate(c[0]));
        mpu.write(17, @truncate(c[0] >> 32));
        mpu.write(18, @truncate(c[1]));
        mpu.write(19, @truncate(c[1] >> 32));
        for (0..6) |k| {
            try testing.expectEqual(@as(u32, @truncate(c[k])), mpu.read(@intCast(16 + 2 * k)));
            try testing.expectEqual(@as(u32, @truncate(c[k] >> 32)), mpu.read(@intCast(17 + 2 * k)));
        }
        try testing.expectEqual(0, mpu.read(31));
    }
}

test "the math unit takes writes to A and B only, and memory keeps nothing" {
    // MOVE @A, 6;  MOVE @B, 7;  MOVE @UMUL_LO, 5;  MOVE R1, @UMUL_LO;  HALT
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),     mpu_base,     6,
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),     mpu_base + 1, 7,
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),     mpu_base + 4, 5,
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), mpu_base + 4, HALT,
    });
    try runToHalt(&cpu);
    try testing.expectEqual(42, cpu.regs[1]);
    try testing.expectEqual(42, cpu.peek(mpu_base + 4));
    try testing.expectEqual(1, cpu.mem.count); // only the program's page
    cpu.reset();
    try testing.expectEqual(0, cpu.peek(mpu_base));
}

test "a write to one half of C or D keeps the other half (DEVICES §2)" {
    // mpu64.nasm writes all four words, low first, so a write of a low
    // word that cleared the high word would go unseen there.
    var mpu: Mpu = .{};
    mpu.write(17, 0x1111_1111); // C_HI
    mpu.write(16, 0x2222_2222); // C_LO
    mpu.write(19, 0x3333_3333); // D_HI
    mpu.write(18, 0x4444_4444); // D_LO
    try testing.expectEqual(0x1111_1111_2222_2222, mpu.c);
    try testing.expectEqual(0x3333_3333_4444_4444, mpu.d);
    mpu.write(16, 5);
    mpu.write(19, 6);
    try testing.expectEqual([4]u32{ 5, 0x1111_1111, 0x4444_4444, 6 }, [4]u32{ mpu.read(16), mpu.read(17), mpu.read(18), mpu.read(19) });
    // The 64-bit operands do not touch A and B, nor the other way round.
    mpu.write(0, 7);
    try testing.expectEqual(0, mpu.read(1));
    try testing.expectEqual(0x1111_1111_0000_0005, mpu.c);
}

test "a read of a counter's low word keeps its high word for the next read (DEVICES §3)" {
    var perf: Perf = .{ .instrs = 0xFFFF_FFFF, .cycles = 0x1_2345_6789 };
    try testing.expectEqual(0xFFFF_FFFF, perf.read(2));
    perf.instrs += 1; // the low word wraps between the two reads
    try testing.expectEqual(0, perf.read(3)); // the snapshot, not the counter
    try testing.expectEqual(0, perf.read(2));
    try testing.expectEqual(1, perf.read(3));
    // The cycle counter has a snapshot of its own, still 0.
    try testing.expectEqual(0, perf.read(1));
    try testing.expectEqual(0x2345_6789, perf.read(0));
    try testing.expectEqual(1, perf.read(1));
    try testing.expectEqual(0, perf.read(6));
    try testing.expectEqual(0, perf.read(15));
    // The fetch statistics read 0.
    try testing.expectEqual(0, perf.read(16));
    try testing.expectEqual(0, perf.read(63));
    // peek leaves the snapshots alone.
    perf.cycles = 0x5_0000_0000;
    try testing.expectEqual(0, perf.peek(0));
    try testing.expectEqual(1, perf.peek(1));
}

test "the microsecond counter has a snapshot of its own (DEVICES §3)" {
    var perf: Perf = .{ .micros = 0x1_FFFF_FFFF, .instrs = 0x7_0000_0000 };
    try testing.expectEqual(0xFFFF_FFFF, perf.read(4));
    perf.micros += 1; // the low word wraps between the two reads
    try testing.expectEqual(1, perf.read(5)); // the snapshot, not the counter
    try testing.expectEqual(0, perf.read(4));
    try testing.expectEqual(2, perf.read(5));
    try testing.expectEqual(0, perf.read(1)); // the cycle snapshot is untouched
    try testing.expectEqual(0, perf.read(3));
    perf.micros = 0x5_0000_0000; // peek takes no snapshot
    try testing.expectEqual(0, perf.peek(4));
    try testing.expectEqual(2, perf.peek(5));
}

test "the counters count instructions and steps, and ignore writes (DEVICES §3)" {
    // 0:  MOVE R1, @INSTR_LO    0 instructions before it
    // 2:  ?Z MOVE R2, 7         skipped, but counts
    // 4:  MOVE R2, @INSTR_LO    2
    // 6:  MOVE R3, @CYCLE_LO    3 steps before it
    // 8:  MOVE R4, @INSTR_LO    4
    // 10: MOVE R5, @CYCLE_LO    5 steps
    // 12: HALT                  the 7th instruction and step
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), perf_base + 2,
        alu_iw(.z, MOVE, .none, reg(2), imm(0), reg(0)),          7,
        alu_iw(.always, MOVE, .none, reg(2), ind_imm(0), reg(0)), perf_base + 2,
        alu_iw(.always, MOVE, .none, reg(3), ind_imm(0), reg(0)), perf_base,
        alu_iw(.always, MOVE, .none, reg(4), ind_imm(0), reg(0)), perf_base + 2,
        alu_iw(.always, MOVE, .none, reg(5), ind_imm(0), reg(0)), perf_base,
        HALT,
    });
    try runToHalt(&cpu);
    try testing.expectEqual([5]u32{ 0, 2, 3, 4, 5 }, cpu.regs[1..6].*);
    try testing.expectEqual(7, cpu.perf.instrs);
    try testing.expectEqual(7, cpu.perf.cycles);
    try cpu.write(perf_base + 2, 99);
    try cpu.write(perf_base + 3, 99);
    try testing.expectEqual(7, cpu.peek(perf_base + 2));
    try testing.expectEqual(0, cpu.peek(perf_base + 3));
    // The words after RANDOM, 0x13 and 0x14, and the fetch statistics are
    // not memory: they ignore writes and read 0.
    try cpu.write(perf_base + 0x13, 3);
    try testing.expectEqual(0, cpu.read(perf_base + 0x13));
    try testing.expectEqual(0, cpu.read(perf_base + 0x14));
    try cpu.write(perf_base + 0x10, 3);
    try cpu.write(perf_base + 0x3F, 99);
    try testing.expectEqual(0, cpu.read(perf_base + 0x10));
    try testing.expectEqual(0, cpu.peek(perf_base + 0x3F));
    try cpu.write(perf_base + 0x40, 5); // past them, memory
    try testing.expectEqual(5, cpu.read(perf_base + 0x40));
    cpu.reset();
    try testing.expectEqual(Perf{}, cpu.perf);
}

test "the counters wrap from 2^64 - 1 to 0 (DEVICES §3)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.perf.instrs = std.math.maxInt(u64);
    cpu.perf.cycles = std.math.maxInt(u64);
    cpu.perf.micros = std.math.maxInt(u64);
    try cpu.step(); // a NOP at 0
    try testing.expectEqual(0, cpu.perf.instrs);
    try testing.expectEqual(0, cpu.perf.cycles);
    try testing.expectEqual(0, cpu.perf.micros);
}

test "with a clock, the microsecond counter counts the host's time while running (DEVICES §3)" {
    // 0: MOVE R1, @TIME_LO
    // 2: HALT
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{ alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), perf_base + 4, HALT });
    var clock: Clock = .{ .io = testing.io };
    cpu.clock = &clock;
    // Stopped, it counts nothing.
    try testing.expectEqual(0, cpu.peek(perf_base + 4));
    clock.ns = 5_000_999;
    try cpu.step();
    try testing.expectEqual(5000, cpu.regs[1]);
    try testing.expectEqual(5000, cpu.perf.micros_snap);
    // Running, it counts on, and the steps add nothing of their own.
    clock.start();
    clock.since.? -= 3 * std.time.ns_per_ms;
    try testing.expect(cpu.peek(perf_base + 4) >= 8000);
    // The halt stops it.
    try cpu.step();
    try testing.expectEqual(.halt, cpu.halt_reason);
    try testing.expectEqual(null, clock.since);
    const at_halt = cpu.peek(perf_base + 4);
    try testing.expect(at_halt >= 8000);
    try testing.expectEqual(at_halt, clock.micros());
    try testing.expectEqual(5000, cpu.perf.micros);
    // A reset sets it to 0.
    cpu.reset();
    try testing.expectEqual(0, clock.ns);
    try testing.expectEqual(0, cpu.peek(perf_base + 4));
}

test "the clock counts nothing for a host's clock that goes back" {
    var clock: Clock = .{ .io = testing.io, .ns = 7000 };
    clock.since = std.math.maxInt(i96);
    try testing.expectEqual(7, clock.micros());
    clock.stop();
    try testing.expectEqual(7000, clock.ns);
}

test "without the cycle counter, its words and the microsecond counter's are memory (--no-cycle-counter)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.cycle_counter = false;
    try cpu.write(perf_base, 5);
    try cpu.write(perf_base + 1, 6);
    try cpu.write(perf_base + 2, 7); // still the instruction counter: ignored
    try testing.expectEqual(5, cpu.read(perf_base));
    try testing.expectEqual(6, cpu.peek(perf_base + 1));
    try testing.expectEqual(0, cpu.read(perf_base + 2));
    try testing.expectEqual(0, cpu.perf.cycles_snap); // no snapshot was taken
    try cpu.write(perf_base + 4, 8);
    try cpu.write(perf_base + 5, 9);
    try testing.expectEqual(8, cpu.read(perf_base + 4));
    try testing.expectEqual(9, cpu.peek(perf_base + 5));
    try testing.expectEqual(0, cpu.perf.micros_snap);
    cpu.cycle_counter = true;
    try testing.expectEqual(0, cpu.read(perf_base)); // the counter again, not the memory
}

test "RANDOM with --step-time follows the steps and the reads before it, and a reset leaves it (DEVICES §15)" {
    // 0: XOR R1, @RANDOM, @RANDOM;  3: MOVE R2, @RANDOM;  5: HALT
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, XOR, .none, reg(1), ind_imm(0), ind_imm(0)), random_addr, random_addr,
        alu_iw(.always, MOVE, .none, reg(2), ind_imm(0), reg(0)),    random_addr, HALT,
    });
    // A peek is the first read of the next step, and changes nothing.
    try testing.expectEqual(stepRandom(0, 0), cpu.peek(random_addr));
    try testing.expectEqual(stepRandom(0, 0), cpu.peek(random_addr));
    try cpu.write(random_addr, 5); // ignored
    try cpu.step();
    try testing.expectEqual(stepRandom(0, 0) ^ stepRandom(0, 1), cpu.regs[1]);
    try testing.expect(cpu.regs[1] != 0); // the two reads differ
    try cpu.step();
    try testing.expectEqual(stepRandom(1, 0), cpu.regs[2]);
    // A reset, as by a start over the debug link, does not repeat them.
    try runToHalt(&cpu);
    cpu.reset();
    try runToHalt(&cpu);
    try testing.expectEqual(stepRandom(3, 0) ^ stepRandom(3, 1), cpu.regs[1]);
    try testing.expectEqual(stepRandom(4, 0), cpu.regs[2]);
    try testing.expectEqual(6, cpu.random_steps);
}

test "the words of stepRandom are never 0, and differ (DEVICES §15)" {
    try testing.expectEqual(0xC4C4_E541, stepRandom(0, 0)); // test/randomword.py
    for (0..4096) |s| {
        for (0..4) |k| try testing.expect(stepRandom(s, @intCast(k)) != 0);
        try testing.expect(stepRandom(s, 0) != stepRandom(s, 1));
        try testing.expect(stepRandom(s, 0) != stepRandom(s + 1, 0));
    }
}

test "RANDOM from the host's source is never 0, and differs from read to read (DEVICES §15)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.random_io = testing.io;
    var words: [64]u32 = undefined;
    for (&words, 0..) |*w, i| {
        w.* = if (i % 2 == 0) cpu.read(random_addr) else cpu.peek(random_addr);
        try testing.expect(w.* != 0);
        for (words[0..i]) |v| try testing.expect(v != w.*);
    }
}

test "without the cycle counter, RANDOM is memory (--no-cycle-counter)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.cycle_counter = false;
    try testing.expectEqual(0, cpu.read(random_addr));
    try cpu.write(random_addr, 5);
    try testing.expectEqual(5, cpu.read(random_addr));
    try testing.expectEqual(5, cpu.peek(random_addr));
    try cpu.write(random_addr + 1, 6); // the next word reads 0, as before
    try testing.expectEqual(0, cpu.read(random_addr + 1));
}

test "a reset of the processor leaves the clock of the time of day (DEVICES §10)" {
    // 0: MOVE R1, R1, then the clock is set and the processor reset, as
    // by a start over the debug link.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{ alu_iw(.always, MOVE, .none, reg(1), reg(1), reg(0)), HALT });
    try cpu.step();
    try testing.expectEqual(1, cpu.peek(perf_base + 6)); // one step, one microsecond
    try cpu.write(perf_base + 7, 3);
    try cpu.write(perf_base + 8, 4);
    try cpu.write(perf_base + 6, 5);
    try testing.expectEqual(5, cpu.read(perf_base + 6));
    cpu.reset();
    try testing.expectEqual(5, cpu.peek(perf_base + 6));
    try testing.expectEqual(3, cpu.peek(perf_base + 7)); // the snapshot
    try testing.expectEqual(4, cpu.peek(perf_base + 8));
    try testing.expectEqual(1, cpu.peek(perf_base + 9)); // still set
    try testing.expectEqual(4 << 32 | 3, cpu.tod.stage);
    try cpu.step(); // the clock counts on from where it was
    try testing.expectEqual(6, cpu.peek(perf_base + 6));
}

test "on the host's clock, the clock of the time of day reads the time plus what a write set (DEVICES §10)" {
    var tod: Tod = .{};
    tod.useHost(testing.io);
    try testing.expectEqual(1, tod.peek(3));
    _ = tod.read(0);
    try testing.expect(tod.snap > 1_700_000_000); // after 2023
    tod.write(1, 100);
    tod.write(2, 0);
    tod.write(0, 0);
    _ = tod.read(0);
    try testing.expect(tod.snap == 100 or tod.snap == 101);
    tod.write(3, 1); // clears "set", whatever the value
    try testing.expectEqual(0, tod.peek(3));
}

test "a read of CLOCK_USEC takes the microseconds and the seconds at one instant (DEVICES §10)" {
    // The clock is set to 10 microseconds before the end of a second, and
    // read until the second has turned: the times read never go
    // backwards, as they would if the seconds were taken at another
    // instant than the microseconds. Twenty turns, as the two instants
    // would be apart by far less than a second.
    var tod: Tod = .{};
    tod.useHost(testing.io);
    for (0..20) |_| {
        tod.write(1, 100);
        tod.write(2, 0);
        tod.write(0, 999_990);
        var last: u128 = 0;
        while (true) {
            const us = tod.read(0);
            const t = @as(u128, tod.snap) * std.time.us_per_s + us;
            try testing.expect(t >= last);
            last = t;
            if (tod.snap > 100) break;
        }
    }
}

test "instruction fetches from the I/O range read 0 (§8.3)" {
    // 0xFFFFFEFF: MOVE R1, c, with c at 0xFFFFFF00 holding 7. The constant
    // is fetched from the I/O range, so R1 = 0. Then the words at
    // 0xFFFFFF01 (the read counter), 0xFFFFFF02 (CONSOLE_IRQ), and the
    // HALT at 0xFFFFFF03 are fetched as 0, NOPs, but a data read still
    // sees the HALT.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0xFFFF_FEFF, &.{ alu_iw(.always, MOVE, .none, reg(1), imm(0), reg(0)), 7, 0, 0, HALT });
    cpu.regs[15] = 0xFFFF_FEFF;
    cpu.regs[1] = 9;
    try cpu.step();
    try testing.expectEqual(0, cpu.regs[1]);
    try testing.expectEqual(0xFFFF_FF01, cpu.regs[15]);
    try cpu.step();
    try cpu.step();
    try cpu.step();
    try testing.expect(!cpu.halted());
    try testing.expectEqual(0xFFFF_FF04, cpu.regs[15]);
    try testing.expectEqual(0, cpu.read_count);
    try testing.expectEqual(HALT, cpu.read(0xFFFF_FF03));
}

/// Run `cpu` for `n` steps, tracing into a buffer, and return the trace.
fn traceSteps(cpu: *Cpu, buf: []u8, n: usize) ![]const u8 {
    var w: std.Io.Writer = .fixed(buf);
    cpu.trace = &w;
    defer cpu.trace = null;
    for (0..n) |_| try cpu.step();
    return w.buffered();
}

test "trace: write, jump, skip and halt" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)), 0x50, 7, // 0: MOVE @0x50, 7 (mode 011)
        alu_iw(.always, MOVE, .none, reg(15), imm(0), reg(0)), 6, // 3: MOVE R15, 6
        HALT, // 5
        alu_iw(.z, MOVE, .none, reg(1), imm(0), reg(0)), 1, // 6: ?Z MOVE R1, 1
        alu_iw(.always, DEC, .m, reg(2), reg(2), reg(0)), // 8: DEC[M] R2, R2
        HALT, // 9
    });
    var buf: [512]u8 = undefined;
    try testing.expectEqualStrings(
        \\00000000 000c1800 [00000050]=00000007
        \\00000003 0003d800 R15=00000006
        \\00000006 30005800 skipped
        \\00000008 02a08100 R2=ffffffff R14=17000000
        \\00000009 0c000000 HALT
        \\
    , try traceSteps(&cpu, &buf, 5));
}

test "trace: control instructions, HALT and reserved (§5.3)" {
    // A skipped control word, then a reserved one: command 7.
    var buf: [512]u8 = undefined;
    var cpu2 = Cpu.init(testing.allocator);
    defer cpu2.deinit();
    try load(&cpu2, 0, &.{ 0x8CE0_0000, 0x0CE0_0000 });
    try testing.expectEqualStrings(
        \\00000000 8ce00000 skipped
        \\00000001 0ce00000 reserved control instruction
        \\
    , try traceSteps(&cpu2, &buf, 2));

    // INT 2 of before #162 is reserved too, and changes nothing.
    var cpu3 = Cpu.init(testing.allocator);
    defer cpu3.deinit();
    try load(&cpu3, 0, &.{OLD_INT2});
    try testing.expectEqualStrings(
        \\00000000 0c400002 reserved control instruction
        \\
    , try traceSteps(&cpu3, &buf, 1));
}

test "trace: the one-word CALL, JMPR, and JMP (§5.3)" {
    var buf: [512]u8 = undefined;
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, reg(13), imm(0), reg(0)), 0x40, // 0: MOVE R13, 0x40
        0x0CC0_0002, // 2: CALL 5, 5-3 = 2
        HALT, // 3
        HALT, // 4
        0x0CBF_FFFD, // 5: JMPR 3, 3-6 = -3
    });
    // The call pushes 3, the address after it, to 0x3f, then jumps to 5.
    try testing.expectEqualStrings(
        \\00000000 00035800 R13=00000040
        \\00000002 0cc00002 R13=0000003f R15=00000005 [0000003f]=00000003
        \\00000005 0cbffffd R15=00000003
        \\00000003 0c000000 HALT
        \\
    , try traceSteps(&cpu, &buf, 4));
    try testing.expectEqual(1, cpu.perf.stores);
    try testing.expectEqual(2, cpu.perf.jumps);
}

test "the one-word JMP, JMPR, and CALL: conditions, reach, and wrap (§5.3)" {
    // ?Z JMP +5 skipped with Z = 0, then JMP to the farthest forward,
    // 0xfffff from the next instruction, and from there JMP back -0x100000.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{ 0x3C80_0005, 0x0C8F_FFFF });
    try load(&cpu, 0x10_0001, &.{0x0C90_0000}); // to 0x100002 - 0x100000 = 2
    try load(&cpu, 2, &.{HALT});
    try runToHalt(&cpu);
    try testing.expectEqual(.halt, cpu.halt_reason);
    try testing.expectEqual(3, cpu.regs[15]);
    try testing.expectEqual(4, cpu.perf.instrs);
    try testing.expectEqual(1, cpu.perf.skips);
    try testing.expectEqual(2, cpu.perf.jumps);

    // A CALL with R13 = 0 pushes to 0xffffffff, and a JMP back from 0
    // wraps to the top of memory: no read, one write.
    var cpu2 = Cpu.init(testing.allocator);
    defer cpu2.deinit();
    try load(&cpu2, 0, &.{0x0CDF_FFFE}); // CALL -2: 1 - 2 = 0xffffffff
    try cpu2.step();
    try testing.expectEqual(0xFFFF_FFFF, cpu2.regs[13]);
    try testing.expectEqual(0xFFFF_FFFF, cpu2.regs[15]);
    try testing.expectEqual(1, cpu2.read(0xFFFF_FFFF));
    try testing.expectEqual(0, cpu2.perf.reads);
    try testing.expectEqual(1, cpu2.perf.stores);
}

test "trace: console output comes before the line of the instruction that wrote it" {
    // MOVE @0xFFFFFF00, 0x1FF;  MOVE @0xFFFFFF00, 0;  HALT. Each write
    // prints bits 7..0, 0xFF and then 0, whatever they are, and memory
    // keeps nothing. The trace shows the whole word written.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)), console_addr, 0x1FF,
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)), console_addr, 0,
        HALT,
    });
    var buf: [512]u8 = undefined;
    var w: std.Io.Writer = .fixed(&buf);
    cpu.console = &w;
    cpu.trace = &w;
    for (0..3) |_| try cpu.step();
    try testing.expectEqualStrings(
        "\xff00000000 000c1800 [ffffff00]=000001ff\n" ++
            "\x0000000003 000c1800 [ffffff00]=00000000\n" ++
            "00000006 0c000000 HALT\n",
        w.buffered(),
    );
    try testing.expectEqual(0, cpu.peek(console_addr));
    try testing.expectEqual(1, cpu.mem.count); // only the program's page
}

/// An image in memory for the tests of the SD card controller, whose
/// reads and writes fail while `fail` is set.
const TestImage = struct {
    bytes: [2 * sector_bytes]u8 = @splat(0),
    fail: bool = false,

    fn image(self: *TestImage, write_protected: bool) Image {
        return .{ .ctx = self, .last = 1, .write_protected = write_protected, .read_fn = read, .write_fn = write };
    }

    fn read(ctx: *anyopaque, lba: u32, bytes: *[sector_bytes]u8) bool {
        const self: *TestImage = @ptrCast(@alignCast(ctx));
        if (self.fail) return false;
        bytes.* = self.bytes[lba * sector_bytes ..][0..sector_bytes].*;
        return true;
    }

    fn write(ctx: *anyopaque, lba: u32, bytes: *const [sector_bytes]u8) bool {
        const self: *TestImage = @ptrCast(@alignCast(ctx));
        if (self.fail) return false;
        self.bytes[lba * sector_bytes ..][0..sector_bytes].* = bytes.*;
        return true;
    }
};

test "SD card: write protection, and the order of the checks (DEVICES §5)" {
    var img: TestImage = .{};
    var sd: Sd = .{};
    sd.insert(1, img.image(true));
    sd.reset();
    sd.write(4, 1);
    try testing.expectEqual(0x34, sd.read(0)); // present, changed, write-protected
    sd.write(0, 2);
    try testing.expectEqual(2, sd.read(3)); // not ready before write-protected
    sd.write(0, 0);
    try testing.expectEqual(0x22C, sd.read(0)); // ready, type 2, write-protected
    sd.write(1, 2);
    sd.write(0, 2);
    try testing.expectEqual(7, sd.read(3)); // out of range before write-protected
    sd.write(1, 1);
    sd.write(8, 0x12345678);
    sd.write(0, 2);
    try testing.expectEqual(6, sd.read(3));
    try testing.expectEqual(0x22E, sd.read(0)); // and the error bit
    try testing.expectEqual(0, img.bytes[512]); // the card is unchanged
    sd.write(0, 1);
    try testing.expectEqual(0, sd.read(3)); // a Read succeeds
    try testing.expectEqual(0, sd.read(8)); // and fills the buffer from the card
}

test "SD card: a failure of the host is error 5 (DEVICES §5)" {
    var img: TestImage = .{};
    var sd: Sd = .{};
    sd.insert(0, img.image(false));
    sd.write(0, 0);
    img.fail = true;
    sd.write(0, 1);
    try testing.expectEqual(5, sd.read(3));
    sd.write(0, 2);
    try testing.expectEqual(5, sd.read(3));
    img.fail = false;
    sd.write(0, 2);
    try testing.expectEqual(0, sd.read(3));
    try testing.expectEqual(0x20C, sd.read(0)); // still ready, no error bit
}

test "SD card: SD_SELECT, and reset (DEVICES §5)" {
    var img: TestImage = .{};
    var sd: Sd = .{};
    sd.insert(0, img.image(false));
    sd.write(0, 0);
    sd.write(4, 0); // the same slot: no change, so still ready
    try testing.expectEqual(0x20C, sd.read(0));
    sd.write(2, 5);
    sd.write(1, 1);
    sd.write(8, 0xABCD);
    sd.write(4, 3);
    sd.write(0, 0);
    try testing.expectEqual(1, sd.read(3));
    try testing.expectEqual(2, sd.read(0)); // no card, the error bit
    sd.reset();
    for ([_]u32{ 0x14, 0, 0, 0, 0, 0, 2, sd_block }, 0..) |want, i| {
        try testing.expectEqual(want, sd.read(@intCast(i)));
    }
    try testing.expectEqual(0xABCD, sd.buf[40]); // the buffer keeps what it had
}

test "SD card: a host's Init of a card neither ready nor changed (DEVICES §5)" {
    var img: TestImage = .{};
    var sd: Sd = .{};
    sd.insert(0, img.image(false));
    sd.write(0, 0); // the program's Init
    sd.write(4, 1);
    sd.write(4, 0);
    try testing.expectEqual(0x04, sd.read(0)); // present, not ready, not changed
    sd.write(0, 0); // the host's Init
    try testing.expectEqual(0x20C, sd.read(0));
    sd.write(4, 1);
    sd.write(4, 0);
    try testing.expectEqual(0x04, sd.read(0)); // as the program had it
}

test "SD card: the processor's accesses, and a write while stopped" {
    var img: TestImage = .{};
    img.bytes[0] = 0x5A;
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.sd.insert(0, img.image(false));
    try cpu.write(sd_base, 0);
    try cpu.write(sd_base, 1);
    try testing.expectEqual(0x5A, cpu.read(sd_base + 8));
    try testing.expectEqual(0x5A, cpu.peek(sd_base + 8));
    try testing.expectEqual(0, cpu.mem.count);
    cpu.stopped = true;
    try cpu.write(sd_base + 1, 1);
    try testing.expectEqual(0, cpu.read(sd_base + 1));
    cpu.stopped = false;
    cpu.reset();
    try testing.expectEqual(0x14, cpu.read(sd_base));
}

test "SD card: the block of the buffer (DEVICES §5)" {
    var img: TestImage = .{};
    img.bytes[4 * 9] = 0x5A;
    img.bytes[4 * 127 + 3] = 0xA5;
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try testing.expectEqual(sd_block, cpu.read(sd_base + 7)); // SD_BUFFER
    try cpu.write(sd_base + 7, 1);
    try testing.expectEqual(sd_block, cpu.peek(sd_base + 7)); // the write is ignored
    cpu.sd.insert(0, img.image(false));
    try cpu.write(sd_base, 0);
    try cpu.write(sd_base, 1);
    try cpu.write(sd_base + 2, 5); // SD_CHUNK
    try testing.expectEqual(0x5A, cpu.read(sd_block + 9));
    try testing.expectEqual(0xA500_0000, cpu.peek(sd_block + 127));
    // A write through the block is read through the chunks, and back.
    try cpu.write(sd_block + 42, 0xDEAD_BEEF);
    try testing.expectEqual(0xDEAD_BEEF, cpu.read(sd_base + 8 + 2));
    try cpu.write(sd_base + 8 + 7, 0x600D_F00D);
    try testing.expectEqual(0x600D_F00D, cpu.read(sd_block + 47));
    try testing.expectEqual(5, cpu.read(sd_base + 2)); // SD_CHUNK as it was
    try testing.expectEqual(0, cpu.mem.count); // nothing reached memory
    // The reserved words, and the word below, are memory.
    try cpu.write(sd_block + 128, 0x66);
    try cpu.write(sd_block -% 1, 0x77);
    try testing.expectEqual(0x66, cpu.mem.read(sd_block + 128));
    try testing.expectEqual(0x77, cpu.mem.read(sd_block -% 1));
    // A fetch from the block reads 0, whatever the memory holds there.
    try cpu.mem.write(sd_block + 9, 0x0C00_0000);
    cpu.regs[15] = sd_block + 9;
    try testing.expectEqual(0, cpu.fetch());
    // The buffer goes to the card from the block.
    try cpu.write(sd_block + 0, 0x0403_0201);
    try cpu.write(sd_base, 2);
    try testing.expectEqual(0, cpu.read(sd_base + 3));
    try testing.expectEqual(0x02, img.bytes[1]);
}

test "the character ROM reads Spleen's rows and drops a write (DEVICES §1.8)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    // Row 6 of A is 0x0FF0, and row 15 is 0x3FFC.
    const a = font_rom + 32 * 0x41;
    try testing.expectEqual(0x0FF0, cpu.read(a + 6));
    try testing.expectEqual(0x3FFC, cpu.peek(a + 15));
    try testing.expectEqual(0, cpu.read(a));
    try cpu.write(a + 6, 0x1234);
    try cpu.write(a, 0xFFFF);
    // The last row of ÿ, the bottom of its descender, is 0x3FF0.
    try cpu.mem.write(font_rom + font_words - 1, 7);
    try testing.expectEqual(0x0FF0, cpu.read(a + 6));
    try testing.expectEqual(0, cpu.peek(a));
    try testing.expectEqual(0x3FF0, cpu.mem.read(font_rom + font_words - 1));
    try testing.expectEqual(0, cpu.mem.count);
    // The words on either side are memory.
    try cpu.write(font_rom + font_words, 0xABCD_0123);
    try testing.expectEqual(0xABCD_0123, cpu.read(font_rom + font_words));
}

test "the font RAM keeps bits 15..0 of a write (DEVICES §1.8)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try cpu.write(font_ram, 0xFFFF_8001);
    try cpu.write(font_ram + font_words - 1, 0x0001_0000);
    try testing.expectEqual(0x8001, cpu.read(font_ram));
    try testing.expectEqual(0, cpu.read(font_ram + font_words - 1));
    // The word below is memory.
    try cpu.write(font_ram - 1, 0xFFFF_8001);
    try testing.expectEqual(0xFFFF_8001, cpu.read(font_ram - 1));
}

test "the mode word keeps the modes there are, and writes 0 for others (DEVICES §1.10)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try testing.expectEqual(mode_text, cpu.read(screen_mode));
    try cpu.write(screen_mode, mode_chunky);
    try testing.expectEqual(mode_chunky, cpu.read(screen_mode));
    try cpu.write(screen_mode, mode_bitmap);
    try testing.expectEqual(mode_bitmap, cpu.read(screen_mode));
    try cpu.write(screen_mode, mode_hires);
    try testing.expectEqual(mode_hires, cpu.read(screen_mode));
    // Bit 8 shows the sprites in each mode (§13).
    for ([_]u32{ mode_text, mode_chunky, mode_bitmap, mode_hires }) |m| {
        try cpu.write(screen_mode, mode_sprites | m);
        try testing.expectEqual(mode_sprites | m, cpu.read(screen_mode));
        try testing.expectEqual(m, modeOf(cpu.read(screen_mode)));
        try testing.expect(spritesShown(cpu.read(screen_mode)));
        try cpu.write(screen_mode, m);
        try testing.expect(!spritesShown(cpu.read(screen_mode)));
    }
    // Bit 9 is kept with each mode and with the sprites, and turns on the
    // attributes in the text alone (§1.1).
    for ([_]u32{ mode_text, mode_chunky, mode_bitmap, mode_hires }) |m| {
        for ([_]u32{ 0, mode_sprites }) |sp| {
            const v = mode_attrs | sp | m;
            try cpu.write(screen_mode, v);
            try testing.expectEqual(v, cpu.read(screen_mode));
            try testing.expectEqual(m, modeOf(v));
            try testing.expectEqual(sp != 0, spritesShown(v));
            try testing.expectEqual(m == mode_text, attrsShown(v));
            try testing.expect(!attrsShown(sp | m));
        }
    }
    // Bit 10 is kept with each mode, the sprites, and the attributes, and
    // gives the rows their palettes in the high-resolution mode alone
    // (§1.13).
    for ([_]u32{ mode_text, mode_chunky, mode_bitmap, mode_hires }) |m| {
        for ([_]u32{ 0, mode_sprites, mode_attrs, mode_sprites | mode_attrs }) |more| {
            const v = mode_row_palettes | more | m;
            try cpu.write(screen_mode, v);
            try testing.expectEqual(v, cpu.read(screen_mode));
            try testing.expectEqual(m, modeOf(v));
            try testing.expectEqual(m == mode_hires, rowPalettesShown(v));
            try testing.expect(!rowPalettesShown(more | m));
        }
    }
    try testing.expect(!rowPalettesShown(0x1_0403));
    // A word that is no mode, as with --no-screen-mode, is the text.
    try testing.expectEqual(mode_text, modeOf(0x1_0101));
    try testing.expect(!spritesShown(0x1_0101));
    try testing.expect(!attrsShown(0x1_0200));
    try testing.expect(!attrsShown(0x203));
    for ([_]u32{ 4, 0x104, 0x204, 0x304, 0x404, 0xFF, 0x800, 0x803, 0x1_0100, 0x1_0200, 0xFFFF_FFFF }) |v| {
        try cpu.write(screen_mode, mode_chunky);
        try cpu.write(screen_mode, v);
        try testing.expectEqual(mode_text, cpu.read(screen_mode));
    }
    // The words beside it are memory.
    try cpu.write(screen_mode + 1, 7);
    try testing.expectEqual(7, cpu.read(screen_mode + 1));
}

test "without the mode word, it is memory (--no-screen-mode)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.mem.screen_mode_word = false;
    try cpu.write(screen_mode, 2);
    try testing.expectEqual(2, cpu.read(screen_mode));
    try cpu.write(screen_mode, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(screen_mode));
    // And so is the palette, and so are the sprites.
    try cpu.write(palette, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(palette));
    try cpu.write(row_palettes, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(row_palettes));
    try cpu.write(sprites + 1, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(sprites + 1));
    try cpu.write(sprite_palettes, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(sprite_palettes));
}

test "the sprites' words keep what a write gives them (DEVICES §13)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    // A position keeps all 32 bits, and a control word bits 31, 27..8,
    // and 6..0: bits 30..28 and 7 read 0.
    try cpu.write(sprites, 0xFFFF_8001);
    try testing.expectEqual(0xFFFF_8001, cpu.read(sprites));
    try cpu.write(sprites + 1, 0xFFFF_FFFF);
    try testing.expectEqual(0x8FFF_FF7F, cpu.read(sprites + 1));
    try cpu.write(sprites + sprite_regs_words - 2, 0x1234_5678);
    try testing.expectEqual(0x1234_5678, cpu.read(sprites + sprite_regs_words - 2));
    try cpu.write(sprites + sprite_regs_words - 1, 0x7000_0080);
    try testing.expectEqual(0, cpu.read(sprites + sprite_regs_words - 1));
    // Each of the six bits alone, and each of the 7 of the width and of
    // the height.
    for (14..28) |i| {
        const bit = @as(u32, 1) << @intCast(i);
        try cpu.write(sprites + 3, bit | 0x80);
        try testing.expectEqual(bit, cpu.read(sprites + 3));
    }
    for ([_]u32{ sprite_8bit, sprite_behind, sprite_magnify_y, sprite_magnify_x, sprite_mirror_y, sprite_mirror_x }) |bit| {
        try cpu.write(sprites + 3, bit | 0x80);
        try testing.expectEqual(bit, cpu.read(sprites + 3));
    }
    // A palette word keeps bits 23..0, the first and the last.
    try cpu.write(sprite_palettes, 0xAB12_3456);
    try testing.expectEqual(0x0012_3456, cpu.read(sprite_palettes));
    try cpu.write(sprite_palettes + sprite_palette_words - 1, 0xFFFF_FFFF);
    try testing.expectEqual(0x00FF_FFFF, cpu.read(sprite_palettes + sprite_palette_words - 1));
    // A bitmap keeps all 32 bits, the first and the last word.
    try cpu.write(sprite_bitmaps, 0xFEDC_BA98);
    try testing.expectEqual(0xFEDC_BA98, cpu.read(sprite_bitmaps));
    try cpu.write(sprite_bitmaps + sprite_bitmap_words - 1, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(sprite_bitmaps + sprite_bitmap_words - 1));
    // The words after the positions and the palettes are memory.
    try cpu.write(sprites + sprite_regs_words + 1, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(sprites + sprite_regs_words + 1));
    try cpu.write(sprite_palettes + sprite_palette_words, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(sprite_palettes + sprite_palette_words));
}

test "the palettes of the rows keep bits 3..0 of a write (DEVICES §1.13)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try testing.expectEqual(0, cpu.read(row_palettes));
    try cpu.write(row_palettes, 0xFFFF_FFF5);
    try testing.expectEqual(5, cpu.read(row_palettes));
    try cpu.write(row_palettes + row_palettes_words - 1, 0xFFFF_FFFF);
    try testing.expectEqual(0xF, cpu.read(row_palettes + row_palettes_words - 1));
    // An instruction fetch reads them as a data read does.
    cpu.regs[15] = row_palettes;
    try testing.expectEqual(5, cpu.fetch());
    // The words beside them are memory.
    for ([_]u32{ row_palettes - 1, row_palettes + row_palettes_words }) |a| {
        try cpu.write(a, 0xFFFF_FFFF);
        try testing.expectEqual(0xFFFF_FFFF, cpu.read(a));
    }
}

test "the palette keeps bits 23..0 of a write (DEVICES §1.12)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try testing.expectEqual(0, cpu.read(palette));
    try cpu.write(palette, 0xAB12_3456);
    try testing.expectEqual(0x0012_3456, cpu.read(palette));
    try cpu.write(palette + palette_words - 1, 0xFFFF_FFFF);
    try testing.expectEqual(0x00FF_FFFF, cpu.read(palette + palette_words - 1));
    // The words beside it are memory.
    try cpu.write(palette - 1, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(palette - 1));
    try cpu.write(palette + palette_words, 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(palette + palette_words));
}

test "without the fonts, their words are memory (--no-font)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.mem.fonts = false;
    const a = font_rom + 32 * 0x41;
    try testing.expectEqual(0, cpu.read(a + 6));
    try cpu.write(a + 6, 0x1234_5678);
    try testing.expectEqual(0x1234_5678, cpu.read(a + 6));
    try cpu.write(font_ram, 0xFFFF_8001);
    try testing.expectEqual(0xFFFF_8001, cpu.read(font_ram));
    try cpu.write(screen_mode, 4);
    try testing.expectEqual(mode_text, cpu.read(screen_mode));
    var words: [2]u32 = undefined;
    cpu.mem.peekWords(font_rom + 32 * 0x41 + 5, &words);
    try testing.expectEqual([2]u32{ 0, 0x1234_5678 }, words);
}

test "peekWords reads across pages, and the ROM where no page is" {
    var mem: Memory = .init(testing.allocator);
    defer mem.deinit();
    try mem.write(font_ram + 0xFFF, 0x11);
    try mem.write(font_ram + 0x1000, 0x22);
    var out: [3]u32 = undefined;
    mem.peekWords(font_ram + 0xFFF, &out);
    try testing.expectEqualSlices(u32, &.{ 0x11, 0x22, 0 }, &out);
    // The last word of the RAM and the first two rows of the ROM's
    // glyph 0, which is blank; then row 6 of A.
    mem.peekWords(font_rom - 1, &out);
    try testing.expectEqualSlices(u32, &.{ 0, 0, 0 }, &out);
    mem.peekWords(font_rom + 32 * 0x41 + 5, &out);
    try testing.expectEqualSlices(u32, &.{ 0, 0x0FF0, 0x1FF8 }, &out);
    // A read that wraps the address space.
    try mem.write(0, 0x33);
    mem.peekWords(0xFFFF_FFFF, out[0..2]);
    try testing.expectEqualSlices(u32, &.{ 0, 0x33 }, out[0..2]);
}

test "network station: the registers, their reset values, and a start (DEVICES §6)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const want = [_]u32{ 0, 0x024E, 0x4943_4500, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    for (want, 0..) |w, i| try testing.expectEqual(w, cpu.read(net_base + @as(u32, @intCast(i))));
    for (0..16) |i| try cpu.write(net_base + @as(u32, @intCast(i)), 0xFFFF_FFFF);
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(net_base));
    try testing.expectEqual(0xFFFF, cpu.read(net_base + 1)); // bits 31..16 are dropped
    try testing.expectEqual(0xFFFF_FFFF, cpu.peek(net_base + 2));
    for (3..16) |i| try testing.expectEqual(0, cpu.read(net_base + @as(u32, @intCast(i))));
    try testing.expectEqual(0, cpu.mem.count); // no word is memory
    cpu.net.status = Net.connected | 4510;
    try testing.expectEqual(0x8000_119E, cpu.read(net_base + 6));
    cpu.reset(); // a start keeps the station
    try testing.expectEqual(0xFFFF_FFFF, cpu.read(net_base));
    try testing.expectEqual(0x8000_119E, cpu.read(net_base + 6));
}

test "Ethernet frames: the port's words, a start, and the station's registers (DEVICES §7)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const base = eth_zig.base;
    for (0..16) |i| try testing.expectEqual(0, cpu.read(base + @as(u32, @intCast(i))));
    try cpu.write(base, 1);
    try cpu.write(base + 3, 0x100);
    try cpu.write(base + 8, 0x1234);
    try testing.expectEqual(1, cpu.read(base));
    try testing.expectEqual(0x1234, cpu.peek(base + 8));
    try testing.expectEqual(0, cpu.mem.count); // no word is memory
    // A frame to the station's MAC address, which a write of NET_MAC_LO changes.
    var f = [_]u8{ 0x02, 0x4E, 0x49, 0x43, 0x45, 0x00, 2, 0, 0, 0, 0, 1, 0x88, 0xB5 };
    cpu.receiveFrame(&f);
    try testing.expectEqual(14, cpu.read(base + 1));
    try cpu.write(net_base + 2, 0x4943_4501);
    cpu.receiveFrame(&f);
    try testing.expectEqual(0, cpu.read(base + 4)); // not to this station: not counted
    f[5] = 1;
    cpu.receiveFrame(&f);
    try testing.expectEqual(0b11, cpu.read(base));
    cpu.reset();
    for (0..8) |i| try testing.expectEqual(0, cpu.read(base + @as(u32, @intCast(i))));
    try testing.expectEqual(0x1234, cpu.eth.tx[0]); // a start keeps the send buffer
}

test "the byte windows: reads, writes, and fetches (DEVICES §9)" {
    var cpu: Cpu = .init(std.testing.allocator);
    defer cpu.deinit();
    try cpu.mem.write(0x100, 0x80FF_7F01);
    try std.testing.expectEqual(@as(u32, 0x0000_0001), cpu.read(0x2000_0400));
    try std.testing.expectEqual(@as(u32, 0xFFFF_FF80), cpu.read(0x3000_0403));
    try std.testing.expectEqual(@as(u32, 0x0000_00FF), cpu.read(0x2000_0402));
    try std.testing.expectEqual(@as(u32, 0x0000_7F01), cpu.read(0x4000_0401));
    try std.testing.expectEqual(@as(u32, 0xFFFF_80FF), cpu.read(0x5000_0402));
    try std.testing.expectEqual(@as(u32, 0x80FF_7F01), cpu.read(0x1000_0403));
    try std.testing.expectEqual(@as(u32, 0xFFFF_80FF), cpu.peek(0x5000_0403));
    try cpu.write(0x3000_0401, 0x1234_56AA);
    try std.testing.expectEqual(@as(u32, 0x80FF_AA01), cpu.mem.read(0x100));
    try cpu.write(0x4000_0402, 0xBEEF);
    try std.testing.expectEqual(@as(u32, 0xBEEF_AA01), cpu.mem.read(0x100));
    try cpu.write(0x1000_0400, 7);
    try std.testing.expectEqual(@as(u32, 7), cpu.mem.read(0x100));
    // The last word a window reaches, and no window above 0x5FFFFFFF.
    try cpu.write(0x1FFF_FFFF, 9);
    try std.testing.expectEqual(@as(u32, 9), cpu.mem.read(0x03FF_FFFF));
    try std.testing.expectEqual(@as(?u3, null), window(0x6000_0000));
    try std.testing.expectEqual(@as(?u3, null), window(0x0FFF_FFFF));
    // A fetch from a window reads 0, whatever the memory holds there.
    try cpu.mem.write(0x5FFF_FFFF, 0x0C00_0000);
    cpu.regs[15] = 0x5FFF_FFFF;
    try std.testing.expectEqual(@as(u32, 0), cpu.fetch());
    // The last address below the windows is memory to a write, a read, and
    // a fetch, and the next one is window 1 to them, which reaches word 0.
    try cpu.write(0x0FFF_FFFF, 0x0C00_0000);
    try std.testing.expectEqual(@as(u32, 0x0C00_0000), cpu.mem.read(0x0FFF_FFFF));
    try std.testing.expectEqual(@as(u32, 0x0FFF_FFFF), cpu.last_write.?.addr);
    try std.testing.expectEqual(@as(u32, 0x0C00_0000), cpu.read(0x0FFF_FFFF));
    try cpu.mem.write(0x1000_0000, 0x0C00_0000);
    try cpu.write(0x1000_0000, 5);
    try std.testing.expectEqual(@as(u32, 5), cpu.mem.read(0));
    try std.testing.expectEqual(@as(u32, 5), cpu.read(0x1000_0000));
    cpu.regs[15] = 0x0FFF_FFFF;
    try std.testing.expectEqual(@as(u32, 0x0C00_0000), cpu.fetch());
    try std.testing.expectEqual(@as(u32, 0), cpu.fetch());
}

test "the FPU: a program pushes, adds, and reads, and reset empties it" {
    // MOVE @X_W, 2;  MOVE @X_W, 3;  MOVE @CMD, 0x10 (ADD);  MOVE R1, @X_W;  HALT
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    try load(&cpu, 0, &.{
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),     fpu_base + 3, 2,
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),     fpu_base + 3, 3,
        alu_iw(.always, MOVE, .none, imm(0), imm(0), reg(0)),     fpu_base + 4, 0x10,
        alu_iw(.always, MOVE, .none, reg(1), ind_imm(0), reg(0)), fpu_base + 3, HALT,
    });
    try runToHalt(&cpu);
    try testing.expectEqual(5, cpu.regs[1]);
    try testing.expectEqual(0x4014_0000, cpu.peek(fpu_base + 1)); // 5.0
    try testing.expectEqual(1, cpu.mem.count); // only the program's page
    cpu.reset();
    try testing.expectEqual(0x0008_0000, cpu.peek(fpu_base + 5)); // empty: depth 0, a NaN
}

test "a fetch from the FPU's words reads 0, a NOP, and pushes nothing" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.regs[15] = fpu_base;
    for (0..8) |_| try cpu.step();
    try testing.expectEqual(fpu_base + 8, cpu.regs[15]);
    try testing.expectEqual(0, cpu.fpu.depth);
    try testing.expectEqual(0, cpu.fpu.flags);
}

test "with --no-fpu, the FPU's words are ordinary memory" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.fpu_enabled = false;
    for (0..8) |i| try cpu.write(fpu_base + @as(u32, @intCast(i)), 0x100 + @as(u32, @intCast(i)));
    for (0..8) |i| try testing.expectEqual(0x100 + @as(u32, @intCast(i)), cpu.read(fpu_base + @as(u32, @intCast(i))));
    try testing.expectEqual(0, cpu.fpu.depth);
}

test "a peek of each FPU word changes nothing, whatever X is" {
    // A NaN, the infinities, 1e300, and -1e300, which a careless conversion
    // to an integer would trap on in ReleaseSafe.
    const values = [_]u64{ 0x7FF8_0000_0000_0123, 0x7FF0_0000_0000_0000, 0xFFF0_0000_0000_0000, 0x7E37_E43C_8800_759C, 0xFE37_E43C_8800_759C };
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    for (values) |v| {
        cpu.fpu = .{};
        cpu.fpu.write(0, @truncate(v));
        cpu.fpu.write(1, @truncate(v >> 32));
        const before = cpu.fpu;
        for (0..8) |i| _ = cpu.peek(fpu_base + @as(u32, @intCast(i)));
        for (0..8) |i| _ = cpu.read(fpu_base + @as(u32, @intCast(i)));
        try testing.expectEqualDeep(before, cpu.fpu);
    }
}

test "the sound's FIFO fills, a sample takes a write, and a reset empties it" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const status = opm_zig.base + 1;
    try cpu.write(opm_zig.base, 0x0F80);
    try cpu.write(opm_zig.base, 0x1802);
    try testing.expectEqual(0x2151_0280, cpu.read(status));
    try testing.expectEqual(0, cpu.read(opm_zig.base));
    // The steps' time: the first sample comes at 18 microseconds.
    cpu.perf.micros = 17;
    try testing.expectEqual(0x2151_0280, cpu.read(status));
    cpu.perf.micros = 18;
    try testing.expectEqual(0x2151_0180, cpu.read(status));
    try testing.expectEqual(0x80, cpu.sound.opm.regs[0x0F]);
    // A write to a full FIFO waits for the next sample, at 36.
    for (0..63) |_| try cpu.write(opm_zig.base, 0x2000);
    try testing.expect(cpu.sound.full());
    try cpu.write(opm_zig.base, 0x2000);
    try testing.expectEqual(36, cpu.perf.micros);
    try testing.expectEqual(18, cpu.perf.cycles);
    try testing.expectEqual(1, cpu.waits);
    try testing.expectEqual(18, cpu.wait_cycles);
    try testing.expectEqual(0x2151_4080, cpu.read(status));
    cpu.reset();
    try testing.expectEqual(0x2151_0000, cpu.read(status));
    try testing.expectEqual(0, cpu.sound.opm.regs[0x0F]);
}

test "the cycle of a step counts the microseconds of countMicros(1), at every rate (DEVICES §3)" {
    // Rates on both sides of 10⁶, that of a board, and the highest. Below
    // 10⁶ a cycle is more than one microsecond: at 750000, every third
    // cycle counts two. `a` counts each cycle with the division, and `b`
    // as a step does.
    for ([_]u32{ 1, 3, 500_000, 500_001, 750_000, 999_983, 999_999, 1_000_000, 1_000_001, 1_500_000, 1_999_999, 2_000_000, 57_142_857, 0xFFFF_FFFF }) |rate| {
        var a = Cpu.init(testing.allocator);
        defer a.deinit();
        var b = Cpu.init(testing.allocator);
        defer b.deinit();
        a.step_rate = rate;
        b.step_rate = rate;
        // A part that a count of several cycles left, as a skip does. Then
        // the largest parts, which the cycles reach only after many: at
        // 999999, the one that counts two is the 999999th.
        a.countMicros(7);
        b.countMicros(7);
        for ([_]usize{ 5000, 10 }) |cycles| {
            for (0..cycles) |_| {
                a.countMicros(1);
                b.countCycle();
                try testing.expectEqual(a.perf.micros, b.perf.micros);
                try testing.expectEqual(a.perf.micros_part, b.perf.micros_part);
                try testing.expectEqual(a.tod.us, b.tod.us);
            }
            if (cycles == 5000) {
                // The microseconds of the 5007 cycles, rounded down.
                try testing.expectEqual(5007 * @as(u64, std.time.us_per_s) / rate, b.perf.micros);
                a.perf.micros_part = rate -| 3;
                b.perf.micros_part = rate -| 3;
            }
        }
    }
    // At the highest rate, a microsecond takes 4295 cycles: the counter
    // stays at 0 for 4294, and counts 1 with the next.
    var c = Cpu.init(testing.allocator);
    defer c.deinit();
    c.step_rate = 0xFFFF_FFFF;
    for (0..4294) |_| c.countCycle();
    try testing.expectEqual(0, c.perf.micros);
    c.countCycle();
    try testing.expectEqual(1, c.perf.micros);
}

test "at a rate, the microseconds follow the cycles, and TIME_SKIP counts microseconds (DEVICES §3)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    // 1500000 steps a second: C cycles read C / 1.5 microseconds.
    cpu.step_rate = 1_500_000;
    cpu.countMicros(1);
    try testing.expectEqual(0, cpu.perf.micros);
    cpu.countMicros(1);
    try testing.expectEqual(1, cpu.perf.micros);
    cpu.countMicros(3);
    try testing.expectEqual(3, cpu.perf.micros);
    try testing.expectEqual(500_000, cpu.perf.micros_part);
    // One count of many cycles gives what as many counts of one give.
    cpu.countMicros(3_000_000);
    try testing.expectEqual(3 + 2_000_000, cpu.perf.micros);
    try testing.expectEqual(3 + 2_000_000, cpu.tod.peek(0) + 2 * std.time.us_per_s);
    // M microseconds of TIME_SKIP are M * 1.5 wait steps, rounded up.
    try testing.expectEqual(15, cpu.skipSteps(10));
    try testing.expectEqual(25001, cpu.skipSteps(16667));
    try testing.expectEqual(6442450943, cpu.skipSteps(0xFFFF_FFFF));
    try cpu.write(perf_base + time_skip_word, 7);
    try testing.expectEqual(11, cpu.time_skip);
    // A rate below a step a microsecond: 500000 counts 2 each.
    cpu.step_rate = 500_000;
    cpu.perf = .{};
    cpu.countMicros(3);
    try testing.expectEqual(6, cpu.perf.micros);
    try testing.expectEqual(4, cpu.skipSteps(7));
    // At the default rate, M steps.
    cpu.step_rate = default_step_rate;
    try testing.expectEqual(0xFFFF_FFFF, cpu.skipSteps(0xFFFF_FFFF));
    // The longest skip at the highest rate, both 2³² - 1: their product
    // is 2⁶⁴ - 2³³ + 1 = 18446744065119617025, so 18446744065120 steps.
    // Those are 18446744065120000000 / (2³² - 1) microseconds: 2³² - 1,
    // and 18446744065120000000 - 18446744065119617025 = 382975 over.
    cpu.step_rate = 0xFFFF_FFFF;
    cpu.perf = .{};
    try testing.expectEqual(18446744065120, cpu.skipSteps(0xFFFF_FFFF));
    try cpu.write(perf_base + time_skip_word, 0xFFFF_FFFF);
    cpu.skipWait(std.math.maxInt(u64));
    try testing.expectEqual(0, cpu.time_skip);
    try testing.expectEqual(18446744065120, cpu.perf.cycles);
    try testing.expectEqual(0xFFFF_FFFF, cpu.perf.micros);
    try testing.expectEqual(382975, cpu.perf.micros_part);
}

test "at a rate, a wait at a full FIFO counts its microseconds in cycles (DEVICES §12.3)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.step_rate = 3_000_000;
    const data = pcm_zig.base;
    for (0..pcm_zig.depth) |i| try cpu.write(data, @intCast(i));
    // At 48000 Hz, a write waits 21 microseconds for the first sample, 63
    // cycles at 3 cycles a microsecond.
    try cpu.write(pcm_zig.base + 1, 48000);
    try cpu.write(data, 0xBEEF);
    try testing.expectEqual(21, cpu.perf.micros);
    try testing.expectEqual(63, cpu.perf.cycles);
    // With a part of a microsecond counted, the wait counts the rest: 2
    // cycles more reach 21.67 microseconds, and the next sample, at the
    // microsecond 42, the first with 42 * 48000 of 2000000 or more, is 21
    // microseconds after 21, 63 cycles, less the 2 counted.
    cpu.perf.cycles += 2;
    cpu.countMicros(2);
    try testing.expectEqual(21, cpu.perf.micros);
    try cpu.write(data, 0xBEEF);
    try testing.expectEqual(42, cpu.perf.micros);
    try testing.expectEqual(63 + 2 + 61, cpu.perf.cycles);
    try testing.expectEqual(0, cpu.perf.micros_part);
}

test "a wait at a full FIFO is counted for a pace, and run returns after it (DEVICES §12.7)" {
    // Four writes of PCM_DATA and HALT, at 3 cycles a microsecond and
    // 48000 Hz, with room for two samples in the FIFO.
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const put = alu_iw(.always, MOVE, .none, ind(5), reg(2), reg(0)); // MOVE @R5, R2
    try load(&cpu, 0, &.{ put, put, put, put, HALT });
    cpu.setReg(5, pcm_zig.base);
    cpu.step_rate = 3_000_000;
    for (0..pcm_zig.depth - 2) |i| try cpu.write(pcm_zig.base, @intCast(i));
    try cpu.write(pcm_zig.base + 1, 48000);
    try testing.expectEqual(0, cpu.waits);
    // Two writes find room. The third waits for the first sample, at 21
    // microseconds, 63 cycles, less the 2 of the steps before it: 61,
    // and its step is the 64th cycle. `run` returns after it.
    try testing.expectEqual(3, try cpu.run(100));
    try testing.expectEqual(1, cpu.waits);
    try testing.expectEqual(61, cpu.wait_cycles);
    try testing.expectEqual(64, cpu.perf.cycles);
    try testing.expectEqual(21, cpu.perf.micros);
    // The fourth waits for the second sample, at 42 microseconds, 126
    // cycles, less the 64 so far: 62.
    try testing.expectEqual(1, try cpu.run(100));
    try testing.expectEqual(2, cpu.waits);
    try testing.expectEqual(61 + 62, cpu.wait_cycles);
    try testing.expectEqual(127, cpu.perf.cycles);
    try testing.expectEqual(42, cpu.perf.micros);
    // The HALT waits for nothing, and a reset leaves the counts.
    try testing.expectEqual(1, try cpu.run(100));
    try testing.expect(cpu.halted());
    cpu.reset();
    try testing.expectEqual(2, cpu.waits);
    try testing.expectEqual(61 + 62, cpu.wait_cycles);
}

test "with the host's time, a wait at a full FIFO is counted, and counts no cycle (DEVICES §12.7)" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.useHostSound(testing.io);
    for (0..pcm_zig.depth) |i| try cpu.write(pcm_zig.base, @intCast(i));
    // Stopped, a write to the full FIFO is dropped, and waits for nothing.
    try cpu.write(pcm_zig.base, 0);
    try testing.expectEqual(0, cpu.waits);
    // At 48000 Hz, a write to the full FIFO waits for the next sample,
    // 21 microseconds at most. A host that stalls before a write plays
    // samples meanwhile, so that the write finds room: then the next one
    // waits.
    try cpu.write(pcm_zig.base + 1, 48000);
    var writes: usize = 0;
    while (cpu.waits == 0 and writes < 100_000) : (writes += 1) try cpu.write(pcm_zig.base, 0);
    try testing.expectEqual(1, cpu.waits);
    try testing.expectEqual(0, cpu.wait_cycles);
    try testing.expectEqual(0, cpu.perf.cycles);
    // The synthesizer's FIFO is the same, with a sample each 18
    // microseconds.
    writes = 0;
    while (cpu.waits == 1 and writes < 100_000) : (writes += 1) try cpu.write(opm_zig.base, 0x2000);
    try testing.expectEqual(2, cpu.waits);
    try testing.expectEqual(0, cpu.wait_cycles);
}

test "with --no-sound, the sound's words are ordinary memory" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    cpu.sound_enabled = false;
    for (0..8) |i| try cpu.write(opm_zig.base + @as(u32, @intCast(i)), 0x100 + @as(u32, @intCast(i)));
    for (0..8) |i| try testing.expectEqual(0x100 + @as(u32, @intCast(i)), cpu.read(opm_zig.base + @as(u32, @intCast(i))));
    try testing.expectEqual(0, cpu.sound.count);
}

test "the sample player's words, and a write to its full FIFO waits for a sample" {
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    const data = pcm_zig.base;
    const status = pcm_zig.base + 2;
    try testing.expectEqual(0x1000_0000, cpu.read(status));
    for (0..pcm_zig.depth) |i| try cpu.write(data, @intCast(i));
    try testing.expectEqual(0x1000_1000, cpu.read(status));
    // Stopped, a write to the full FIFO is dropped at once.
    try cpu.write(data, 0xDEAD);
    try testing.expectEqual(0, cpu.perf.micros);
    // At 48000 Hz, a write waits 21 microseconds for the first sample.
    try cpu.write(pcm_zig.base + 1, 48000);
    try testing.expectEqual(48000, cpu.read(pcm_zig.base + 1));
    try cpu.write(data, 0xBEEF);
    try testing.expectEqual(21, cpu.perf.micros);
    try testing.expectEqual(21, cpu.perf.cycles);
    try testing.expectEqual(0x1000_1000, cpu.read(status));
    try testing.expectEqual(1, cpu.pcm.fifo[cpu.pcm.head]);
    // The synthesizer's words are its own.
    try testing.expectEqual(0x2151_0000, cpu.read(opm_zig.base + 1));
    try testing.expectEqual(0, cpu.read(pcm_zig.base + 3));
    cpu.reset();
    try testing.expectEqual(0x1000_0000, cpu.read(status));
    try testing.expectEqual(0, cpu.read(pcm_zig.base + 1));
}
