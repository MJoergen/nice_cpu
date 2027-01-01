// nice.zig: the console, the performance counters, and the screen. It
// prints a line with std.fmt, echoes the console input in upper case until
// it ends, checks that pollc then finds the end, checks the counters as
// libc/test/nice.c does, and reads back what it wrote to the screen, and
// the palette and a frame of the bitmap mode and of the high-resolution
// mode, the sprites' words, the
// keys held down, and the word of random numbers.
// main returns the number of bytes it read, 4 with test/nicezig.input.
const nice = @import("nice");

export fn main() i32 {
    nice.print("{s} {d} 0x{x}\n", .{ "Zig", 42, 0xBEEF });
    const cycles = nice.cycles();
    const instrs = nice.instructions();
    var n: i32 = 0;
    while (nice.getc()) |c| : (n += 1) {
        nice.putc(if (c >= 'a' and c <= 'z') c - 32 else c);
    }
    const instrs2 = nice.instructions();
    const cycles2 = nice.cycles();
    nice.print("{} {} {}\n", .{ nice.pollc() == .end, instrs2 > instrs, cycles2 - cycles > instrs2 - instrs });

    nice.screenClear();
    nice.screenPut(2, 1, 0xC80FF021);
    nice.screenPut(nice.screen_cols - 1, nice.screen_rows - 1, 'Z');
    const screen: u32 = 0xFFFF0000;
    nice.print("{x} {x} {x} {x}\n", .{ nice.peek(screen), nice.peek(screen + 82), nice.peek(screen + 2239), nice.peek(screen + 2559) });

    nice.paletteDefault();
    // A frame of the bitmap mode, 4 pixels to a word, from the heap.
    const frame = nice.heap.create([nice.bitmap_words]u32) catch return -1;
    frame.* = @splat(0);
    frame[0] = 0x04000001;
    frame[nice.bitmap_words - 1] = 0xDD000000;
    nice.bitmapCopy(frame);
    nice.print("{x} {x} {x} {x}\n", .{ nice.peek(nice.palette + 0x6D), nice.peek(nice.palette + 255), nice.peek(screen), nice.peek(screen + nice.bitmap_words - 1) });
    nice.heap.destroy(frame);

    // And the 16 colors and a frame of the high-resolution mode, 8 pixels
    // to a word. Color 0x6D stays.
    nice.paletteHires();
    const hires = nice.heap.create([nice.hires_words]u32) catch return -1;
    hires[0] = 0x40000001;
    hires[nice.hires_words - 1] = 0xD0000000;
    nice.hiresCopy(hires);
    nice.print("{x} {x} {x} {x} {x}\n", .{ nice.peek(nice.palette + 1), nice.peek(nice.palette + 15), nice.peek(nice.palette + 0x6D), nice.peek(screen), nice.peek(screen + nice.hires_words - 1) });
    nice.heap.destroy(hires);

    // The palettes of its rows.
    const rows = nice.heap.create([nice.hires_rows]u32) catch return -1;
    rows.* = @splat(7);
    rows[0] = 15;
    rows[nice.hires_rows - 1] = 10;
    nice.rowPalettesCopy(rows);
    nice.print("{x} {x} {x}\n", .{ nice.peek(nice.row_palettes), nice.peek(nice.row_palettes + 1), nice.peek(nice.row_palettes + nice.hires_rows - 1) });
    nice.heap.destroy(rows);

    // The sprites, as runtime/test/sprites.nasm sets them, but with the
    // bits mirror x, behind, and 8 bits a pixel alone, 100 columns by 77
    // rows, and for a mode word that has no mode, which the cores of hdl/ keep.
    const on = nice.spritesOn(nice.mode_text);
    var bitmap: [nice.sprite_bitmap_words]u32 = @splat(0);
    bitmap[0] = 0x12345678;
    bitmap[nice.sprite_bitmap_words - 1] = 0x9ABCDEF0;
    nice.spriteBitmap(5, &bitmap);
    var colors: [16]u32 = undefined;
    for (&colors, 0..) |*c, i| c.* = @as(u32, @intCast(i)) * 0x110000;
    nice.spritePalette(127, &colors);
    nice.spriteMove(127, -8, 511);
    nice.spriteShow(127, 5 | nice.sprite_mirror_x | nice.sprite_behind | nice.sprite_8bit | 100 * nice.sprite_width | 77 * nice.sprite_height);
    nice.spriteShow(0, 1);
    nice.spriteHide(0);
    nice.print("{} {x} {x} {x} {x} {x} {x} {x}\n", .{
        on,                                       nice.peek(nice.screen_mode),
        nice.peek(nice.sprites + 254),            nice.peek(nice.sprites + 255),
        nice.peek(nice.sprites + 1),              nice.peek(nice.sprite_palettes + 16 * 127 + 15),
        nice.peek(nice.sprite_bitmaps + 128 * 5), nice.peek(nice.sprite_bitmaps + 128 * 5 + 127),
    });

    // The keys held down (DEVICES.md §14): Left's bit is written, which
    // the emulator ignores, where the signature is there and no key is
    // held: true false false. On the cores of hdl/, and with --no-keys,
    // the words are memory, the signature keeps the 0, and Left reads
    // held: false true false.
    const present = nice.keysPresent();
    nice.poke(nice.keys + nice.key_left / 32, @as(u32, 1) << nice.key_left % 32);
    nice.print("{} {} {}\n", .{ present, nice.keyDown(nice.key_left), nice.keyDown(nice.key_right) });

    // The joysticks, in the same way: fire of joystick 2 is written. true 0
    // 0 0 0 in the emulator, and false 0 10 0 0 where the words are memory.
    const joys = nice.joysPresent();
    nice.poke(nice.joys, 0);
    nice.poke(nice.joys + 1, nice.joy_fire);
    nice.print("{} {x} {x} {x} {x}\n", .{ joys, nice.joy(1), nice.joy(2), nice.joy(0), nice.joy(3) });

    // The word of random numbers (DEVICES.md §15): two reads differ, and
    // are not 0. On the cores of hdl/ the word is memory: false.
    const r1 = nice.random();
    const r2 = nice.random();
    nice.print("{}\n", .{r1 != 0 and r2 != 0 and r1 != r2});
    return n;
}
