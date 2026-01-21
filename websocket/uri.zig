const std = @import("std");
const utils = @import("utils.zig");

pub const Uri = enum(u8) {
    Root = '/',

    const Self = @This();

    pub fn parse(input: std.net.Stream) !Self {
        var c: [1]u8 = undefined;
        try utils.readNoEof(input, &c);
        if (c[0] != '/') return error.InvalidURI;
        return Self.Root;
    }
};
