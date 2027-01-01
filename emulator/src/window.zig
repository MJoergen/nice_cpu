//! The window of `--window` (doc/DEVICES.md §1), on SDL 3. It shows the
//! frame of frame.zig, queues the keys of keys.zig, takes the joysticks
//! from the game controllers (§14), and plays the samples of the sound
//! (§12) and of its sample player (§12.7). Only a build with
//! `-Dwindow` has it.

const std = @import("std");
const c = @import("sdl");
const cpu_ = @import("cpu.zig");
const Cpu = cpu_.Cpu;
const frame = @import("frame.zig");
const keys = @import("keys.zig");
const opm = @import("opm.zig");
const pcm = @import("pcm.zig");

/// The time between two redraws, about 60 a second.
const redraw_ms = 16;
/// The time of each half of the cursor's blink, so that it blinks about
/// twice a second.
const blink_ms = 250;

/// The samples go to SDL in batches of this many.
const batch = 512;
/// The device's buffer: the samples it takes from the streams at a time,
/// at its rate.
const Buffer = struct {
    frames: u32,
    rate: u32,
};
/// The silence that goes ahead of the samples when a stream to the device
/// is empty, at the start and after the samples came too late, so that
/// the next ones come in time: the device's buffer and 50 ms more, at the
/// stream's rate. The device takes a buffer at a time, so the 50 ms are
/// how late the samples may come.
fn leadSamples(rate: u32, buf: Buffer) u32 {
    return rate / 20 + @as(u32, @intCast(@as(u64, buf.frames) * rate / buf.rate));
}
/// A stream that holds more than this, 200 ms more than the lead, as the
/// samples came faster than the device plays them, starts again with the
/// lead.
fn mostSamples(rate: u32, buf: Buffer) u32 {
    return leadSamples(rate, buf) + rate / 5;
}
/// Pumped with the sound, the window looks for events no longer than this
/// at a time, so that the samples go to the stream before the lead ends.
const sound_look_ms = 10;
const silence: [batch][2]i16 = @splat(.{ 0, 0 });

/// A stream of samples to the audio device, at its rate, which SDL
/// converts to the device's, and the samples not yet in it.
const Track = struct {
    stream: *c.SDL_AudioStream,
    rate: u32,
    buffer: Buffer,
    held: [batch][2]i16 = undefined,
    held_len: usize = 0,

    fn spec(rate: u32) c.SDL_AudioSpec {
        return .{ .format = c.SDL_AUDIO_S16LE, .channels = 2, .freq = @intCast(rate) };
    }

    fn add(self: *Track, s: opm.Sample) void {
        self.held[self.held_len] = .{ s.left, s.right };
        self.held_len += 1;
        if (self.held_len == batch) self.flush();
    }

    /// Put the samples held into the stream, behind the lead if the
    /// stream is empty, or after a clear if it holds too many.
    fn flush(self: *Track) void {
        if (self.held_len == 0) return;
        if (restartDue(c.SDL_GetAudioStreamQueued(self.stream), self.rate, self.buffer)) {
            _ = c.SDL_ClearAudioStream(self.stream);
            var left = leadSamples(self.rate, self.buffer);
            while (left > 0) {
                const n: u32 = @min(left, batch);
                _ = c.SDL_PutAudioStreamData(self.stream, &silence, @intCast(n * 4));
                left -= n;
            }
        }
        _ = c.SDL_PutAudioStreamData(self.stream, &self.held, @intCast(self.held_len * 4));
        self.held_len = 0;
    }

    /// The samples from now on come at `rate`: those held go first at the
    /// rate before (DEVICES §12.7).
    fn setRate(self: *Track, rate: u32) void {
        if (rate == self.rate) return;
        self.flush();
        const sp = spec(rate);
        _ = c.SDL_SetAudioStreamFormat(self.stream, &sp, null);
        self.rate = rate;
    }
};

/// The window's title, when it says nothing of the run's speed.
const title = "niceemu";

pub const Window = struct {
    window: *c.SDL_Window,
    renderer: *c.SDL_Renderer,
    texture: *c.SDL_Texture,
    frame: frame.Frame,
    /// The rows that the window shows.
    size: frame.Size,
    /// The console's input, which the keys go into.
    queue: keys.Queue,
    /// The SDL time of the last redraw, in ms.
    drawn_at: u64 = 0,
    /// The audio device, if it plays, or 0.
    device: c.SDL_AudioDeviceID = 0,
    /// The streams of the synthesizer and of the sample player, which the
    /// device mixes, while it plays.
    synth: ?Track = null,
    player: ?Track = null,
    /// The game controller of each joystick, if it has one.
    pads: [cpu_.joy_words]?*c.SDL_Gamepad = @splat(null),

    /// Open the window, as high as the rows of `size`. `file` is the input
    /// of `--input`, if given, which the console reads before the keys.
    pub fn open(self: *Window, gpa: std.mem.Allocator, invert: bool, size: frame.Size, file: ?*std.Io.Reader) !void {
        const height: c_int = @intCast(size.height());
        // A signal ends the run as without the window, not as a close.
        _ = c.SDL_SetHint(c.SDL_HINT_NO_SIGNAL_HANDLERS, "1");
        if (!c.SDL_Init(c.SDL_INIT_VIDEO)) return sdlError("SDL_Init");
        errdefer c.SDL_Quit();
        var window: ?*c.SDL_Window = null;
        var renderer: ?*c.SDL_Renderer = null;
        if (!c.SDL_CreateWindowAndRenderer(title, frame.width, height, c.SDL_WINDOW_RESIZABLE, &window, &renderer))
            return sdlError("SDL_CreateWindowAndRenderer");
        errdefer c.SDL_DestroyWindow(window);
        errdefer c.SDL_DestroyRenderer(renderer);
        // A resized window scales the frame and keeps its aspect.
        if (!c.SDL_SetRenderLogicalPresentation(renderer, frame.width, height, c.SDL_LOGICAL_PRESENTATION_LETTERBOX))
            return sdlError("SDL_SetRenderLogicalPresentation");
        const texture = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_ARGB8888, c.SDL_TEXTUREACCESS_STREAMING, frame.width, height) orelse
            return sdlError("SDL_CreateTexture");
        errdefer c.SDL_DestroyTexture(texture);
        // Pixel for pixel at a scale of 1. At another, each pixel keeps
        // its size within one of the window's, where nearest sampling
        // would drop or double whole lines and columns, so that the
        // strokes of a character came out of uneven widths.
        _ = c.SDL_SetTextureScaleMode(texture, c.SDL_SCALEMODE_PIXELART);
        fit(window.?, frame.width, height);
        if (!c.SDL_StartTextInput(window)) return sdlError("SDL_StartTextInput");
        self.* = .{
            .window = window.?,
            .renderer = renderer.?,
            .texture = texture,
            .frame = try frame.Frame.init(gpa, invert),
            .size = size,
            .queue = .{ .file = file },
        };
    }

    /// Play the samples of `sound` and of `player` on the default device,
    /// with SDL's conversion from their rates to the device's, and SDL's
    /// mix of the two. If no device can be opened, the run goes on without
    /// the sound, after a warning.
    pub fn playSound(self: *Window, sound: *opm.Sound, player: *pcm.Player) void {
        if (!c.SDL_InitSubSystem(c.SDL_INIT_AUDIO)) return noSound("SDL_InitSubSystem");
        // The device at the synthesizer's rate, if it can, as the stream
        // opened for the synthesizer alone asked for it.
        const dev_spec = Track.spec(opm.sample_rate);
        const device = c.SDL_OpenAudioDevice(c.SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &dev_spec);
        if (device == 0) {
            noSound("SDL_OpenAudioDevice");
            c.SDL_QuitSubSystem(c.SDL_INIT_AUDIO);
            return;
        }
        // The player's rate is set by its first sample.
        const rates = [2]u32{ opm.sample_rate, pcm.max_rate };
        var streams: [2]?*c.SDL_AudioStream = .{ null, null };
        for (&streams, rates) |*st, rate| {
            const sp = Track.spec(rate);
            st.* = c.SDL_CreateAudioStream(&sp, null);
        }
        if (streams[0] == null or streams[1] == null or !c.SDL_BindAudioStreams(device, &streams, 2)) {
            noSound("SDL_BindAudioStreams");
            for (streams) |st| if (st) |x| c.SDL_DestroyAudioStream(x);
            c.SDL_CloseAudioDevice(device);
            c.SDL_QuitSubSystem(c.SDL_INIT_AUDIO);
            return;
        }
        // Without the size of the device's buffer, the lead is the 50 ms.
        var buffer: Buffer = .{ .frames = 0, .rate = 1 };
        var got_spec: c.SDL_AudioSpec = undefined;
        var frames: c_int = 0;
        if (c.SDL_GetAudioDeviceFormat(device, &got_spec, &frames) and frames > 0 and got_spec.freq > 0)
            buffer = .{ .frames = @intCast(frames), .rate = @intCast(got_spec.freq) };
        self.device = device;
        self.synth = .{ .stream = streams[0].?, .rate = rates[0], .buffer = buffer };
        self.player = .{ .stream = streams[1].?, .rate = rates[1], .buffer = buffer };
        sound.sink = .{ .ctx = self, .put_fn = putSynth };
        player.sink = .{ .ctx = self, .put_fn = putPlayer };
    }

    /// Take the joysticks from SDL's game controllers, whose events say
    /// which there are, those of the start too. If SDL cannot start them,
    /// the run goes on without them, after a warning.
    pub fn openPads(_: *Window) void {
        if (!c.SDL_InitSubSystem(c.SDL_INIT_GAMEPAD)) noPads("SDL_InitSubSystem");
    }

    /// The joystick of the controller `id`, if it is one.
    fn joyOf(self: *const Window, id: c.SDL_JoystickID) ?usize {
        for (self.pads, 0..) |pad, n| {
            if (pad) |p| if (c.SDL_GetGamepadID(p) == id) return n;
        }
        return null;
    }

    /// A controller was plugged in: it is the first joystick that has none.
    fn addPad(self: *Window, cpu: *Cpu, id: c.SDL_JoystickID) void {
        if (self.joyOf(id) != null) return;
        for (&self.pads, &cpu.joys) |*pad, *joy| {
            if (pad.* != null) continue;
            pad.* = c.SDL_OpenGamepad(id) orelse return noPads("SDL_OpenGamepad");
            joy.* = padWord(pad.*.?);
            return;
        }
    }

    /// A controller was unplugged, which releases its joystick.
    fn removePad(self: *Window, cpu: *Cpu, id: c.SDL_JoystickID) void {
        const n = self.joyOf(id) orelse return;
        c.SDL_CloseGamepad(self.pads[n]);
        self.pads[n] = null;
        cpu.joys[n] = 0;
    }

    /// A button or an axis of a controller changed.
    fn readPad(self: *Window, cpu: *Cpu, id: c.SDL_JoystickID) void {
        const n = self.joyOf(id) orelse return;
        cpu.joys[n] = padWord(self.pads[n].?);
    }

    /// A sample of the synthesizer, which goes to its stream with its batch.
    fn putSynth(ctx: *anyopaque, s: opm.Sample) void {
        const self: *Window = @ptrCast(@alignCast(ctx));
        self.synth.?.add(s);
    }

    /// A sample of the player, at its rate.
    fn putPlayer(ctx: *anyopaque, s: pcm.Sample, rate: u32) void {
        const self: *Window = @ptrCast(@alignCast(ctx));
        const t = &self.player.?;
        t.setRate(rate);
        t.add(s);
    }

    /// Put the samples held into the streams.
    fn flush(self: *Window) void {
        if (self.synth) |*t| t.flush();
        if (self.player) |*t| t.flush();
    }

    /// Compute the samples of the sound and the player up to now, and put
    /// them into the streams.
    fn playSamples(self: *Window, cpu: *Cpu) void {
        if (self.device == 0) return;
        cpu.syncSound();
        self.flush();
    }

    /// Say in the title that the run keeps `percent` percent of the speed
    /// of `--speed`, or nothing of its speed with null (emulator/README.md,
    /// Window).
    pub fn setTitle(self: *Window, percent: ?u8) void {
        var buf: [title.len + 24]u8 = undefined;
        const text: [:0]const u8 = if (percent) |p|
            std.mem.printSentinel(&buf, title ++ ": {d} % of --speed", .{p}, 0) catch unreachable
        else
            title;
        _ = c.SDL_SetWindowTitle(self.window, text.ptr);
    }

    pub fn close(self: *Window, gpa: std.mem.Allocator) void {
        if (self.synth) |t| c.SDL_DestroyAudioStream(t.stream);
        if (self.player) |t| c.SDL_DestroyAudioStream(t.stream);
        if (self.device != 0) c.SDL_CloseAudioDevice(self.device);
        for (self.pads) |pad| if (pad) |p| c.SDL_CloseGamepad(p);
        self.frame.deinit(gpa);
        c.SDL_DestroyTexture(self.texture);
        c.SDL_DestroyRenderer(self.renderer);
        c.SDL_DestroyWindow(self.window);
        c.SDL_Quit();
    }

    /// Handle the events that have come, waiting up to `timeout_ms` for the
    /// first, play the samples of the sound up to now, and redraw the
    /// screen at `base` and count the frame if it is time. With the sound,
    /// the wait plays the samples every `sound_look_ms`. Returns false when
    /// the window has been closed.
    pub fn pump(self: *Window, cpu: *Cpu, base: u32, timeout_ms: i32) bool {
        var ev: c.SDL_Event = undefined;
        var left = timeout_ms;
        var got = false;
        while (true) {
            const wait = if (self.device != 0) @min(left, sound_look_ms) else left;
            got = if (wait > 0) c.SDL_WaitEventTimeout(&ev, wait) else c.SDL_PollEvent(&ev);
            self.playSamples(cpu);
            if (got or left <= wait) break;
            left -= wait;
        }
        while (got) : (got = c.SDL_PollEvent(&ev)) {
            if (!self.handle(cpu, &ev)) return false;
        }
        const now = c.SDL_GetTicks();
        if (now -% self.drawn_at >= redraw_ms) {
            self.drawn_at = now;
            self.redraw(cpu, base, now / blink_ms % 2 == 0);
            // The frame counter counts the frame once it is drawn
            // (doc/DEVICES.md §1.11).
            cpu.frames +%= 1;
        }
        return true;
    }

    /// Queue the bytes of a key event, and keep the keys held down and the
    /// joysticks (doc/DEVICES.md §14). Returns false for a close.
    fn handle(self: *Window, cpu: *Cpu, ev: *const c.SDL_Event) bool {
        switch (ev.type) {
            c.SDL_EVENT_QUIT, c.SDL_EVENT_WINDOW_CLOSE_REQUESTED => return false,
            c.SDL_EVENT_KEY_UP => keys.press(&cpu.keys, @intCast(ev.key.scancode), false),
            // No key up comes for a key released while the window does not
            // have the focus. SDL gives the releases of a controller then,
            // so the joysticks stay.
            c.SDL_EVENT_WINDOW_FOCUS_LOST => cpu.keys = @splat(0),
            c.SDL_EVENT_KEY_DOWN => {
                keys.press(&cpu.keys, @intCast(ev.key.scancode), true);
                if (control(ev.key.key, ev.key.mod)) |b| {
                    self.queue.push(&.{b});
                } else if (key(ev.key.key)) |k| self.queue.push(keys.bytes(k));
            },
            c.SDL_EVENT_GAMEPAD_ADDED => self.addPad(cpu, ev.gdevice.which),
            c.SDL_EVENT_GAMEPAD_REMOVED => self.removePad(cpu, ev.gdevice.which),
            c.SDL_EVENT_GAMEPAD_BUTTON_DOWN, c.SDL_EVENT_GAMEPAD_BUTTON_UP => self.readPad(cpu, ev.gbutton.which),
            c.SDL_EVENT_GAMEPAD_AXIS_MOTION => self.readPad(cpu, ev.gaxis.which),
            c.SDL_EVENT_TEXT_INPUT => {
                // Ctrl with a letter is the key event's, above.
                if (c.SDL_GetModState() & c.SDL_KMOD_CTRL != 0) return true;
                const text = std.mem.span(ev.text.text);
                for (text) |b| {
                    if (keys.typed(b)) self.queue.push(&.{b});
                }
            },
            else => {},
        }
        return true;
    }

    /// Draw the screen at `base` as frame.zig does, and show the frame.
    fn redraw(self: *Window, cpu: *const Cpu, base: u32, blink_on: bool) void {
        if (self.frame.drawScreen(cpu, base, self.size, blink_on)) {
            _ = c.SDL_UpdateTexture(self.texture, null, self.frame.shownPixels().ptr, frame.width * 4);
        }
        _ = c.SDL_RenderClear(self.renderer);
        _ = c.SDL_RenderTexture(self.renderer, self.texture, null, null);
        _ = c.SDL_RenderPresent(self.renderer);
    }
};

/// The size of a window of `width`×`height` whose frame, its borders
/// included, fits into the room of `room_w`×`room_h`: its own size if it
/// fits, or else scaled down, with the same aspect.
fn fitted(width: c_int, height: c_int, room_w: c_int, room_h: c_int) [2]c_int {
    if (width <= room_w and height <= room_h) return .{ width, height };
    // The smaller of the two scales, as a fraction, with no rounding up.
    const w: i64 = width;
    const h: i64 = height;
    const rw: i64 = @max(room_w, 1);
    const rh: i64 = @max(room_h, 1);
    if (rw * h <= rh * w) return .{ @intCast(rw), @intCast(@max(@divFloor(h * rw, w), 1)) };
    return .{ @intCast(@max(@divFloor(w * rh, h), 1)), @intCast(rh) };
}

/// Scale the window of `width`×`height`, which is shown, down to fit the
/// usable part of its display, with its borders and title bar, if it does
/// not fit there (doc/DEVICES.md §1.3). The borders are known only once
/// the window manager has framed the window, so it waits for that. A
/// display or a size that SDL does not tell leaves the window as it is.
fn fit(window: *c.SDL_Window, width: c_int, height: c_int) void {
    _ = c.SDL_SyncWindow(window);
    const display = c.SDL_GetDisplayForWindow(window);
    if (display == 0) return;
    var usable: c.SDL_Rect = undefined;
    if (!c.SDL_GetDisplayUsableBounds(display, &usable)) return;
    var top: c_int = 0;
    var left: c_int = 0;
    var bottom: c_int = 0;
    var right: c_int = 0;
    if (!c.SDL_GetWindowBordersSize(window, &top, &left, &bottom, &right)) {
        top = 0;
        left = 0;
        bottom = 0;
        right = 0;
    }
    const size = fitted(width, height, usable.w - left - right, usable.h - top - bottom);
    if (size[0] == width and size[1] == height) return;
    _ = c.SDL_SetWindowSize(window, size[0], size[1]);
    const centered: c_int = @bitCast(c.SDL_WINDOWPOS_CENTERED_DISPLAY(display));
    _ = c.SDL_SetWindowPosition(window, centered, centered);
    _ = c.SDL_SyncWindow(window);
}

/// The control code of a key event: Ctrl with a letter, but not with Alt
/// too, as AltGr is Ctrl and Alt on some layouts, and types a character.
fn control(code: c.SDL_Keycode, mod: c.SDL_Keymod) ?u8 {
    if (mod & c.SDL_KMOD_CTRL == 0 or mod & c.SDL_KMOD_ALT != 0) return null;
    if (code >= 0x80) return null;
    return keys.ctrl(@intCast(code));
}

/// The key of an SDL keycode, if it is one that does not type a character.
fn key(code: c.SDL_Keycode) ?keys.Key {
    return switch (code) {
        c.SDLK_RETURN, c.SDLK_KP_ENTER => .enter,
        c.SDLK_BACKSPACE => .backspace,
        c.SDLK_DELETE => .delete,
        c.SDLK_TAB => .tab,
        c.SDLK_ESCAPE => .escape,
        c.SDLK_UP => .up,
        c.SDLK_DOWN => .down,
        c.SDLK_RIGHT => .right,
        c.SDLK_LEFT => .left,
        c.SDLK_F1 => .f1,
        c.SDLK_F2 => .f2,
        c.SDLK_F3 => .f3,
        c.SDLK_F4 => .f4,
        c.SDLK_F5 => .f5,
        c.SDLK_F6 => .f6,
        c.SDLK_F7 => .f7,
        c.SDLK_F8 => .f8,
        c.SDLK_F9 => .f9,
        c.SDLK_F10 => .f10,
        c.SDLK_F11 => .f11,
        c.SDLK_F12 => .f12,
        else => null,
    };
}

/// Half of the way of a stick from its center, of 32767.
const half_way = 16384;

/// The word of the joystick that the controller `pad` is
/// (doc/DEVICES.md §14.2): its directions are those of the d-pad, and of
/// the left stick past half of its way, and its south button is fire.
fn padWord(pad: *c.SDL_Gamepad) u32 {
    var word = stickWord(c.SDL_GetGamepadAxis(pad, c.SDL_GAMEPAD_AXIS_LEFTX), c.SDL_GetGamepadAxis(pad, c.SDL_GAMEPAD_AXIS_LEFTY));
    const buttons = [_]struct { button: c.SDL_GamepadButton, bit: u32 }{
        .{ .button = c.SDL_GAMEPAD_BUTTON_DPAD_UP, .bit = cpu_.joy_up },
        .{ .button = c.SDL_GAMEPAD_BUTTON_DPAD_DOWN, .bit = cpu_.joy_down },
        .{ .button = c.SDL_GAMEPAD_BUTTON_DPAD_LEFT, .bit = cpu_.joy_left },
        .{ .button = c.SDL_GAMEPAD_BUTTON_DPAD_RIGHT, .bit = cpu_.joy_right },
        .{ .button = c.SDL_GAMEPAD_BUTTON_SOUTH, .bit = cpu_.joy_fire },
    };
    for (buttons) |b| {
        if (c.SDL_GetGamepadButton(pad, b.button)) word |= b.bit;
    }
    return word;
}

/// The directions of a stick at (x, y), where y grows downwards.
fn stickWord(x: i16, y: i16) u32 {
    var word: u32 = 0;
    if (y < -half_way) word |= cpu_.joy_up;
    if (y > half_way) word |= cpu_.joy_down;
    if (x < -half_way) word |= cpu_.joy_left;
    if (x > half_way) word |= cpu_.joy_right;
    return word;
}

/// Whether a stream at `rate` that holds `queued` bytes starts again with
/// the lead: when it is empty, or holds more than `mostSamples`.
fn restartDue(queued: c_int, rate: u32, buf: Buffer) bool {
    return queued <= 0 or queued > mostSamples(rate, buf) * 4;
}

fn noSound(what: []const u8) void {
    std.debug.print("niceemu: no sound: {s}: {s}\n", .{ what, c.SDL_GetError() });
}

fn noPads(what: []const u8) void {
    std.debug.print("niceemu: no game controller: {s}: {s}\n", .{ what, c.SDL_GetError() });
}

fn sdlError(what: []const u8) error{Sdl} {
    std.debug.print("niceemu: {s}: {s}\n", .{ what, c.SDL_GetError() });
    return error.Sdl;
}

const testing = std.testing;

test "the keys that type no character, from SDL's keycodes" {
    try testing.expectEqual(.enter, key(c.SDLK_RETURN));
    try testing.expectEqual(.enter, key(c.SDLK_KP_ENTER));
    try testing.expectEqual(.backspace, key(c.SDLK_BACKSPACE));
    try testing.expectEqual(.delete, key(c.SDLK_DELETE));
    try testing.expectEqual(.escape, key(c.SDLK_ESCAPE));
    try testing.expectEqual(.left, key(c.SDLK_LEFT));
    try testing.expectEqual(.f1, key(c.SDLK_F1));
    try testing.expectEqual(.f12, key(c.SDLK_F12));
    // Characters come as text input.
    try testing.expectEqual(null, key(c.SDLK_C));
    try testing.expectEqual(null, key(c.SDLK_SPACE));
    try testing.expectEqual(null, key(c.SDLK_LSHIFT));
}

test "the keys of --keys stay when the window loses the focus (DEVICES §14.2)" {
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_VIDEO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    var w: Window = undefined;
    try w.open(testing.allocator, false, frame.size_full, null);
    defer w.close(testing.allocator);
    // LEFT, 0x50, held by the file, and A, 0x04, and LEFT down in the
    // window: a read returns both, ORed.
    cpu.host_keys[2] = 0x10000;
    var ev: c.SDL_Event = std.mem.zeroes(c.SDL_Event);
    ev.type = c.SDL_EVENT_KEY_DOWN;
    for ([_]c.SDL_Scancode{ c.SDL_SCANCODE_A, c.SDL_SCANCODE_LEFT }) |sc| {
        ev.key.scancode = sc;
        try testing.expect(w.handle(&cpu, &ev));
    }
    try testing.expectEqual(0x10, cpu.read(cpu_.keys_base));
    try testing.expectEqual(0x10000, cpu.read(cpu_.keys_base + 2));
    // LEFT up in the window: the file still holds it.
    ev.type = c.SDL_EVENT_KEY_UP;
    try testing.expect(w.handle(&cpu, &ev));
    try testing.expectEqual(0x10000, cpu.read(cpu_.keys_base + 2));
    // The loss of the focus clears the window's keys, and not the file's.
    ev.type = c.SDL_EVENT_WINDOW_FOCUS_LOST;
    try testing.expect(w.handle(&cpu, &ev));
    try testing.expectEqual(0, cpu.read(cpu_.keys_base));
    try testing.expectEqual(0x10000, cpu.read(cpu_.keys_base + 2));
}

test "a stick past half of its way is a direction (DEVICES §14.2)" {
    try testing.expectEqual(0, stickWord(0, 0));
    try testing.expectEqual(0, stickWord(16384, -16384));
    try testing.expectEqual(cpu_.joy_right | cpu_.joy_up, stickWord(16385, -16385));
    try testing.expectEqual(cpu_.joy_left | cpu_.joy_down, stickWord(-32768, 32767));
}

/// A game controller of SDL's that is not there, with the buttons of SDL's
/// order and its axes.
fn virtualPad() !c.SDL_JoystickID {
    var desc: c.SDL_VirtualJoystickDesc = std.mem.zeroes(c.SDL_VirtualJoystickDesc);
    desc.version = @sizeOf(c.SDL_VirtualJoystickDesc);
    desc.type = c.SDL_JOYSTICK_TYPE_GAMEPAD;
    desc.naxes = c.SDL_GAMEPAD_AXIS_COUNT;
    desc.nbuttons = c.SDL_GAMEPAD_BUTTON_COUNT;
    const id = c.SDL_AttachVirtualJoystick(&desc);
    if (id == 0) return sdlError("SDL_AttachVirtualJoystick");
    return id;
}

/// The window's look at the events that came, which also takes the changes
/// of the virtual controllers.
fn look(w: *Window, cpu: *Cpu) !void {
    try testing.expect(w.pump(cpu, 0xFFFF_0000, 0));
}

test "the game controllers are the joysticks (DEVICES §14.2)" {
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_VIDEO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    // The controllers of the host stay out of the test, and a window
    // without the focus would get no press.
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_JOYSTICK_HIDAPI, "0", c.SDL_HINT_OVERRIDE);
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1", c.SDL_HINT_OVERRIDE);
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    var w: Window = undefined;
    try w.open(testing.allocator, false, frame.size_full, null);
    defer w.close(testing.allocator);
    w.openPads();
    try look(&w, &cpu);
    // A controller of the host would be a joystick before those below.
    if (w.pads[0] != null) return error.SkipZigTest;
    const joy1 = cpu_.joys_base;
    const joy2 = cpu_.joys_base + 1;

    const first = try virtualPad();
    const second = try virtualPad();
    try look(&w, &cpu);
    try testing.expectEqual(0, w.joyOf(first).?);
    try testing.expectEqual(1, w.joyOf(second).?);
    try testing.expectEqual(0, cpu.read(joy1));

    // Each button of a joystick, and one that is none.
    const pad = w.pads[0].?;
    const stick = c.SDL_GetGamepadJoystick(pad);
    for ([_]c_int{ c.SDL_GAMEPAD_BUTTON_DPAD_UP, c.SDL_GAMEPAD_BUTTON_DPAD_DOWN, c.SDL_GAMEPAD_BUTTON_DPAD_LEFT, c.SDL_GAMEPAD_BUTTON_DPAD_RIGHT, c.SDL_GAMEPAD_BUTTON_SOUTH, c.SDL_GAMEPAD_BUTTON_EAST }, [_]u32{ 1, 2, 4, 8, 16, 0 }) |button, bit| {
        try testing.expect(c.SDL_SetJoystickVirtualButton(stick, button, true));
        try look(&w, &cpu);
        try testing.expectEqual(bit, cpu.read(joy1));
        try testing.expectEqual(0, cpu.read(joy2));
        try testing.expect(c.SDL_SetJoystickVirtualButton(stick, button, false));
        try look(&w, &cpu);
        try testing.expectEqual(0, cpu.read(joy1));
    }
    // The left stick with a button, and the host's switches ORed in. The
    // loss of the focus releases none of them, as it does the keys.
    try testing.expect(c.SDL_SetJoystickVirtualAxis(stick, c.SDL_GAMEPAD_AXIS_LEFTX, -30000));
    try testing.expect(c.SDL_SetJoystickVirtualButton(stick, c.SDL_GAMEPAD_BUTTON_SOUTH, true));
    try look(&w, &cpu);
    try testing.expectEqual(cpu_.joy_left | cpu_.joy_fire, cpu.read(joy1));
    cpu.host_joys[0] = cpu_.joy_up;
    var ev: c.SDL_Event = std.mem.zeroes(c.SDL_Event);
    ev.type = c.SDL_EVENT_WINDOW_FOCUS_LOST;
    try testing.expect(w.handle(&cpu, &ev));
    try testing.expectEqual(cpu_.joy_up | cpu_.joy_left | cpu_.joy_fire, cpu.read(joy1));
    cpu.host_joys[0] = 0;

    // Unplugged, the joystick is released, and the second keeps its place.
    // The next controller is joystick 1 again, and a third has none.
    try testing.expect(c.SDL_DetachVirtualJoystick(first));
    try look(&w, &cpu);
    try testing.expectEqual(0, cpu.read(joy1));
    try testing.expectEqual(null, w.pads[0]);
    try testing.expectEqual(1, w.joyOf(second).?);
    const next = try virtualPad();
    try look(&w, &cpu);
    const third = try virtualPad();
    try look(&w, &cpu);
    try testing.expectEqual(0, w.joyOf(next).?);
    try testing.expectEqual(null, w.joyOf(third));
    const stick2 = c.SDL_GetGamepadJoystick(w.pads[1].?);
    try testing.expect(c.SDL_SetJoystickVirtualButton(stick2, c.SDL_GAMEPAD_BUTTON_SOUTH, true));
    try look(&w, &cpu);
    try testing.expectEqual(0, cpu.read(joy1));
    try testing.expectEqual(cpu_.joy_fire, cpu.read(joy2));
    // No key is held, and nothing is typed.
    for (0..8) |i| try testing.expectEqual(0, cpu.read(cpu_.keys_base + @as(u32, @intCast(i))));
    try testing.expectEqual(null, w.queue.pop());
}

test "Ctrl with a letter gives its control code, but not with Alt" {
    try testing.expectEqual(0x03, control(c.SDLK_C, c.SDL_KMOD_LCTRL));
    try testing.expectEqual(0x1A, control(c.SDLK_Z, c.SDL_KMOD_RCTRL | c.SDL_KMOD_LSHIFT));
    try testing.expectEqual(null, control(c.SDLK_C, c.SDL_KMOD_NONE));
    try testing.expectEqual(null, control(c.SDLK_C, c.SDL_KMOD_LSHIFT));
    try testing.expectEqual(null, control(c.SDLK_C, c.SDL_KMOD_LCTRL | c.SDL_KMOD_RALT));
    try testing.expectEqual(null, control(c.SDLK_RETURN, c.SDL_KMOD_LCTRL));
    try testing.expectEqual(null, control(c.SDLK_F1, c.SDL_KMOD_LCTRL));
}

test "the lead is the device's buffer and 50 ms more" {
    // A buffer of 2048 frames at 55930 Hz, as SDL's disk driver has, is
    // 36.6 ms: 292 samples at 8000 Hz.
    const disk: Buffer = .{ .frames = 2048, .rate = 55930 };
    try testing.expectEqual(2796 + 2048, leadSamples(55930, disk));
    try testing.expectEqual(400 + 292, leadSamples(8000, disk));
    try testing.expectEqual(2796, leadSamples(55930, .{ .frames = 0, .rate = 1 }));
    try testing.expectEqual(2796 + 2048 + 11186, mostSamples(55930, disk));
    try testing.expectEqual(400 + 292 + 1600, mostSamples(8000, disk));
}

test "the stream starts again with the lead when it is empty or holds too much" {
    const disk: Buffer = .{ .frames = 2048, .rate = 55930 };
    const most: c_int = @intCast(mostSamples(opm.sample_rate, disk) * 4);
    try testing.expect(restartDue(0, opm.sample_rate, disk));
    try testing.expect(restartDue(-1, opm.sample_rate, disk)); // SDL's error
    try testing.expect(!restartDue(4, opm.sample_rate, disk));
    try testing.expect(!restartDue(most, opm.sample_rate, disk));
    try testing.expect(restartDue(most + 4, opm.sample_rate, disk));
    try testing.expect(restartDue(most, 8000, disk));
}

test "the samples of the sound go to the stream behind the lead (DEVICES §12.3)" {
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_VIDEO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_AUDIO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    var w: Window = undefined;
    try w.open(testing.allocator, false, frame.size_full, null);
    defer w.close(testing.allocator);
    w.playSound(&cpu.sound, &cpu.pcm);
    const t = &(w.synth orelse return error.NoStream);
    // The lead covers the dummy driver's buffer.
    try testing.expect(t.buffer.frames > 0);
    const lead = leadSamples(opm.sample_rate, t.buffer);
    try testing.expect(lead > opm.sample_rate / 20);
    // Paused, the device takes nothing from the stream.
    try testing.expect(c.SDL_PauseAudioDevice(w.device));
    try testing.expectEqual(0, c.SDL_GetAudioStreamQueued(t.stream));
    // A batch goes in with the lead ahead of it, the rest of the samples
    // when the window plays them.
    for (0..batch + 3) |_| cpu.sound.tick();
    try testing.expectEqual(3, t.held_len);
    try testing.expectEqual(@as(c_int, @intCast((lead + batch) * 4)), c.SDL_GetAudioStreamQueued(t.stream));
    w.flush();
    try testing.expectEqual(0, t.held_len);
    try testing.expectEqual(@as(c_int, @intCast((lead + batch + 3) * 4)), c.SDL_GetAudioStreamQueued(t.stream));
    // Too many start again with the lead: without, the stream would hold
    // more than mostSamples.
    const most = mostSamples(opm.sample_rate, t.buffer);
    for (0..most) |_| cpu.sound.tick();
    w.flush();
    try testing.expect(c.SDL_GetAudioStreamQueued(t.stream) <= most * 4);
}

test "the player's samples go to their own stream, at their rate (DEVICES §12.7)" {
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_VIDEO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_AUDIO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    var cpu = Cpu.init(testing.allocator);
    defer cpu.deinit();
    var w: Window = undefined;
    try w.open(testing.allocator, false, frame.size_full, null);
    defer w.close(testing.allocator);
    w.playSound(&cpu.sound, &cpu.pcm);
    const t = &(w.player orelse return error.NoStream);
    try testing.expect(c.SDL_PauseAudioDevice(w.device));
    // At 8000 Hz: the batch goes in behind a lead of 400 samples and the
    // device's buffer at that rate.
    cpu.pcm.write(1, 8000);
    for (0..batch) |i| cpu.pcm.write(0, @intCast(i));
    for (0..batch) |_| cpu.pcm.tick();
    try testing.expectEqual(8000, t.rate);
    var sp: c.SDL_AudioSpec = undefined;
    try testing.expect(c.SDL_GetAudioStreamFormat(t.stream, &sp, null));
    try testing.expectEqual(8000, sp.freq);
    const lead = leadSamples(8000, t.buffer);
    try testing.expect(lead > 400);
    try testing.expectEqual(@as(c_int, @intCast((lead + batch) * 4)), c.SDL_GetAudioStreamQueued(t.stream));
    // A new rate puts the samples held at the old rate into the stream
    // first, then changes its format.
    cpu.pcm.tick();
    cpu.pcm.write(1, 16000);
    cpu.pcm.tick();
    try testing.expectEqual(16000, t.rate);
    try testing.expectEqual(1, t.held_len);
    try testing.expect(c.SDL_GetAudioStreamFormat(t.stream, &sp, null));
    try testing.expectEqual(16000, sp.freq);
    // The synthesizer's stream has none of them.
    try testing.expectEqual(0, c.SDL_GetAudioStreamQueued(w.synth.?.stream));
}

/// Whether the lines of the frame above `lines` are all white, and those
/// from it on all black.
fn whiteAbove(f: *const frame.Frame, lines: usize) bool {
    for (f.pixels, 0..) |p, i| {
        const want: u32 = if (i / frame.width < lines) 0xFFFF_FFFF else 0xFF00_0000;
        if (p != want) return false;
    }
    return true;
}

/// The color of a pixel of a surface, as 0xRRGGBB.
fn colorAt(surface: *c.SDL_Surface, x: c_int, y: c_int) !u32 {
    var r: u8 = undefined;
    var g: u8 = undefined;
    var b: u8 = undefined;
    if (!c.SDL_ReadSurfacePixel(surface, x, y, &r, &g, &b, null)) return sdlError("SDL_ReadSurfacePixel");
    return @as(u32, r) << 16 | @as(u32, g) << 8 | b;
}

test "a window too large for its room is scaled down, with its aspect (DEVICES §1.3)" {
    // Room for it, or exactly.
    try testing.expectEqual([2]c_int{ 1280, 1024 }, fitted(1280, 1024, 2560, 1400));
    try testing.expectEqual([2]c_int{ 1280, 1024 }, fitted(1280, 1024, 1280, 1024));
    // A display of 1920×1080 with a task bar of 48 lines and a title bar
    // of 30: the height sets the scale, 1002 / 1024, so the width is
    // 1280 · 1002 / 1024 = 1252.5, rounded down.
    try testing.expectEqual([2]c_int{ 1252, 1002 }, fitted(1280, 1024, 1920, 1080 - 48 - 30));
    // A narrow room: the width sets it.
    try testing.expectEqual([2]c_int{ 1000, 800 }, fitted(1280, 1024, 1000, 2000));
    try testing.expectEqual([2]c_int{ 1000, 625 }, fitted(1280, 800, 1000, 2000));
    // No room at all still gives a window.
    try testing.expectEqual([2]c_int{ 1, 1 }, fitted(1280, 1024, 0, -5));
}

test "the title says what the run keeps of --speed, or nothing of its speed" {
    _ = c.SDL_SetHintWithPriority(c.SDL_HINT_VIDEO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
    var w: Window = undefined;
    try w.open(testing.allocator, false, frame.size_full, null);
    defer w.close(testing.allocator);
    try testing.expectEqualStrings("niceemu", std.mem.span(c.SDL_GetWindowTitle(w.window)));
    w.setTitle(53);
    try testing.expectEqualStrings("niceemu: 53 % of --speed", std.mem.span(c.SDL_GetWindowTitle(w.window)));
    w.setTitle(0);
    try testing.expectEqualStrings("niceemu: 0 % of --speed", std.mem.span(c.SDL_GetWindowTitle(w.window)));
    // The longest text fits its buffer.
    w.setTitle(255);
    try testing.expectEqualStrings("niceemu: 255 % of --speed", std.mem.span(c.SDL_GetWindowTitle(w.window)));
    w.setTitle(null);
    try testing.expectEqualStrings("niceemu", std.mem.span(c.SDL_GetWindowTitle(w.window)));
}

test "the window is as high as its rows, and shows no word after them (DEVICES §1.1, §1.3)" {
    // The window is 1280×1024, and 1280×800 with -2004, whose screen is at
    // 0x400. The dummy video driver's display is 1024×768, too small for
    // either, so each opens scaled down to fit it, to 960×768 and
    // 1024×640.
    const cases = [_]struct { size: frame.Size, base: u32, lines: c_int, shown: [2]c_int }{
        .{ .size = frame.size_full, .base = 0xFFFF_0000, .lines = 1024, .shown = .{ 960, 768 } },
        .{ .size = frame.size_2004, .base = 0x400, .lines = 800, .shown = .{ 1024, 640 } },
    };
    for (cases) |case| {
        // SDL's dummy video driver needs no display. SDL_Quit, in close,
        // forgets the hint, so each window sets it.
        _ = c.SDL_SetHintWithPriority(c.SDL_HINT_VIDEO_DRIVER, "dummy", c.SDL_HINT_OVERRIDE);
        var cpu = Cpu.init(testing.allocator);
        defer cpu.deinit();
        // White on white in all the words of the full screen, in each
        // mode. With -2004, the words after its rows are the program's,
        // and must not show.
        for (0..frame.hires_words) |i| try cpu.write(case.base + @as(u32, @intCast(i)), 0xFFFF_FF22);
        var w: Window = undefined;
        try w.open(testing.allocator, false, case.size, null);
        defer w.close(testing.allocator);
        var width: c_int = 0;
        var height: c_int = 0;
        try testing.expect(c.SDL_GetWindowSize(w.window, &width, &height));
        try testing.expectEqual(case.shown, [2]c_int{ width, height });
        // The frame keeps the window's full size, which SDL scales.
        var lw: c_int = 0;
        var lh: c_int = 0;
        try testing.expect(c.SDL_GetRenderLogicalPresentation(w.renderer, &lw, &lh, null));
        try testing.expectEqual([2]c_int{ 1280, case.lines }, [2]c_int{ lw, lh });
        // In the bitmap mode, the bytes of those words are white too, and
        // so are the 4 bits of the high-resolution mode. Color 0, of the
        // frame after the rows, stays black.
        for ([_]u32{ 0x22, 0xFF, 0x2, 0xF }) |v| try cpu.write(cpu_.palette + v, 0xFF_FFFF);
        for ([_]u32{ 0, cpu_.mode_chunky, cpu_.mode_bitmap, cpu_.mode_hires }) |mode| {
            try cpu.write(cpu_.screen_mode, mode);
            w.redraw(&cpu, case.base, true);
            // The frame is black after the rows of the size.
            try testing.expect(whiteAbove(&w.frame, @intCast(case.lines)));
            // And the window shows the lines before that, scaled, with its
            // last row at its bottom edge.
            const shot: *c.SDL_Surface = c.SDL_RenderReadPixels(w.renderer, null) orelse return sdlError("SDL_RenderReadPixels");
            defer c.SDL_DestroySurface(shot);
            try testing.expectEqual(width, shot.w);
            try testing.expectEqual(height, shot.h);
            for ([_]c_int{ 0, width - 1 }) |x| {
                for ([_]c_int{ 0, height - 1 }) |y| try testing.expectEqual(0xFFFFFF, try colorAt(shot, x, y));
            }
        }
        // The sprites over each mode (DEVICES §13): sprite 0 at (0, 0), all
        // of color 1, red, covers 64×64 of the frame at its top left, and
        // the rest stays white. Without bit 8, the sprites go.
        for (0..128) |i| try cpu.write(cpu_.sprite_bitmaps + @as(u32, @intCast(i)), 0x1111_1111);
        try cpu.write(cpu_.sprite_palettes + 1, 0xFF_0000);
        try cpu.write(cpu_.sprites + 1, cpu_.sprite_show);
        for ([_]u32{ 0, cpu_.mode_chunky, cpu_.mode_bitmap, cpu_.mode_hires }) |mode| {
            for ([_]bool{ true, false }) |on| {
                try cpu.write(cpu_.screen_mode, mode | if (on) cpu_.mode_sprites else 0);
                w.redraw(&cpu, case.base, true);
                try testing.expect(whiteAbove(&w.frame, @intCast(case.lines)));
                const shot: *c.SDL_Surface = c.SDL_RenderReadPixels(w.renderer, null) orelse return sdlError("SDL_RenderReadPixels");
                defer c.SDL_DestroySurface(shot);
                try testing.expectEqual(@as(u32, if (on) 0xFF0000 else 0xFFFFFF), try colorAt(shot, 0, 0));
                try testing.expectEqual(0xFFFFFF, try colorAt(shot, width - 1, height - 1));
                try testing.expectEqual(0xFFFFFF, try colorAt(shot, @divTrunc(width, 2), 0));
            }
        }
    }
}
