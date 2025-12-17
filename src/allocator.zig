const std = @import("std");

var GPA = std.heap.GeneralPurposeAllocator(.{}){};
pub const allocator = if (@import("builtin").target.cpu.arch.isWasm()) std.heap.wasm_allocator else GPA.allocator();
