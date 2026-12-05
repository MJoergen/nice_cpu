//! A PNG writer for the frames of `--snap` and `--frames`: 8-bit RGB, not
//! interlaced, every line with filter 0, and the pixels in one IDAT chunk,
//! deflated at the fastest level of Zig's compressor. So a test reads it
//! back with a zlib decompressor alone.

const std = @import("std");
const flate = std.compress.flate;

const signature = "\x89PNG\r\n\x1a\n";

/// Write the first `height` lines of `pixels`, `width` to a line, in SDL's
/// ARGB8888 as frame.zig draws them, to `out` as a PNG. The alpha is
/// dropped.
pub fn write(gpa: std.mem.Allocator, out: *std.Io.Writer, pixels: []const u32, width: usize, height: usize) !void {
    std.debug.assert(pixels.len >= width * height);
    var data: std.Io.Writer.Allocating = try .initCapacity(gpa, 1 << 16);
    defer data.deinit();
    const buf = try gpa.alloc(u8, flate.max_window_len);
    defer gpa.free(buf);
    const z = try gpa.create(flate.Compress);
    defer gpa.destroy(z);
    z.* = try .init(&data.writer, buf, .zlib, .fastest);
    const line = try gpa.alloc(u8, 1 + 3 * width);
    defer gpa.free(line);
    line[0] = 0; // filter 0, none
    for (0..height) |y| {
        for (pixels[y * width ..][0..width], 0..) |p, x| {
            line[1 + 3 * x ..][0..3].* = .{ @truncate(p >> 16), @truncate(p >> 8), @truncate(p) };
        }
        try z.writer.writeAll(line);
    }
    try z.finish();

    try out.writeAll(signature);
    var ihdr: [13]u8 = undefined;
    std.mem.writeInt(u32, ihdr[0..4], @intCast(width), .big);
    std.mem.writeInt(u32, ihdr[4..8], @intCast(height), .big);
    // 8 bits a sample, color type 2 (RGB), deflate, filter method 0, not
    // interlaced.
    ihdr[8..13].* = .{ 8, 2, 0, 0, 0 };
    try chunk(out, "IHDR", &ihdr);
    try chunk(out, "IDAT", data.written());
    try chunk(out, "IEND", "");
}

/// One chunk: its length, its type, its data, and the CRC of the type and
/// the data.
fn chunk(out: *std.Io.Writer, kind: *const [4]u8, data: []const u8) !void {
    try out.writeInt(u32, @intCast(data.len), .big);
    try out.writeAll(kind);
    try out.writeAll(data);
    var crc: std.hash.Crc32 = .init();
    crc.update(kind);
    crc.update(data);
    try out.writeInt(u32, crc.final(), .big);
}

const testing = std.testing;

test "a PNG reads back as its pixels" {
    // 3×2 pixels, and a line more that is not written.
    const px = [_]u32{
        0xFFFF_0000, 0xFF00_FF00, 0xFF00_00FF,
        0x0012_3456, 0xFFFF_FFFF, 0xFF00_0000,
        0xFFAB_CDEF, 0xFFAB_CDEF, 0xFFAB_CDEF,
    };
    var file: std.Io.Writer.Allocating = .init(testing.allocator);
    defer file.deinit();
    try write(testing.allocator, &file.writer, &px, 3, 2);
    const b = file.written();
    try testing.expectEqualSlices(u8, signature, b[0..8]);
    // The chunks in order, each with its CRC.
    var at: usize = 8;
    var idat: []const u8 = "";
    for ([_]*const [4]u8{ "IHDR", "IDAT", "IEND" }) |kind| {
        const len = std.mem.readInt(u32, b[at..][0..4], .big);
        try testing.expectEqualSlices(u8, kind, b[at + 4 ..][0..4]);
        const data = b[at + 8 ..][0..len];
        try testing.expectEqual(std.hash.Crc32.hash(b[at + 4 .. at + 8 + len]), std.mem.readInt(u32, b[at + 8 + len ..][0..4], .big));
        if (std.mem.eql(u8, kind, "IHDR")) {
            try testing.expectEqualSlices(u8, &.{ 0, 0, 0, 3, 0, 0, 0, 2, 8, 2, 0, 0, 0 }, data);
        }
        if (std.mem.eql(u8, kind, "IDAT")) idat = data;
        at += 12 + len;
    }
    try testing.expectEqual(b.len, at);
    // The lines, each with filter 0, as R, G, and B.
    var in: std.Io.Reader = .fixed(idat);
    var dbuf: [flate.max_window_len]u8 = undefined;
    var d: flate.Decompress = .init(&in, .zlib, &dbuf);
    var raw: [32]u8 = undefined;
    const n = try d.reader.readSliceShort(&raw);
    try testing.expectEqualSlices(u8, &.{
        0, 0xFF, 0,    0,    0,    0xFF, 0,    0,    0,    0xFF,
        0, 0x12, 0x34, 0x56, 0xFF, 0xFF, 0xFF, 0x00, 0x00, 0x00,
    }, raw[0..n]);
}
