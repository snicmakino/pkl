const std = @import("std");

pub const Process = struct {
    pid: i32,
    name: []const u8,
    cmdline: []const u8,
};

pub fn filterProcesses(allocator: std.mem.Allocator, processes: []const Process, keyword: []const u8) ![]const Process {
    var list: std.ArrayList(Process) = .empty;
    for (processes) |p| {
        if (keyword.len == 0 or std.mem.indexOf(u8, p.name, keyword) != null or std.mem.indexOf(u8, p.cmdline, keyword) != null) {
            try list.append(allocator, p);
        }
    }
    return list.toOwnedSlice(allocator);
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
