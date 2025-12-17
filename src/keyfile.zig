const std = @import("std");
const crypto = @import("crypto.zig");
const Kyber = crypto.Kyber;
const Argon2 = crypto.Argon2;
const allocator = @import("allocator.zig").allocator;
const state = @import("state.zig");
const extern_fns = @import("extern_fns.zig");

pub const KEYFILE_SALT_LEN = 32;
pub const KEYFILE_PLAINTEXT_LEN = 32 + crypto.Dilithium.PUBKEY_LEN + crypto.Dilithium.SECRET_KEY_LEN;
pub const KEYFILE_LEN = KEYFILE_SALT_LEN + crypto.CHACHAPOLY_DATA_LEN + KEYFILE_PLAINTEXT_LEN;

pub fn get_keypair_from_keyfile(file_content: *const [KEYFILE_LEN]u8, keyfile_password: []const u8) !crypto.Keypair {
    const salt = file_content[0..KEYFILE_SALT_LEN];

    var derived_password: [32]u8 = undefined;
    try Argon2.kdf(allocator, &derived_password, keyfile_password, salt, .owasp_2id, .argon2id);

    var decrypted_key: [KEYFILE_PLAINTEXT_LEN]u8 = undefined;

    try crypto.decrypt_xchachapoly(derived_password, &decrypted_key, file_content[KEYFILE_SALT_LEN..]);

    return try crypto.Keypair.init_deterministic(decrypted_key[0..32], decrypted_key[32 .. 32 + crypto.Dilithium.PUBKEY_LEN], decrypted_key[32 + crypto.Dilithium.PUBKEY_LEN ..]);
}

///returns 0 on success
pub fn generate_root_file(password: []const u8, keyfile_content_out: *[KEYFILE_LEN]u8) !void {
    const salt = keyfile_content_out[0..KEYFILE_SALT_LEN];
    extern_fns.random_bytes(salt, salt.len);

    var derived_password: [32]u8 = undefined;
    try Argon2.kdf(allocator, &derived_password, password, salt, .owasp_2id, .argon2id);

    const encrypted_password = keyfile_content_out[salt.len..];

    var plaintext: [KEYFILE_PLAINTEXT_LEN]u8 = undefined;

    const seed = plaintext[0..32];
    extern_fns.random_bytes(seed, seed.len);

    try crypto.Dilithium.generate_keypair(plaintext[32 .. 32 + crypto.Dilithium.PUBKEY_LEN], plaintext[32 + crypto.Dilithium.PUBKEY_LEN ..]);

    try crypto.encrypt_xchachapoly(derived_password, encrypted_password, &plaintext);
}
