//! niceemu: runs a NICE program in the `.bin` format of doc/ISA.md §10.4.

const std = @import("std");
const cpu_ = @import("cpu.zig");
const Cpu = cpu_.Cpu;
const Clock = @import("cpu.zig").Clock;
const Image = @import("cpu.zig").Image;
const sector_bytes = @import("cpu.zig").sector_bytes;
const screen_mode = @import("cpu.zig").screen_mode;
const mode_chunky = @import("cpu.zig").mode_chunky;
const mode_bitmap = @import("cpu.zig").mode_bitmap;
const mode_hires = @import("cpu.zig").mode_hires;
const modeOf = @import("cpu.zig").modeOf;
const attrsShown = @import("cpu.zig").attrsShown;
const palette = @import("cpu.zig").palette;
const palette_words = @import("cpu.zig").palette_words;
const Link = @import("link.zig").Link;
const frame = @import("frame.zig");
const eth = @import("eth.zig");
const opm = @import("opm.zig");
const pcm = @import("pcm.zig");
const png = @import("png.zig");
const keys_ = @import("keys.zig");
const build_options = @import("build_options");
const Window = if (build_options.window) @import("window.zig").Window else void;

const usage =
    \\Usage: niceemu [options] program.bin
    \\       niceemu --link [ADDR:]PORT [options] [program.bin]
    \\
    \\Runs the program from address 0 until it halts, then prints the
    \\registers. A write to 0xFFFFFF00 prints its low byte on stdout. A read
    \\of 0xFFFFFF00 returns the next byte of stdin plus 0x100, or 0x200 after
    \\the end of the input. The read counter is at 0xFFFFFF01, the sound at
    \\0xFFFFFF08-0xFFFFFF0F, the frame counter at 0xFFFFFF10, the math unit
    \\at 0xFFFFFF20-0xFFFFFF3F, the performance counters, the clock, and
    \\the random numbers at 0xFFFFFF40-0xFFFFFF7F, the screen's mode word
    \\at 0xFFFFFF87, the floating-point unit at 0xFFFFFF88-0xFFFFFF8F, the
    \\SD card controller at 0xFFFFFFA0-0xFFFFFFAF, the network station's
    \\registers at 0xFFFFFFB0-0xFFFFFFBF, and the port for Ethernet frames
    \\at 0xFFFFFFC0-0xFFFFFFCF. Below them are the screen at 0xFFFF0000, the
    \\font at 0xFFFE0000, the sprites and the palettes at 0xFFFD0000, the
    \\keys held down and the joysticks at 0xFFFC0000, and the SD card's
    \\buffer at 0xFFFB0000.
    \\
    \\Options:
    \\  -t, --trace          Print one line per instruction.
    \\  -s, --screen         Print the 80x32 character screen at 0xFFFF0000.
    \\      --color          Like --screen, with the colors as ANSI escapes,
    \\                       and the pixels of the 160x128, 320x256, and
    \\                       640x512 modes, without the sprites.
    \\      --invert-fg      With --color, invert the foreground, as the 2004 IDE does,
    \\                       and the same with --snap.
    \\      --snap FILE      After the halt or the step limit, write the frame
    \\                       that the window would show to FILE as a PNG, with
    \\                       the font, the cursor, and the sprites. Not with
    \\                       --link or --window.
    \\      --frames DIR     Write each frame of a run with --step-time to
    \\                       DIR/NNNNNN.png, as --snap does, file N at the
    \\                       step where the frame counter counts from N to
    \\                       N + 1. Makes DIR if it is missing, and replaces
    \\                       the frames in it. Not with --link or --window.
    \\  -2004                Put the screen at 0x400, as the 2004 emulator does,
    \\                       with 25 rows, and the 100, 200, or 400 rows of
    \\                       pixels that cover them.
    \\  -d, --dump ADDR:N    Print N memory words from ADDR. May be repeated.
    \\  -n, --max-steps N    Stop after N steps (default: no limit).
    \\  -i, --input FILE     Read the console input from FILE, or stdin for -.
    \\                       With --link, each run reads FILE from its start,
    \\                       not -, and the host's console bytes are dropped.
    \\                       Not with --link and --window together.
    \\      --sd0 FILE       Put a card into SD slot 0, with FILE as its image of
    \\                       512-byte sectors. Write-protected if FILE cannot be written.
    \\      --sd1 FILE       The same for slot 1.
    \\      --eth-in FILE    Receive the Ethernet frames of FILE, one per line in
    \\                       hex, as doc/DEVICES.md §7 says: at the write that
    \\                       enables the port, and at each frame sent.
    \\      --eth-out FILE   Write the frames sent to FILE, one per line in hex.
    \\      --eth-udp [ADDR:]PORT  Receive frames as UDP datagrams on PORT of ADDR
    \\                       (default 127.0.0.1), and send them to --eth-peer.
    \\      --eth-peer [ADDR:]PORT  The address the frames of --eth-udp go to.
    \\      --symbols FILE   Read labels from FILE, as niceasm --symbols writes it, and
    \\                       name the location of a halt other than HALT, of the
    \\                       step limit, and of a wasm trap (translator/WASM.md),
    \\                       after the message of the stop.
    \\      --stack          After the halt or the step limit, print the first
    \\                       value of R13, the stack pointer, the lowest since,
    \\                       and the words between them.
    \\      --sprites        After the halt or the step limit of a run with
    \\                       --step-time, print the most columns that the
    \\                       sprites with a width had on a row, and the first
    \\                       row and frame that had them. Not with --link.
    \\      --no-cycle-counter  Make 0xFFFFFF40, 0xFFFFFF41, 0xFFFFFF44-
    \\                       0xFFFFFF49, the random numbers at 0xFFFFFF52,
    \\                       and the frame counter at 0xFFFFFF10 ordinary
    \\                       memory, for comparing traces with an FPGA core.
    \\      --no-fpu         Make the floating-point unit, 0xFFFFFF88-0xFFFFFF8F,
    \\                       ordinary memory, as on a system without one.
    \\      --no-sound       Make the sound, 0xFFFFFF08-0xFFFFFF0F, ordinary
    \\                       memory, as on a system without one.
    \\      --wav FILE       Write the sound's samples to FILE, a WAV file of
    \\                       16-bit stereo at 55930 Hz, until the halt or the
    \\                       step limit. Not with --link or --window.
    \\      --pcm-wav FILE   Write the samples of the sample player to FILE,
    \\                       a WAV file of 16-bit stereo at the rate of its
    \\                       first sample, as --wav.
    \\      --no-font        Make the font RAM and the character ROM,
    \\                       0xFFFE0000-0xFFFE3FFF, ordinary memory, for
    \\                       comparing traces with an FPGA core.
    \\      --no-screen-mode Make the screen's mode word, 0xFFFFFF87, the
    \\                       palette, and the sprites, 0xFFFD0000-0xFFFD7FFF,
    \\                       ordinary memory, for the same.
    \\      --keys FILE      Hold and release keys of 0xFFFC0000-0xFFFC0007 and
    \\                       the joysticks of 0xFFFC0010 and 0xFFFC0011 at the
    \\                       frames of FILE, one event a line: the frame, the
    \\                       key, and down or up. Needs --step-time. Not with
    \\                       --no-keys or --link.
    \\      --no-keys        Make the keys held down, 0xFFFC0000-0xFFFC0008,
    \\                       and the joysticks, 0xFFFC0010-0xFFFC0012,
    \\                       ordinary memory, for the same.
    \\      --step-time      Count one microsecond per step in 0xFFFFFF44 and
    \\                       0xFFFFFF45, and in the clock at 0xFFFFFF46-
    \\                       0xFFFFFF49 from 0, rather than the host's time,
    \\                       one frame per 16667 steps at 0xFFFFFF10, also
    \\                       with --window, skip N wait steps at a write of
    \\                       N to 0xFFFFFF5F, TIME_SKIP, and read RANDOM at
    \\                       0xFFFFFF52 as a function of the steps.
    \\      --step-rate N    Like --step-time, at N steps a second: the
    \\                       microsecond counter reads C*1000000/N after C
    \\                       steps, and a write of M to TIME_SKIP skips the
    \\                       steps of M microseconds. --step-time alone is
    \\                       --step-rate 1000000.
    \\      --link [ADDR:]PORT  Serve the debug link of doc/DEBUG.md on PORT of
    \\                       ADDR (default 127.0.0.1), or on a free port for 0,
    \\                       until a signal. ADDR is an IPv4 address, or an IPv6
    \\                       one in brackets; 0.0.0.0 lets other computers connect.
    \\      --window         Show the screen in a window while the program runs, and
    \\                       keep it after the halt until it is closed. The console
    \\                       reads --input, if given, then the keys typed into the
    \\                       window, and a read returns 0 while no byte waits.
    \\                       The window plays the sound. Needs a build with
    \\                       -Dwindow.
    \\      --speed N        With --window, run N steps a second: 1000000 is one
    \\                       per microsecond. A host too slow for N says so in
    \\                       the window's title, and on stderr at the end of
    \\                       the run. 0, the default, runs as fast as the host
    \\                       can, and sleeps while the program polls the
    \\                       console, TIME_LO, or the frame counter.
    \\  -h, --help           Print this help.
    \\
    \\Numbers may be decimal or 0x hex. Exit status: 0 after HALT, 1 on a
    \\usage, file, or memory error, 2 after any other halt, 3 at the step
    \\limit, 4 when the window was closed before either.
    \\
;

/// The character screen (doc/DEVICES.md §1). Each word holds a character in
/// bits 7..0, its background color in bits 31..20, and its foreground color
/// in bits 19..8, each as 4-bit R, G, and B. The 2004 emulator has it at
/// 0x400.
const screen_base = 0xFFFF0000;
const screen_base_2004 = 0x400;

const Dump = struct { addr: u32, len: u32 };

const Options = struct {
    path: []const u8,
    trace: bool = false,
    screen: bool = false,
    color: bool = false,
    invert_fg: bool = false,
    screen_base: u32 = screen_base,
    screen_size: frame.Size = frame.size_full,
    dumps: []const Dump = &.{},
    max_steps: u64 = std.math.maxInt(u64),
    cycle_counter: bool = true,
    fpu: bool = true,
    sound: bool = true,
    keys: bool = true,
    /// The file of --keys, or "" for none.
    keys_file: []const u8 = "",
    /// The directory of --frames, or "" for none.
    frames_dir: []const u8 = "",
    sprites: bool = false,
    /// The PNG file of --snap, or "" for none.
    snap: []const u8 = "",
    /// The WAV file of the sound's samples, or "" for none.
    wav: []const u8 = "",
    /// The WAV file of the sample player's samples, or "" for none.
    pcm_wav: []const u8 = "",
    fonts: bool = true,
    screen_mode_word: bool = true,
    /// Count the time of the steps rather than the host's.
    step_time: bool = false,
    /// The steps a second of the steps' time (`--step-rate`).
    step_rate: u32 = cpu_.default_step_rate,
    /// The console input file, or "-" for stdin.
    input: []const u8 = "-",
    /// Whether --input was given, as the window reads stdin only then.
    input_given: bool = false,
    /// The image files of the SD card slots, or "" for an empty slot.
    sd: [2][]const u8 = .{ "", "" },
    /// The files of the Ethernet frames received and sent, or "" for none,
    /// and the UDP socket's address and its peer (doc/DEVICES.md §7).
    eth_in: []const u8 = "",
    eth_out: []const u8 = "",
    eth_udp: ?std.Io.net.IpAddress = null,
    eth_peer: ?std.Io.net.IpAddress = null,
    /// The label file of niceasm --symbols, or "" for none.
    symbols: []const u8 = "",
    /// Print the lowest SP after the halt.
    stack: bool = false,
    /// The address of --link, or null to run the program once.
    link: ?std.Io.net.IpAddress = null,
    /// Show the screen in a window (doc/DEVICES.md §1).
    window: bool = false,
    /// Steps a second with the window, or 0 for as fast as the host can,
    /// sleeping in the wait loops that `Idle` finds.
    speed: u64 = 0,
    /// NICEEMU_CLOSE_AFTER in the environment, a hook for test/window.py,
    /// which cannot close a window on SDL's dummy video driver: the window
    /// counts as closed once a run has made this many steps.
    close_after: ?u64 = null,
    help: bool = false,
};

/// A label and its address, from a file of niceasm --symbols.
const Symbol = struct {
    addr: u32,
    name: []const u8,

    fn before(_: void, a: Symbol, b: Symbol) bool {
        return a.addr < b.addr;
    }
};

/// Read a file of lines "address name", as niceasm --symbols writes it.
/// The result is sorted by address.
fn loadSymbols(arena: std.mem.Allocator, io: std.Io, path: []const u8) error{ Load, OutOfMemory }![]Symbol {
    const text = std.Io.Dir.cwd().readFileAlloc(io, path, arena, .limited(1 << 30)) catch |err| {
        std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(err) });
        return error.Load;
    };
    var syms: std.ArrayList(Symbol) = .empty;
    var lines = std.mem.splitScalar(u8, text, '\n');
    var line_no: usize = 0;
    while (lines.next()) |raw| {
        line_no += 1;
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        var it = std.mem.tokenizeAny(u8, line, " \t");
        const a = it.next().?;
        const name = it.next() orelse
            return loadError(path, line_no, "expected 'address name', found only '{s}'", .{a});
        if (it.next()) |extra|
            return loadError(path, line_no, "unexpected '{s}' after the name", .{extra});
        try syms.append(arena, .{ .addr = try parseHex(path, line_no, a), .name = name });
    }
    std.sort.insertion(Symbol, syms.items, {}, Symbol.before);
    return syms.items;
}

/// The symbol at or before `addr` that comes first in the file, among
/// those at the same address, or null if `addr` is before them all.
fn findSymbol(syms: []const Symbol, addr: u32) ?Symbol {
    var lo: usize = 0;
    var hi: usize = syms.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (syms[mid].addr <= addr) lo = mid + 1 else hi = mid;
    }
    if (lo == 0) return null;
    var i = lo - 1;
    while (i > 0 and syms[i - 1].addr == syms[i].addr) i -= 1;
    return syms[i];
}

/// Print `addr` as "name+0x1f", or just "name", or as hex if no symbol
/// is at or before it.
fn printLocation(out: *std.Io.Writer, syms: []const Symbol, addr: u32) !void {
    const sym = findSymbol(syms, addr) orelse return out.print("{x:0>8}", .{addr});
    if (addr == sym.addr) return out.writeAll(sym.name);
    try out.print("{s}+0x{x}", .{ sym.name, addr - sym.addr });
}

/// The meaning of a wasm trap code (translator/WASM.md).
fn trapName(code: u32) []const u8 {
    return switch (code) {
        1 => "unreachable",
        2 => "memory access out of bounds",
        3 => "division by zero",
        4 => "integer overflow",
        5 => "float to integer conversion",
        6 => "call_indirect: bad index",
        7 => "call_indirect: type mismatch",
        8 => "memory beyond the byte windows",
        9 => "no FPU",
        else => "unknown code",
    };
}

/// After a halt other than HALT, or at the step limit: where the program
/// was, and for a halt at the default trap handler, `___wasm_trap`, where
/// the wasm instruction trapped, from R2.
fn printWhere(out: *std.Io.Writer, cpu: *const Cpu, syms: []const Symbol) !void {
    // After a halt, PC is the address after the halting instruction, a
    // control word of one word.
    const pc = if (cpu.halted()) cpu.getReg(15) -% 1 else cpu.getReg(15);
    try out.writeAll("At ");
    try printLocation(out, syms, pc);
    try out.writeByte('\n');
    const at = findSymbol(syms, pc) orelse return;
    if (cpu.halted() and pc == at.addr and std.mem.eql(u8, at.name, "___wasm_trap")) {
        try out.print("Trap {d} ({s}) at ", .{ cpu.getReg(1), trapName(cpu.getReg(1)) });
        try printLocation(out, syms, cpu.getReg(2));
        try out.writeByte('\n');
    }
}

/// The signal that asked the run to stop, or 0. Set by `onSignal`.
var stop_signal: std.atomic.Value(u8) = .init(0);

/// How often, in steps, the run loop looks at `stop_signal`.
const signal_check_mask: u64 = 0xFFFF;
/// How often the run loop looks for frames on the socket of --eth-udp.
const eth_check_mask: u64 = 0x3FF;

fn onSignal(sig: std.posix.SIG) callconv(.c) void {
    stop_signal.store(@intCast(@backingInt(sig)), .release);
}

/// A reader of a file descriptor that, unlike `std.Io.File.Reader`, gives up
/// when a signal interrupts the read. The console read then returns the end
/// of the input, and the run loop sees `stop_signal` at its next check.
const InterruptibleReader = struct {
    fd: std.posix.fd_t,
    interface: std.Io.Reader,

    fn init(fd: std.posix.fd_t, buffer: []u8) InterruptibleReader {
        return .{
            .fd = fd,
            .interface = .{ .vtable = &.{ .stream = stream }, .buffer = buffer, .seek = 0, .end = 0 },
        };
    }

    fn stream(io_reader: *std.Io.Reader, w: *std.Io.Writer, limit: std.Io.Limit) std.Io.Reader.StreamError!usize {
        const self: *InterruptibleReader = @alignCast(@fieldParentPtr("interface", io_reader));
        const dest = limit.slice(try w.writableSliceGreedy(1));
        const rc = std.posix.system.read(self.fd, dest.ptr, dest.len);
        switch (std.posix.errno(rc)) {
            .SUCCESS => {},
            else => return error.ReadFailed,
        }
        if (rc == 0) return error.EndOfStream;
        w.advance(@intCast(rc));
        return @intCast(rc);
    }
};

/// Catch the signals that end a run from outside, so that the buffered
/// output can be written first. No SA_RESTART, as the default is.
fn catchSignals() void {
    const act: std.posix.Sigaction = .{
        .handler = .{ .handler = onSignal },
        .mask = std.posix.sigemptyset(),
        .flags = 0,
    };
    for ([_]std.posix.SIG{ .INT, .TERM, .HUP }) |sig| {
        std.posix.sigaction(sig, &act, null);
    }
}

/// Write the output so far, then die of `sig` with the default action, so
/// that the parent sees the signal.
fn dieOfSignal(out: *std.Io.Writer, sig: u8) noreturn {
    out.flush() catch {};
    const dfl: std.posix.Sigaction = .{
        .handler = .{ .handler = std.posix.SIG.DFL },
        .mask = std.posix.sigemptyset(),
        .flags = 0,
    };
    std.posix.sigaction(@fromBackingInt(@intCast(sig)), &dfl, null);
    std.posix.raise(@fromBackingInt(@intCast(sig))) catch {};
    std.process.exit(128 + @as(u8, sig));
}

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const io = init.io;
    const args = try init.minimal.args.toSlice(arena);

    var out_buf: [64 * 1024]u8 = undefined;
    // Streaming, not positional: when stdout is a file shared with other
    // writers, as in `(niceemu x.bin; echo) > log`, the output must go
    // where the file offset is.
    var out_w = std.Io.File.stdout().writerStreaming(io, &out_buf);
    const out = &out_w.interface;

    const close_after = init.environ_map.get("NICEEMU_CLOSE_AFTER");
    const status = run(arena, io, args, close_after, out) catch |err| switch (err) {
        error.Usage, error.Load => 1,
        error.OutOfMemory => blk: {
            out.flush() catch {};
            std.debug.print("niceemu: out of memory\n", .{});
            break :blk 1;
        },
        error.WriteFailed => outputFailed(&out_w),
        else => return err,
    };
    out.flush() catch outputFailed(&out_w);
    std.process.exit(status);
}

/// Exit after stdout failed. A closed pipe, as in `niceemu -t x.bin | head`,
/// ends the program quietly with the status of a filter killed by SIGPIPE.
fn outputFailed(out_w: *const std.Io.File.Writer) noreturn {
    const err = out_w.err orelse error.Unexpected;
    if (err == error.BrokenPipe) std.process.exit(128 + 13);
    std.debug.print("niceemu: cannot write the output: {s}\n", .{@errorName(err)});
    std.process.exit(1);
}

fn fail(comptime fmt: []const u8, args: anytype) error{Usage} {
    std.debug.print("niceemu: " ++ fmt ++ "\n", args);
    return error.Usage;
}

/// The `[ADDR:]PORT` of --link: ADDR is an IPv4 address, or an IPv6 one in
/// brackets, and 127.0.0.1 if none is given.
fn parseLink(opt: []const u8, s: []const u8) !std.Io.net.IpAddress {
    const net = std.Io.net;
    const colon = std.mem.findScalarLast(u8, s, ':') orelse
        return .{ .ip4 = .loopback(try parseNumber(u16, opt, s)) };
    const addr = s[0..colon];
    const port = try parseNumber(u16, opt, s[colon + 1 ..]);
    if (addr.len >= 2 and addr[0] == '[' and addr[addr.len - 1] == ']') {
        return net.IpAddress.parseIp6(addr[1 .. addr.len - 1], port) catch fail("{s}: bad address '{s}'", .{ opt, addr });
    }
    return net.IpAddress.parseIp4(addr, port) catch fail("{s}: bad address '{s}'", .{ opt, addr });
}

/// Parse the value `s` of option `opt`: decimal, or hex after 0x.
fn parseNumber(comptime T: type, opt: []const u8, s: []const u8) !T {
    const hex = std.mem.startsWith(u8, s, "0x") or std.mem.startsWith(u8, s, "0X");
    const base: u8 = if (hex) 16 else 10;
    const digits = if (hex) s[2..] else s;
    // parseInt would also take a sign and underscores.
    if (digits.len == 0) return fail("{s}: bad number '{s}'", .{ opt, s });
    for (digits) |c| {
        _ = std.fmt.charToDigit(c, base) catch return fail("{s}: bad number '{s}'", .{ opt, s });
    }
    return std.fmt.parseInt(T, digits, base) catch |err| switch (err) {
        error.Overflow => fail("{s}: '{s}' is larger than {d}", .{ opt, s, std.math.maxInt(T) }),
        error.InvalidCharacter => unreachable,
    };
}

fn parseArgs(arena: std.mem.Allocator, args: []const [:0]const u8) !Options {
    var opts: Options = .{ .path = "" };
    var speed_given = false;
    var dumps: std.ArrayList(Dump) = .empty;
    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        const arg = args[i];
        const takes_value = for ([_][]const u8{ "-d", "--dump", "-n", "--max-steps", "-i", "--input", "--sd0", "--sd1", "--eth-in", "--eth-out", "--wav", "--pcm-wav", "--snap", "--frames", "--keys", "--eth-udp", "--eth-peer", "--symbols", "--link", "--speed", "--step-rate" }) |o| {
            if (std.mem.eql(u8, arg, o)) break true;
        } else false;
        const value = if (takes_value) blk: {
            i += 1;
            if (i == args.len) return fail("{s} needs a value", .{arg});
            break :blk args[i];
        } else "";

        if (std.mem.eql(u8, arg, "-h") or std.mem.eql(u8, arg, "--help")) {
            opts.help = true;
            return opts;
        } else if (std.mem.eql(u8, arg, "-t") or std.mem.eql(u8, arg, "--trace")) {
            opts.trace = true;
        } else if (std.mem.eql(u8, arg, "-s") or std.mem.eql(u8, arg, "--screen")) {
            opts.screen = true;
        } else if (std.mem.eql(u8, arg, "--color")) {
            opts.screen = true;
            opts.color = true;
        } else if (std.mem.eql(u8, arg, "--invert-fg")) {
            opts.screen = true;
            opts.color = true;
            opts.invert_fg = true;
        } else if (std.mem.eql(u8, arg, "-2004")) {
            opts.screen_base = screen_base_2004;
            opts.screen_size = frame.size_2004;
        } else if (std.mem.eql(u8, arg, "-d") or std.mem.eql(u8, arg, "--dump")) {
            const colon = std.mem.indexOfScalar(u8, value, ':') orelse
                return fail("{s} wants ADDR:N, not '{s}'", .{ arg, value });
            try dumps.append(arena, .{
                .addr = try parseNumber(u32, arg, value[0..colon]),
                .len = try parseNumber(u32, arg, value[colon + 1 ..]),
            });
        } else if (std.mem.eql(u8, arg, "-n") or std.mem.eql(u8, arg, "--max-steps")) {
            opts.max_steps = try parseNumber(u64, arg, value);
        } else if (std.mem.eql(u8, arg, "-i") or std.mem.eql(u8, arg, "--input")) {
            opts.input = value;
            opts.input_given = true;
        } else if (std.mem.eql(u8, arg, "--sd0") or std.mem.eql(u8, arg, "--sd1")) {
            opts.sd[arg[4] - '0'] = value;
        } else if (std.mem.eql(u8, arg, "--eth-in")) {
            opts.eth_in = value;
        } else if (std.mem.eql(u8, arg, "--eth-out")) {
            opts.eth_out = value;
        } else if (std.mem.eql(u8, arg, "--wav")) {
            opts.wav = value;
        } else if (std.mem.eql(u8, arg, "--pcm-wav")) {
            opts.pcm_wav = value;
        } else if (std.mem.eql(u8, arg, "--snap")) {
            opts.snap = value;
        } else if (std.mem.eql(u8, arg, "--frames")) {
            opts.frames_dir = value;
        } else if (std.mem.eql(u8, arg, "--keys")) {
            opts.keys_file = value;
        } else if (std.mem.eql(u8, arg, "--eth-udp")) {
            opts.eth_udp = try parseLink(arg, value);
        } else if (std.mem.eql(u8, arg, "--eth-peer")) {
            opts.eth_peer = try parseLink(arg, value);
        } else if (std.mem.eql(u8, arg, "--symbols")) {
            opts.symbols = value;
        } else if (std.mem.eql(u8, arg, "--link")) {
            opts.link = try parseLink(arg, value);
        } else if (std.mem.eql(u8, arg, "--window")) {
            opts.window = true;
        } else if (std.mem.eql(u8, arg, "--speed")) {
            opts.speed = try parseNumber(u64, arg, value);
            speed_given = true;
        } else if (std.mem.eql(u8, arg, "--stack")) {
            opts.stack = true;
        } else if (std.mem.eql(u8, arg, "--sprites")) {
            opts.sprites = true;
        } else if (std.mem.eql(u8, arg, "--no-cycle-counter")) {
            opts.cycle_counter = false;
        } else if (std.mem.eql(u8, arg, "--no-fpu")) {
            opts.fpu = false;
        } else if (std.mem.eql(u8, arg, "--no-keys")) {
            opts.keys = false;
        } else if (std.mem.eql(u8, arg, "--no-sound")) {
            opts.sound = false;
        } else if (std.mem.eql(u8, arg, "--no-font")) {
            opts.fonts = false;
        } else if (std.mem.eql(u8, arg, "--no-screen-mode")) {
            opts.screen_mode_word = false;
        } else if (std.mem.eql(u8, arg, "--step-time")) {
            opts.step_time = true;
        } else if (std.mem.eql(u8, arg, "--step-rate")) {
            opts.step_rate = try parseNumber(u32, arg, value);
            if (opts.step_rate == 0) return fail("--step-rate must be more than 0", .{});
            opts.step_time = true;
        } else if (arg.len > 1 and arg[0] == '-') {
            return fail("unknown option '{s}'\n\n{s}", .{ arg, usage });
        } else if (opts.path.len != 0) {
            return fail("more than one program given", .{});
        } else {
            opts.path = arg;
        }
    }
    if (opts.link != null and opts.input_given and opts.window) return fail("--input cannot be given with --link and --window", .{});
    // Stdin may have no end, and a read of it would hold the link.
    if (opts.link != null and opts.input_given and std.mem.eql(u8, opts.input, "-")) return fail("--input - cannot be given with --link", .{});
    if (speed_given and !opts.window) return fail("--speed needs --window", .{});
    if (opts.wav.len != 0 and (opts.link != null or opts.window)) return fail("--wav cannot be given with --link or --window", .{});
    if (opts.wav.len != 0 and !opts.sound) return fail("--wav cannot be given with --no-sound", .{});
    if (opts.pcm_wav.len != 0 and (opts.link != null or opts.window)) return fail("--pcm-wav cannot be given with --link or --window", .{});
    if (opts.pcm_wav.len != 0 and !opts.sound) return fail("--pcm-wav cannot be given with --no-sound", .{});
    if (opts.keys_file.len != 0 and !opts.step_time) return fail("--keys needs --step-time", .{});
    if (opts.keys_file.len != 0 and !opts.keys) return fail("--keys cannot be given with --no-keys", .{});
    if (opts.keys_file.len != 0 and opts.link != null) return fail("--keys cannot be given with --link", .{});
    if (opts.frames_dir.len != 0 and (opts.link != null or opts.window)) return fail("--frames cannot be given with --link or --window", .{});
    if (opts.frames_dir.len != 0 and !opts.step_time) return fail("--frames needs --step-time", .{});
    if (opts.sprites and opts.link != null) return fail("--sprites cannot be given with --link", .{});
    if (opts.sprites and !opts.step_time) return fail("--sprites needs --step-time", .{});
    if (opts.snap.len != 0 and (opts.link != null or opts.window)) return fail("--snap cannot be given with --link or --window", .{});
    if ((opts.eth_udp == null) != (opts.eth_peer == null)) return fail("--eth-udp and --eth-peer go together", .{});
    if (opts.window and !build_options.window) return fail("--window needs a build with -Dwindow (emulator/README.md)", .{});
    if (opts.path.len == 0 and opts.link == null) return fail("no program given\n\n{s}", .{usage});
    opts.dumps = dumps.items;
    return opts;
}

/// An image file of an SD card (doc/DEVICES.md §5), read and written in place.
const ImageFile = struct {
    io: std.Io,
    file: std.Io.File,

    fn read(ctx: *anyopaque, lba: u32, bytes: *[sector_bytes]u8) bool {
        const self: *ImageFile = @ptrCast(@alignCast(ctx));
        const n = self.file.readPositionalAll(self.io, bytes, @as(u64, lba) * sector_bytes) catch return false;
        return n == sector_bytes;
    }

    fn write(ctx: *anyopaque, lba: u32, bytes: *const [sector_bytes]u8) bool {
        const self: *ImageFile = @ptrCast(@alignCast(ctx));
        self.file.writePositionalAll(self.io, bytes, @as(u64, lba) * sector_bytes) catch return false;
        return true;
    }
};

/// Open the image `path` for writing, or for reading only as a
/// write-protected card. Its size must be a positive multiple of 512
/// bytes, and at most 2^32 sectors.
fn openImage(arena: std.mem.Allocator, io: std.Io, path: []const u8) error{ Load, OutOfMemory }!Image {
    const cwd = std.Io.Dir.cwd();
    var protected = false;
    const file = cwd.openFile(io, path, .{ .mode = .read_write, .allow_directory = false }) catch |err| switch (err) {
        error.AccessDenied, error.PermissionDenied, error.ReadOnlyFileSystem => blk: {
            protected = true;
            break :blk cwd.openFile(io, path, .{ .allow_directory = false }) catch |e| {
                std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(e) });
                return error.Load;
            };
        },
        else => {
            std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        },
    };
    const size = file.length(io) catch |err| {
        std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(err) });
        return error.Load;
    };
    if (size == 0 or size % sector_bytes != 0 or size / sector_bytes > 1 << 32) {
        std.debug.print("niceemu: {s}: an SD card image must be a positive multiple of 512 bytes, not {d}\n", .{ path, size });
        return error.Load;
    }
    const f = try arena.create(ImageFile);
    f.* = .{ .io = io, .file = file };
    return .{
        .ctx = f,
        .last = @intCast(size / sector_bytes - 1),
        .write_protected = protected,
        .read_fn = ImageFile.read,
        .write_fn = ImageFile.write,
    };
}

/// The file of --wav: a WAV file of 16-bit stereo PCM at the sound's
/// rate (doc/DEVICES.md §12.3), or of --pcm-wav, at the rate of the sample
/// player's first sample (§12.7). Its header states the sizes and the
/// rate, which `finish` writes once the samples are known.
const WavFile = struct {
    io: std.Io,
    path: []const u8,
    file: std.Io.File,
    w: std.Io.File.Writer,
    buf: [64 * 1024]u8,
    rate: u32,
    samples: u64 = 0,
    /// Whether a sample of the player came at another rate than the first.
    rate_changed: bool = false,
    failed: bool = false,

    const header_len = 44;

    fn open(arena: std.mem.Allocator, io: std.Io, path: []const u8, rate: u32) error{ Load, OutOfMemory }!*WavFile {
        const file = std.Io.Dir.cwd().createFile(io, path, .{}) catch |err| {
            std.debug.print("niceemu: cannot write {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        };
        const self = try arena.create(WavFile);
        self.* = .{ .io = io, .path = path, .file = file, .w = undefined, .buf = undefined, .rate = rate };
        self.w = file.writer(io, &self.buf);
        self.header(0) catch {
            std.debug.print("niceemu: cannot write {s}\n", .{path});
            return error.Load;
        };
        return self;
    }

    /// The header for `samples` samples.
    fn header(self: *WavFile, samples: u64) !void {
        const data: u32 = @intCast(@min(samples * 4, std.math.maxInt(u32) - header_len));
        const w = &self.w.interface;
        try w.writeAll("RIFF");
        try w.writeInt(u32, data + header_len - 8, .little);
        try w.writeAll("WAVEfmt ");
        try w.writeInt(u32, 16, .little);
        try w.writeInt(u16, 1, .little); // PCM
        try w.writeInt(u16, 2, .little); // stereo
        try w.writeInt(u32, self.rate, .little);
        try w.writeInt(u32, self.rate * 4, .little);
        try w.writeInt(u16, 4, .little);
        try w.writeInt(u16, 16, .little);
        try w.writeAll("data");
        try w.writeInt(u32, data, .little);
    }

    fn put(ctx: *anyopaque, sm: opm.Sample) void {
        const self: *WavFile = @ptrCast(@alignCast(ctx));
        const w = &self.w.interface;
        w.writeInt(i16, sm.left, .little) catch {
            self.failed = true;
        };
        w.writeInt(i16, sm.right, .little) catch {
            self.failed = true;
        };
        self.samples += 1;
    }

    /// A sample of the sample player, at `rate`: the first sets the rate
    /// of the file.
    fn putPcm(ctx: *anyopaque, sm: pcm.Sample, rate: u32) void {
        const self: *WavFile = @ptrCast(@alignCast(ctx));
        if (self.samples == 0) {
            self.rate = rate;
        } else if (rate != self.rate) {
            self.rate_changed = true;
        }
        put(ctx, sm);
    }

    /// Write the rest, and the sizes into the header.
    fn finish(self: *WavFile) !void {
        try self.w.interface.flush();
        if (self.failed) return error.WriteFailed;
        try self.w.seekTo(0);
        try self.header(self.samples);
        try self.w.interface.flush();
        self.file.close(self.io);
        if (self.rate_changed) std.debug.print("niceemu: {s}: the rate changed after the first sample, and the file states {d} Hz\n", .{ self.path, self.rate });
    }
};

/// The file of --snap, made at the start of the run, so that a path that
/// cannot be written fails before it, and written at its end.
const SnapFile = struct {
    io: std.Io,
    path: []const u8,
    file: std.Io.File,

    fn open(arena: std.mem.Allocator, io: std.Io, path: []const u8) error{ Load, OutOfMemory }!*SnapFile {
        const file = std.Io.Dir.cwd().createFile(io, path, .{}) catch |err| {
            std.debug.print("niceemu: cannot write {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        };
        const self = try arena.create(SnapFile);
        self.* = .{ .io = io, .path = path, .file = file };
        return self;
    }

    /// Write the frame of the screen of `cpu` as the window would show it
    /// (doc/DEVICES.md §1.3), the cursor drawn whatever its blink, as a
    /// PNG of 1280 pixels by the lines of the screen's rows.
    fn write(self: *SnapFile, arena: std.mem.Allocator, cpu: *const Cpu, opts: Options) error{ Load, OutOfMemory }!void {
        var f = try frame.Frame.init(arena, opts.invert_fg);
        defer f.deinit(arena);
        _ = f.drawScreen(cpu, opts.screen_base, opts.screen_size, true);
        var buf: [64 * 1024]u8 = undefined;
        var w = self.file.writer(self.io, &buf);
        png.write(arena, &w.interface, f.shownPixels(), frame.width, opts.screen_size.height()) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            error.WriteFailed => return self.failed(w.err),
        };
        w.interface.flush() catch return self.failed(w.err);
        self.file.close(self.io);
    }

    fn failed(self: *SnapFile, err: ?anyerror) error{Load} {
        std.debug.print("niceemu: cannot write {s}: {s}\n", .{ self.path, if (err) |e| @errorName(e) else "WriteFailed" });
        return error.Load;
    }
};

/// The directory of --frames: a PNG of each frame of a run with
/// --step-time, file N at the step where the frame counter counts from N
/// to N + 1 (doc/DEVICES.md §1.11). The frames of an earlier run in it are
/// removed at the start, so that it holds those of this run alone.
const FramesDir = struct {
    io: std.Io,
    path: []const u8,
    dir: std.Io.Dir,
    opts: Options,
    frame: frame.Frame,
    /// The files written, and so the number of the next.
    written: u64 = 0,
    /// The PNG of the last file, written again while the frame does not
    /// change.
    png: std.Io.Writer.Allocating,

    fn open(arena: std.mem.Allocator, io: std.Io, opts: Options) error{ Load, OutOfMemory }!*FramesDir {
        const path = opts.frames_dir;
        const cwd = std.Io.Dir.cwd();
        cwd.createDirPath(io, path) catch |err| {
            std.debug.print("niceemu: cannot make {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        };
        // Asked, and not tried with a file, which would stay after a run of
        // less than a frame.
        cwd.access(io, path, .{ .write = true, .execute = true }) catch |err| {
            std.debug.print("niceemu: cannot write {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        };
        const dir = cwd.openDir(io, path, .{ .iterate = true }) catch |err| {
            std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        };
        try removeFrames(arena, io, path, dir);
        const self = try arena.create(FramesDir);
        self.* = .{
            .io = io,
            .path = path,
            .dir = dir,
            .opts = opts,
            .frame = try frame.Frame.init(arena, opts.invert_fg),
            .png = .init(arena),
        };
        return self;
    }

    /// Remove the frames of an earlier run from `dir`, and nothing else. All
    /// names are read first, as `dir` must not change while it is read, and
    /// so that a directory with the name of a frame is an error before
    /// anything is removed.
    fn removeFrames(arena: std.mem.Allocator, io: std.Io, path: []const u8, dir: std.Io.Dir) error{ Load, OutOfMemory }!void {
        var names: std.ArrayList([]const u8) = .empty;
        var it = dir.iterate();
        while (it.next(io) catch |err| {
            std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(err) });
            return error.Load;
        }) |entry| {
            if (!isFrameName(entry.name)) continue;
            // Some file systems do not tell the kind with the name.
            const kind = if (entry.kind != .unknown) entry.kind else if (dir.statFile(io, entry.name, .{ .follow_symlinks = false })) |st| st.kind else |err| return cannotRemove(path, entry.name, err);
            if (kind == .directory) return cannotRemove(path, entry.name, error.IsDir);
            try names.append(arena, try arena.dupe(u8, entry.name));
        }
        for (names.items) |name| dir.deleteFile(io, name) catch |err| return cannotRemove(path, name, err);
    }

    fn cannotRemove(path: []const u8, name: []const u8, err: anyerror) error{Load} {
        std.debug.print("niceemu: cannot remove {s}/{s}: {s}\n", .{ path, name, @errorName(err) });
        return error.Load;
    }

    /// Whether `name` is one that catchUp gives a file: six digits or more,
    /// and then ".png".
    fn isFrameName(name: []const u8) bool {
        if (!std.mem.endsWith(u8, name, ".png")) return false;
        const digits = name[0 .. name.len - ".png".len];
        if (digits.len < 6) return false;
        for (digits) |c| if (!std.ascii.isDigit(c)) return false;
        return true;
    }

    /// Write the files of the frames that the counter has counted since
    /// the last call, each with the screen as it is now. A blinking cursor
    /// is on in the frames whose number divided by 15 is even, 250 ms on
    /// and 250 ms off, as in the window.
    fn catchUp(self: *FramesDir, arena: std.mem.Allocator, cpu: *const Cpu) error{ Load, OutOfMemory }!void {
        const now = cpu.stepFrames();
        while (self.written < now) : (self.written += 1) {
            const blink_on = self.written / 15 % 2 == 0;
            const changed = self.frame.drawScreen(cpu, self.opts.screen_base, self.opts.screen_size, blink_on);
            if (changed or self.written == 0) {
                self.png.clearRetainingCapacity();
                png.write(arena, &self.png.writer, self.frame.shownPixels(), frame.width, self.opts.screen_size.height()) catch |err| switch (err) {
                    error.OutOfMemory, error.WriteFailed => return error.OutOfMemory,
                };
            }
            var name_buf: [32]u8 = undefined;
            const name = std.fmt.bufPrint(&name_buf, "{d:0>6}.png", .{self.written}) catch unreachable;
            self.dir.writeFile(self.io, .{ .sub_path = name, .data = self.png.written() }) catch |err| {
                std.debug.print("niceemu: cannot write {s}/{s}: {s}\n", .{ self.path, name, @errorName(err) });
                return error.Load;
            };
        }
    }
};

/// The count of --sprites: the most columns that the sprites with a width
/// had on a row (doc/DEVICES.md §13.2), and the first row and frame that
/// had them, over the frames of a run with --step-time. The sprites of
/// frame N are those at the step where the frame counter counts from N to
/// N + 1, as in `FramesDir`.
const SpriteColumns = struct {
    size: frame.Size,
    /// The frames looked at.
    frames: u64 = 0,
    most: frame.RowColumns = .{},
    frame: u64 = 0,

    /// Look at the frames that the counter has counted since the last
    /// call, which all have the sprites as they are now.
    fn catchUp(self: *SpriteColumns, cpu: *const Cpu) void {
        const now = cpu.stepFrames();
        if (now == self.frames) return;
        const most = frame.mostColumns(cpu, @intCast(self.size.hires_rows));
        if (most.columns > self.most.columns) {
            self.most = most;
            self.frame = self.frames;
        }
        self.frames = now;
    }

    fn print(self: *const SpriteColumns, out: *std.Io.Writer) !void {
        if (self.most.columns == 0) return out.writeAll("Sprites: no sprite had a width\n");
        try out.print("Sprites: {d} columns on row {d} of frame {d}\n", .{ self.most.columns, self.most.row, self.frame });
    }
};

/// The host's side of the Ethernet frames (doc/DEVICES.md §7): the file of
/// --eth-out, and the UDP socket of --eth-udp with its peer.
const EthHost = struct {
    io: std.Io,
    out: ?*std.Io.Writer = null,
    sock: ?std.Io.net.Socket = null,
    peer: std.Io.net.IpAddress = undefined,
    out_w: std.Io.File.Writer = undefined,
    out_buf: [4096]u8 = undefined,

    fn send(ctx: *anyopaque, f: []const u8) void {
        const self: *EthHost = @ptrCast(@alignCast(ctx));
        if (self.out) |w| {
            eth.writeLine(w, f) catch {};
            w.flush() catch {};
        }
        if (self.sock) |*sock| {
            // Padded, as on the wire.
            var padded: [eth.wire_min_len]u8 = @splat(0);
            const data = if (f.len < eth.wire_min_len) blk: {
                @memcpy(padded[0..f.len], f);
                break :blk &padded;
            } else f;
            sock.send(self.io, &self.peer, data) catch {};
        }
    }

    /// Pass the datagrams that wait on the socket to the station, without
    /// waiting for one.
    fn poll(self: *EthHost, cpu: *Cpu) void {
        const sock = self.sock orelse return;
        var buf: [2048]u8 = undefined;
        while (true) {
            var fds = [1]std.posix.pollfd{.{ .fd = sock.handle, .events = std.posix.POLL.IN, .revents = 0 }};
            const n = std.posix.poll(&fds, 0) catch return;
            if (n == 0 or fds[0].revents & std.posix.POLL.IN == 0) return;
            const msg = sock.receive(self.io, &buf) catch return;
            if (msg.data.len >= eth.min_len and msg.data.len <= eth.max_len) cpu.receiveFrame(msg.data);
        }
    }
};

/// Set up the Ethernet frames of `opts` on `cpu`, with `host` the host's
/// side.
fn openEth(arena: std.mem.Allocator, io: std.Io, opts: Options, cpu: *Cpu, host: *EthHost) error{ Load, OutOfMemory }!void {
    host.* = .{ .io = io };
    if (opts.eth_in.len != 0) {
        const text = std.Io.Dir.cwd().readFileAlloc(io, opts.eth_in, arena, .limited(1 << 30)) catch |err| {
            std.debug.print("niceemu: cannot read {s}: {s}\n", .{ opts.eth_in, @errorName(err) });
            return error.Load;
        };
        cpu.eth.lines = eth.parseLines(arena, opts.eth_in, text) catch |err| switch (err) {
            error.Parse => return error.Load,
            error.OutOfMemory => return error.OutOfMemory,
        };
    }
    if (opts.eth_out.len != 0) {
        const file = std.Io.Dir.cwd().createFile(io, opts.eth_out, .{}) catch |err| {
            std.debug.print("niceemu: cannot write {s}: {s}\n", .{ opts.eth_out, @errorName(err) });
            return error.Load;
        };
        host.out_w = file.writerStreaming(io, &host.out_buf);
        host.out = &host.out_w.interface;
    }
    if (opts.eth_udp) |addr| {
        host.sock = addr.bind(io, .{ .mode = .dgram }) catch |err| {
            std.debug.print("niceemu: cannot receive frames on {f}: {s}\n", .{ addr, @errorName(err) });
            return error.Load;
        };
        host.peer = opts.eth_peer.?;
    }
    if (host.out != null or host.sock != null) cpu.eth.wire = .{ .ctx = host, .send_fn = EthHost.send };
}

/// Load the `.bin` file `text` (doc/ISA.md §10.4) into memory: one
/// "address word" line per word, each field 1 to 8 hex digits. Returns the
/// lowest address that it loads.
fn load(arena: std.mem.Allocator, cpu: *Cpu, path: []const u8, text: []const u8) error{ Load, OutOfMemory }!u32 {
    // The line that loaded each address, to report duplicates.
    var loaded: std.AutoHashMapUnmanaged(u32, usize) = .empty;
    var lines = std.mem.splitScalar(u8, text, '\n');
    var line_no: usize = 0;
    while (lines.next()) |raw| {
        line_no += 1;
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        var it = std.mem.tokenizeAny(u8, line, " \t");
        const a = it.next().?;
        const w = it.next() orelse
            return loadError(path, line_no, "expected 'address word', found only '{s}'", .{a});
        if (it.next()) |extra|
            return loadError(path, line_no, "unexpected '{s}' after the word", .{extra});
        const addr = try parseHex(path, line_no, a);
        const word = try parseHex(path, line_no, w);
        const gop = try loaded.getOrPut(arena, addr);
        if (gop.found_existing)
            return loadError(path, line_no, "address {x:0>8} is already loaded by line {d}", .{ addr, gop.value_ptr.* });
        gop.value_ptr.* = line_no;
        try cpu.mem.write(addr, word);
    }
    if (loaded.count() == 0) {
        std.debug.print("{s}: error: no words to load\n", .{path});
        return error.Load;
    }
    var lowest: u32 = std.math.maxInt(u32);
    var keys = loaded.keyIterator();
    while (keys.next()) |addr| lowest = @min(lowest, addr.*);
    return lowest;
}

fn parseHex(path: []const u8, line_no: usize, s: []const u8) error{Load}!u32 {
    for (s) |c| {
        if (!std.ascii.isHex(c)) return loadError(path, line_no, "'{s}' is not a hex number", .{s});
    }
    if (s.len > 8) return loadError(path, line_no, "'{s}' has more than 8 hex digits", .{s});
    return std.fmt.parseInt(u32, s, 16) catch unreachable;
}

fn loadError(path: []const u8, line_no: usize, comptime fmt: []const u8, args: anytype) error{Load} {
    std.debug.print("{s}:{d}: error: " ++ fmt ++ "\n", .{ path, line_no } ++ args);
    return error.Load;
}

/// Run with the arguments `args`, and `close_after` the value of
/// NICEEMU_CLOSE_AFTER if it is set (Options).
fn run(arena: std.mem.Allocator, io: std.Io, args: []const [:0]const u8, close_after: ?[]const u8, out: *std.Io.Writer) !u8 {
    var opts = try parseArgs(arena, args);
    if (close_after) |s| opts.close_after = try parseNumber(u64, "NICEEMU_CLOSE_AFTER", s);
    if (opts.help) {
        // Through `out`, so that a closed pipe is handled as for any output.
        try out.writeAll(usage);
        return 0;
    }

    var cpu = Cpu.init(arena);
    cpu.step_rate = opts.step_rate;
    if (opts.path.len != 0) {
        const text = std.Io.Dir.cwd().readFileAlloc(io, opts.path, arena, .limited(1 << 30)) catch |err| {
            std.debug.print("niceemu: cannot read {s}: {s}\n", .{ opts.path, @errorName(err) });
            return error.Load;
        };
        const lowest = try load(arena, &cpu, opts.path, text);
        // The processor starts at 0. A program that loads nothing there,
        // such as one of nicebuild --monitor at 0x40000, or routines of
        // nicebuild --entries, would run through the empty words up to it,
        // return to nowhere, and never stop. With --link the processor
        // starts held, and the host starts it.
        if (lowest != 0 and opts.link == null) {
            std.debug.print("niceemu: {s} loads nothing at 0, where the processor starts; its lowest word is at {x:0>8}, and" ++
                " a program of nicebuild --monitor runs behind a monitor, and routines of --entries after their host" ++
                " (runtime/ABI.md)\n", .{ opts.path, lowest });
            return error.Load;
        }
    }
    for (opts.sd, 0..) |path, slot| {
        if (path.len != 0) cpu.sd.insert(@intCast(slot), try openImage(arena, io, path));
    }
    const eth_host = try arena.create(EthHost);
    try openEth(arena, io, opts, &cpu, eth_host);
    const syms: []const Symbol = if (opts.symbols.len != 0) try loadSymbols(arena, io, opts.symbols) else &.{};
    var schedule: ?keys_.Schedule = if (opts.keys_file.len != 0) try loadKeys(arena, io, opts.keys_file) else null;
    if (opts.link) |addr| return serve(arena, io, opts, syms, &cpu, addr, eth_host);

    if (opts.trace) cpu.trace = out;
    cpu.console = out;
    cpu.console_flush = std.Io.File.stdout().isTty(io) catch false;
    cpu.cycle_counter = opts.cycle_counter;
    cpu.fpu_enabled = opts.fpu;
    cpu.sound_enabled = opts.sound;
    cpu.keys_enabled = opts.keys;
    cpu.mem.fonts = opts.fonts;
    cpu.mem.screen_mode_word = opts.screen_mode_word;
    // Before the files below, which may lie in its directory.
    const frames: ?*FramesDir = if (opts.frames_dir.len != 0) try FramesDir.open(arena, io, opts) else null;
    var sprite_columns: SpriteColumns = .{ .size = opts.screen_size };
    const sprites: ?*SpriteColumns = if (opts.sprites) &sprite_columns else null;
    const wav: ?*WavFile = if (opts.wav.len != 0) try WavFile.open(arena, io, opts.wav, opm.sample_rate) else null;
    if (wav) |f| cpu.sound.sink = .{ .ctx = f, .put_fn = WavFile.put };
    const pcm_wav: ?*WavFile = if (opts.pcm_wav.len != 0) try WavFile.open(arena, io, opts.pcm_wav, pcm.max_rate) else null;
    if (pcm_wav) |f| cpu.pcm.sink = .{ .ctx = f, .put_fn = WavFile.putPcm };
    const snap: ?*SnapFile = if (opts.snap.len != 0) try SnapFile.open(arena, io, opts.snap) else null;
    // The clock counts from here, as a board's from its reset. A halt
    // stops it, the step limit does not (doc/DEVICES.md §3).
    var clock: Clock = .{ .io = io };
    if (!opts.step_time) {
        cpu.clock = &clock;
        clock.start();
        cpu.tod.useHost(io); // the host's time of day (doc/DEVICES.md §10)
        cpu.useHostSound(io); // and of the sound (doc/DEVICES.md §12.3)
        cpu.random_io = io; // and its random numbers (doc/DEVICES.md §15)
    }
    var in_buf: [4096]u8 = undefined;
    var in_r: InterruptibleReader = undefined;
    const in_file = if (std.mem.eql(u8, opts.input, "-")) std.Io.File.stdin() else std.Io.Dir.cwd().openFile(io, opts.input, .{}) catch |err| {
        std.debug.print("niceemu: cannot read {s}: {s}\n", .{ opts.input, @errorName(err) });
        return error.Load;
    };
    // A directory opens, but every read of it fails, which would pass for
    // the end of the input.
    if (!std.mem.eql(u8, opts.input, "-")) {
        const stat = in_file.stat(io) catch |err| {
            std.debug.print("niceemu: cannot read {s}: {s}\n", .{ opts.input, @errorName(err) });
            return error.Load;
        };
        if (stat.kind == .directory) {
            std.debug.print("niceemu: cannot read {s}: IsDir\n", .{opts.input});
            return error.Load;
        }
    }
    // Streaming, so that stdin may be a terminal or a pipe. Nothing is read
    // until the program reads the console.
    in_r = InterruptibleReader.init(in_file.handle, &in_buf);
    catchSignals();
    if (comptime build_options.window) {
        if (opts.window) return runWindow(arena, io, out, opts, syms, &cpu, if (opts.input_given) &in_r.interface else null, eth_host, if (schedule) |*s| s else null, sprites);
    }
    cpu.input = .fromReader(&in_r.interface);
    // A step is one instruction, or a wait step of a skip of `TIME_SKIP`
    // (doc/DEVICES.md §3).
    var steps: u64 = 0;
    // The turns of the loop, each a step or a jump over wait steps.
    var turns: u64 = 0;
    const stop: Stop = while (!cpu.halted() and steps < opts.max_steps) {
        if (turns & eth_check_mask == 0) eth_host.poll(&cpu);
        if (turns & signal_check_mask == 0) {
            const sig = stop_signal.load(.acquire);
            if (sig != 0) {
                finishWav(&cpu, .{ wav, pcm_wav }) catch {};
                dieOfSignal(out, sig);
            }
        }
        const k = skipWaits(&cpu, opts, steps, std.math.maxInt(u64));
        if (k != 0) {
            steps += k;
            turns += 1;
            continue;
        }
        if (schedule) |*s| applyKeys(&cpu, s);
        if (frames) |f| try f.catchUp(arena, &cpu);
        if (sprites) |s| s.catchUp(&cpu);
        // The keys, the frames, and the sprites are looked at before each
        // step. Without them, the steps up to the next look at the socket
        // are one call, which returns early at a skip.
        const to_check = eth_check_mask + 1 - (turns & eth_check_mask);
        const batch = if (schedule != null or frames != null or sprites != null) 1 else @min(opts.max_steps - steps, to_check);
        const n = try cpu.run(batch);
        steps += n;
        turns += n;
    } else .ran;
    // A signal that interrupted a console read ended the input, and the
    // program may have halted before the next check above.
    const sig = stop_signal.load(.acquire);
    if (sig != 0) {
        finishWav(&cpu, .{ wav, pcm_wav }) catch {};
        dieOfSignal(out, sig);
    }
    try finishWav(&cpu, .{ wav, pcm_wav });
    if (frames) |f| try f.catchUp(arena, &cpu);
    if (sprites) |s| s.catchUp(&cpu);
    if (snap) |f| try f.write(arena, &cpu, opts);
    return report(out, opts, syms, &cpu, steps, stop, sprites);
}

/// Apply the events of --keys whose frame the frame counter of --step-time
/// has reached, before a step (DEVICES §14.2).
fn applyKeys(cpu: *Cpu, s: *keys_.Schedule) void {
    const due = s.due() orelse return;
    const now = cpu.stepFrames();
    if (now >= due) s.apply(&cpu.host_keys, &cpu.host_joys, now);
}

/// The events of the file of --keys, or an error with the file's name and
/// the line's number.
fn loadKeys(arena: std.mem.Allocator, io: std.Io, path: []const u8) error{ Load, OutOfMemory }!keys_.Schedule {
    const text = std.Io.Dir.cwd().readFileAlloc(io, path, arena, .limited(1 << 30)) catch |err| {
        std.debug.print("niceemu: cannot read {s}: {s}\n", .{ path, @errorName(err) });
        return error.Load;
    };
    var err: keys_.ParseError = .{};
    const events = keys_.parse(arena, text, &err) catch |e| switch (e) {
        error.OutOfMemory => return error.OutOfMemory,
        error.Parse => return loadError(path, err.line, "{s}", .{err.message()}),
    };
    return .{ .events = events };
}

/// The samples up to the halt, the step limit, or a signal, and then the
/// sizes into the headers of the files of --wav and --pcm-wav, so that a
/// run that a signal ends leaves them whole too.
fn finishWav(cpu: *Cpu, files: [2]?*WavFile) error{Load}!void {
    cpu.syncSound();
    for (files) |file| if (file) |f| f.finish() catch |err| {
        std.debug.print("niceemu: cannot write {s}: {s}\n", .{ f.path, @errorName(err) });
        return error.Load;
    };
}

/// The wait steps of the rest of a skip of `TIME_SKIP` (doc/DEVICES.md §3)
/// that a run counts at once at step `steps`, up to the step limit, and no
/// more than `budget` of them, so that a loop paced by --speed looks at the
/// window and serves the link as often in a long skip as otherwise.
/// Returns the steps jumped over, 0 when the next step is not a wait step.
fn skipWaits(cpu: *Cpu, opts: Options, steps: u64, budget: u64) u64 {
    if (!cpu.skipStepDue()) return 0;
    const m = @min(cpu.time_skip, opts.max_steps - steps, budget);
    if (m != 0) cpu.skipWait(m);
    return m;
}

/// Why a run without the link stopped: the processor halted, or the step
/// limit stopped it, or the window was closed.
const Stop = enum { ran, closed };

/// The steps that the pace of --speed counts after `steps` steps: with
/// them, the cycles that writes to a full FIFO of the sound or of its
/// sample player waited under the steps' time, which are no steps
/// (doc/DEVICES.md §3, §12.3). So a run at the speed of its step rate
/// takes the time of its microseconds.
fn pacedSteps(cpu: *const Cpu, steps: u64) u64 {
    return steps +% cpu.wait_cycles;
}

/// Keeps the speed of --speed: how long to wait after a number of steps,
/// so that they take as long as they would at `speed` steps a second. The
/// steps are those of `pacedSteps`.
const Pacer = struct {
    speed: u64,
    /// The time and the steps from which the pace counts.
    start_ns: i96,
    start_steps: u64 = 0,
    /// How often the run fell further behind than the slack, so that the
    /// pace started again: the host was too slow for the speed then, and
    /// the steps not made in time are not made up.
    behind: u64 = 0,
    /// The time that the pace left out, as the run was behind by it when
    /// a step had waited in the host's time (`caughtUp`): no host would
    /// have made more steps in it.
    waited_ns: u64 = 0,

    /// A run that falls further behind than this starts the pace again
    /// rather than catch up in a burst.
    const slack_ns = 100 * std.time.ns_per_ms;

    /// Count the pace from `steps` at `now_ns`, after a time without steps.
    fn restart(self: *Pacer, steps: u64, now_ns: i96) void {
        self.start_ns = now_ns;
        self.start_steps = steps;
    }

    /// The time from `start_ns` at which `steps` steps are due.
    fn due(self: *const Pacer, steps: u64) i96 {
        return @intCast(@as(u128, steps - self.start_steps) * std.time.ns_per_s / self.speed);
    }

    /// A step has just waited, until `now_ns`, for a sample of the host's
    /// time to take a write from a full FIFO (doc/DEVICES.md §12.3,
    /// §12.7). The samples are the host's clock, so the program is where
    /// it would be on a host of any speed: if the run is behind the pace,
    /// the pace goes on from here, and the time is not the host's fault.
    /// A run ahead of the pace still waits for it.
    fn caughtUp(self: *Pacer, steps: u64, now_ns: i96) void {
        if (self.speed == 0) return;
        const late = now_ns - self.start_ns - self.due(steps);
        if (late <= 0) return;
        self.start_ns += late;
        self.waited_ns += @intCast(late);
    }

    /// The ms to wait now, after `steps` steps, at the time `now_ns`.
    fn wait(self: *Pacer, steps: u64, now_ns: i96) u32 {
        if (self.speed == 0) return 0;
        const due_ns = self.due(steps);
        const elapsed = now_ns - self.start_ns;
        if (elapsed > due_ns + slack_ns) {
            self.restart(steps, now_ns);
            self.behind += 1;
            return 0;
        }
        if (due_ns <= elapsed) return 0;
        return @intCast(@divFloor(due_ns - elapsed, std.time.ns_per_ms));
    }
};

/// The nanoseconds from `from_ns` to `to_ns` without `waited_ns` of them,
/// which a pacer left out, and 0 at least: the time left out may be of a
/// pace that started before `from_ns`.
fn pacedNs(from_ns: i96, to_ns: i96, waited_ns: u64) u64 {
    return @intCast(@max(0, to_ns - from_ns - waited_ns));
}

/// The share of `speed` steps a second that `steps` steps in `ns`
/// nanoseconds are, in percent, rounded down, and 100 at most.
fn percentKept(steps: u64, speed: u64, ns: u64) u8 {
    const due = @as(u128, speed) * ns;
    if (due == 0) return 100;
    return @intCast(@min(100, @as(u128, steps) * 100 * std.time.ns_per_s / due));
}

/// What the window's title says of a run that the host is too slow for at
/// the speed of --speed (emulator/README.md, Window). Once a second, it
/// takes the share of the speed that the run kept in that second, in
/// percent, if the pacer started the pace again in it. It then takes the
/// share of each second until one in which the run kept 99 % or more: a
/// host that is a little too slow falls behind by the pacer's slack only
/// once in some seconds, and the title would come and go. Otherwise it
/// takes nothing: a run that is behind by less than the slack catches up,
/// and keeps its speed. The steps are those of `pacedSteps`, and the time
/// that the pacer left out is none in which steps were due.
const Kept = struct {
    /// The time, the steps, and the pacer's counts at the last look.
    at_ns: i96,
    at_steps: u64 = 0,
    at_behind: u64 = 0,
    at_waited: u64 = 0,
    /// The percent for the title, 99 at most, or null for none.
    shown: ?u8 = null,

    const period_ns = std.time.ns_per_s;

    /// Look at the run after `steps` steps at `now_ns`, and return whether
    /// `shown` changed.
    fn look(self: *Kept, pacer: *const Pacer, steps: u64, now_ns: i96) bool {
        if (pacer.speed == 0 or now_ns - self.at_ns < period_ns) return false;
        const was = self.shown;
        const ns = pacedNs(self.at_ns, now_ns, pacer.waited_ns - self.at_waited);
        const percent = percentKept(steps - self.at_steps, pacer.speed, ns);
        self.shown = if (pacer.behind != self.at_behind)
            @min(99, percent)
        else if (was != null and percent < 99)
            percent
        else
            null;
        self.at_ns = now_ns;
        self.at_steps = steps;
        self.at_behind = pacer.behind;
        self.at_waited = pacer.waited_ns;
        return self.shown != was;
    }

    /// Start a second at `steps` and `now_ns`, with nothing for the title,
    /// after a time without steps and at the end of the run. Returns
    /// whether `shown` changed.
    fn restart(self: *Kept, pacer: *const Pacer, steps: u64, now_ns: i96) bool {
        const was = self.shown;
        self.* = .{ .at_ns = now_ns, .at_steps = steps, .at_behind = pacer.behind, .at_waited = pacer.waited_ns };
        return was != null;
    }
};

/// What a run with the window says on stderr at its end, when it did not
/// keep the speed of --speed: the percent of it that its `steps` steps,
/// those of `pacedSteps`, are in the nanoseconds from `from_ns` to `to_ns`
/// that the pacer did not leave out, if the pacer started the pace again
/// at least once and they are less than 99. Null for a run that kept its
/// speed.
fn keptOfRun(pacer: *const Pacer, steps: u64, from_ns: i96, to_ns: i96) ?u8 {
    if (pacer.behind == 0) return null;
    const percent = percentKept(steps, pacer.speed, pacedNs(from_ns, to_ns, pacer.waited_ns));
    return if (percent < 99) percent else null;
}

/// The ms to wait for the pace after `steps` steps, those of `pacedSteps`,
/// at `now_ns`, with the window's title set to what the run keeps of its
/// speed, when that changes.
fn pace(win: *Window, pacer: *Pacer, kept: *Kept, steps: u64, now_ns: i96) u32 {
    const wait_ms = pacer.wait(steps, now_ns);
    if (kept.look(pacer, steps, now_ns)) win.setTitle(kept.shown);
    return wait_ms;
}

fn nowNs(io: std.Io) i96 {
    return std.Io.Timestamp.now(io, .awake).toNanoseconds();
}

/// Finds the wait loops of a program under the window without a pace, so
/// that the run loop sleeps in them rather than keep a host core busy
/// (doc/DEVICES.md §1.6): two console reads of the Cpu that find no byte
/// within `span` steps of each other mean one, and so do two reads of
/// `TIME_LO` or the frame counter within `time_span` steps. The chunk then
/// ends, and the window waits for an event, so a key still comes at once:
/// up to `time_wait_ms` when the loop has read `TIME_LO` or the frame
/// counter within `span` steps, as a wait on a counter must end on time,
/// and up to `key_wait_ms` when it waits for a key alone. The span of the
/// counters is short, as a program may read them often in the course of
/// its work, as an interpreter that calls a handler at each new frame
/// reads the frame counter before each statement, while a loop that
/// waits on one only compares and branches between two reads. With
/// `--step-time`, a loop that reads a counter does not sleep, as its time
/// passes only with the steps. A program that polls seldom never sleeps.
const Idle = struct {
    /// Whether the rule applies: with the window, without a pace.
    on: bool,
    /// Whether the counters count the steps (`--step-time`).
    step_time: bool = false,
    /// The idle reads, and the reads of `TIME_LO` and of the frame
    /// counter, counted at the last step seen.
    idle_reads: u64 = 0,
    time_reads: u64 = 0,
    /// The step count at the last console read that found no byte, and
    /// at the last read of `TIME_LO` or the frame counter, if any.
    key_at: ?u64 = null,
    time_at: ?u64 = null,

    const span = 1000;
    const time_span = 64;
    const time_wait_ms = 1;
    const key_wait_ms = 10;

    /// The ms to wait after the step just made, or 0 when it is not one
    /// of a wait loop, with `steps` the steps made so far and the counts
    /// the Cpu's.
    fn wait(self: *Idle, steps: u64, idle_reads: u64, time_reads: u64) u32 {
        if (!self.on or idle_reads == self.idle_reads) return 0;
        // The reads of the step: of the counters, and of the console.
        const timed = time_reads -% self.time_reads;
        const keyed = (idle_reads -% self.idle_reads) -% timed;
        self.idle_reads = idle_reads;
        self.time_reads = time_reads;
        var loop = false;
        if (timed != 0) {
            if (self.time_at) |t| loop = steps - t <= time_span;
            self.time_at = steps;
        }
        if (keyed != 0) {
            if (self.key_at) |k| loop = loop or steps - k <= span;
            self.key_at = steps;
        }
        if (!loop) return 0;
        const counted = if (self.time_at) |t| steps - t <= span else false;
        if (counted) return if (self.step_time) 0 else time_wait_ms;
        return key_wait_ms;
    }

    /// Forget the last idle reads, when the step count starts again.
    fn restart(self: *Idle) void {
        self.key_at = null;
        self.time_at = null;
    }
};

/// The steps of a chunk, between two looks at the window: a millisecond at
/// `speed`, or 65536 without a pace.
fn chunkSteps(speed: u64) u64 {
    return if (speed == 0) 65536 else @max(1, speed / 1000);
}

/// Pump the window, waiting up to `wait_ms` for an event, and say whether
/// it is still open. With NICEEMU_CLOSE_AFTER (Options), it counts as
/// closed once the run has made `steps` steps and that is the number or
/// more.
fn windowOpen(win: *Window, cpu: *Cpu, opts: Options, wait_ms: u32, steps: u64) bool {
    const open = win.pump(cpu, opts.screen_base, @intCast(wait_ms));
    if (opts.close_after) |n| if (steps >= n) return false;
    return open;
}

/// Run the program with the window (doc/DEVICES.md §1): the console reads
/// `file`, if given, then the keys. After the halt or the step limit, the
/// report is printed, and the window stays until it is closed. Closing it
/// before ends the run.
fn runWindow(arena: std.mem.Allocator, io: std.Io, out: *std.Io.Writer, opts: Options, syms: []const Symbol, cpu: *Cpu, file: ?*std.Io.Reader, eth_host: *EthHost, schedule: ?*keys_.Schedule, sprites: ?*SpriteColumns) !u8 {
    var win: Window = undefined;
    win.open(arena, opts.invert_fg, opts.screen_size, file) catch return error.Load;
    defer win.close(arena);
    if (opts.sound) win.playSound(&cpu.sound, &cpu.pcm);
    if (opts.keys) win.openPads();
    // With the host's time, the frame counter counts the redraws
    // (doc/DEVICES.md §1.11).
    cpu.window_frames = !opts.step_time;
    cpu.input = win.queue.input();
    const began_ns = nowNs(io);
    var pacer: Pacer = .{ .speed = opts.speed, .start_ns = began_ns };
    var kept: Kept = .{ .at_ns = began_ns };
    const chunk = chunkSteps(opts.speed);
    var idle: Idle = .{ .on = opts.speed == 0, .step_time = opts.step_time };
    var steps: u64 = 0;
    var closed = false;
    while (!cpu.halted() and steps < opts.max_steps) {
        const sig = stop_signal.load(.acquire);
        if (sig != 0) dieOfSignal(out, sig);
        eth_host.poll(cpu);
        // A chunk of steps, which a wait loop cuts short.
        const end = @min(opts.max_steps, steps +| chunk);
        const waited = cpu.wait_cycles;
        var wait_ms: u32 = 0;
        while (!cpu.halted() and steps < end) {
            // With the pace of --speed, no further than the chunk's end,
            // and the cycles that the chunk's steps waited at a full FIFO
            // are of the chunk as its steps are (`pacedSteps`).
            var budget: u64 = std.math.maxInt(u64);
            if (opts.speed != 0) {
                budget = (end - steps) -| (cpu.wait_cycles -% waited);
                if (budget == 0) break;
            }
            const k = skipWaits(cpu, opts, steps, budget);
            if (k != 0) {
                steps += k;
                continue;
            }
            // The keys and the sprites are looked at before each step.
            // Without them, the steps up to an idle read, a wait at a full
            // FIFO, or the chunk's end, are one call.
            if (schedule) |s| applyKeys(cpu, s);
            if (sprites) |s| s.catchUp(cpu);
            const waits = cpu.waits;
            steps += try cpu.run(if (schedule != null or sprites != null) 1 else @min(end - steps, budget));
            if (cpu.waits != waits and pacer.speed != 0 and !opts.step_time) pacer.caughtUp(pacedSteps(cpu, steps), nowNs(io));
            wait_ms = idle.wait(steps, cpu.idle_reads, cpu.time_reads);
            if (wait_ms != 0) break;
        }
        // Show the console output with the screen.
        out.flush() catch {};
        if (wait_ms == 0) wait_ms = pace(&win, &pacer, &kept, pacedSteps(cpu, steps), nowNs(io));
        if (!windowOpen(&win, cpu, opts, wait_ms, steps)) {
            // A close in the look that follows the halt or the step limit
            // comes after the run: the report is theirs.
            closed = !cpu.halted() and steps < opts.max_steps;
            break;
        }
    }
    // The run is over, so the title says nothing of its speed now. What
    // it kept of it, if not all, is a line on stderr, as the report on
    // stdout is the same on every host.
    const ended_ns = nowNs(io);
    if (kept.restart(&pacer, pacedSteps(cpu, steps), ended_ns)) win.setTitle(null);
    if (sprites) |s| s.catchUp(cpu);
    const status = try report(out, opts, syms, cpu, steps, if (closed) .closed else .ran, sprites);
    try out.flush();
    if (keptOfRun(&pacer, pacedSteps(cpu, steps), began_ns, ended_ns)) |percent| {
        std.debug.print("niceemu: the run kept {d} % of --speed\n", .{percent});
    }
    while (!closed and windowOpen(&win, cpu, opts, 100, steps)) {
        const sig = stop_signal.load(.acquire);
        if (sig != 0) dieOfSignal(out, sig);
    }
    return status;
}

/// Print why the run stopped, the registers, the dumps, and the screen, and
/// return the exit status.
fn report(out: *std.Io.Writer, opts: Options, syms: []const Symbol, cpu: *Cpu, steps: u64, stop: Stop, sprites: ?*const SpriteColumns) !u8 {
    // After a halt, PC is the address after the halting instruction.
    if (stop == .closed) {
        try out.print("Stopped when the window was closed after {d} steps, PC={x:0>8}\n", .{ steps, cpu.regs[15] });
    } else if (cpu.halted()) {
        try out.print("Halted ({s}) after {d} steps, PC={x:0>8}\n", .{ cpu.halt_reason.describe(), steps, cpu.regs[15] });
    } else {
        try out.print("Stopped at the step limit after {d} steps, PC={x:0>8}\n", .{ steps, cpu.regs[15] });
    }
    if (syms.len != 0 and !(cpu.halted() and cpu.halt_reason == .halt)) try printWhere(out, cpu, syms);
    try printRegisters(out, cpu);
    if (opts.stack) try printStack(out, cpu);
    if (sprites) |s| try s.print(out);
    for (opts.dumps) |d| try printMemory(out, cpu, d);
    if (opts.screen) try printScreen(out, cpu, opts.screen_base, opts.screen_size, opts.color, opts.invert_fg);

    return switch (stop) {
        .closed => 4,
        .ran => if (!cpu.halted()) 3 else if (cpu.halt_reason == .halt) 0 else 2,
    };
}

/// Where `serve` prints, so that a signal can flush it before the exit.
var serve_out: ?*std.Io.Writer = null;

/// End the emulator with status 0 if a signal asked it to stop.
fn exitOnSignal() void {
    if (stop_signal.load(.acquire) == 0) return;
    if (serve_out) |w| w.flush() catch {};
    std.process.exit(0);
}

/// Serve the debug link (doc/DEBUG.md) on `addr`, and run each program
/// that the host starts. What a run prints goes to stderr. Runs until a
/// signal, or with --window until the window is closed.
fn serve(arena: std.mem.Allocator, io: std.Io, opts: Options, syms: []const Symbol, cpu: *Cpu, addr: std.Io.net.IpAddress, eth_host: *EthHost) !u8 {
    var err_buf: [64 * 1024]u8 = undefined;
    var err_w = std.Io.File.stderr().writerStreaming(io, &err_buf);
    const out = &err_w.interface;
    serve_out = out;
    catchSignals();

    // The console input of each run, read whole here, so that no read of
    // the program waits (doc/DEBUG.md §7.2).
    const input: ?[]const u8 = if (opts.input_given) std.Io.Dir.cwd().readFileAlloc(io, opts.input, arena, .limited(1 << 30)) catch |err| {
        std.debug.print("niceemu: cannot read {s}: {s}\n", .{ opts.input, @errorName(err) });
        return error.Load;
    } else null;

    var link: Link = undefined;
    const actual = link.open(arena, io, cpu, addr, exitOnSignal) catch |err| {
        std.debug.print("niceemu: cannot serve the link on {f}: {s}\n", .{ addr, @errorName(err) });
        return error.Load;
    };
    link.file = input;
    if (addr.getPort() == 0) std.debug.print("link: port {d}\n", .{actual});
    if (opts.trace) cpu.trace = out;
    cpu.console = &link.console_w;
    cpu.cycle_counter = opts.cycle_counter;
    cpu.fpu_enabled = opts.fpu;
    cpu.sound_enabled = opts.sound;
    cpu.keys_enabled = opts.keys;
    cpu.mem.fonts = opts.fonts;
    cpu.mem.screen_mode_word = opts.screen_mode_word;
    // The sound runs on through a hold, a pause, and a halt (doc/DEVICES.md §12.3).
    if (!opts.step_time) cpu.useHostSound(io);
    // Stopped while the processor is held, halted, or paused, and set to
    // 0 by the reset of a start (doc/DEVICES.md §3).
    var clock: Clock = .{ .io = io };
    if (!opts.step_time) cpu.clock = &clock;
    // The clock of the time of day runs on through a start (doc/DEVICES.md §10).
    if (!opts.step_time) cpu.tod.useHost(io);
    // The host's random numbers (doc/DEVICES.md §15).
    if (!opts.step_time) cpu.random_io = io;
    // With the window, the console reads do not wait, and the run is paced
    // (doc/DEVICES.md §1).
    const windowed = build_options.window and opts.window;
    var win: Window = undefined;
    if (windowed) {
        win.open(arena, opts.invert_fg, opts.screen_size, null) catch return error.Load;
        if (opts.sound) win.playSound(&cpu.sound, &cpu.pcm);
        if (opts.keys) win.openPads();
        cpu.window_frames = !opts.step_time;
        cpu.input = link.pollInput();
    } else if (input != null) {
        cpu.input = link.fileInput();
    } else {
        cpu.input = .fromReader(&link.reader);
    }
    // Whether no console read waits, and so none stops a step (DEBUG.md
    // §7): the window's keys and a file's bytes are there or are not.
    const no_wait = windowed or input != null;
    var pacer: Pacer = .{ .speed = if (windowed) opts.speed else 0, .start_ns = nowNs(io) };
    var kept: Kept = .{ .at_ns = pacer.start_ns };
    const chunk: u64 = if (windowed) chunkSteps(opts.speed) else 4096;
    var idle: Idle = .{ .on = windowed and opts.speed == 0, .step_time = opts.step_time };

    var steps: u64 = 0;
    var reported = false;
    while (true) {
        exitOnSignal();
        eth_host.poll(cpu);
        if (link.started) {
            link.started = false;
            cpu.reset();
            steps = 0;
            reported = false;
            pacer.restart(pacedSteps(cpu, 0), nowNs(io));
            if (windowed and kept.restart(&pacer, pacer.start_steps, pacer.start_ns)) win.setTitle(null);
            idle.restart();
        }
        if (link.pauseDue(steps == opts.max_steps)) link.pause();
        if (!link.running()) {
            clock.stop();
            if (link.halted() and !reported) {
                _ = try report(out, opts, syms, cpu, steps, .ran, null);
                link.notifyHalt();
                reported = true;
            }
            try out.flush();
            if (windowed) {
                try link.service(0);
                lookAtWindow(arena, &win, &link, cpu, opts, 10, steps);
                // The time while the program does not run is none of the
                // pace's, and the title says nothing of its speed then.
                pacer.restart(pacedSteps(cpu, steps), nowNs(io));
                if (kept.restart(&pacer, pacer.start_steps, pacer.start_ns)) win.setTitle(null);
            } else {
                try link.service(100);
            }
            continue;
        }
        // A chunk of steps, which a wait loop cuts short, then the link is
        // served. A step is as in `run`. The waits of the window's pace
        // between chunks, and its sleeps in a wait loop, count as running.
        clock.start();
        var n: u64 = 0; // the steps of the chunk so far
        const waited = cpu.wait_cycles;
        var wait_ms: u32 = 0;
        while (n < chunk and link.running() and !link.started and !link.pauseDue(steps == opts.max_steps)) {
            if (steps == opts.max_steps) {
                link.limit_hit = true;
                break;
            }
            if (link.breakDue()) {
                link.pause();
                break;
            }
            // With the pace of --speed, the cycles that the chunk's steps
            // waited at a full FIFO are of the chunk as its steps are
            // (`pacedSteps`).
            const left = if (pacer.speed != 0) (chunk - n) -| (cpu.wait_cycles -% waited) else chunk - n;
            if (left == 0) break;
            const waits = cpu.waits;
            // The wait steps of a skip at once. A single step of the link
            // runs the rest of a skip, and the step after it.
            {
                // With the pace of --speed, no further than the chunk's end.
                const budget = if (pacer.speed != 0) left else std.math.maxInt(u64);
                const k = skipWaits(cpu, opts, steps, budget);
                if (k != 0) {
                    steps += k;
                    n +|= k;
                    link.after_go = false;
                    continue;
                }
            }
            // With nothing for the link to do between two steps, the
            // steps up to an idle read, a wait at a full FIFO, or the
            // chunk's end, are one call, as in `run`: no read stops a
            // step, and no breakpoint, watchpoint, or single step asks for
            // a look after each. The host changes these only when the link
            // is served, between two chunks.
            if (no_wait and link.break_en == 0 and cpu.watch.en == 0 and !link.step_due) {
                const k = try cpu.run(@min(left, opts.max_steps - steps));
                steps += k;
                n += k;
                if (cpu.waits != waits and pacer.speed != 0 and !opts.step_time) pacer.caughtUp(pacedSteps(cpu, steps), nowNs(io));
                link.after_go = false;
                wait_ms = idle.wait(steps, cpu.idle_reads, cpu.time_reads);
                if (wait_ms != 0) break;
                continue;
            }
            const saved = cpu.save();
            link.taken = 0;
            try cpu.step();
            link.step_due = false;
            link.after_go = false;
            if (cpu.stopped) {
                cpu.stopped = false;
                if (link.undo) {
                    link.undo = false;
                    cpu.putBack(saved);
                    link.putBackInput();
                    // The step did not run, so it hit nothing.
                    cpu.watch.hits = 0;
                }
                break;
            }
            steps += 1;
            n += 1;
            if (cpu.waits != waits and pacer.speed != 0 and !opts.step_time) pacer.caughtUp(pacedSteps(cpu, steps), nowNs(io));
            // A step that hit a watchpoint stops the processor before
            // anything else, unless it halted, or the step limit, a halt,
            // comes now (DEBUG.md §6).
            if (link.watchDue() and steps != opts.max_steps) {
                link.pause();
                break;
            }
            wait_ms = idle.wait(steps, cpu.idle_reads, cpu.time_reads);
            if (wait_ms != 0) break;
        }
        link.console_w.flush() catch {};
        try link.service(0);
        if (windowed) {
            if (wait_ms == 0) wait_ms = pace(&win, &pacer, &kept, pacedSteps(cpu, steps), nowNs(io));
            lookAtWindow(arena, &win, &link, cpu, opts, wait_ms, steps);
        }
    }
}

/// Pump the window of `serve`, waiting up to `wait_ms` for an event, and
/// move the keys typed to the link's input. Closing the window ends the
/// emulator with status 0, as a signal does. `steps` are the run's, for
/// `windowOpen`.
fn lookAtWindow(gpa: std.mem.Allocator, win: *Window, link: *Link, cpu: *Cpu, opts: Options, wait_ms: u32, steps: u64) void {
    if (!windowOpen(win, cpu, opts, wait_ms, steps)) {
        win.close(gpa);
        if (serve_out) |w| w.flush() catch {};
        std.process.exit(0);
    }
    link.takeKeys(&win.queue);
}

fn printRegisters(out: *std.Io.Writer, cpu: *const Cpu) !void {
    for (0..16) |i| {
        try out.print("R{d:<2} {x:0>8}", .{ i, cpu.getReg(@intCast(i)) });
        try out.writeByte(if (i % 4 == 3) '\n' else ' ');
    }
}

/// The first value of R13, the lowest since, and the words between them.
fn printStack(out: *std.Io.Writer, cpu: *const Cpu) !void {
    if (cpu.sp_first) |first| {
        try out.print("Stack: first SP={x:0>8}, lowest SP={x:0>8}, {d} words below\n", .{ first, cpu.sp_low, first - cpu.sp_low });
    } else {
        try out.writeAll("Stack: R13 never changed\n");
    }
}

fn printMemory(out: *std.Io.Writer, cpu: *const Cpu, d: Dump) !void {
    var i: u32 = 0;
    while (i < d.len) : (i += 1) {
        const addr = d.addr +% i;
        if (i % 8 == 0) try out.print("{x:0>8}:", .{addr});
        try out.print(" {x:0>8}", .{cpu.peek(addr)});
        if (i % 8 == 7 or i + 1 == d.len) try out.writeByte('\n');
    }
}

/// Print the rows of `size` of the screen, one per line, without trailing
/// blanks. Characters outside printable ASCII show as blanks. With `color`,
/// each row has the colors of its words as 24-bit ANSI escapes, changing
/// only where they change, and ends with a reset. With `invert`, the
/// foreground is inverted. With the attributes of doc/DEVICES.md §1.1 on,
/// each escape starts with a reset, then SGR 4 for an underlined
/// character and 5 for a blinking one, and has the colors that the
/// attributes leave. The sprites (§13) are not printed.
fn printScreen(out: *std.Io.Writer, cpu: *const Cpu, base: u32, size: frame.Size, color: bool, invert: bool) !void {
    const mode_word = cpu.peek(screen_mode);
    const attrs = attrsShown(mode_word);
    switch (modeOf(mode_word)) {
        mode_chunky => return printChunky(out, cpu, base, size, color),
        mode_bitmap => return printBitmap(out, cpu, base, size, color),
        mode_hires => return printHires(out, cpu, base, size, color),
        else => {},
    }
    var words: [frame.rows][frame.cols]u32 = undefined;
    var rows: [frame.rows][frame.cols]u8 = undefined;
    var last_row: usize = 0;
    for (rows[0..size.rows], words[0..size.rows], 0..) |*row, *word_row, y| {
        for (row, word_row, 0..) |*ch, *w, x| {
            w.* = cpu.peek(base + @as(u32, @intCast(y * frame.cols + x)));
            const c: u8 = @truncate(w.*);
            ch.* = if (c > ' ' and c < 0x7F) c else ' ';
            if (ch.* != ' ') last_row = y + 1;
        }
    }
    try out.writeAll("Screen:\n");
    for (rows[0..last_row], words[0..last_row]) |*row, *word_row| {
        try out.writeByte('|');
        const text = std.mem.trimEnd(u8, row, " ");
        if (!color) {
            try out.writeAll(text);
        } else {
            const Look = struct { bg: frame.Rgb, fg: frame.Rgb, underline: bool, blink: bool };
            var prev: ?Look = null;
            for (text, word_row[0..text.len]) |ch, w| {
                const c = if (attrs) frame.attrColors(w) else w;
                const now: Look = .{
                    .bg = frame.background(c),
                    .fg = frame.foreground(c, invert),
                    .underline = attrs and w & frame.attr_underline != 0,
                    .blink = attrs and w & frame.attr_blink != 0,
                };
                if (prev == null or !std.meta.eql(prev.?, now)) {
                    try out.writeAll("\x1b[");
                    if (attrs) try out.writeAll("0;");
                    if (now.underline) try out.writeAll("4;");
                    if (now.blink) try out.writeAll("5;");
                    try out.print("48;2;{d};{d};{d};38;2;{d};{d};{d}m", .{
                        now.bg[0], now.bg[1], now.bg[2], now.fg[0], now.fg[1], now.fg[2],
                    });
                    prev = now;
                }
                try out.writeByte(ch);
            }
            try out.writeAll("\x1b[0m");
        }
        try out.writeByte('\n');
    }
}

/// Print the screen of the chunky mode (doc/DEVICES.md §1.10) as
/// `printPixels` does: each pixel's color is the background of its word.
fn printChunky(out: *std.Io.Writer, cpu: *const Cpu, base: u32, size: frame.Size, color: bool) !void {
    const cols = frame.pixel_cols;
    var px: [frame.pixels]u32 = undefined;
    cpu.mem.peekWords(base, px[0 .. size.pixel_rows * cols]);
    var colors: [frame.pixels]frame.Rgb = undefined;
    for (colors[0 .. size.pixel_rows * cols], px[0 .. size.pixel_rows * cols]) |*c, w| c.* = frame.background(w);
    try printPixels(out, cols, size.pixel_rows, colors[0 .. size.pixel_rows * cols], color);
}

/// Print the screen of the bitmap mode (doc/DEVICES.md §1.12) as
/// `printPixels` does: each pixel's color is its palette entry.
fn printBitmap(out: *std.Io.Writer, cpu: *const Cpu, base: u32, size: frame.Size, color: bool) !void {
    const cols = frame.bitmap_cols;
    const n = size.bitmap_rows * cols;
    var px: [frame.pixels]u32 = undefined;
    cpu.mem.peekWords(base, px[0 .. size.bitmap_rows * frame.bitmap_row_words]);
    var pal: [palette_words]u32 = undefined;
    cpu.mem.peekWords(palette, &pal);
    var colors: [frame.bitmap_cols * frame.bitmap_rows]frame.Rgb = undefined;
    for (0..size.bitmap_rows) |y| {
        const row = px[y * frame.bitmap_row_words ..][0..frame.bitmap_row_words];
        for (0..cols) |x| colors[y * cols + x] = frame.bitmapColor(row, x, &pal);
    }
    try printPixels(out, cols, size.bitmap_rows, colors[0..n], color);
}

/// Print the screen of the high-resolution mode (doc/DEVICES.md §1.13) as
/// `printPixels` does: each pixel's color is its entry of the row's
/// palette.
fn printHires(out: *std.Io.Writer, cpu: *const Cpu, base: u32, size: frame.Size, color: bool) !void {
    const cols = frame.hires_cols;
    const n = size.hires_rows * cols;
    var px: [frame.hires_words]u32 = undefined;
    cpu.mem.peekWords(base, px[0 .. size.hires_rows * frame.hires_row_words]);
    var pal: [palette_words]u32 = undefined;
    cpu.mem.peekWords(palette, &pal);
    const row_pals = frame.rowPalettes(cpu, size);
    var colors: [frame.hires_cols * frame.hires_rows]frame.Rgb = undefined;
    for (0..size.hires_rows) |y| {
        const row = px[y * frame.hires_row_words ..][0..frame.hires_row_words];
        for (0..cols) |x| colors[y * cols + x] = frame.hiresColor(row, x, &pal, row_pals[y]);
    }
    try printPixels(out, cols, size.hires_rows, colors[0..n], color);
}

/// Print a screen of pixels of `cols` by `rows`, their `colors` row by
/// row: its size, and with `color` its pixels, two rows to a line, as
/// upper half blocks with the top pixel's color in the foreground and the
/// bottom one's in the background, as 24-bit ANSI escapes, changing only
/// where they change. Each line ends with a reset. The black pixels at the
/// end of a line, and the lines after the last that has a pixel not black,
/// are left out, as the blanks of the text are.
fn printPixels(out: *std.Io.Writer, cols: usize, rows: usize, colors: []const frame.Rgb, color: bool) !void {
    try out.print("Screen: {d}x{d} pixels\n", .{ cols, rows });
    if (!color) return;
    const black: frame.Rgb = .{ 0, 0, 0 };
    var lens: [frame.hires_rows / 2]usize = @splat(0);
    var last: usize = 0;
    for (lens[0 .. rows / 2], 0..) |*n, l| {
        for (0..cols) |x| {
            if (!std.meta.eql(colors[2 * l * cols + x], black) or !std.meta.eql(colors[(2 * l + 1) * cols + x], black)) n.* = x + 1;
        }
        if (n.* != 0) last = l + 1;
    }
    for (lens[0..last], 0..) |n, l| {
        try out.writeByte('|');
        var prev: ?[2]frame.Rgb = null;
        for (0..n) |x| {
            const now = [2]frame.Rgb{ colors[2 * l * cols + x], colors[(2 * l + 1) * cols + x] };
            if (prev == null or !std.meta.eql(prev.?, now)) {
                try out.print("\x1b[38;2;{d};{d};{d};48;2;{d};{d};{d}m", .{
                    now[0][0], now[0][1], now[0][2], now[1][0], now[1][1], now[1][2],
                });
                prev = now;
            }
            try out.writeAll("\u{2580}");
        }
        try out.writeAll("\x1b[0m\n");
    }
}

test "findSymbol takes the nearest label at or before, the first at a tie" {
    const syms = [_]Symbol{
        .{ .addr = 2, .name = "a" },
        .{ .addr = 8, .name = "b" },
        .{ .addr = 8, .name = "c" },
        .{ .addr = 0x20, .name = "d" },
    };
    try std.testing.expect(findSymbol(&syms, 1) == null);
    try std.testing.expectEqualStrings("a", findSymbol(&syms, 2).?.name);
    try std.testing.expectEqualStrings("a", findSymbol(&syms, 7).?.name);
    try std.testing.expectEqualStrings("b", findSymbol(&syms, 8).?.name);
    try std.testing.expectEqualStrings("b", findSymbol(&syms, 0x1F).?.name);
    try std.testing.expectEqualStrings("d", findSymbol(&syms, 0xFFFFFFFF).?.name);
    try std.testing.expect(findSymbol(&.{}, 5) == null);
}

test "the pacer waits until the steps are due at their speed" {
    const ms = std.time.ns_per_ms;
    var p: Pacer = .{ .speed = 1_000_000, .start_ns = 0 };
    // 1000 steps at one a microsecond are due at 1 ms.
    try std.testing.expectEqual(1, p.wait(1000, 0));
    try std.testing.expectEqual(0, p.wait(1000, ms / 2 * 3));
    try std.testing.expectEqual(3, p.wait(5000, 2 * ms));
    // Less than 1 ms ahead waits 0.
    try std.testing.expectEqual(0, p.wait(5000, 4 * ms + 1));
    // 100 ms behind is within the slack; more starts the pace again, and
    // counts as a time that the run fell behind.
    try std.testing.expectEqual(0, p.wait(5000, 105 * ms));
    try std.testing.expectEqual(0, p.start_steps);
    try std.testing.expectEqual(0, p.behind);
    try std.testing.expectEqual(0, p.wait(5000, 106 * ms));
    try std.testing.expectEqual(5000, p.start_steps);
    try std.testing.expectEqual(1, p.behind);
    try std.testing.expectEqual(2, p.wait(7000, 106 * ms));
    try std.testing.expectEqual(1, p.behind);
    // Without a speed, it never waits.
    var q: Pacer = .{ .speed = 0, .start_ns = 0 };
    try std.testing.expectEqual(0, q.wait(1_000_000, 0));
}

test "the percent of its speed that a run keeps is rounded down, and 100 at most" {
    const expectEqual = std.testing.expectEqual;
    const s = std.time.ns_per_s;
    try expectEqual(50, percentKept(500, 1000, s));
    try expectEqual(99, percentKept(999, 1000, s));
    try expectEqual(98, percentKept(989, 1000, s));
    try expectEqual(0, percentKept(9, 1000, s));
    try expectEqual(0, percentKept(0, 1000, s));
    try expectEqual(100, percentKept(1000, 1000, s));
    try expectEqual(100, percentKept(5000, 1000, s));
    // 53 hundredths of the steps of 5 minutes at a board's speed, which
    // are 100 * 171428571.
    try expectEqual(53, percentKept(53 * 171_428_571, 57_142_857, 300 * s));
    try expectEqual(52, percentKept(53 * 171_428_571 - 1, 57_142_857, 300 * s));
    // With no time, or no speed, no step was due.
    try expectEqual(100, percentKept(0, 1000, 0));
    try expectEqual(100, percentKept(7, 0, s));
    // The largest values overflow nothing.
    const most = std.math.maxInt(u64);
    try expectEqual(100, percentKept(most, most, s));
    try expectEqual(0, percentKept(1, most, most));
}

test "the title has what a run kept of its speed in a second in which it fell behind" {
    const expect = std.testing.expect;
    const expectEqual = std.testing.expectEqual;
    const s = std.time.ns_per_s;
    // 1000000 steps a second, so a step is due each microsecond.
    var p: Pacer = .{ .speed = 1_000_000, .start_ns = 0 };
    var k: Kept = .{ .at_ns = 0 };
    // A second on the pace: no look counts before its end, and there is
    // nothing to say at it.
    _ = p.wait(500_000, s / 2);
    try expect(!k.look(&p, 500_000, s / 2));
    _ = p.wait(1_000_000, s);
    try expect(!k.look(&p, 1_000_000, s));
    try expectEqual(null, k.shown);
    // A second of 530000 steps. At its half the run is 235 ms behind,
    // more than the slack, so the pace starts again; the title has 53.
    _ = p.wait(1_265_000, s + s / 2);
    try expectEqual(1, p.behind);
    try expect(!k.look(&p, 1_265_000, s + s / 2));
    _ = p.wait(1_530_000, 2 * s);
    try expect(k.look(&p, 1_530_000, 2 * s));
    try expectEqual(53, k.shown);
    // The same again changes nothing.
    _ = p.wait(2_060_000, 3 * s);
    try expectEqual(3, p.behind);
    try expect(!k.look(&p, 2_060_000, 3 * s));
    try expectEqual(53, k.shown);
    // A second of 950000 steps is 50 ms behind, within the slack, so
    // the pace does not start again. The title stays, with its 95: the
    // host is still too slow.
    _ = p.wait(3_010_000, 4 * s);
    try expectEqual(3, p.behind);
    try expect(k.look(&p, 3_010_000, 4 * s));
    try expectEqual(95, k.shown);
    // One of 940000 more is 110 ms behind in all: the pace starts again,
    // and the title has the 94 of that second.
    _ = p.wait(3_950_000, 5 * s);
    try expectEqual(4, p.behind);
    try expect(k.look(&p, 3_950_000, 5 * s));
    try expectEqual(94, k.shown);
    // A second with all of its steps: the title says nothing again.
    _ = p.wait(4_950_000, 6 * s);
    try expect(k.look(&p, 4_950_000, 6 * s));
    try expectEqual(null, k.shown);
    // With nothing in the title, a second of 950000 steps, 50 ms behind,
    // leaves it so: the run can catch up.
    _ = p.wait(5_900_000, 7 * s);
    try expectEqual(4, p.behind);
    try expect(!k.look(&p, 5_900_000, 7 * s));
    try expectEqual(null, k.shown);
    // One of 940000 more starts the pace again, as above: 94. Then a
    // second of 980000 steps keeps the title, with 98, and one of 990000
    // ends it: the run kept 99 % of its speed.
    _ = p.wait(6_840_000, 8 * s);
    try expectEqual(5, p.behind);
    try expect(k.look(&p, 6_840_000, 8 * s));
    try expectEqual(94, k.shown);
    _ = p.wait(7_820_000, 9 * s);
    try expect(k.look(&p, 7_820_000, 9 * s));
    try expectEqual(98, k.shown);
    _ = p.wait(8_810_000, 10 * s);
    try expectEqual(5, p.behind);
    try expect(k.look(&p, 8_810_000, 10 * s));
    try expectEqual(null, k.shown);
    // A second of 500000 steps: 50.
    _ = p.wait(9_310_000, 11 * s);
    try expectEqual(6, p.behind);
    try expect(k.look(&p, 9_310_000, 11 * s));
    try expectEqual(50, k.shown);
    // A time without steps, as while the link pauses the program, starts
    // a second with nothing in the title, and changes it once.
    try expect(k.restart(&p, 9_310_000, 13 * s));
    try expectEqual(null, k.shown);
    try expect(!k.restart(&p, 9_310_000, 14 * s));
    p.restart(9_310_000, 14 * s);
    // No look counts before the end of the second that started there.
    p.behind += 1;
    try expect(!k.look(&p, 9_360_000, 15 * s - 1));
    // A second with a fresh start of the pace and all of its steps: 99.
    try expect(k.look(&p, 10_310_000, 15 * s));
    try expectEqual(99, k.shown);
    // Without a speed, there is none to keep.
    var q: Pacer = .{ .speed = 0, .start_ns = 0, .behind = 1 };
    var kq: Kept = .{ .at_ns = 0 };
    try expect(!kq.look(&q, 5, 10 * s));
    try expectEqual(null, kq.shown);
}

test "a run says what it kept of its speed if it fell behind and lost a hundredth or more" {
    const expectEqual = std.testing.expectEqual;
    const s = std.time.ns_per_s;
    var p: Pacer = .{ .speed = 1000, .start_ns = 0 };
    // Never further behind than the slack, as a short run can be: nothing.
    try expectEqual(null, keptOfRun(&p, 50, 0, s / 10));
    p.behind = 1;
    try expectEqual(50, keptOfRun(&p, 50, 0, s / 10));
    try expectEqual(53, keptOfRun(&p, 530, 0, s));
    try expectEqual(0, keptOfRun(&p, 0, 0, s));
    try expectEqual(98, keptOfRun(&p, 989, 0, s));
    try expectEqual(null, keptOfRun(&p, 990, 0, s));
    try expectEqual(null, keptOfRun(&p, 1000, 0, s));
    // The time counts from the run's start.
    try expectEqual(53, keptOfRun(&p, 530, 7 * s, 8 * s));
    // The time that the pacer left out is none of the run's: 530 steps
    // in 2 s, half of it left out, and 990 in 3 s with 2 s left out.
    p.waited_ns = s;
    try expectEqual(53, keptOfRun(&p, 530, 0, 2 * s));
    p.waited_ns = 2 * s;
    try expectEqual(null, keptOfRun(&p, 990, 0, 3 * s));
}

test "a wait in the host's time at a full FIFO catches the pace up, and leaves a run ahead of it alone" {
    const expect = std.testing.expect;
    const expectEqual = std.testing.expectEqual;
    const ms = std.time.ns_per_ms;
    const s = std.time.ns_per_s;
    // 1000000 steps a second. 2000 steps are due at 2 ms. A step of them
    // that waited until 90 ms leaves the run 88 ms behind: the pace goes
    // on from there, with the 88 ms left out, and not as one that the
    // host was too slow for.
    var p: Pacer = .{ .speed = 1_000_000, .start_ns = 0 };
    p.caughtUp(2000, 90 * ms);
    try expectEqual(88 * ms, p.start_ns);
    try expectEqual(0, p.start_steps);
    try expectEqual(88 * ms, p.waited_ns);
    try expectEqual(0, p.behind);
    try expectEqual(0, p.wait(2000, 90 * ms));
    try expectEqual(1, p.wait(3000, 90 * ms));
    // So a run of such waits, 300 ms in all, is never behind, where the
    // same steps without the waits are.
    var q: Pacer = .{ .speed = 1_000_000, .start_ns = 0 };
    for (1..4) |i| {
        p.caughtUp(2000 + 1000 * i, (90 + 100 * i) * ms);
        try expectEqual(0, p.wait(2000 + 1000 * i, (90 + 100 * i) * ms));
        _ = q.wait(2000 + 1000 * i, (90 + 100 * i) * ms);
    }
    try expectEqual(0, p.behind);
    try expectEqual(385 * ms, p.waited_ns);
    try expectEqual(2, q.behind);
    try expectEqual(0, q.waited_ns);
    // A run ahead of the pace at the end of a wait still waits for the
    // pace: 9000 steps at 391 ms, with 385 ms left out, are due 3 ms on.
    p.caughtUp(9000, 391 * ms);
    try expectEqual(385 * ms, p.waited_ns);
    try expectEqual(3, p.wait(9000, 391 * ms));
    // Without a speed, there is no pace.
    var r: Pacer = .{ .speed = 0, .start_ns = 0 };
    r.caughtUp(5, s);
    try expectEqual(0, r.start_ns);
    try expectEqual(0, r.waited_ns);
    // The title's share is of the time not left out. A second of 100000
    // steps: at 250 ms, with 10000 made, the run is 240 ms behind, and
    // the pace starts again; then its steps wait, 650 ms in all. The
    // 350 ms left had 350000 steps due, and the title has 28.
    var t: Pacer = .{ .speed = 1_000_000, .start_ns = 0 };
    var k: Kept = .{ .at_ns = 0 };
    _ = t.wait(10_000, 250 * ms);
    try expectEqual(1, t.behind);
    t.caughtUp(100_000, 990 * ms);
    try expectEqual(650 * ms, t.waited_ns);
    try expectEqual(0, t.wait(100_000, s));
    try expect(k.look(&t, 100_000, s));
    try expectEqual(28, k.shown);
    try expectEqual(650 * ms, k.at_waited);
    // The next second counts from there: 50000 steps, due in 50 ms, so
    // at the end of a wait 1000 ms on the run is 950 ms behind, which
    // are left out. There is no new start, and the run kept its speed
    // in the 50 ms that are left, so the title says nothing.
    t.caughtUp(150_000, 2 * s - 10 * ms);
    try expectEqual((650 + 950) * ms, t.waited_ns);
    try expectEqual(0, t.wait(150_000, 2 * s));
    try expectEqual(1, t.behind);
    try expect(k.look(&t, 150_000, 2 * s));
    try expectEqual(null, k.shown);
    // A restart of the title's second keeps the pacer's count.
    _ = k.restart(&t, 150_000, 3 * s);
    try expectEqual((650 + 950) * ms, k.at_waited);
    // More time left out than passed, as of a pace that started before,
    // is no time.
    try expectEqual(0, pacedNs(s, 2 * s, 3 * s));
    try expectEqual(s / 4, pacedNs(s, 2 * s, 3 * s / 4));
}

test "the pace counts the cycles that writes to a full FIFO waited as steps" {
    var cpu = Cpu.init(std.testing.allocator);
    defer cpu.deinit();
    try std.testing.expectEqual(1000, pacedSteps(&cpu, 1000));
    // 1000 steps that waited 4000 cycles are due as 5000 steps are.
    cpu.wait_cycles = 4000;
    try std.testing.expectEqual(5000, pacedSteps(&cpu, 1000));
    var p: Pacer = .{ .speed = 1_000_000, .start_ns = 0 };
    try std.testing.expectEqual(4, p.wait(pacedSteps(&cpu, 1000), std.time.ns_per_ms));
}

test "a chunk is a millisecond of steps, or 65536 without a pace" {
    try std.testing.expectEqual(1000, chunkSteps(1_000_000));
    try std.testing.expectEqual(1, chunkSteps(500));
    try std.testing.expectEqual(65536, chunkSteps(0));
}

test "idle reads close together are a wait loop" {
    const expectEqual = std.testing.expectEqual;
    var idle: Idle = .{ .on = true };
    // Steps without an idle read are no wait, nor is the first idle read.
    try expectEqual(0, idle.wait(1, 0, 0));
    try expectEqual(0, idle.wait(2, 1, 0));
    // One 4 steps later is, as in a loop that polls the console, which
    // waits for a key alone.
    try expectEqual(10, idle.wait(6, 2, 0));
    try expectEqual(0, idle.wait(7, 2, 0));
    // A program that polls the console every 100000 steps never waits,
    // and the span of 1000 counts from the last read, inclusive.
    try expectEqual(0, idle.wait(100_006, 3, 0));
    try expectEqual(0, idle.wait(201_007, 4, 0));
    try expectEqual(10, idle.wait(202_007, 5, 0));
    try expectEqual(0, idle.wait(400_000, 6, 0));
    // A step with several idle reads counts once.
    try expectEqual(10, idle.wait(400_002, 8, 0));
    // A read of TIME_LO 3 steps after a console read is no wait, as a
    // counter pairs only with a counter, but a loop that waits for a key
    // and reads TIME_LO waits 1 ms at its console reads, until the last
    // read of TIME_LO is over 1000 steps back.
    try expectEqual(0, idle.wait(400_005, 9, 1));
    try expectEqual(1, idle.wait(400_009, 10, 1));
    try expectEqual(1, idle.wait(401_005, 11, 1));
    try expectEqual(10, idle.wait(401_006, 12, 1));
    // Two reads of the counters are a wait loop within 64 steps of each
    // other, inclusive, and wait 1 ms.
    try expectEqual(0, idle.wait(500_000, 13, 2));
    try expectEqual(1, idle.wait(500_003, 14, 3));
    try expectEqual(1, idle.wait(500_067, 15, 4));
    // A program that reads a counter every 65 steps or more, as between
    // pieces of work, does not wait, though it reads within 1000.
    try expectEqual(0, idle.wait(500_132, 16, 5));
    try expectEqual(0, idle.wait(500_332, 17, 6));
    try expectEqual(0, idle.wait(500_532, 18, 7));
    // Nor does one that reads a counter between two console reads over
    // 1000 steps apart.
    try expectEqual(0, idle.wait(600_000, 19, 7));
    try expectEqual(0, idle.wait(600_500, 20, 8));
    try expectEqual(0, idle.wait(601_001, 21, 8));
    // After a restart, the first idle read is no wait again, and the
    // reads before it are forgotten, of TIME_LO too.
    idle.restart();
    try expectEqual(0, idle.wait(3, 22, 8));
    try expectEqual(10, idle.wait(4, 23, 8));
    // With --step-time, a loop that reads a counter does not sleep, but
    // one that waits for a key alone does.
    var stepped: Idle = .{ .on = true, .step_time = true };
    try expectEqual(0, stepped.wait(1, 1, 1));
    try expectEqual(0, stepped.wait(2, 2, 2));
    try expectEqual(0, stepped.wait(3, 3, 2));
    try expectEqual(0, stepped.wait(2000, 4, 2));
    try expectEqual(10, stepped.wait(2001, 5, 2));
    // With a pace, the rule is off.
    var paced: Idle = .{ .on = false };
    try expectEqual(0, paced.wait(1, 1, 1));
    try expectEqual(0, paced.wait(2, 2, 2));
}

test {
    _ = @import("cpu.zig");
    _ = @import("fpu.zig");
    _ = @import("opm.zig");
    _ = @import("pcm.zig");
    _ = @import("eth.zig");
    _ = @import("link.zig");
    _ = @import("frame.zig");
    _ = @import("keys.zig");
    _ = @import("png.zig");
    // Its tests need no display: the key mapping opens no window, and
    // the window's size opens one on SDL's dummy video driver.
    if (@import("build_options").window) {
        _ = @import("window.zig");
    }
}
