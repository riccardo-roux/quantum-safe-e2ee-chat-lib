const std = @import("std");

pub const Dilithium = @import("zig_dilithium");
pub const Kyber = std.crypto.kem.kyber_d00.Kyber1024;
pub const Argon2 = std.crypto.pwhash.argon2;
pub const XChaChaPoly = std.crypto.aead.chacha_poly.XChaCha20Poly1305;

comptime {
    std.debug.assert(Dilithium.PUBKEY_LEN == @import("constants.zig").DILITHIUM_PUBKEY_LEN);
}

var GPA = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = GPA.allocator();

pub const keypair: ?Keypair = null;

pub const Pubkey = struct {
    kyber_pk: Kyber.PublicKey,
    dilithium_pk: [Dilithium.PUBKEY_LEN]u8,

    pub const LENGTH = Kyber.PublicKey.bytes_length + Dilithium.PUBKEY_LEN;

    const Self = @This();

    pub fn init(raw_id: *const [LENGTH]u8) !Self {
        var self: Self = undefined;

        self.kyber_pk = try .fromBytes(raw_id[0..Kyber.PublicKey.bytes_length]);
        self.dilithium_pk = raw_id[Kyber.PublicKey.bytes_length..].*;

        return self;
    }

    pub fn to_bytes(self: *const Self, out: *[LENGTH]u8) void {
        @memcpy(out[0..Kyber.PublicKey.bytes_length], &self.kyber_pk.toBytes());
        @memcpy(out[Kyber.PublicKey.bytes_length..], &self.dilithium_pk);
    }
};

pub const Keypair = struct {
    kyber_keypair: Kyber.KeyPair,
    dilithium_pk: [Dilithium.PUBKEY_LEN]u8,
    dilithium_sk: [Dilithium.SECRET_KEY_LEN]u8,

    const Self = @This();

    pub fn init_deterministic(seed: []const u8, dilithium_pk: *const [Dilithium.PUBKEY_LEN]u8, dilithium_sk: *const [Dilithium.SECRET_KEY_LEN]u8) !Self {
        if (seed.len < 32) return error.WeakSeed;

        var kyber_seed: [Kyber.seed_length]u8 = undefined;

        try Argon2.kdf(allocator, &kyber_seed, seed, "this is kyber", .owasp_2id, .argon2id);

        const kyber_keypair = try Kyber.KeyPair.generateDeterministic(kyber_seed);

        return .{ .kyber_keypair = kyber_keypair, .dilithium_pk = dilithium_pk.*, .dilithium_sk = dilithium_sk.* };
    }

    pub fn pubkey(self: *const Self) Pubkey {
        return .{ .kyber_pk = self.kyber_keypair.public_key, .dilithium_pk = self.dilithium_pk };
    }
};

pub const SALT_LEN = 32;

pub const CHACHAPOLY_DATA_LEN = XChaChaPoly.nonce_length + XChaChaPoly.tag_length;
pub const CHACHAPOLY_AD = "THIS IS QUITE COOL";

///out.len == plaintext.len + CHACHAPOLY_DATA_LEN
pub fn encrypt_xchachapoly(key: [32]u8, out: []u8, plaintext: []const u8) !void {
    if (out.len != plaintext.len + CHACHAPOLY_DATA_LEN) return error.LengthMismatch;

    const nonce: *[XChaChaPoly.nonce_length]u8 = out[0..XChaChaPoly.nonce_length];
    std.crypto.random.bytes(nonce);

    const tag: *[XChaChaPoly.tag_length]u8 = out[nonce.len..CHACHAPOLY_DATA_LEN];

    XChaChaPoly.encrypt(out[nonce.len + tag.len ..], tag, plaintext, CHACHAPOLY_AD, nonce.*, key);
}

///plaintext_out.len + CHACHAPOLY_DATA_LEN == ciphertext.len
pub fn decrypt_xchachapoly(key: [32]u8, plaintext_out: []u8, ciphertext: []const u8) !void {
    if (plaintext_out.len + CHACHAPOLY_DATA_LEN != ciphertext.len) return error.LengthMismatch;

    try XChaChaPoly.decrypt(plaintext_out, ciphertext[CHACHAPOLY_DATA_LEN..], ciphertext[XChaChaPoly.nonce_length..CHACHAPOLY_DATA_LEN].*, CHACHAPOLY_AD, ciphertext[0..XChaChaPoly.nonce_length].*, key);
}
