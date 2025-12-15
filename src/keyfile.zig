const std = @import("std");
const crypto = @import("crypto.zig");
const Kyber = crypto.Kyber;
const Argon2 = crypto.Argon2;
const allocator = @import("allocator.zig").allocator;

pub const KEYFILE_SALT_LEN = 32;
pub const KEYFILE_PLAINTEXT_LEN = 32 + crypto.Dilithium.PUBKEY_LEN + crypto.Dilithium.SECRET_KEY_LEN;
pub const KEYFILE_LEN = KEYFILE_SALT_LEN + crypto.CHACHAPOLY_DATA_LEN + KEYFILE_PLAINTEXT_LEN;

///returns 0 on success
pub export fn set_keypair_from_keyfile(file_content: *const [KEYFILE_LEN]u8, keyfile_password_ptr: [*]const u8, keyfile_password_len: usize) u8 {
    const salt = file_content[0..KEYFILE_SALT_LEN];

    var derived_password: [32]u8 = undefined;
    Argon2.kdf(allocator, &derived_password, keyfile_password_ptr[0..keyfile_password_len], salt, .owasp_2id, .argon2id) catch return 1;

    var decrypted_key: [KEYFILE_PLAINTEXT_LEN]u8 = undefined;

    crypto.decrypt_xchachapoly(derived_password, &decrypted_key, file_content[KEYFILE_SALT_LEN..]) catch return 2;

    crypto.keypair = crypto.Keypair.init_deterministic(decrypted_key[0..32], decrypted_key[32 .. 32 + crypto.Dilithium.PUBKEY_LEN], decrypted_key[32 + crypto.Dilithium.PUBKEY_LEN ..]) catch return 3;

    return 0;
}

///returns 0 on success
pub export fn generate_root_file(password_ptr: [*]const u8, password_len: usize, keyfile_content_out: *[KEYFILE_LEN]u8) u8 {
    const salt = keyfile_content_out[0..KEYFILE_SALT_LEN];
    std.crypto.random.bytes(salt);

    var derived_password: [32]u8 = undefined;
    Argon2.kdf(allocator, &derived_password, password_ptr[0..password_len], salt, .owasp_2id, .argon2id) catch return 1;

    const encrypted_password = keyfile_content_out[salt.len..];

    var plaintext: [KEYFILE_PLAINTEXT_LEN]u8 = undefined;

    const seed = plaintext[0..32];
    std.crypto.random.bytes(seed);

    crypto.Dilithium.generate_keypair(plaintext[32 .. 32 + crypto.Dilithium.PUBKEY_LEN], plaintext[32 + crypto.Dilithium.PUBKEY_LEN ..]) catch return 2;

    crypto.encrypt_xchachapoly(derived_password, encrypted_password, &plaintext) catch return 3;

    return 0;
}
