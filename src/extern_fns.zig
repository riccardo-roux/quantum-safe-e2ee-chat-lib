const constants = @import("constants.zig");

pub extern fn send_hi(pubkey: *const [constants.HASHED_PUBKEY]u8) void;
pub extern fn send_msg(data: *const [constants.HASHED_PUBKEY + constants.FULL_BLOCK_SIZE]u8) void;
pub extern fn append_sending_msg(id: *const [32]u8, content_ptr: [*]const u8, content_len: usize) void;
pub extern fn mark_sending_msg_as_waiting_for_confirmation(id: *const [32]u8) void;
///Move from "waiting for receipt confirmation" to "messages sent and successfully received by the other peer"
pub extern fn mark_waiting_for_confirmation_msg_as_received(id: *const [32]u8) void;
pub extern fn append_msg(is_from_me: bool, content_ptr: [*]const u8, content_len: usize) void;
pub extern fn update_last_time_online() void;
pub extern fn random_bytes(ptr: [*]u8, len: usize) void;
///in seconds
pub extern fn get_timestamp() i64;
