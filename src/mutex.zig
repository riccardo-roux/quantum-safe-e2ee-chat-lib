const std = @import("std");

pub fn Mutex(comptime T: type) type {
    return struct {
        _data: T,
        mutex: std.Thread.Mutex = .{},

        const Self = @This();

        pub fn init(data: T) Self {
            return .{
                ._data = data,
            };
        }

        pub fn lock(self: *Self) *T {
            self.mutex.lock();

            return &self._data;
        }

        pub fn unlock(self: *Self) void {
            self.mutex.unlock();
        }
    };
}
