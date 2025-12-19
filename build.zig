const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lib = b.addLibrary(.{
        .name = "quantum_safe_e2ee_chat_lib",
        .root_module = b.addModule("quantum_safe_e2ee_chat_lib", .{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
            .link_libc = false,
        }),
    });

    const zig_dilithium = b.dependency("zig_dilithium", .{ .target = target, .optimize = optimize });
    lib.root_module.addImport("zig_dilithium", zig_dilithium.module("zig_dilithium"));

    const zig_kyber = b.dependency("zig_kyber", .{ .target = target, .optimize = optimize });
    lib.root_module.addImport("zig_kyber", zig_kyber.module("zig_kyber"));

    const mod_tests = b.addTest(.{
        .root_module = lib.root_module,
    });

    const run_mod_tests = b.addRunArtifact(mod_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);

    if (target.result.cpu.arch.isWasm()) {
        const exe = b.addExecutable(.{
            .name = "quantum_safe_e2ee_chat_lib",
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/root.zig"),
                .target = target,
                .optimize = optimize,
                .link_libc = false,
            }),
        });
        exe.entry = .disabled;
        exe.rdynamic = true;
        exe.export_memory = false;
        // exe.import_memory = true;

        exe.root_module.addImport("zig_dilithium", zig_dilithium.module("zig_dilithium"));
        exe.root_module.addImport("zig_kyber", zig_kyber.module("zig_kyber"));

        b.installArtifact(exe);

        const run_step = b.step("run", "Run the app");

        const run_cmd = b.addRunArtifact(exe);
        run_step.dependOn(&run_cmd.step);

        run_cmd.step.dependOn(b.getInstallStep());

        if (b.args) |args| {
            run_cmd.addArgs(args);
        }

        const exe_tests = b.addTest(.{
            .root_module = exe.root_module,
        });

        const run_exe_tests = b.addRunArtifact(exe_tests);

        test_step.dependOn(&run_exe_tests.step);
    }
}
