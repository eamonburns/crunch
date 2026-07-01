const std = @import("std");

const crunch = @import("crunch");

pub fn main(init: std.process.Init) !void {
    const cmd: Cmd = .parse(init.arena.allocator(), init.minimal.args);

    std.debug.print(
        \\--quiet: {?}
        \\--verbose: {?}
        \\
        \\--message: {?s}
        \\--author: {?s}
        \\
    , .{
        cmd.quiet,
        cmd.verbose,
        cmd.message,
        cmd.author,
    });
    std.debug.print("--fixup: ", .{});
    if (cmd.fixup) |fixup| {
        std.debug.print("{{ type: {t}, commit: {s} }}\n", .{ fixup.type, fixup.commit });
    } else std.debug.print("null\n", .{});
    std.debug.print(
        \\--cleanup: {t}
        \\
        \\--all: {?}
        \\--interactive: {?}
        \\--patch: {?}
        \\
    , .{
        cmd.cleanup,
        cmd.all,
        cmd.interactive,
        cmd.patch,
    });
}

const Cmd = struct {
    quiet: ?bool,
    verbose: ?bool,

    message: ?[]const u8,
    author: ?[]const u8,
    fixup: ?struct {
        type: enum { fixup, amend, reword },
        commit: []const u8,
    },
    cleanup: enum { strip, whitespace, verbatim, scissors, default },

    all: ?bool,
    interactive: ?bool,
    patch: ?bool,

    pathspecs: []const [:0]const u8,

    pub fn parse(arena: std.mem.Allocator, args: std.process.Args) Cmd {
        var p: crunch.Parser = .init(arena, args);
        var cmd: Cmd = .{
            .quiet = null,
            .verbose = null,
            .message = null,
            .author = null,
            .fixup = null,
            .cleanup = .default,
            .all = null,
            .interactive = null,
            .patch = null,
            .pathspecs = &.{},
        };

        while (p.moreOptions()) {
            if (p.help()) exitHelp(0);
            if (p.flag("quiet")) |quiet| {
                cmd.quiet = quiet;
            } else if (p.flag("verbose")) |verbose| {
                cmd.verbose = verbose;
            } else if (p.option("message")) |message| {
                cmd.message = message;
            } else if (p.option("author")) |author| {
                cmd.author = author;
            } else if (p.option("fixup")) |fixup_opt| {
                if (std.mem.startsWith(u8, fixup_opt, "amend:")) {
                    cmd.fixup = .{
                        .type = .amend,
                        .commit = fixup_opt["amend:".len..],
                    };
                } else if (std.mem.startsWith(u8, fixup_opt, "reword:")) {
                    cmd.fixup = .{
                        .type = .reword,
                        .commit = fixup_opt["reword:".len..],
                    };
                } else {
                    cmd.fixup = .{
                        .type = .fixup,
                        .commit = fixup_opt,
                    };
                }
            } else if (p.option("cleanup")) |cleanup_opt| {
                cmd.cleanup = std.meta.stringToEnum(@FieldType(Cmd, "cleanup"), cleanup_opt) orelse {
                    p.fatal("invalid cleanup mode {s}", .{cleanup_opt});
                };
            } else if (p.flag("all")) |all| {
                cmd.all = all;
            } else if (p.flag("interactive")) |interactive| {
                cmd.interactive = interactive;
            } else if (p.flag("patch")) |patch| {
                cmd.patch = patch;
            }
        }

        if (cmd.all orelse false and (cmd.patch orelse false or cmd.interactive orelse false)) {
            p.fatal("options '--all' and '--interactive/--patch' cannot be used together", .{});
        }

        return cmd;
    }
};

fn exitHelp(status: u8) noreturn {
    std.debug.print(
        \\usage: git commit [--all | --interactive | --patch]
        \\
        \\    --[no-]quiet          suppress summary after successful commit
        \\    --[no-]verbose        show diff in commit message template
        \\
        \\Commit message options
        \\    --message <message>   commit message
        \\    --author <author>     override author for commit
        \\    --[no-]fixup [(amend|reword):]commit
        \\                          use autosquash formatted message to fixup or amend/reword specified commit
        \\    --cleanup <mode>      how to strip spaces and #comments from message
        \\
        \\Commit contents options
        \\    --[no-]all            commit all changed files
        \\    --[no-]interactive    add specified files to index for commit
        \\    --[no-]patch          interactively add changes
        \\
    , .{});

    std.process.exit(status);
}
