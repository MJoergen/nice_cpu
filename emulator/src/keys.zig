//! The bytes of the window's keys (doc/DEVICES.md §1), as xterm sends them,
//! and the keys held down and the joysticks (§14), with the file of --keys:
//! its parser, and the schedule that holds and releases them at its frames.
//! It needs no SDL, so its tests run in every build.

const std = @import("std");
const cpu_ = @import("cpu.zig");
const Input = cpu_.Input;

/// The keys that do not type a character.
pub const Key = enum { enter, backspace, delete, tab, escape, up, down, right, left, f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12 };

/// The bytes of a key.
pub fn bytes(key: Key) []const u8 {
    return switch (key) {
        .enter => "\r",
        .backspace, .delete => "\x7f",
        .tab => "\t",
        .escape => "\x1b",
        .up => "\x1b[A",
        .down => "\x1b[B",
        .right => "\x1b[C",
        .left => "\x1b[D",
        .f1 => "\x1bOP",
        .f2 => "\x1bOQ",
        .f3 => "\x1bOR",
        .f4 => "\x1bOS",
        .f5 => "\x1b[15~",
        .f6 => "\x1b[17~",
        .f7 => "\x1b[18~",
        .f8 => "\x1b[19~",
        .f9 => "\x1b[20~",
        .f10 => "\x1b[21~",
        .f11 => "\x1b[23~",
        .f12 => "\x1b[24~",
    };
}

/// The control code of Ctrl with a letter, or null for another character.
pub fn ctrl(c: u8) ?u8 {
    return switch (c) {
        'a'...'z' => c - 'a' + 1,
        'A'...'Z' => c - 'A' + 1,
        else => null,
    };
}

/// Whether a byte of typed text is passed on: printable ASCII. The bytes of
/// a character outside ASCII are all 0x80 or more in UTF-8, so dropping
/// those drops the character.
pub fn typed(b: u8) bool {
    return b >= 0x20 and b < 0x7F;
}

/// The keys held down (doc/DEVICES.md §14): bit `n mod 32` of word `n / 32`
/// is set while the key with the USB HID usage ID n is held. SDL's
/// scancodes are those IDs.
pub const Held = [8]u32;

/// `held` after a key down, or a key up, of `scancode`. A scancode above
/// 0xFF has no bit. A repeat is a key down of a key held, so it changes
/// nothing.
pub fn press(held: *Held, scancode: u32, down: bool) void {
    if (scancode > 0xFF) return;
    const bit = @as(u32, 1) << @as(u5, @truncate(scancode));
    const w = &held[scancode / 32];
    if (down) w.* |= bit else w.* &= ~bit;
}

/// The switches held of the two joysticks (doc/DEVICES.md §14), the bits
/// `joy_up` to `joy_fire` of cpu.zig.
pub const Joys = [cpu_.joy_words]u32;

/// The console's input with the window: the bytes of `--input`, if given,
/// and then the keys typed. It has no end, so a read returns 0 while no
/// byte is waiting (doc/DEVICES.md §1).
pub const Queue = struct {
    file: ?*std.Io.Reader,
    buf: [size]u8 = undefined,
    head: usize = 0,
    len: usize = 0,

    pub const size = 2048;

    /// Queue the bytes of a key, or drop the key if they do not all fit.
    pub fn push(self: *Queue, b: []const u8) void {
        if (b.len > size - self.len) return;
        for (b) |c| {
            self.buf[(self.head + self.len) % size] = c;
            self.len += 1;
        }
    }

    pub fn input(self: *Queue) Input {
        return .{ .ctx = self, .next_fn = next };
    }

    /// The next byte of the keys, if any.
    pub fn pop(self: *Queue) ?u8 {
        if (self.len == 0) return null;
        const b = self.buf[self.head];
        self.head = (self.head + 1) % size;
        self.len -= 1;
        return b;
    }

    /// Drop the keys.
    pub fn clear(self: *Queue) void {
        self.len = 0;
    }

    fn next(ctx: *anyopaque) Input.Next {
        const self: *Queue = @ptrCast(@alignCast(ctx));
        if (self.file) |r| {
            if (r.takeByte()) |b| return .{ .byte = b } else |_| self.file = null;
        }
        const b = self.pop() orelse return .none;
        return .{ .byte = b };
    }
};

/// An event of the file of `--keys`: at frame `frame` of the frame counter
/// (doc/DEVICES.md §1.11), a key or a switch of a joystick goes down or up.
pub const Event = struct { frame: u32, what: Target, down: bool };

/// A key by its ID, or the switch `bit` of joystick `n` + 1.
pub const Target = union(enum) { key: u8, joy: struct { n: u1, bit: u32 } };

/// The names of a joystick's switches, after `JOY1_` or `JOY2_`.
const switches = [_]struct { name: []const u8, bit: u32 }{
    .{ .name = "UP", .bit = cpu_.joy_up },
    .{ .name = "DOWN", .bit = cpu_.joy_down },
    .{ .name = "LEFT", .bit = cpu_.joy_left },
    .{ .name = "RIGHT", .bit = cpu_.joy_right },
    .{ .name = "FIRE", .bit = cpu_.joy_fire },
};

/// The names of the keys that §14.1 asks of every keyboard, but the digits,
/// whose IDs a file writes in hex. `A` to `Z` are apart.
const names = [_]struct { name: []const u8, id: u8 }{
    .{ .name = "RETURN", .id = 0x28 },
    .{ .name = "ESC", .id = 0x29 },
    .{ .name = "SPACE", .id = 0x2C },
    .{ .name = "RIGHT", .id = 0x4F },
    .{ .name = "LEFT", .id = 0x50 },
    .{ .name = "DOWN", .id = 0x51 },
    .{ .name = "UP", .id = 0x52 },
    .{ .name = "LCTRL", .id = 0xE0 },
    .{ .name = "LSHIFT", .id = 0xE1 },
    .{ .name = "RSHIFT", .id = 0xE5 },
};

/// Why a line of a file of `--keys` is wrong, and which.
pub const ParseError = struct {
    line: usize = 0,
    buf: [160]u8 = undefined,
    len: usize = 0,

    pub fn message(self: *const ParseError) []const u8 {
        return self.buf[0..self.len];
    }

    fn set(self: *ParseError, line: usize, comptime fmt: []const u8, args: anytype) error{Parse} {
        self.line = line;
        self.len = if (std.fmt.bufPrint(&self.buf, fmt, args)) |m| m.len else |_| self.buf.len;
        return error.Parse;
    }
};

/// What `s` names: a switch of a joystick, in either case, or a key.
fn target(s: []const u8, line: usize, err: *ParseError) error{Parse}!Target {
    for ([_][]const u8{ "JOY1_", "JOY2_" }, 0..) |prefix, n| {
        if (!std.ascii.startsWithIgnoreCase(s, prefix)) continue;
        for (switches) |sw| {
            if (std.ascii.eqlIgnoreCase(s[prefix.len..], sw.name)) return .{ .joy = .{ .n = @intCast(n), .bit = sw.bit } };
        }
    }
    return .{ .key = try keyId(s, line, err) };
}

/// The ID of the key `s`: a name of `names` or a letter, in either case, or
/// an ID in hex with `0x`, of hex digits alone.
fn keyId(s: []const u8, line: usize, err: *ParseError) error{Parse}!u8 {
    if (s.len >= 2 and s[0] == '0' and (s[1] == 'x' or s[1] == 'X')) {
        // parseInt would also take a sign and underscores.
        const digits = s[2..];
        if (digits.len == 0) return err.set(line, "'{s}' is not a key ID in hex", .{s});
        for (digits) |c| if (!std.ascii.isHex(c)) return err.set(line, "'{s}' is not a key ID in hex", .{s});
        return std.fmt.parseInt(u8, digits, 16) catch err.set(line, "key ID '{s}' is above 0xFF", .{s});
    }
    if (s.len == 1 and std.ascii.isAlphabetic(s[0])) return std.ascii.toUpper(s[0]) - 'A' + 0x04;
    for (names) |n| {
        if (std.ascii.eqlIgnoreCase(s, n.name)) return n.id;
    }
    if (std.ascii.isDigit(s[0])) return err.set(line, "a key ID is written in hex with 0x, not '{s}'", .{s});
    return err.set(line, "unknown key '{s}'", .{s});
}

/// The events of a file of `--keys`: one a line, `frame key down|up`, and
/// `#` to the end of a line a comment. The frames must not go down.
pub fn parse(gpa: std.mem.Allocator, text: []const u8, err: *ParseError) error{ Parse, OutOfMemory }![]Event {
    var events: std.ArrayList(Event) = .empty;
    errdefer events.deinit(gpa);
    var lines = std.mem.splitScalar(u8, text, '\n');
    var line_no: usize = 0;
    while (lines.next()) |raw| {
        line_no += 1;
        const code = if (std.mem.indexOfScalar(u8, raw, '#')) |i| raw[0..i] else raw;
        var it = std.mem.tokenizeAny(u8, code, " \t\r");
        const f = it.next() orelse continue;
        const k = it.next() orelse return err.set(line_no, "expected 'frame key down|up', found only '{s}'", .{f});
        const d = it.next() orelse return err.set(line_no, "expected down or up after '{s}'", .{k});
        if (it.next()) |extra| return err.set(line_no, "unexpected '{s}' after '{s}'", .{ extra, d });
        for (f) |ch| if (!std.ascii.isDigit(ch)) return err.set(line_no, "'{s}' is not a decimal frame", .{f});
        const frame = std.fmt.parseInt(u32, f, 10) catch
            return err.set(line_no, "frame '{s}' is larger than 4294967295", .{f});
        const what = try target(k, line_no, err);
        const down = if (std.ascii.eqlIgnoreCase(d, "down")) true else if (std.ascii.eqlIgnoreCase(d, "up")) false else return err.set(line_no, "expected down or up, not '{s}'", .{d});
        if (events.items.len != 0) {
            const last = events.items[events.items.len - 1].frame;
            if (frame < last) return err.set(line_no, "frame {d} comes after frame {d}", .{ frame, last });
        }
        try events.append(gpa, .{ .frame = frame, .what = what, .down = down });
    }
    return events.toOwnedSlice(gpa);
}

/// The events of a file of `--keys`, applied to their own bitmap and their
/// own joysticks as the frames come.
pub const Schedule = struct {
    events: []const Event,
    next: usize = 0,

    /// Apply each event not yet applied whose frame the count `frame` has
    /// reached, in the order of the file.
    pub fn apply(self: *Schedule, held: *Held, joys: *Joys, frame: u64) void {
        while (self.next < self.events.len and self.events[self.next].frame <= frame) : (self.next += 1) {
            const e = self.events[self.next];
            switch (e.what) {
                .key => |id| press(held, id, e.down),
                .joy => |j| if (e.down) {
                    joys[j.n] |= j.bit;
                } else {
                    joys[j.n] &= ~j.bit;
                },
            }
        }
    }

    /// The frame of the next event, or null when none is left.
    pub fn due(self: *const Schedule) ?u32 {
        return if (self.next < self.events.len) self.events[self.next].frame else null;
    }
};

const testing = std.testing;

test "a key down sets the bit of its ID, and a key up clears it (DEVICES §14)" {
    var held: Held = @splat(0);
    // A: 0x04, bit 4 of word 0. Left: 0x50, bit 16 of word 2. Right Shift:
    // 0xE5, bit 5 of word 7. 0xFF: bit 31 of word 7.
    press(&held, 0x04, true);
    press(&held, 0x50, true);
    press(&held, 0xE5, true);
    press(&held, 0xFF, true);
    try testing.expectEqual(Held{ 0x10, 0, 0x10000, 0, 0, 0, 0, 0x8000_0020 }, held);
    // A repeat changes nothing.
    press(&held, 0x50, true);
    try testing.expectEqual(0x10000, held[2]);
    // A key up clears its bit alone: Right, 0x4F, bit 15 of word 2, stays
    // held. A key up of a key not held changes nothing.
    press(&held, 0x4F, true);
    press(&held, 0x50, false);
    try testing.expectEqual(0x8000, held[2]);
    press(&held, 0x51, false);
    try testing.expectEqual(0x8000, held[2]);
    press(&held, 0x4F, false);
    try testing.expectEqual(Held{ 0x10, 0, 0, 0, 0, 0, 0, 0x8000_0020 }, held);
    // A scancode above 0xFF has no bit: SDL's are up to 0x1FF.
    press(&held, 0x100, true);
    press(&held, 0x1FF, true);
    try testing.expectEqual(Held{ 0x10, 0, 0, 0, 0, 0, 0, 0x8000_0020 }, held);
    press(&held, 0x104, false);
    try testing.expectEqual(0x10, held[0]);
}

test "the bytes of the keys, as in DEVICES.md" {
    try testing.expectEqualStrings("\x0d", bytes(.enter));
    try testing.expectEqualStrings("\x7f", bytes(.backspace));
    try testing.expectEqualStrings("\x7f", bytes(.delete));
    try testing.expectEqualStrings("\x09", bytes(.tab));
    try testing.expectEqualStrings("\x1b", bytes(.escape));
    try testing.expectEqualStrings("\x1b\x5b\x41", bytes(.up));
    try testing.expectEqualStrings("\x1b\x5b\x42", bytes(.down));
    try testing.expectEqualStrings("\x1b\x5b\x43", bytes(.right));
    try testing.expectEqualStrings("\x1b\x5b\x44", bytes(.left));
    try testing.expectEqualStrings("\x1b\x4f\x50", bytes(.f1));
    try testing.expectEqualStrings("\x1b\x4f\x51", bytes(.f2));
    try testing.expectEqualStrings("\x1b\x4f\x52", bytes(.f3));
    try testing.expectEqualStrings("\x1b\x4f\x53", bytes(.f4));
    try testing.expectEqualStrings("\x1b\x5b\x31\x35\x7e", bytes(.f5));
    try testing.expectEqualStrings("\x1b\x5b\x31\x37\x7e", bytes(.f6));
    try testing.expectEqualStrings("\x1b\x5b\x31\x38\x7e", bytes(.f7));
    try testing.expectEqualStrings("\x1b\x5b\x31\x39\x7e", bytes(.f8));
    try testing.expectEqualStrings("\x1b\x5b\x32\x30\x7e", bytes(.f9));
    try testing.expectEqualStrings("\x1b\x5b\x32\x31\x7e", bytes(.f10));
    try testing.expectEqualStrings("\x1b\x5b\x32\x33\x7e", bytes(.f11));
    try testing.expectEqualStrings("\x1b\x5b\x32\x34\x7e", bytes(.f12));
}

test "Ctrl with a letter gives its control code" {
    try testing.expectEqual(0x01, ctrl('a'));
    try testing.expectEqual(0x03, ctrl('c'));
    try testing.expectEqual(0x03, ctrl('C'));
    try testing.expectEqual(0x1A, ctrl('z'));
    try testing.expectEqual(null, ctrl('1'));
    try testing.expectEqual(null, ctrl('['));
}

test "typed text passes printable ASCII only" {
    try testing.expect(typed(' '));
    try testing.expect(typed('A'));
    try testing.expect(typed('~'));
    try testing.expect(!typed(0x7F));
    try testing.expect(!typed('\n'));
    // The two bytes of "é" in UTF-8.
    try testing.expect(!typed(0xC3));
    try testing.expect(!typed(0xA9));
}

test "the queue gives the file, then the keys, and never ends" {
    var r: std.Io.Reader = .fixed("ab");
    var q: Queue = .{ .file = &r };
    const in = q.input();
    q.push("c");
    try testing.expectEqual(Input.Next{ .byte = 'a' }, in.next());
    try testing.expectEqual(Input.Next{ .byte = 'b' }, in.next());
    try testing.expectEqual(Input.Next{ .byte = 'c' }, in.next());
    try testing.expectEqual(Input.Next.none, in.next());
    q.push(bytes(.up));
    try testing.expectEqual(Input.Next{ .byte = 0x1b }, in.next());
    try testing.expectEqual(Input.Next{ .byte = '[' }, in.next());
    try testing.expectEqual(Input.Next{ .byte = 'A' }, in.next());
    try testing.expectEqual(Input.Next.none, in.next());
}

test "a key that does not fit in the queue is dropped whole" {
    var q: Queue = .{ .file = null };
    for (0..Queue.size - 2) |_| q.push("x");
    q.push(bytes(.up));
    try testing.expectEqual(Queue.size - 2, q.len);
    q.push("\r");
    q.push("\r");
    try testing.expectEqual(Queue.size, q.len);
    q.push("y");
    try testing.expectEqual(Queue.size, q.len);
    // The ring wraps: take one, and one more fits, at the start of buf.
    const in = q.input();
    try testing.expectEqual(Input.Next{ .byte = 'x' }, in.next());
    q.push("z");
    try testing.expectEqual('z', q.buf[0]);
}

test "a file of --keys gives its events, by name or by ID (DEVICES §14.1)" {
    var err: ParseError = .{};
    // A line may end with CR LF.
    const good =
        \\# frame  key    down/up
        \\4500     LEFT   down
        \\4530     left   UP      # a comment
        \\
        \\4530     0x2D   Down
        \\
    ++ "4531     a      down\r\n" ++
        \\4531     Z      up
        \\4532     JOY1_FIRE down
        \\4532     joy2_up   up
        \\
    ;
    const text = good ++ "9        x\n";
    try testing.expectError(error.Parse, parse(testing.allocator, text, &err));
    try testing.expectEqual(10, err.line);
    try testing.expectEqualStrings("expected down or up after 'x'", err.message());
    const ev = try parse(testing.allocator, good, &err);
    defer testing.allocator.free(ev);
    try testing.expectEqualSlices(Event, &.{
        .{ .frame = 4500, .what = .{ .key = 0x50 }, .down = true },
        .{ .frame = 4530, .what = .{ .key = 0x50 }, .down = false },
        .{ .frame = 4530, .what = .{ .key = 0x2D }, .down = true },
        .{ .frame = 4531, .what = .{ .key = 0x04 }, .down = true },
        .{ .frame = 4531, .what = .{ .key = 0x1D }, .down = false },
        .{ .frame = 4532, .what = .{ .joy = .{ .n = 0, .bit = 0x10 } }, .down = true },
        .{ .frame = 4532, .what = .{ .joy = .{ .n = 1, .bit = 0x01 } }, .down = false },
    }, ev);
}

test "the names of --keys give the IDs of §14.1's table" {
    var err: ParseError = .{};
    const cases = [_]struct { name: []const u8, id: u8 }{
        .{ .name = "A", .id = 0x04 },     .{ .name = "Z", .id = 0x1D },      .{ .name = "RETURN", .id = 0x28 },
        .{ .name = "ESC", .id = 0x29 },   .{ .name = "SPACE", .id = 0x2C },  .{ .name = "RIGHT", .id = 0x4F },
        .{ .name = "LEFT", .id = 0x50 },  .{ .name = "DOWN", .id = 0x51 },   .{ .name = "UP", .id = 0x52 },
        .{ .name = "lctrl", .id = 0xE0 }, .{ .name = "LShift", .id = 0xE1 }, .{ .name = "RSHIFT", .id = 0xE5 },
        .{ .name = "0x1E", .id = 0x1E },  .{ .name = "0x27", .id = 0x27 },   .{ .name = "0XfF", .id = 0xFF },
        .{ .name = "0x00", .id = 0x00 },  .{ .name = "0x5", .id = 0x05 },    .{ .name = "0x0050", .id = 0x50 },
    };
    for (cases) |c| try testing.expectEqual(Target{ .key = c.id }, try target(c.name, 1, &err));
    const bad = [_]struct { name: []const u8, msg: []const u8 }{
        .{ .name = "4", .msg = "a key ID is written in hex with 0x, not '4'" },
        .{ .name = "0x100", .msg = "key ID '0x100' is above 0xFF" },
        .{ .name = "0x100000000", .msg = "key ID '0x100000000' is above 0xFF" },
        .{ .name = "0xg", .msg = "'0xg' is not a key ID in hex" },
        // Hex digits alone: no sign, no underscore, and not none.
        .{ .name = "0x+5", .msg = "'0x+5' is not a key ID in hex" },
        .{ .name = "0x-0", .msg = "'0x-0' is not a key ID in hex" },
        .{ .name = "0x0_5", .msg = "'0x0_5' is not a key ID in hex" },
        .{ .name = "0x", .msg = "'0x' is not a key ID in hex" },
        .{ .name = "0X", .msg = "'0X' is not a key ID in hex" },
        .{ .name = "F1", .msg = "unknown key 'F1'" },
        .{ .name = "AA", .msg = "unknown key 'AA'" },
        .{ .name = "JOY1", .msg = "unknown key 'JOY1'" },
        .{ .name = "JOY3_UP", .msg = "unknown key 'JOY3_UP'" },
        .{ .name = "JOY1_A", .msg = "unknown key 'JOY1_A'" },
    };
    for (bad) |b| {
        try testing.expectError(error.Parse, target(b.name, 3, &err));
        try testing.expectEqualStrings(b.msg, err.message());
    }
}

test "a schedule applies the events of each frame reached, in order" {
    const ev = [_]Event{
        .{ .frame = 2, .what = .{ .key = 0x50 }, .down = true },
        .{ .frame = 5, .what = .{ .key = 0x50 }, .down = false },
        .{ .frame = 5, .what = .{ .key = 0x04 }, .down = true },
        .{ .frame = 9, .what = .{ .key = 0x04 }, .down = false },
        .{ .frame = 9, .what = .{ .key = 0x04 }, .down = true },
    };
    var s: Schedule = .{ .events = &ev };
    var held: Held = @splat(0);
    var joys: Joys = @splat(0);
    s.apply(&held, &joys, 1);
    try testing.expectEqual(0, held[2]);
    try testing.expectEqual(2, s.due().?);
    s.apply(&held, &joys, 2);
    try testing.expectEqual(0x10000, held[2]);
    // A jump over several frames applies them all, in the order of the
    // file: 0x04 is up, then down again, at frame 9.
    s.apply(&held, &joys, 100);
    try testing.expectEqual(0, held[2]);
    try testing.expectEqual(0x10, held[0]);
    try testing.expectEqual(null, s.due());
}

test "the names of --keys for the joysticks give their bits (DEVICES §14.1)" {
    var err: ParseError = .{};
    const bits = [_]struct { name: []const u8, bit: u32 }{
        .{ .name = "UP", .bit = 1 },    .{ .name = "down", .bit = 2 },  .{ .name = "LEFT", .bit = 4 },
        .{ .name = "RIGHT", .bit = 8 }, .{ .name = "Fire", .bit = 16 },
    };
    for (bits) |b| {
        for (0..2) |n| {
            var buf: [16]u8 = undefined;
            const name = try std.fmt.bufPrint(&buf, "{s}{d}_{s}", .{ if (n == 0) "JOY" else "joy", n + 1, b.name });
            try testing.expectEqual(Target{ .joy = .{ .n = @intCast(n), .bit = b.bit } }, try target(name, 1, &err));
        }
    }
}

test "a schedule holds the switches of each joystick apart from the keys" {
    const ev = [_]Event{
        .{ .frame = 1, .what = .{ .joy = .{ .n = 0, .bit = 0x04 } }, .down = true },
        .{ .frame = 1, .what = .{ .joy = .{ .n = 1, .bit = 0x10 } }, .down = true },
        .{ .frame = 2, .what = .{ .joy = .{ .n = 0, .bit = 0x08 } }, .down = true },
        .{ .frame = 3, .what = .{ .joy = .{ .n = 0, .bit = 0x04 } }, .down = false },
    };
    var s: Schedule = .{ .events = &ev };
    var held: Held = @splat(0);
    var joys: Joys = @splat(0);
    s.apply(&held, &joys, 1);
    try testing.expectEqual(Joys{ 0x04, 0x10 }, joys);
    // Both left and right, as the file holds them.
    s.apply(&held, &joys, 2);
    try testing.expectEqual(Joys{ 0x0C, 0x10 }, joys);
    s.apply(&held, &joys, 3);
    try testing.expectEqual(Joys{ 0x08, 0x10 }, joys);
    try testing.expectEqual(@as(Held, @splat(0)), held);
}
