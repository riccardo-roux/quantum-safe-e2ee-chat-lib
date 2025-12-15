const std = @import("std");

var GPA = std.heap.GeneralPurposeAllocator(.{}){};
pub const allocator = GPA.allocator();
