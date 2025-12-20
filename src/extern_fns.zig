const constants = @import("constants.zig");
const std = @import("std");
const allocator = @import("allocator.zig").allocator;

pub extern fn send_msg(data: *const [constants.HASHED_PUBKEY + constants.FULL_BLOCK_SIZE]u8) void;
pub extern fn append_sending_msg(hex_id: *const [2 * 32]u8, content_ptr: [*]const u8, content_len: usize) void;
pub extern fn mark_sending_msg_as_waiting_for_confirmation(hex_id: *const [2 * 32]u8) void;
///Move from "waiting for receipt confirmation" to "messages sent and successfully received by the other peer"
pub extern fn mark_waiting_for_confirmation_msg_as_received(hex_id: *const [2 * 32]u8) void;
pub extern fn append_msg(is_from_me: bool, content_ptr: [*]const u8, content_len: usize) void;
pub extern fn update_last_time_online() void;

pub fn random_bytes(buf: []u8) void {
    //The random_bytes functions only needs to be implemented for WASM
    if (@import("builtin").target.cpu.arch.isWasm()) {
        @extern(*const fn (ptr: [*]u8, len: usize) callconv(.c) void, .{ .name = "randombytes" })(buf.ptr, buf.len);
    } else std.crypto.random.bytes(buf);
}

///in seconds
pub fn get_timestamp() i64 {
    return if (@import("builtin").cpu.arch.isWasm())
        @extern(*const fn () callconv(.c) i64, .{ .name = "get_timestamp" })()
    else
        std.time.timestamp();
}

pub fn print_error(comptime fmt: []const u8, args: anytype) void {
    if (@import("builtin").cpu.arch.isWasm()) {
        const data_str = std.fmt.allocPrint(allocator, fmt, args) catch return;
        defer allocator.free(data_str);
        @extern(*const fn (ptr: [*]u8, len: usize) callconv(.c) void, .{ .name = "print_error" })(data_str.ptr, data_str.len);
    } else std.log.err(fmt, args);
}
