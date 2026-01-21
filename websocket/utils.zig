const std = @import("std");

pub fn readNoEof(stream: std.net.Stream, buf: []u8) !void {
    var buf_mut = buf;

    while (buf_mut.len > 0) {
        const n = try stream.read(buf_mut);
        if (n == 0) return error.EOF;
        buf_mut = buf_mut[n..];
    }
}
