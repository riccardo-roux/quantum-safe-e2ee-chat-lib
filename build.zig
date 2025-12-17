const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.addLibrary(.{
        .name = "quantum_safe_e2ee_chat_lib",
        .root_module = b.addModule("quantum_safe_e2ee_chat_lib", .{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    const zig_dilithium = b.dependency("zig_dilithium", .{ .target = target, .optimize = optimize });
    mod.root_module.addImport("zig_dilithium", zig_dilithium.module("zig_dilithium"));

    const zig_kyber = b.dependency("zig_kyber", .{ .target = target, .optimize = optimize });
    mod.root_module.addImport("zig_kyber", zig_kyber.module("zig_kyber"));

    b.installArtifact(mod);

    const mod_tests = b.addTest(.{
        .root_module = mod.root_module,
    });

    const run_mod_tests = b.addRunArtifact(mod_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
}
