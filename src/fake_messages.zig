const state = @import("state.zig");
const std = @import("std");
const msg_mod = @import("message.zig");

pub fn send_fake_messages() noreturn {
    while (true) {
        send_fake_messages_err() catch |err| {
            std.log.err("Error sending fake messages : {}", .{err});
            std.Thread.sleep(std.time.ns_per_ms * 200);
        };
    }
}

pub fn send_fake_messages_err() !void {
    var plaintext: msg_mod.MessagePlaintext = undefined;

    while (true) {
        {
            const time_to_wait: u64 = ((std.crypto.random.int(u64) % 2000) + 200) * std.time.ns_per_ms;
            std.Thread.sleep(time_to_wait);
        }

        const message_count_to_send = (std.crypto.random.int(u8) % 6) + 2;

        for (0..message_count_to_send) |_| {
            plaintext = msg_mod.MessagePlaintext.init_empty();
            try plaintext.full_sign_encrypt_send();

            const time_to_wait = (std.crypto.random.int(u64) % 150) * std.time.ns_per_ms;
            std.Thread.sleep(time_to_wait);
        }
    }
}
