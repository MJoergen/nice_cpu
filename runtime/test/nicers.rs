// nice.rs: the console, the performance counters, and the screen. It
// prints a line with core::fmt, echoes the console input in upper case
// until it ends, checks that pollc then finds the end, checks the counters
// as libc/test/nice.c does, and reads back what it wrote to the screen,
// the palette and a frame of the bitmap mode and of the high-resolution
// mode, the sprites' words, the
// keys held down, and the word of random numbers.
// main returns the number of bytes it read, 4 with test/nicers.input.
#![no_std]

extern crate alloc;

use core::convert::TryInto;

#[path = "../nice.rs"]
mod nice;

#[global_allocator]
static HEAP: nice::Heap = nice::Heap;

#[no_mangle]
pub extern "C" fn main() -> i32 {
    println!("{} {} {:#x}", "Rust", 42, 0xBEEF);
    let cycles = nice::cycles();
    let instrs = nice::instructions();
    let mut n = 0;
    while let Some(c) = nice::getc() {
        nice::putc(c.to_ascii_uppercase());
        n += 1;
    }
    let instrs2 = nice::instructions();
    let cycles2 = nice::cycles();
    println!(
        "{} {} {}",
        nice::pollc() == nice::Poll::End,
        instrs2 > instrs,
        cycles2 - cycles > instrs2 - instrs
    );

    nice::screen_clear();
    nice::screen_put(2, 1, 0xC80FF021);
    nice::screen_put(nice::SCREEN_COLS - 1, nice::SCREEN_ROWS - 1, 'Z' as u32);
    const SCREEN: u32 = 0xFFFF0000;
    println!(
        "{:x} {:x} {:x} {:x}",
        nice::peek(SCREEN),
        nice::peek(SCREEN + 82),
        nice::peek(SCREEN + 2239),
        nice::peek(SCREEN + 2559)
    );

    nice::palette_default();
    // A frame of the bitmap mode, 4 pixels to a word, from the heap.
    let mut words = alloc::vec![0u32; nice::BITMAP_WORDS as usize];
    let frame: &mut [u32; nice::BITMAP_WORDS as usize] = words.as_mut_slice().try_into().unwrap();
    frame[0] = 0x0400_0001;
    frame[nice::BITMAP_WORDS as usize - 1] = 0xDD00_0000;
    nice::bitmap_copy(frame);
    println!(
        "{:x} {:x} {:x} {:x}",
        nice::peek(nice::PALETTE + 0x6D),
        nice::peek(nice::PALETTE + 255),
        nice::peek(SCREEN),
        nice::peek(SCREEN + nice::BITMAP_WORDS - 1)
    );
    drop(words);

    // And the 16 colors and a frame of the high-resolution mode, 8 pixels
    // to a word. Color 0x6D stays.
    nice::palette_hires();
    let mut words = alloc::vec![0u32; nice::HIRES_WORDS as usize];
    let frame: &mut [u32; nice::HIRES_WORDS as usize] = words.as_mut_slice().try_into().unwrap();
    frame[0] = 0x4000_0001;
    frame[nice::HIRES_WORDS as usize - 1] = 0xD000_0000;
    nice::hires_copy(frame);
    println!(
        "{:x} {:x} {:x} {:x} {:x}",
        nice::peek(nice::PALETTE + 1),
        nice::peek(nice::PALETTE + 15),
        nice::peek(nice::PALETTE + 0x6D),
        nice::peek(SCREEN),
        nice::peek(SCREEN + nice::HIRES_WORDS - 1)
    );
    drop(words);

    // The palettes of its rows.
    let mut words = alloc::vec![7u32; nice::HIRES_ROWS as usize];
    let rows: &mut [u32; nice::HIRES_ROWS as usize] = words.as_mut_slice().try_into().unwrap();
    rows[0] = 15;
    rows[nice::HIRES_ROWS as usize - 1] = 10;
    nice::row_palettes_copy(rows);
    println!(
        "{:x} {:x} {:x}",
        nice::peek(nice::ROW_PALETTES),
        nice::peek(nice::ROW_PALETTES + 1),
        nice::peek(nice::ROW_PALETTES + nice::HIRES_ROWS - 1)
    );
    drop(words);

    // The sprites, as runtime/test/sprites.nasm sets them, but with the
    // bits mirror x, behind, and 8 bits a pixel alone, 100 columns by 77
    // rows, and for a mode word that has no mode, which the cores of hdl/ keep.
    let on = nice::sprites_on(nice::MODE_TEXT);
    let mut bitmap = [0u32; nice::SPRITE_BITMAP_WORDS as usize];
    bitmap[0] = 0x1234_5678;
    bitmap[nice::SPRITE_BITMAP_WORDS as usize - 1] = 0x9ABC_DEF0;
    nice::sprite_bitmap(5, &bitmap);
    let mut colors = [0u32; 16];
    for (i, c) in colors.iter_mut().enumerate() {
        *c = i as u32 * 0x11_0000;
    }
    nice::sprite_palette(127, &colors);
    nice::sprite_move(127, -8, 511);
    let bits = nice::SPRITE_MIRROR_X | nice::SPRITE_BEHIND | nice::SPRITE_8BIT;
    nice::sprite_show(127, 5 | bits | 100 * nice::SPRITE_WIDTH | 77 * nice::SPRITE_HEIGHT);
    nice::sprite_show(0, 1);
    nice::sprite_hide(0);
    println!(
        "{} {:x} {:x} {:x} {:x} {:x} {:x} {:x}",
        on,
        nice::peek(nice::SCREEN_MODE),
        nice::peek(nice::SPRITES + 254),
        nice::peek(nice::SPRITES + 255),
        nice::peek(nice::SPRITES + 1),
        nice::peek(nice::SPRITE_PALETTES + 16 * 127 + 15),
        nice::peek(nice::SPRITE_BITMAPS + 128 * 5),
        nice::peek(nice::SPRITE_BITMAPS + 128 * 5 + 127)
    );

    // The keys held down (DEVICES.md §14): Left's bit is written, which
    // the emulator ignores, where the signature is there and no key is
    // held: true false false. On the cores of hdl/, and with --no-keys,
    // the words are memory, the signature keeps the 0, and Left reads
    // held: false true false.
    let present = nice::keys_present();
    nice::poke(nice::KEYS + nice::KEY_LEFT / 32, 1 << (nice::KEY_LEFT % 32));
    println!(
        "{} {} {}",
        present,
        nice::key_down(nice::KEY_LEFT as u8),
        nice::key_down(nice::KEY_RIGHT as u8)
    );

    // The joysticks, in the same way: fire of joystick 2 is written. true 0
    // 0 0 0 in the emulator, and false 0 10 0 0 where the words are memory.
    let joys = nice::joys_present();
    nice::poke(nice::JOYS, 0);
    nice::poke(nice::JOYS + 1, nice::JOY_FIRE);
    println!("{} {:x} {:x} {:x} {:x}", joys, nice::joy(1), nice::joy(2), nice::joy(0), nice::joy(3));

    // The word of random numbers (DEVICES.md §15): two reads differ, and
    // are not 0. On the cores of hdl/ the word is memory: false.
    let r1 = nice::random();
    let r2 = nice::random();
    println!("{}", r1 != 0 && r2 != 0 && r1 != r2);
    n
}

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    core::arch::wasm32::unreachable()
}
