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

/// do not append the message but only send a receipt confirmation
var receivedMsgIds = std.AutoHashMap([32]u8, void).init(allocator);
var receivedMsgIdsMutex = std.Thread.Mutex{};

pub export fn handle_new_msg(got_ciphertext: *const [constants.FULL_BLOCK_SIZE]u8) !void {
    const got_ciphertext_high_level: *const message_mod.Message = @ptrCast(got_ciphertext);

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
                const msg_alloc = try allocator.dupe(u8, txt_data.text_slice);

                {
                    const messages = state_data.messages.lock();
                    defer state_data.messages.unlock();

                    try messages.append(allocator, .{ .is_from_me = is_from_me, .content = msg_alloc });
                }

                dvui.refresh(&Main.window, @src(), null);
            }

            {
                got_plaintext = message_mod.MessagePlaintext.init_confirmation(&txt_data.id);

                try got_plaintext.full_sign_encrypt_send();
            }
        },
        .ReceivedConfirmation => |id| {
            const confirmed_message = blk: {
                const confirmed_msg = blk2: {
                    const lock = SendingQueue.waitingForConfirmationMessages.lock();
                    defer SendingQueue.waitingForConfirmationMessages.unlock();

                    break :blk2 lock.fetchRemove(id) orelse {
                        std.log.info("Ignoring unknown message {s}", .{std.fmt.bytesToHex(&id, .lower)});
                        return;
                    };
                };

                dvui.refresh(&Main.window, @src(), null);

                break :blk confirmed_msg;
            };

            {
                const messages = state_data.messages.lock();
                defer state_data.messages.unlock();
                try messages.append(allocator, .{ .content = confirmed_message.value, .is_from_me = true });
            }

            dvui.refresh(&Main.window, @src(), null);
        },
        .Empty => {},
    }

    {
        const last_timestamp_seconds_ptr = state_data.last_time_online_seconds.lock();
        defer state_data.last_time_online_seconds.unlock();

        last_timestamp_seconds_ptr.* = std.time.timestamp();
    }
}
