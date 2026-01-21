const HttpVersion = @import("version.zig").HttpVersion;
const Method = @import("method.zig").Method;
const std = @import("std");
const Reader = @import("reader.zig");
const Uri = @import("uri.zig").Uri;
const utils = @import("utils.zig");

pub const Request = struct {
    method: Method,
    uri: Uri,
    version: HttpVersion,
    headers: std.StringHashMap([]const u8),
    body: void,

    const Self = @This();

    pub fn parse(input: std.net.Stream, allocator: std.mem.Allocator) !Self {
        const method = try Method.parse(input);
        try Self.read_whitespace(input);
        const uri = try Uri.parse(input);
        try Self.read_whitespace(input);
        const version = try HttpVersion.parse(input);
        try Self.read_crlf(input);

        var headers = std.StringHashMap([]const u8).init(allocator);

        while (true) {
            const header = (try Self.parse_header(input, allocator)) orelse break;

            const entry = try headers.getOrPut(header.name);
            if (entry.found_existing) return error.DupplicateHeader;
            entry.value_ptr.* = header.value;
        }
        if (!std.mem.eql(u8, headers.get("content-length") orelse "0", "0")) return error.InvalidLength;

        const req = Self{
            .method = method,
            .uri = uri,
            .version = version,
            .headers = headers,
            .body = {},
        };

        return req;
    }

    fn read_whitespace(input: std.net.Stream) !void {
        var byte: [1]u8 = undefined;
        try utils.readNoEof(input, &byte);
        if (byte[0] != ' ') return error.ExpectedWhitespace;
    }

    fn read_crlf(input: std.net.Stream) !void {
        var bytes: [2]u8 = undefined;
        try utils.readNoEof(input, &bytes);
        if ((bytes[0] == '\r' and bytes[1] == '\n') or (bytes[0] == '\n' and bytes[1] == '\r')) return;

        return error.ExpectedCRLF;
    }

    fn parse_header(input: std.net.Stream, allocator: std.mem.Allocator) !?struct { name: []u8, value: []u8 } {
        var header_name: []u8 = &.{};

        while (true) {
            var byte: [1]u8 = undefined;
            try utils.readNoEof(input, &byte);

            if (byte[0] == ':') {
                break;
            }

            if (header_name.len == 0) {
                if (byte[0] == '\r' or byte[0] == '\n') {
                    try utils.readNoEof(input, &byte);
                    return null;
                }
            }

            header_name = try allocator.realloc(header_name, header_name.len + 1);
            header_name[header_name.len - 1] = std.ascii.toLower(byte[0]);
            continue;
        }

        var header_value: []u8 = try allocator.alloc(u8, 1);
        try utils.readNoEof(input, header_value);
        if (header_value[0] == ' ') {
            try utils.readNoEof(input, header_value);
        }

        while (true) {
            var byte: [1]u8 = undefined;
            try utils.readNoEof(input, &byte);
            if (byte[0] == '\r' or byte[0] == '\n') {
                try utils.readNoEof(input, &byte);
                break;
            }

            header_value = try allocator.realloc(header_value, header_value.len + 1);
            header_value[header_value.len - 1] = byte[0];
        }

        return .{
            .name = header_name,
            .value = header_value,
        };
    }
};
