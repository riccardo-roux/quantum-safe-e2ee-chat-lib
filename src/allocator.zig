const std = @import("std");

const is_wasm = @import("builtin").target.cpu.arch.isWasm();

pub const memory_size = if (is_wasm) @extern(*const usize, .{ .name = "memory_size" }) else undefined;
pub const memory = if (is_wasm) @extern([*]u8, .{ .name = "memory" });

var wasm_fba = if (is_wasm) std.heap.FixedBufferAllocator.init(memory[0..memory_size.*]) else undefined;

var GPA = std.heap.GeneralPurposeAllocator(.{}){ .backing_allocator = if (is_wasm) wasm_fba.allocator() else std.heap.page_allocator };
pub const allocator = GPA.allocator();
