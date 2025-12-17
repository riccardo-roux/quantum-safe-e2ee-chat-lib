const std = @import("std");
const extern_fns = @import("extern_fns.zig");
const allocator = @import("allocator.zig").allocator;

pub const Dilithium = @import("zig_dilithium");
pub const Kyber = @import("zig_kyber");
pub const Argon2 = std.crypto.pwhash.argon2;
pub const XChaChaPoly = std.crypto.aead.chacha_poly.XChaCha20Poly1305;

pub const Pubkey = extern struct {
    kyber_pk: [Kyber.PUBKEY_LEN]u8,
    dilithium_pk: [Dilithium.PUBKEY_LEN]u8,

    pub const LENGTH = Kyber.PUBKEY_LEN + Dilithium.PUBKEY_LEN;

    const Self = @This();

    pub fn init(raw_id: *const [LENGTH]u8) *const Self {
        return @ptrCast(raw_id);
    }

    pub fn to_bytes(self: *const Self) *const [LENGTH]u8 {
        return @ptrCast(self);
    }
};

pub const Keypair = struct {
    kyber_pk: [Kyber.PUBKEY_LEN]u8,
    kyber_sk: [Kyber.SECRET_KEY_LEN]u8,
    dilithium_pk: [Dilithium.PUBKEY_LEN]u8,
    dilithium_sk: [Dilithium.SECRET_KEY_LEN]u8,

    const Self = @This();

    pub fn init_deterministic(seed: []const u8, dilithium_pk: *const [Dilithium.PUBKEY_LEN]u8, dilithium_sk: *const [Dilithium.SECRET_KEY_LEN]u8) !Self {
        if (seed.len < 32) return error.WeakSeed;

        var kyber_seed: [Kyber.SEED_LENGTH]u8 = undefined;

        try Argon2.kdf(allocator, &kyber_seed, seed, "this is kyber", .owasp_2id, .argon2id);

        var self: Self = undefined;
        self.dilithium_pk = dilithium_pk.*;
        self.dilithium_sk = dilithium_sk.*;

        try Kyber.generate_keypair(&self.kyber_pk, &self.kyber_sk, kyber_seed);

        return self;
    }

    pub fn pubkey(self: *const Self) Pubkey {
        return .{ .kyber_pk = self.kyber_pk, .dilithium_pk = self.dilithium_pk };
    }
};

pub const SALT_LEN = 32;

pub const CHACHAPOLY_DATA_LEN = XChaChaPoly.nonce_length + XChaChaPoly.tag_length;
pub const CHACHAPOLY_AD = "THIS IS QUITE COOL";

///out.len == plaintext.len + CHACHAPOLY_DATA_LEN
pub fn encrypt_xchachapoly(key: [32]u8, out: []u8, plaintext: []const u8) !void {
    if (out.len != plaintext.len + CHACHAPOLY_DATA_LEN) return error.LengthMismatch;

    const nonce: *[XChaChaPoly.nonce_length]u8 = out[0..XChaChaPoly.nonce_length];

    extern_fns.random_bytes(nonce, nonce.len);

    const tag: *[XChaChaPoly.tag_length]u8 = out[nonce.len..CHACHAPOLY_DATA_LEN];

    XChaChaPoly.encrypt(out[nonce.len + tag.len ..], tag, plaintext, CHACHAPOLY_AD, nonce.*, key);
}

///plaintext_out.len + CHACHAPOLY_DATA_LEN == ciphertext.len
pub fn decrypt_xchachapoly(key: [32]u8, plaintext_out: []u8, ciphertext: []const u8) !void {
    if (plaintext_out.len + CHACHAPOLY_DATA_LEN != ciphertext.len) return error.LengthMismatch;

    try XChaChaPoly.decrypt(plaintext_out, ciphertext[CHACHAPOLY_DATA_LEN..], ciphertext[XChaChaPoly.nonce_length..CHACHAPOLY_DATA_LEN].*, CHACHAPOLY_AD, ciphertext[0..XChaChaPoly.nonce_length].*, key);
}
