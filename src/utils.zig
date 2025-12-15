const std = @import("std");
const extern_fns = @import("extern_fns.zig");
const crypto = @import("crypto.zig");

pub export fn sayHiToServer() void {
    try extern_fns.send_hi(&crypto.keypair.pubkey);
}
