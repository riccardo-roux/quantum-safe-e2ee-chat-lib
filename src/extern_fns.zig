const constants = @import("constants.zig");

pub extern fn send_hi(pubkey: *const [constants.DILITHIUM_PUBKEY_LEN]u8) void;
pub extern fn send_msg(data: *const [constants.DILITHIUM_PUBKEY_LEN + constants.FULL_BLOCK_SIZE]u8) void;
