const constants = @import("constants.zig");
const msg_mod = @import("message.zig");
const keyfile_mod = @import("keyfile.zig");
const crypto = @import("crypto.zig");

comptime {
    if (constants.FULL_BLOCK_SIZE != @sizeOf(msg_mod.Message)) {
        @compileLog("Message", @sizeOf(msg_mod.Message));
    }

    if (constants.KEYFILE_LENGTH != keyfile_mod.KEYFILE_LEN) {
        @compileLog("Keyfile length", keyfile_mod.KEYFILE_LEN);
    }

    if (constants.HEX_PUBKEY_LENGTH != crypto.Pubkey.LENGTH * 2) {
        @compileLog("Hex pubkey length", crypto.Pubkey.LENGTH * 2);
    }
}
