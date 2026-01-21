const std = @import("std");
const utils = @import("utils.zig");

pub const HttpVersion = enum {
    @"HTTP/1.1",

    const Self = @This();

    pub fn parse(input: std.net.Stream) !Self {
        const expected = @tagName(HttpVersion.@"HTTP/1.1");
        var got: [expected.len]u8 = undefined;
        try utils.readNoEof(input, &got);

        if (!std.mem.eql(u8, expected, &got)) return error.InvalidHttpVersion;
        return HttpVersion.@"HTTP/1.1";
    }
};
