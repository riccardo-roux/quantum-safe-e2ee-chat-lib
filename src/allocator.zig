const std = @import("std");

const isWASM = @import("builtin").cpu.arch.isWasm();

var buffer: [if (isWASM) 50_000_000 else 0]u8 = undefined;

var wasm_fba = if (isWASM) std.heap.FixedBufferAllocator.init(&buffer) else undefined;

var GPA = std.heap.GeneralPurposeAllocator(.{}){ .backing_allocator = if (isWASM) wasm_fba.allocator() else std.heap.page_allocator };
pub const allocator = GPA.allocator();
