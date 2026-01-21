const std = @import("std");
const Reader = @import("reader.zig");
const utils = @import("utils.zig");

pub const Method = enum {
    get,

    const Self = @This();

    pub fn parse(input: std.net.Stream) !Self {
        var method: [3]u8 = undefined;
        try utils.readNoEof(input, &method);

        std.log.info("Method = {s}\n", .{method});

        for (&method) |*c| {
            c.* = std.ascii.toLower(c.*);
        }
        if (!std.mem.eql(u8, &method, "get")) return error.InvalidMethod;

        return Self.get;
    }
};
