const std = @import("std");
const utils = @import("websocket/utils.zig");
const constants = @import("src/constants.zig");
const websocket_mod = @import("websocket/websocket.zig");

var GPA = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = GPA.allocator();

var LOCAL_ADDR = std.net.Address.parseIp6("::", constants.SERVER_PORT) catch @compileError("no");
var LOCAL_WS_ADDR = std.net.Address.parseIp6("::", constants.WS_SERVER_PORT) catch @compileError("no");

const WebSocket = struct {
    _stream: std.net.Stream,

    const Self = @This();

    pub fn send_message(self: Self, data: []const u8) !void {
        try websocket_mod.send_binary_websocket_message(self._stream, data);
    }

    pub fn read_message(self: Self, out: []u8) !void {
        try websocket_mod.receive_binary_websocket_message(self._stream, out);
    }
};

pub const AnyStream = union(enum) {
    raw: std.net.Stream,
    ws: WebSocket,

    pub fn send(self: @This(), data: []const u8) !void {
        switch (self) {
            .raw => |raw_stream| try raw_stream.writeAll(data),
            .ws => |ws_stream| try ws_stream.send_message(data),
        }
    }

    pub fn read(self: @This(), out: []u8) !void {
        switch (self) {
            .raw => |raw_stream| try utils.readNoEof(raw_stream, out),
            .ws => |ws_stream| try ws_stream.read_message(out),
        }
    }
};

pub const Client = struct {
    next_id: u32 = 0,
    mutex: std.Thread.Mutex = .{},
    connections: std.AutoHashMap(u32, AnyStream),

    const Self = @This();

    pub fn append(self: *Self, connection: AnyStream) !u32 {
        const id = self.next_id;
        self.next_id += 1;
        try self.connections.put(id, connection);

        return id;
    }

    pub fn remove(self: *Self, id: u32) void {
        _ = self.connections.remove(id);
    }

    pub fn broadcast(self: *Self, data: []const u8) void {
        self.mutex.lock();
        defer self.mutex.unlock();

        var iterator = self.connections.valueIterator();

        while (iterator.next()) |stream| {
            stream.send(data) catch {}; //TODO throw an error ?
        }
    }
};

const HashMapType = std.AutoHashMap([constants.HASHED_PUBKEY]u8, Client);

var clients = HashMapType.init(allocator);

pub fn main() !void {
    var args = try std.process.argsWithAllocator(allocator);
    defer args.deinit();

    _ = args.next().?;

    if (args.next()) |str_port| {
        const port = try std.fmt.parseInt(u16, str_port, 10);
        LOCAL_ADDR.setPort(port);
    }

    _ = try std.Thread.spawn(.{}, handle_ws_server, .{});

    var server = LOCAL_ADDR.listen(.{ .reuse_address = true }) catch |e| {
        std.log.err("{}", .{e});
        std.process.exit(1);
    };

    std.log.info("Server listening on 0.0.0.0:{d}", .{LOCAL_ADDR.getPort()});

    while (true) {
        const client = try server.accept();

        _ = try std.Thread.spawn(.{}, handle_client, .{AnyStream{ .raw = client.stream }});
    }
}

fn handle_ws_server() noreturn {
    var ws_server = LOCAL_WS_ADDR.listen(.{ .reuse_address = true }) catch |e| {
        std.log.err("{}", .{e});
        std.process.exit(2);
    };

    std.log.info("WS server listening on 0.0.0.0:{d}", .{LOCAL_WS_ADDR.getPort()});

    while (true) {
        const client = ws_server.accept() catch |err| {
            std.log.err("Error accepting client : {}", .{err});
            continue;
        };

        const stream = websocket_mod.handle_ws_http_req(client, allocator) catch |err| {
            std.log.err("Error handling WS HTTP request : {}", .{err});
            continue;
        };

        _ = std.Thread.spawn(.{}, handle_client, .{AnyStream{ .ws = WebSocket{ ._stream = stream } }}) catch |e| {
            std.log.err("Error while spawning thread : {}", .{e});
        };
    }
}

fn handle_ws_conn(conn: std.net.Stream) void {
    const ws_conn = try websocket_mod.handle_ws_http_req(conn, std.heap.page_allocator);

    handle_client(.{ .ws = ws_conn });
}

fn append_client(pubkey: [constants.HASHED_PUBKEY]u8, socket: AnyStream) !u32 {
    const entry = try clients.getOrPut(pubkey);
    if (!entry.found_existing) {
        entry.value_ptr.* = Client{ .connections = .init(allocator) };
    }
    return try entry.value_ptr.append(socket);
}

fn remove_client(pubkey: [constants.HASHED_PUBKEY]u8, id: u32) void {
    const ptr = clients.getPtr(pubkey) orelse return;

    ptr.remove(id);

    if (ptr.connections.count() == 0) {
        ptr.connections.deinit();
        _ = clients.remove(pubkey);
    }
}

fn handle_client(socket: AnyStream) void {
    var pubkey: [constants.HASHED_PUBKEY]u8 = undefined;

    socket.read(&pubkey) catch |err| {
        std.log.err("Error while reading from client : {}", .{err});
        return;
    };

    const id = append_client(pubkey, socket) catch |err| {
        std.log.err("Error while trying to append client : {}", .{err});
        return;
    };

    defer remove_client(pubkey, id);

    var target_id_and_full_block: [constants.HASHED_PUBKEY + constants.FULL_BLOCK_SIZE]u8 = undefined;

    const target_id = target_id_and_full_block[0..constants.HASHED_PUBKEY];

    const full_block = target_id_and_full_block[constants.HASHED_PUBKEY..];

    while (true) {
        socket.read(&target_id_and_full_block) catch break;

        const client_ptr = clients.getPtr(target_id.*) orelse {
            std.log.info("{s} tried to send a message to offline {s}, continuing...", .{ std.fmt.bytesToHex(&pubkey, .lower), std.fmt.bytesToHex(target_id, .lower) });
            continue;
        };

        client_ptr.broadcast(@ptrCast(full_block));

        std.log.info("New message from {s} to {s}\n", .{ std.fmt.bytesToHex(&pubkey, .lower), std.fmt.bytesToHex(target_id, .lower) });
    }
}
