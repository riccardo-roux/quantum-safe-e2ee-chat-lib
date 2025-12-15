const state = @import("state.zig");
const std = @import("std");
const listen_mod = @import("listen.zig");
const fake_msg_mod = @import("fake_messages.zig");
const keyfile_mod = @import("keyfile.zig");

pub fn main() !void {
    const keyfile_content = if (keyfile_exists) state.app_state.HandleReadFile.keyfile_content else try keyfile_mod.generate_root_file(allocator, KEYFILE_NAME, password);
    const keypair = try keyfile_mod.get_keypair_from_keyfile(allocator, keyfile_content, password);
    //TODO set keypair

    //TODO set target

    //TODO handle messages listened from the app using this library

    _ = try std.Thread.spawn(.{}, fake_msg_mod.send_fake_messages, .{});
}
