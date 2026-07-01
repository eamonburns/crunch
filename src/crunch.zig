//! Parsing primitives to write your own command line parsing logic

const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const mem = std.mem;

pub const Parser = struct {
    arg0: [:0]const u8,
    slice: []const [:0]const u8,
    idx: usize, // Points to the next arg

    pub fn init(arena: Allocator, args: std.process.Args) Parser {
        const slice = args.toSlice(arena) catch |err| switch (err) {
            error.OutOfMemory => {
                std.debug.print("error: unable to parse command line arguments: out of memory\n", .{});
                std.process.exit(1);
            },
            error.Unexpected => {
                std.debug.print("error: unable to parse command line arguments: an unexpected error occured\n", .{});
                std.process.exit(1);
            },
        };
        return .fromSlice(slice);
    }

    pub fn initFallible(arena: Allocator, args: std.process.Args) std.process.Args.ToSliceError!Parser {
        const slice = try args.toSlice(arena);
        return .fromSlice(slice);
    }

    pub fn fromSlice(slice: []const [:0]const u8) Parser {
        return .{
            .arg0 = slice[0],
            .slice = slice[1..],
            .idx = 0,
        };
    }

    pub fn peek(p: *const Parser) ?[:0]const u8 {
        if (p.idx >= p.slice.len) return null;
        return p.slice[p.idx];
    }

    pub fn next(p: *Parser) ?[:0]const u8 {
        if (p.idx >= p.slice.len) return null;
        defer p.idx += 1;
        return p.slice[p.idx];
    }

    /// Check if there are more arguments to parse
    pub fn moreArguments(p: *const Parser) bool {
        return p.idx < p.slice.len;
    }

    /// Check if there are more option/flag arguments to parse
    pub fn moreOptions(p: *Parser) bool {
        const next_arg = p.peek() orelse {
            // There are no arguments left
            return false;
        };
        if (mem.eql(u8, next_arg, "--")) {
            // Option parsing was explicitly stopped using `--`
            _ = p.next();
            return false;
        } else if (!mem.startsWith(u8, next_arg, "--")) {
            // The next argument is not an option/flag
            return false;
        }
        return true;
    }

    pub fn remainingArguments(p: *const Parser) []const [:0]const u8 {
        return p.slice[p.idx..];
    }

    /// Check if the next argument is `--help` or `-h`
    pub fn help(p: *Parser) bool {
        const next_arg = p.peek() orelse return false;
        if (mem.eql(u8, next_arg, "--help") or mem.eql(u8, next_arg, "-h")) {
            _ = p.next();
            return true;
        }

        return false;
    }

    /// Parses an option with a parameter from the next (and possibly subsequent) argument(s).
    /// Returns `null` if the argument doesn't match, or the parameter value on success.
    /// Crashes with `cli.fatal` and an error message if the argument matches, but is missing its parameter,
    /// Supports both `--name <value>` and `--name=<value>` forms.
    pub fn option(p: *Parser, name: []const u8) ?[:0]const u8 {
        const next_arg = p.peek() orelse return null;

        if (!mem.startsWith(u8, next_arg, "--")) return null;

        const arg_name = next_arg["--".len..];
        if (mem.eql(u8, arg_name, name)) {
            _ = p.next();
            const value = p.next() orelse p.fatal("missing argument for --{s}", .{name});
            // Dissallow values starting with `--`. They must be passed using `--name=--value`
            if (mem.startsWith(u8, value, "--")) p.fatal("missing argument for --{s}", .{name});
            return value;
        } else if (arg_name.len > name.len and mem.startsWith(u8, arg_name, name) and arg_name[name.len] == '=') {
            _ = p.next();
            // Allows '--name=', which would mean the value of `name` is the empty string
            return arg_name[name.len + 1 .. :0];
        }

        return null;
    }

    /// Parses a flag from the next argument.
    /// Returns `true` if the argument matches `--[name]`, `false` if it matches `--no-[name]`, and `null` if it doesn't match.
    pub fn flag(p: *Parser, name: []const u8) ?bool {
        const next_arg = p.peek() orelse return null;

        if (mem.startsWith(u8, next_arg, "--") and mem.eql(u8, next_arg["--".len..], name)) {
            _ = p.next();
            return true;
        } else if (mem.startsWith(u8, next_arg, "--no-") and mem.eql(u8, next_arg["--no-".len..], name)) {
            _ = p.next();
            return false;
        }

        return null;
    }

    pub fn fatal(p: *const Parser, comptime fmt: []const u8, args: anytype) noreturn {
        std.debug.print("{s}: error: ", .{std.fs.path.basename(p.arg0)});
        std.debug.print(fmt ++ "\n", args);
        std.process.exit(1);
    }
};

test Parser {
    var p: Parser = .fromSlice(&.{ "./crunch", "foo", "--bar", "--no-baz", "--quux=123", "--" });

    try std.testing.expectEqualStrings("./crunch", p.arg0);

    try std.testing.expect(!p.moreOptions());
    try std.testing.expect(p.moreArguments());
    try std.testing.expectEqualStrings("foo", p.peek() orelse return error.TestFailed);
    try std.testing.expectEqualStrings("foo", p.next() orelse return error.TestFailed);

    try std.testing.expect(p.moreOptions());
    try std.testing.expect(p.moreArguments());
    try std.testing.expectEqual(null, p.flag("nope"));
    try std.testing.expectEqual(true, p.flag("bar"));
    try std.testing.expectEqual(false, p.flag("baz"));
    try std.testing.expectEqualStrings("123", p.option("quux") orelse return error.TestFailed);

    try std.testing.expect(p.moreArguments()); // `--` still present
    try std.testing.expect(!p.moreOptions()); // `--` stopped option parsing
    try std.testing.expect(!p.moreArguments()); // `--` was consumed

    try std.testing.expectEqual(null, p.next());
}
