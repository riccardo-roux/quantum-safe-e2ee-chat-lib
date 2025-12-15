const std = @import("std");
const utils = @import("src/utils.zig");
const constants = @import("src/constants.zig");

var GPA = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = GPA.allocator();

var LOCAL_ADDR = std.net.Address.parseIp6("::", constants.SERVER_PORT) catch @compileError("no");

pub const Client = struct {
    next_id: u32 = 0,
    mutex: std.Thread.Mutex = .{},
    connections: std.AutoHashMap(u32, std.net.Stream),

    const Self = @This();

    pub fn append(self: *Self, connection: std.net.Stream) !u32 {
        const id = self.next_id;
        self.next_id += 1;
        try self.connections.put(id, connection);

        return id;
    }

    pub fn remove(self: *Self, id: u32) void {
        _ = self.connections.remove(id);
    }

    pub fn broadcast(self: *Self, data: []const u8) !void {
        self.mutex.lock();
        defer self.mutex.unlock();

        var iterator = self.connections.valueIterator();

        while (iterator.next()) |stream| {
            stream.writeAll(data) catch {}; //TODO throw an error ?
        }
    }
};

const HashMapType = std.AutoHashMap([constants.DILITHIUM_PUBKEY_LEN]u8, Client);

var clients = HashMapType.init(allocator);

pub fn main() !void {
    var args = try std.process.argsWithAllocator(allocator);
    defer args.deinit();

    _ = args.next().?;

    if (args.next()) |str_port| {
        const port = try std.fmt.parseInt(u16, str_port, 10);
        LOCAL_ADDR.setPort(port);
    }

    var server = try LOCAL_ADDR.listen(.{ .reuse_address = true });

    while (true) {
        const client = try server.accept();

        _ = try std.Thread.spawn(.{}, handle_client, .{client.stream});
    }
}

fn append_client(pubkey: [constants.DILITHIUM_PUBKEY_LEN]u8, socket: std.net.Stream) !u32 {
    const entry = try clients.getOrPut(pubkey);
    if (!entry.found_existing) {
        entry.value_ptr.* = Client{ .connections = .init(allocator) };
    }
    return try entry.value_ptr.append(socket);
}

fn remove_client(pubkey: [constants.DILITHIUM_PUBKEY_LEN]u8, id: u32) void {
    const ptr = clients.getPtr(pubkey) orelse return;

    ptr.remove(id);

    if (ptr.connections.count() == 0) {
        ptr.connections.deinit();
        _ = clients.remove(pubkey);
    }
}

fn handle_client(socket: std.net.Stream) void {
    var pubkey: [constants.DILITHIUM_PUBKEY_LEN]u8 = undefined;

    utils.readStreamNoEof(socket, &pubkey) catch |err| {
        std.log.err("Error while reading from client : {}", .{err});
        return;
    };

    const id = append_client(pubkey, socket) catch |err| {
        std.log.err("Error while trying to append client : {}", .{err});
        return;
    };

    defer remove_client(pubkey, id);

    var target_id: [constants.DILITHIUM_PUBKEY_LEN]u8 = undefined;

    var full_block: [constants.FULL_BLOCK_SIZE]u8 = undefined;

    while (true) {
        utils.readStreamNoEof(socket, &target_id) catch break;

        utils.readStreamNoEof(socket, @ptrCast(&full_block)) catch break;

        const client_ptr = clients.getPtr(target_id) orelse {
            std.log.info("{s} tried to send a message to offline {s}, continuing...", .{ std.fmt.bytesToHex(&pubkey, .lower), std.fmt.bytesToHex(&target_id, .lower) });
            continue;
        };

        client_ptr.broadcast(@ptrCast(&full_block)) catch break;

        std.log.info("New message from {s} to {s}\n", .{ std.fmt.bytesToHex(&pubkey, .lower), std.fmt.bytesToHex(&target_id, .lower) });
    }
}
