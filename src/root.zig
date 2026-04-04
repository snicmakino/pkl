const std = @import("std");

pub const Process = struct {
    pid: i32,
    name: []const u8,
    cmdline: []const u8,

    pub fn deinit(self: Process, allocator: std.mem.Allocator) void {
        allocator.free(self.name);
        allocator.free(self.cmdline);
    }
};

pub fn getProcesses(allocator: std.mem.Allocator, io: std.Io) ![]const Process {
    const dir = try std.Io.Dir.openDirAbsolute(io, "/proc", .{ .iterate = true });
    defer dir.close(io);

    var it = dir.iterate();
    var list: std.ArrayList(Process) = .empty;

    while (try it.next(io)) |entry| {
        const pid = std.fmt.parseInt(i32, entry.name, 10) catch continue;
        if (entry.kind == std.Io.File.Kind.directory) {
            var pid_dir = try dir.openDir(io, entry.name, .{});
            defer pid_dir.close(io);

            const comm = try pid_dir.openFile(io, "comm", .{ .mode = .read_only });
            defer comm.close(io);
            var commBuffer: [4096]u8 = undefined;
            var commReader = comm.readerStreaming(io, &commBuffer);
            const commContent = try commReader.interface.allocRemaining(allocator, .unlimited);

            const cmdline = try pid_dir.openFile(io, "cmdline", .{ .mode = .read_only });
            defer cmdline.close(io);
            var cmdlineBuffer: [4096]u8 = undefined;
            var cmdlineReader = cmdline.readerStreaming(io, &cmdlineBuffer);
            const cmdlineContent = try cmdlineReader.interface.allocRemaining(allocator, .unlimited);

            try list.append(allocator, Process{
                .pid = pid,
                .name = commContent,
                .cmdline = cmdlineContent,
            });
        }
    }
    return list.toOwnedSlice(allocator);
}

pub fn filterProcesses(allocator: std.mem.Allocator, processes: []const Process, keyword: []const u8) ![]const Process {
    var list: std.ArrayList(Process) = .empty;
    for (processes) |p| {
        if (keyword.len == 0 or std.mem.indexOf(u8, p.name, keyword) != null or std.mem.indexOf(u8, p.cmdline, keyword) != null) {
            try list.append(allocator, p);
        }
    }
    return list.toOwnedSlice(allocator);
}

test "プロセス一覧を取得できる" {
    const allocator = std.testing.allocator;
    const io = std.testing.io;
    const result = try getProcesses(allocator, io);
    defer {
        for (result) |p| {
            p.deinit(allocator);
        }
        allocator.free(result);
    }

    try std.testing.expect(@as(usize, 0) < result.len);
    for (result) |p| {
        try std.testing.expect(@as(usize, 0) < p.name.len);
        try std.testing.expect(@as(i32, 0) < p.pid);
    }
}

test "キーワードに一致するプロセスだけが返される" {
    const allocator = std.testing.allocator;
    const processes = [_]Process{
        .{ .pid = 1, .name = "nginx", .cmdline = "/usr/sbin/nginx" },
        .{ .pid = 2, .name = "node", .cmdline = "/usr/bin/node server.js" },
        .{ .pid = 3, .name = "nginx", .cmdline = "/usr/sbin/nginx worker" },
        .{ .pid = 4, .name = "postgres", .cmdline = "/usr/bin/postgres" },
    };

    const result = try filterProcesses(allocator, &processes, "nginx");
    defer allocator.free(result);

    try std.testing.expectEqual(@as(usize, 2), result.len);
    try std.testing.expectEqualStrings("nginx", result[0].name);
    try std.testing.expectEqualStrings("nginx", result[1].name);
}

test "キーワードが空の場合は全てのプロセスが返される" {
    const allocator = std.testing.allocator;
    const processes = [_]Process{
        .{ .pid = 1, .name = "nginx", .cmdline = "/usr/sbin/nginx" },
        .{ .pid = 2, .name = "node", .cmdline = "/usr/bin/node server.js" },
        .{ .pid = 3, .name = "nginx", .cmdline = "/usr/sbin/nginx worker" },
        .{ .pid = 4, .name = "postgres", .cmdline = "/usr/bin/postgres" },
    };

    const result = try filterProcesses(allocator, &processes, "");
    defer allocator.free(result);

    try std.testing.expectEqual(@as(usize, 4), result.len);
}

test "nameの部分一致でフィルタされる" {
    const allocator = std.testing.allocator;
    const processes = [_]Process{
        .{ .pid = 1, .name = "nginx", .cmdline = "/usr/sbin/nginx" },
        .{ .pid = 2, .name = "node", .cmdline = "/usr/bin/node server.js" },
        .{ .pid = 3, .name = "nginx", .cmdline = "/usr/sbin/nginx worker" },
        .{ .pid = 4, .name = "postgres", .cmdline = "/usr/bin/postgres" },
    };

    const result = try filterProcesses(allocator, &processes, "ngi");
    defer allocator.free(result);

    try std.testing.expectEqual(@as(usize, 2), result.len);
    try std.testing.expectEqualStrings("nginx", result[0].name);
    try std.testing.expectEqualStrings("nginx", result[1].name);
}

test "cmdlineの部分一致でフィルタされる" {
    const allocator = std.testing.allocator;
    const processes = [_]Process{
        .{ .pid = 1, .name = "nginx", .cmdline = "/usr/sbin/nginx" },
        .{ .pid = 2, .name = "node", .cmdline = "/usr/bin/node server.js" },
        .{ .pid = 3, .name = "nginx", .cmdline = "/usr/sbin/nginx worker" },
        .{ .pid = 4, .name = "postgres", .cmdline = "/usr/bin/postgres" },
    };

    const result = try filterProcesses(allocator, &processes, "server");
    defer allocator.free(result);

    try std.testing.expectEqual(@as(usize, 1), result.len);
    try std.testing.expectEqualStrings("/usr/bin/node server.js", result[0].cmdline);
}

test "一致するプロセスがない場合は空のリストが返される" {
    const allocator = std.testing.allocator;
    const processes = [_]Process{
        .{ .pid = 1, .name = "nginx", .cmdline = "/usr/sbin/nginx" },
        .{ .pid = 2, .name = "node", .cmdline = "/usr/bin/node server.js" },
        .{ .pid = 3, .name = "nginx", .cmdline = "/usr/sbin/nginx worker" },
        .{ .pid = 4, .name = "postgres", .cmdline = "/usr/bin/postgres" },
    };

    const result = try filterProcesses(allocator, &processes, "mysql");
    defer allocator.free(result);

    try std.testing.expectEqual(@as(usize, 0), result.len);
}
