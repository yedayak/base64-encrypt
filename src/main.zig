const std = @import("std");
const Io = std.Io;

pub fn main(init: std.process.Init) !void {
    // This is appropriate for anything that lives as long as the process.
    const arena: std.mem.Allocator = init.arena.allocator();

    // Accessing command line arguments:
    _ = try init.minimal.args.toSlice(arena);

    // In order to do I/O operations need an `Io` instance.
    const io = init.io;

    // Stdout is for the actual output of your application, for example if you
    // are implementing gzip, then only the compressed bytes should be sent to
    // stdout, not any debugging messages.
    var stdout_buffer: [1024]u8 = undefined;
    var stdout_file_writer: Io.File.Writer = .init(.stdout(), io, &stdout_buffer);
    const stdout_writer = &stdout_file_writer.interface;

    var output: std.ArrayList(u8) = try .initCapacity(arena, std.math.divCeil(usize, 6 * 4, 3) catch {
        unreachable;
    });

    _ = try stdout_writer.write(try encrypt(arena, @constCast("google\n"), &output));
    _ = try stdout_writer.write("\n");

    try stdout_writer.flush(); // Don't forget to flush!
}

/// Super secure
pub fn encrypt(allocator: std.mem.Allocator, input: []u8, output: *std.ArrayList(u8)) !void {
    return base64_encode(allocator, input, output);
}

fn base64_encode(allocator: std.mem.Allocator, input: []u8, output: *std.ArrayList(u8)) !void {
    // Loop over every three bytes in input
    // If we have three bytes:
    //  1. Take the first 6 bits of byte 1, treat them as a number, put the corresponding symbol
    //  2. Take the last 2 bits byte 1 (LSB), and concat the first 4 bits of byte 2 ^
    //  3. Take the last 4 bits of byte 2, and the first 2 bits of byte 3 ^
    //  4. Take the last 6 bits of byte 3 ^
    // If we have 2 bytes:
    //  Step 3 replaces missing byte 3 with all zeroes
    //  Step 4 Puts '=' into the output
    // If we have 1 byte:
    //  Step 2 treats byte 2 as all zeroes
    //  Step 3 & 4 put '=' into the output

    // Base64 alphabet table (https://datatracker.ietf.org/doc/html/rfc4648#section-4:~:text=Table%201%3A%20The%20Base%2064%20Alphabet)
    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const padding = '=';

    const byte_groups = input.len / 3;
    //std.debug.print("byte_groups: {d}\n", .{byte_groups});
    const extra_bytes = input.len % 3;
    //std.debug.print("extra_bytes: {d}\n", .{extra_bytes});
    var i: usize = 0;
    while (i < byte_groups * 3) {
        const inputBytes = [_]u8{ input[i], input[i + 1], input[i + 2] };
        //std.debug.print("byte 1: {d} byte 2: {d}, byte 3: {d}\n", .{ inputBytes[0], inputBytes[1], inputBytes[2] });
        const first = inputBytes[0] >> 2;
        const second = ((inputBytes[0] & 0b11) << 4) | (inputBytes[1] >> 4);
        const third = ((inputBytes[1] & 0b1111) << 2) | (inputBytes[2] >> 6);
        const fourth = inputBytes[2] & 0b111111;
        //std.debug.print("cutup: {d} {d} {d} {d}\n", .{ first, second, third, fourth });
        try output.appendSlice(allocator, &[_]u8{ alphabet[first], alphabet[second], alphabet[third], alphabet[fourth] });
        i += 3;
    }
    if (extra_bytes == 0) return;
    const first = input[i] >> 2;
    try output.append(allocator, alphabet[first]);
    if (extra_bytes == 1) {
        const second = (input[i] & 0b11) << 4;
        try output.appendSlice(allocator, &[_]u8{ alphabet[second], padding, padding });
    } else if (extra_bytes == 2) {
        const second = ((input[i] & 0b11) << 4) | (input[i + 1] >> 4);
        const third = input[i + 1] << 2;
        try output.appendSlice(allocator, &[_]u8{ alphabet[second], alphabet[third], padding });
    }
}

test "simple test" {
    const gpa = std.testing.allocator;
    var output: std.ArrayList(u8) = .empty;
    try encrypt(gpa, @constCast("googlegooglegooglegoogle\n"), &output);
    try std.testing.expectEqualSlices(u8, output.items, "Z29vZ2xlZ29vZ2xlZ29vZ2xlZ29vZ2xlCg==");
    output.clearAndFree(gpa);
    try encrypt(gpa, @constCast("google\n"), &output);
    try std.testing.expectEqualSlices(u8, output.items, "Z29vZ2xlCg==");
    output.clearAndFree(gpa);
}
