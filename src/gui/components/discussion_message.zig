const dvui = @import("dvui");

pub const MessageStatus = enum(u8) {
    NotSentByMe = 0,
    Sending = 1,
    Sent = 2,
    Received = 3,
};
