const std = @import("std");
const message_mod = @import("message.zig");
const state = @import("state.zig");
const utils = @import("utils.zig");
const Main = @import("main.zig");
const dvui = @import("dvui");
const SendingQueue = @import("sending_queue.zig");
const allocator = @import("allocator.zig").allocator;
const constants = @import("constants.zig");
const crypto = @import("crypto.zig");
const extern_fns = @import("extern_fns.zig");

/// do not append the message but only send a receipt confirmation
var receivedMsgIds = std.AutoHashMap([32]u8, void).init(allocator);
var receivedMsgIdsMutex = std.Thread.Mutex{};

pub fn handle_new_msg(got_ciphertext: *const [constants.FULL_BLOCK_SIZE]u8) !void {
    const got_ciphertext_high_level: *const message_mod.Message = @ptrCast(got_ciphertext);

    const state_data = &(state.app_state orelse return error.InvalidState);

    var got_plaintext: message_mod.MessagePlaintext = undefined;

    try got_ciphertext_high_level.decrypt(&crypto.keypair.?.kyber_keypair, &got_plaintext);

    if (!std.mem.eql(u8, &state_data.target.dilithium_pk, &got_plaintext.author)) {
        std.log.info("Ignoring message from {s}", .{std.fmt.bytesToHex(&got_plaintext.author, .lower)});
        return;
    }

    const high_level_message = try got_plaintext.check_signature();

    switch (high_level_message) {
        .Text => |txt_data| {
            std.log.info("Got message from {s}", .{&std.fmt.bytesToHex(&got_plaintext.author, .lower)});

            const is_from_me = std.mem.eql(u8, &got_plaintext.author, &state_data.keypair.dilithium_pk);

            const known_id = blk: {
                receivedMsgIdsMutex.lock();
                defer receivedMsgIdsMutex.unlock();

                const value = receivedMsgIds.contains(txt_data.id);

                if (!value) {
                    try receivedMsgIds.put(txt_data.id, {});
                }

                break :blk value;
            };

            //do not append the message if already received
            if (!known_id and !is_from_me) {
                extern_fns.append_msg(is_from_me, txt_data.text_slice.ptr, txt_data.text_slice.len);
            }

            {
                got_plaintext = message_mod.MessagePlaintext.init_confirmation(&txt_data.id);

                try got_plaintext.full_sign_encrypt_send();
            }
        },
        .ReceivedConfirmation => |id| {
            extern_fns.mark_waiting_for_confirmation_msg_as_received(&id);
        },
        .Empty => {},
    }

    extern_fns.update_last_time_online();
}
