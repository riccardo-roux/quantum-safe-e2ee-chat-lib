const std = @import("std");

// const MutexType = if (@import("builtin").cpu.arch.isWasm()) struct {
//     const Self = @This();
//     pub fn lock(_: *Self) void {}
//     pub fn unlock(_: *Self) void {}
// } else std.Thread.Mutex;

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
