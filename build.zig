const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // ===== Module ===== //

    const crunch_mod = b.addModule("crunch", .{
        .root_source_file = b.path("src/crunch.zig"),
        .target = target,
    });

    // ===== Examples ===== //

    const examples_step = b.step("examples", "Build all examples");

    const example_names: []const []const u8 = &.{
        "git-commit",
    };

    for (example_names) |example_name| {
        const example_step = b.step(b.fmt("example_{s}", .{example_name}), b.fmt("Run the {s} example", .{example_name}));
        const example_exe = addExample(b, target, optimize, crunch_mod, example_name);
        examples_step.dependOn(&example_exe.step);

        const example_cmd = b.addRunArtifact(example_exe);
        example_step.dependOn(&example_cmd.step);

        if (b.args) |args| {
            example_cmd.addArgs(args);
        }
    }

    // ===== Tests ===== //

    const mod_tests = b.addTest(.{
        .root_module = crunch_mod,
    });

    const run_mod_tests = b.addRunArtifact(mod_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
}

fn addExample(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.OptimizeMode, crunch_mod: *std.Build.Module, name: []const u8) *std.Build.Step.Compile {
    const exe = b.addExecutable(.{
        .name = b.fmt("example_{s}", .{name}),
        .root_module = b.createModule(.{
            .root_source_file = b.path(b.fmt("examples/{s}.zig", .{name})),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "crunch", .module = crunch_mod },
            },
        }),
    });

    return exe;
}
