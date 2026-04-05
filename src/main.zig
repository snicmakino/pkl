const std = @import("std");
const pkl = @import("pkl");

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const io = init.io;

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const keyword = if (args.len > 1) args[1] else "";

    const processes = try pkl.getProcesses(allocator, io);
    defer {
        for (processes) |p| {
            p.deinit(allocator);
        }
        allocator.free(processes);
    }

    const filtered = try pkl.filterProcesses(allocator, processes, keyword);
    defer allocator.free(filtered);

    if (filtered.len == 0) {
        var stdout_buffer: [4096]u8 = undefined;
        var stdout_writer: std.Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
        const w = &stdout_writer.interface;
        try w.print("一致するプロセスが見つかりませんでした\n", .{});
        try w.flush();
        return;
    }

    // ターミナルをraw modeに設定
    const stdin_handle = std.Io.File.stdin().handle;
    const original_termios = try std.posix.tcgetattr(stdin_handle);
    var raw = original_termios;
    raw.lflag.ECHO = false;
    raw.lflag.ICANON = false;
    raw.cc[@intFromEnum(std.posix.V.MIN)] = 1;
    raw.cc[@intFromEnum(std.posix.V.TIME)] = 0;
    try std.posix.tcsetattr(stdin_handle, .NOW, raw);
    defer std.posix.tcsetattr(stdin_handle, .NOW, original_termios) catch {};

    var stdout_buffer: [4096]u8 = undefined;
    var stdout_writer: std.Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const w = &stdout_writer.interface;

    var cursor: usize = 0;

    // 初回描画
    try drawList(w, filtered, cursor, false);

    // キー入力ループ
    while (true) {
        var stdin_buf: [1]u8 = undefined;
        const stdin_file = std.Io.File.stdin();
        const n = try stdin_file.readStreaming(io, &.{&stdin_buf});
        if (n == 0) break;

        switch (stdin_buf[0]) {
            'q' => break,
            '\x1b' => {
                // エスケープシーケンス（矢印キー）
                var seq: [2]u8 = undefined;
                _ = try stdin_file.readStreaming(io, &.{seq[0..1]});
                _ = try stdin_file.readStreaming(io, &.{seq[1..2]});
                if (seq[0] == '[') {
                    switch (seq[1]) {
                        'A' => { // ↑
                            if (cursor > 0) cursor -= 1;
                        },
                        'B' => { // ↓
                            if (cursor < filtered.len - 1) cursor += 1;
                        },
                        else => {},
                    }
                }
            },
            '\n', '\r' => {
                const selected = filtered[cursor];
                // カーソルをリストの下に移動
                try w.print("\x1b[{d}B", .{filtered.len - cursor});
                try w.print("\r\x1b[K", .{});
                try w.print("PID={d} {s} をkillしますか？ (y/n): ", .{ selected.pid, selected.name });
                try w.flush();

                // 確認入力を待つ
                var confirm_buf: [1]u8 = undefined;
                _ = try stdin_file.readStreaming(io, &.{&confirm_buf});
                if (confirm_buf[0] == 'y') {
                    pkl.killProcess(selected.pid) catch |err| {
                        try w.print("\nkill失敗: {}\n", .{err});
                        try w.flush();
                        return;
                    };
                    try w.print("\nPID={d} をkillしました\n", .{selected.pid});
                } else {
                    try w.print("\nキャンセルしました\n", .{});
                }
                try w.flush();
                return;
            },
            else => {},
        }

        // 再描画
        try drawList(w, filtered, cursor, true);
    }

    // 終了時：カーソルをリストの下に移動してクリーンアップ
    try w.print("\x1b[{d}B", .{filtered.len - cursor});
    try w.print("\r\x1b[K", .{});
    try w.flush();
}

fn drawList(w: *std.Io.Writer, processes: []const pkl.Process, cursor: usize, redraw: bool) !void {
    if (redraw and processes.len > 0) {
        try w.print("\x1b[{d}A\r", .{processes.len});
    }

    for (processes, 0..) |p, i| {
        const cmdline = truncate(p.cmdline, 50);
        if (i == cursor) {
            try w.print("\x1b[7m> {d:<8} {s:<20} {s}\x1b[0m\x1b[K\n", .{ p.pid, p.name, cmdline });
        } else {
            try w.print("  {d:<8} {s:<20} {s}\x1b[K\n", .{ p.pid, p.name, cmdline });
        }
    }
    try w.flush();
}

fn truncate(s: []const u8, max: usize) []const u8 {
    if (s.len <= max) return s;
    return s[0..max];
}
