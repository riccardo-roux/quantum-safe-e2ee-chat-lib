data: std.net.Stream,
read_count: usize,

const std = @import("std");

const Self = @This();

pub fn init(stream: std.net.Stream) Self {
    return .{
        .data = stream,
        .read_count = 0,
    };
}

pub fn read(self: *Self, size: usize) ?[]const u8 {
    // try self.handle_eof(size);
    const data = self.data[self.read_count .. self.read_count + size];
    self.read_count += size;
    return data;
}

pub fn read_byte(self: *Self) ?u8 {
    try self.handle_eof(1);

    const byte = self.data[self.read_count];
    self.read_count += 1;
    return byte;
}

pub fn seek_byte(self: Self) ?u8 {
    self.handle_eof(1) catch return null;

    return self.data[self.read_count];
}

pub fn read_into(self: *Self, output: []u8) !void {
    try self.handle_eof(output.len);

    @memcpy(output, self.data[self.read_count .. self.read_count + output.len]);

    self.read_count += output.len;
}

pub fn read_whitespace(self: *Self) !void {
    const byte = self.read_byte() orelse return error.UnexpectedEOF;
    if (byte != ' ') return error.ExpectedWhitespace;
}

pub fn read_crlf(self: *Self) !void {
    const b1 = self.read_byte() orelse return error.UnexpectedEOF;
    const b2 = self.read_byte() orelse return error.UnexpectedEOF;

    if ((b1 == '\r' and b2 == '\n') or (b1 == '\n' and b2 == '\r')) return;

    return error.ExpectedCRLF;
}
