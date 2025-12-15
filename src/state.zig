const std = @import("std");
const keyfile = @import("keyfile.zig");
const crypto = @import("crypto.zig");
const Mutex = @import("mutex.zig").Mutex;

const PUBKEY_LENGTH = crypto.Pubkey.LENGTH;

pub const State = union(enum) {
    CreateFile: void,
    HandleReadFile: HandleReadFileData,
    ChooseTarget: ChooseTargetData,
    DiscussionScreen: DiscussionScreenData,

    const Self = @This();

    pub fn update(self: *Self, new: Self) void {
        self.* = new;
    }
};

pub const HandleReadFileData = struct {
    keyfile_content: [keyfile.KEYFILE_LEN]u8,
};

pub const ChooseTargetData = struct {
    keypair: crypto.Keypair,
};

pub const DiscussionScreenData = struct {
    keypair: crypto.Keypair,
    hex_target_id: [2 * PUBKEY_LENGTH]u8,
    target: crypto.Pubkey,
    messages: Mutex(std.ArrayList(Message)) = .init(.empty),
    last_time_online_seconds: Mutex(?i64) = .init(null),
};

pub var app_state: State = undefined;

pub const Message = struct {
    is_from_me: bool,
    content: []u8,
};
