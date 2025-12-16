const crypto = @import("crypto.zig");
const Mutex = @import("mutex.zig").Mutex;

pub const State = struct {
    keypair: crypto.Keypair,
    my_pubkey: [crypto.Pubkey.LENGTH]u8,
    hashed_pubkey: [32]u8,
    target: crypto.Pubkey,
    //TODO put that in the app code instead of the library
    // last_time_online_seconds: Mutex(?i64) = .init(null),
    hashed_target: [32]u8,
};

pub var app_state: ?State = null;
