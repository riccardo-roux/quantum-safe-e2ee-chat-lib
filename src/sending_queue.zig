const std = @import("std");
const message_mod = @import("message.zig");
const crypto = @import("crypto.zig");
const Mutex = @import("mutex.zig").Mutex;
const Main = @import("main.zig");
const allocator = @import("allocator.zig").allocator;
const state = @import("state.zig");
const dvui = @import("dvui");

pub const SendingMessages = std.AutoHashMap([32]u8, []u8);

pub var sendingMessages = Mutex(SendingMessages).init(.init(allocator));
pub var waitingForConfirmationMessages = Mutex(SendingMessages).init(.init(allocator));

pub fn handleMessageToSend(txt_alloc: []u8) !void {
    var id: [32]u8 = undefined;
    std.crypto.random.bytes(&id);

    {
        const array = sendingMessages.lock();
        defer sendingMessages.unlock();

        try array.put(id, txt_alloc);

        dvui.refresh(&Main.window, @src(), null);
    }

    try message_mod.MessagePlaintext.full_sign_encrypt_send_text(txt_alloc, id);

    {
        const array = sendingMessages.lock();
        defer sendingMessages.unlock();
        const dest_array = waitingForConfirmationMessages.lock();
        defer waitingForConfirmationMessages.unlock();

        _ = array.remove(id);
        try dest_array.put(id, txt_alloc);
    }

    dvui.refresh(&Main.window, @src(), null);
}
