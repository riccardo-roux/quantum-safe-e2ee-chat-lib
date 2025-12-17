const crypto = @import("crypto.zig");
const std = @import("std");
const Kyber = crypto.Kyber;
const constants = @import("constants.zig");
const TEXT_SIZE = constants.TEXT_SIZE;
const FULL_BLOCK_SIZE = constants.FULL_BLOCK_SIZE;
const Dilithium = @import("zig_dilithium");
const state = @import("state.zig");
const extern_fns = @import("extern_fns.zig");

///TODO Not sure
const MAX_TIMESTAMP_DIFF_ALLOWED_SECONDS = 60;

///To prevent replay attacks
fn check_timestamp(timestamp_be: *const [8]u8) !void {
    const timestamp = std.mem.readInt(i64, timestamp_be, .big);

    if (@abs(std.time.timestamp() - timestamp) > MAX_TIMESTAMP_DIFF_ALLOWED_SECONDS) return error.ReplayAttackRisk;
}

pub const Message = extern struct {
    kyber_ciphertext: [Kyber.ciphertext_length]u8,
    nonce: [crypto.XChaChaPoly.nonce_length]u8,
    tag: [crypto.XChaChaPoly.tag_length]u8,
    ciphertext: [@sizeOf(MessagePlaintext)]u8,

    const Self = @This();

    comptime {
        if (@sizeOf(Self) != constants.FULL_BLOCK_SIZE) {
            @compileLog(@sizeOf(Self), constants.FULL_BLOCK_SIZE);
        }
    }

    pub fn decrypt(self: *const Self, kyber_keypair: *const Kyber.KeyPair, out: *MessagePlaintext) !void {
        const key = try kyber_keypair.secret_key.decaps(&self.kyber_ciphertext);

        const self_bytes: []const u8 = @ptrCast(self);

        try crypto.decrypt_xchachapoly(key, @ptrCast(out), self_bytes[Kyber.ciphertext_length..]);
    }
};

pub const SignatureCheckedMessage = union(enum) {
    ///a pointer to the actual text (with the right size), and thus is only valid until this struct is
    Text: struct {
        text_slice: []const u8,
        id: [32]u8,
    },
    ReceivedConfirmation: [32]u8,
    Empty: void,
};

pub const MessagePlaintext = extern struct {
    author: [Dilithium.PUBKEY_LEN]u8,
    signature: [Dilithium.SIGNATURE_LEN]u8,
    payload: MessagePlaintextPayload,

    const Self = @This();

    pub fn check_signature(self: *const Self) !SignatureCheckedMessage {
        try check_timestamp(&self.payload.timestamp_seconds); //don't even check it if it's too old

        try Dilithium.verify(&self.signature, @ptrCast(&self.payload), &self.author);

        switch (self.payload.kind) {
            .text => {
                const msg_len = std.mem.readInt(u16, &self.payload.data.text.len, .big);

                return .{ .Text = .{ .text_slice = self.payload.data.text.text_and_padding[0..msg_len], .id = self.payload.data.text.id } };
            },
            .received_confirmation => {
                return .{ .ReceivedConfirmation = self.payload.data.received_confirmation.id };
            },
            .empty_message => return .{ .Empty = {} },
        }
    }

    pub fn update_time_and_sign(self: *Self, dilithium_pk: *const [Dilithium.PUBKEY_LEN]u8, dilithium_sk: *const [Dilithium.SECRET_KEY_LEN]u8) !void {
        std.mem.writeInt(i64, &self.payload.timestamp_seconds, extern_fns.get_timestamp(), .big);

        self.author = dilithium_pk.*;

        try Dilithium.sign(&self.signature, @ptrCast(&self.payload), dilithium_sk);
    }

    pub fn init_text(text: []const u8, id: [32]u8) !Self {
        if (text.len > TEXT_SIZE) return error.TooBig;

        var data: Self = undefined;
        data.payload.kind = .text;

        data.payload.data.text.id = id;

        std.mem.writeInt(u16, &data.payload.data.text.len, @intCast(text.len), .big);

        @memcpy(data.payload.data.text.text_and_padding[0..text.len], text);
        {
            const slice = data.payload.data.text.text_and_padding[text.len..];
            extern_fns.random_bytes(slice.ptr, slice.len);
        }

        return data;
    }

    pub fn init_confirmation(id: *const [32]u8) Self {
        var data: Self = undefined;
        data.payload.kind = .received_confirmation;

        data.payload.data.received_confirmation.id = id.*;
        {
            const slice = &data.payload.data.received_confirmation.random_padding;
            extern_fns.random_bytes(slice, slice.len);
        }

        return data;
    }

    pub fn init_empty() Self {
        var data: Self = undefined;
        data.payload.kind = .empty_message;

        {
            const slice = &data.payload.data.empty_random_message;
            extern_fns.random_bytes(slice, slice.len);
        }

        return data;
    }

    pub fn encrypt(self: *const Self, target_kyber_pubkey: *Kyber.PublicKey, out: *Message) !void {
        var encap_seed: [Kyber.encaps_seed_length]u8 = undefined;
        extern_fns.random_bytes(&encap_seed, encap_seed.len);
        const key = target_kyber_pubkey.encaps(encap_seed);

        const out_bytes: []u8 = @ptrCast(out);

        out.kyber_ciphertext = key.ciphertext;

        try crypto.encrypt_xchachapoly(key.shared_secret, out_bytes[Kyber.ciphertext_length..], @ptrCast(self));
    }

    pub fn full_sign_encrypt_send(self: *Self) !void {
        const app_state = &(state.app_state orelse return error.InvalidState);
        const keypair = &app_state.keypair;

        var full_out_buffer: [32 + @sizeOf(Message)]u8 = undefined;
        @memcpy(full_out_buffer[0..32], &app_state.hashed_target);

        const out_buffer: *Message = @ptrCast(full_out_buffer[32..]);

        try self.update_time_and_sign(&keypair.dilithium_pk, &keypair.dilithium_sk);

        try self.encrypt(&app_state.target.kyber_pk, out_buffer);

        extern_fns.send_msg(&full_out_buffer);
    }

    pub fn full_sign_encrypt_send_text(text: []const u8, id: [32]u8) !void {
        var txt_msg = try Self.init_text(text, id);
        try txt_msg.full_sign_encrypt_send();
    }
};

pub const MessagePlaintextPayload = extern struct {
    timestamp_seconds: [8]u8,
    kind: MessagePlaintextPayloadKind,
    data: MessagePlaintextPayloadKindData,
};

pub const MessagePlaintextPayloadKind = enum(u8) {
    text = 0,
    received_confirmation = 1,
    empty_message = 2,
};

pub const MessagePlaintextPayloadKindData = extern union {
    text: MessagePlaintextPayloadKindDataText,
    received_confirmation: MessagePlaintextPayloadKindDataReceivedConfirmation,
    empty_random_message: [@sizeOf(MessagePlaintextPayloadKindDataText)]u8,
};

pub const MessagePlaintextPayloadKindDataText = extern struct {
    id: [32]u8,
    len: [2]u8,
    text_and_padding: [TEXT_SIZE]u8,
};

pub const MessagePlaintextPayloadKindDataReceivedConfirmation = extern struct {
    id: [32]u8,
    random_padding: [2 + TEXT_SIZE]u8,
};
