const state = @import("state.zig");
const std = @import("std");
const listen_mod = @import("listen.zig");
const keyfile_mod = @import("keyfile.zig");
const constants = @import("constants.zig");
const extern_fns = @import("extern_fns.zig");
const crypto = @import("crypto.zig");
const message_mod = @import("message.zig");
const allocator = @import("allocator.zig").allocator;

pub export fn alloc(len: usize) [*]u8 {
    //TODO perhaps handle that better, but it should probably crash if it happens anyway
    const slice = allocator.alloc(u8, len) catch undefined;
    return slice.ptr;
}

pub export fn free(ptr: [*]u8, len: usize) void {
    allocator.free(ptr[0..len]);
}

///Returns 0 on success
pub export fn generate_keyfile_content(password_ptr: [*]const u8, password_len: usize, keyfile_content_out: *[keyfile_mod.KEYFILE_LEN]u8) u8 {
    keyfile_mod.generate_root_file(password_ptr[0..password_len], keyfile_content_out) catch return 1;

    return 0;
}

///Returns 0 on success
pub export fn init_everything(keyfile_content: *const [keyfile_mod.KEYFILE_LEN]u8, keyfile_password_ptr: [*]const u8, keyfile_password_len: usize, target_id: *const [crypto.Pubkey.LENGTH]u8, my_pubkey_out: *[crypto.Pubkey.LENGTH]u8) u8 {
    if (state.app_state != null) {
        return 1;
    }

    const keypair = keyfile_mod.get_keypair_from_keyfile(keyfile_content, keyfile_password_ptr[0..keyfile_password_len]) catch return 2;

    var new_state = state.State{
        .keypair = keypair,
        .target = crypto.Pubkey.init(target_id) catch return 3,
        .my_pubkey = undefined,
        .hashed_pubkey = undefined,
        .hashed_target = undefined,
    };

    keypair.pubkey().to_bytes(&new_state.my_pubkey);

    std.crypto.hash.sha3.Sha3_256.hash(&new_state.my_pubkey, &new_state.hashed_pubkey, .{});
    std.crypto.hash.sha3.Sha3_256.hash(target_id, &new_state.hashed_target, .{});

    my_pubkey_out.* = new_state.my_pubkey;

    return 0;
}

///**WARNING : Must call this just after connecting and before any other function that would send data to the server**
///
/// Returns 0 on success
pub export fn sayHiToServer() u8 {
    if (state.app_state) |*app_state| {
        extern_fns.send_hi(&app_state.hashed_pubkey);
        return 0;
    } else {
        return 1;
    }
}

///Returns 0 on success
pub export fn handleMessageToSend(txt_ptr: [*]const u8, txt_len: usize) u8 {
    var id: [32]u8 = undefined;
    extern_fns.random_bytes(&id, id.len);

    extern_fns.append_sending_msg(&id, txt_ptr, txt_len);

    {
        const res = resend_msg(&id, txt_ptr, txt_len);
        if (res != 0) return res;
    }

    extern_fns.mark_sending_msg_as_waiting_for_confirmation(&id);

    return 0;
}

///TO CALL REGULARLY
///
/// Returns 0 on success
pub export fn send_fake_message_err() u8 {
    var plaintext = message_mod.MessagePlaintext.init_empty();
    plaintext.full_sign_encrypt_send() catch return 1;

    return 0;
}

/// Resend the message
///
/// If already received, the other peer will simply send a new receipt confirmation, without displaying it again
pub export fn resend_msg(id: *const [32]u8, txt_ptr: [*]const u8, txt_len: usize) u8 {
    message_mod.MessagePlaintext.full_sign_encrypt_send_text(txt_ptr[0..txt_len], id.*) catch return 1;

    return 0;
}

///Defines the C-declared randombytes function
pub export fn randombytes(ptr: [*]u8, len: usize) void {
    extern_fns.random_bytes(ptr, len);
}
