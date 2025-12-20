const state = @import("state.zig");
const std = @import("std");
const listen_mod = @import("listen.zig");
const keyfile_mod = @import("keyfile.zig");
const constants = @import("constants.zig");
const extern_fns = @import("extern_fns.zig");
const crypto = @import("crypto.zig");
const message_mod = @import("message.zig");
const allocator = @import("allocator.zig").allocator;

comptime {
    _ = @import("constants_test.zig");
}

pub export fn alloc(len: usize) [*]u8 {
    //TODO perhaps handle that better, but it should probably crash if it happens anyway
    const slice = allocator.alloc(u8, len) catch unreachable;
    return slice.ptr;
}

pub export fn free(ptr: [*]u8, len: usize) void {
    allocator.free(ptr[0..len]);
}

///Returns 0 on success
pub export fn generate_keyfile_content(password_ptr: [*]const u8, password_len: usize, keyfile_content_out: *[keyfile_mod.KEYFILE_LEN]u8) u8 {
    keyfile_mod.generate_root_file(password_ptr[0..password_len], keyfile_content_out) catch |e| {
        extern_fns.print_error("Error generating root file : {}", .{e});
        return 1;
    };

    return 0;
}

///**WARNING : Must send the hashed pubkey to the server just after connecting and before any other function that would send data to the server**
///
///Returns 0 on success
pub export fn init_everything(keyfile_content: *const [keyfile_mod.KEYFILE_LEN]u8, keyfile_password_ptr: [*]const u8, keyfile_password_len: usize, my_hex_pubkey_out: *[crypto.Pubkey.LENGTH * 2]u8, my_hashed_pubkey: *[32]u8) u8 {
    if (state.app_state != null) {
        extern_fns.print_error("Invalid state", .{});
        return 1;
    }

    const keypair = keyfile_mod.get_keypair_from_keyfile(keyfile_content, keyfile_password_ptr[0..keyfile_password_len]) catch |e| {
        extern_fns.print_error("Error getting keypair from keyfile : {}", .{e});
        return 1;
    };

    var new_state = state.State{
        .keypair = keypair,
        .target = null,
        .my_pubkey = keypair.pubkey().to_bytes().*,
        .hashed_target = undefined,
    };

    std.crypto.hash.sha3.Sha3_256.hash(&new_state.my_pubkey, my_hashed_pubkey, .{});

    my_hex_pubkey_out.* = std.fmt.bytesToHex(&new_state.my_pubkey, .lower);

    state.app_state = new_state;

    return 0;
}

pub export fn set_target(hex_target_id: *const [crypto.Pubkey.LENGTH * 2]u8) u8 {
    var target_id: [crypto.Pubkey.LENGTH]u8 = undefined;
    _ = std.fmt.hexToBytes(&target_id, hex_target_id) catch |e| {
        extern_fns.print_error("Invalid hex target id to set : {}", .{e});
        return 1;
    };

    state.app_state.?.target = crypto.Pubkey.init(&target_id).*;

    std.crypto.hash.sha3.Sha3_256.hash(&target_id, &state.app_state.?.hashed_target, .{});

    return 0;
}

///Returns 0 on success
pub export fn handleMessageToSend(txt_ptr: [*]const u8, txt_len: usize) u8 {
    var id: [32]u8 = undefined;
    extern_fns.random_bytes(&id);

    const hex_id = std.fmt.bytesToHex(&id, .lower);

    extern_fns.append_sending_msg(&hex_id, txt_ptr, txt_len);

    {
        const res = resend_msg(&hex_id, txt_ptr, txt_len);
        if (res != 0) return res;
    }

    extern_fns.mark_sending_msg_as_waiting_for_confirmation(&hex_id);

    return 0;
}

///TO CALL REGULARLY
///
/// Returns 0 on success
pub export fn send_fake_message_err() u8 {
    var plaintext = message_mod.MessagePlaintext.init_empty();
    plaintext.full_sign_encrypt_send() catch |e| {
        extern_fns.print_error("Error sending empty message : {}", .{e});
        return 1;
    };

    return 0;
}

/// Resend the message
///
/// If already received, the other peer will simply send a new receipt confirmation, without displaying it again
pub export fn resend_msg(hex_id: *const [2 * 32]u8, txt_ptr: [*]const u8, txt_len: usize) u8 {
    var id: [32]u8 = undefined;
    _ = std.fmt.hexToBytes(&id, hex_id) catch |e| {
        extern_fns.print_error("Error while trying to resend message : invalid hex id : {}", .{e});
        return 1;
    };

    message_mod.MessagePlaintext.full_sign_encrypt_send_text(txt_ptr[0..txt_len], id) catch |e| {
        extern_fns.print_error("Error while trying to sign, encrypt and send text : {}", .{e});
        return 1;
    };

    return 0;
}

pub export fn handle_msg(ciphertext: *const [constants.FULL_BLOCK_SIZE]u8) u8 {
    listen_mod.handle_new_msg(ciphertext) catch |e| {
        extern_fns.print_error("Error while trying to handle new msg : {}", .{e});
        return 1;
    };

    return 0;
}
