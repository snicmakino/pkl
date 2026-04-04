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

    var stdout_buffer: [4096]u8 = undefined;
    var stdout_writer: std.Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const w = &stdout_writer.interface;

    try w.print("{s:<10} {s:<20} {s}\n", .{ "PID", "NAME", "CMDLINE" });
    try w.print("{s:<10} {s:<20} {s}\n", .{ "----------", "--------------------", "--------------------" });
    for (filtered) |p| {
        try w.print("{d:<10} {s:<20} {s}\n", .{ p.pid, p.name, p.cmdline });
    }
    try w.flush();
}
