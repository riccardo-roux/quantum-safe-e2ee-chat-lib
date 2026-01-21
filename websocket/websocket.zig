const std = @import("std");
const http = @import("./http.zig");
const utils = @import("utils.zig");

pub fn handle_ws_http_req(conn: std.net.Server.Connection, allocator: std.mem.Allocator) !std.net.Stream {
    const http_req = try http.Request.parse(conn.stream, allocator);

    var encoded_nonce: [ws_nonce_len]u8 = undefined;

    {
        const host_header = http_req.headers.get("host") orelse return error.HostHeaderMissing;
        _ = host_header;
        //TODO check the host header

        const upgrade = http_req.headers.get("upgrade") orelse return error.UpgradeHeaderMissing;
        const upgrade_lower = try allocator.alloc(u8, upgrade.len);
        defer allocator.free(upgrade_lower);
        for (upgrade_lower, upgrade) |*lower, old| {
            lower.* = std.ascii.toLower(old);
        }
        if (!std.mem.containsAtLeast(u8, upgrade_lower, 1, "websocket")) return error.InvalidUpgradeHeader;

        const connection = http_req.headers.get("connection") orelse return error.ConnectionHeaderMissing;
        const connection_lower = try allocator.alloc(u8, connection.len);
        defer allocator.free(connection_lower);
        for (connection_lower, connection) |*lower, old| {
            lower.* = std.ascii.toLower(old);
        }
        if (!std.mem.containsAtLeast(u8, connection_lower, 1, "upgrade")) return error.InvalidConnectionHeader;

        const encoded_nonce_slice = http_req.headers.get("sec-websocket-key") orelse return error.WebSocketKeyHeaderMissing;
        @memcpy(&encoded_nonce, encoded_nonce_slice);

        //WS version
        {
            const unparsed = http_req.headers.get("sec-websocket-version") orelse return error.WSVersionHeaderMissing;
            const parsed = try std.fmt.parseInt(u8, unparsed, 10);
            if (parsed != 13) return error.InvalidWSVersion;
        }

        //TODO check the `origin` header, if present

        //TODO perhaps use the `Sec-WebSocket-Protocol` and `Sec-WebSocket-Extensions` headers, but probably useless
    }

    // ------ Response ------
    try send_res(conn.stream, &encoded_nonce);

    return conn.stream;
}

pub fn send_binary_websocket_message(stream: std.net.Stream, data: []const u8) !void {
    // var writer = stream.writer(&.{}).interface;
    try stream.writeAll(&.{FIRST_BYTE}); // is the last part (because there is no fragmentation)

    var mask_and_payload_len: u8 = 0b0000_0000;
    switch (data.len) {
        0...125 => |n| {
            mask_and_payload_len |= @intCast(n);
            try stream.writeAll(&.{mask_and_payload_len});
        },
        126...(std.math.pow(usize, 2, 16) - 1) => |n| {
            mask_and_payload_len |= 126;
            try stream.writeAll(&.{mask_and_payload_len});
            var int: [2]u8 = undefined;
            std.mem.writeInt(u16, &int, @intCast(n), .big);
            try stream.writeAll(&int);
        },
        else => |n| {
            mask_and_payload_len |= 127;
            try stream.writeAll(&.{mask_and_payload_len});
            var int: [8]u8 = undefined;
            std.mem.writeInt(u64, &int, n, .big);
            try stream.writeAll(&int);
        },
    }

    try stream.writeAll(data);
}

pub fn receive_binary_websocket_message(stream: std.net.Stream, out: []u8) !void {
    {
        var first_byte: [1]u8 = undefined;
        try utils.readNoEof(stream, &first_byte);
        if (first_byte[0] != FIRST_BYTE) {
            std.log.err("Invalid first WS byte: expected {b}, got {b}", .{ FIRST_BYTE, first_byte[0] });
            return error.InvalidFirstWSByte;
        }
    }

    const payload_length: u64 = blk: {
        var mask_and_len: [1]u8 = undefined;
        try utils.readNoEof(stream, &mask_and_len);
        if (mask_and_len[0] & 0b1000_0000 != 0b1000_0000) return error.MissingMask;
        mask_and_len[0] &= ~(@as(u8, 0b1000_0000));

        switch (@as(u7, @intCast(mask_and_len[0]))) {
            0...125 => |n| break :blk n,
            126 => {
                var actual_length: [2]u8 = undefined;
                try utils.readNoEof(stream, &actual_length);
                break :blk std.mem.readInt(u16, &actual_length, .big);
            },
            127 => {
                var actual_length: [8]u8 = undefined;
                try utils.readNoEof(stream, &actual_length);
                break :blk std.mem.readInt(u64, &actual_length, .big);
            },
        }
    };

    if (payload_length != out.len) {
        return error.WrongPayloadLength;
    }

    var masking_key: [4]u8 = undefined;
    try utils.readNoEof(stream, &masking_key);

    try utils.readNoEof(stream, out);

    for (0..payload_length) |i| {
        out[i] ^= masking_key[i % 4];
    }
}

const magic_string = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const ws_nonce_len = std.base64.standard.Encoder.calcSize(16);

const FIRST_BYTE = 0b1000_0010; //= binary data
const CLOSE_FIRST_BYTE = 0x88;

fn send_res(stream: std.net.Stream, encoded_nonce: *[ws_nonce_len]u8) !void {
    // var writer = stream.writer(&.{}).interface;
    try stream.writeAll("HTTP/1.1 101 Switching Protocols\r\n");
    try stream.writeAll("Upgrade: websocket\r\n");
    try stream.writeAll("Connection: Upgrade\r\n");

    const Sha1 = std.crypto.hash.Sha1;
    var ws_accept: [ws_nonce_len + magic_string.len]u8 = undefined;
    @memcpy(ws_accept[0..ws_nonce_len], encoded_nonce);
    @memcpy(ws_accept[ws_nonce_len..], magic_string);
    var out: [Sha1.digest_length]u8 = undefined;
    Sha1.hash(&ws_accept, &out, .{});

    var final_base64_accept: [std.base64.standard.Encoder.calcSize(out.len)]u8 = undefined;
    const base64_accept_slice = std.base64.standard.Encoder.encode(&final_base64_accept, &out);
    std.debug.assert(final_base64_accept.len == base64_accept_slice.len);

    try stream.writeAll("Sec-WebSocket-Accept: ");
    try stream.writeAll(&final_base64_accept);
    try stream.writeAll("\r\n\r\n");
}
