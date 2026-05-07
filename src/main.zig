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

    _ = try stdout_writer.write(try encrypt(arena, @constCast("google\n")));
    _ = try stdout_writer.write("\n");

    try stdout_writer.flush(); // Don't forget to flush!
}

/// Super secure
pub fn encrypt(allocator: std.mem.Allocator, input: []u8) ![]u8 {
    return base64_encode(allocator, input);
}

fn base64_encode(allocator: std.mem.Allocator, input: []u8) ![]u8 {

    // Base64 alphabet table (https://datatracker.ietf.org/doc/html/rfc4648#section-4:~:text=Table%201%3A%20The%20Base%2064%20Alphabet)
    // Value Encoding  Value Encoding  Value Encoding  Value Encoding
    //     0 A            17 R            34 i            51 z
    //     1 B            18 S            35 j            52 0
    //     2 C            19 T            36 k            53 1
    //     3 D            20 U            37 l            54 2
    //     4 E            21 V            38 m            55 3
    //     5 F            22 W            39 n            56 4
    //     6 G            23 X            40 o            57 5
    //     7 H            24 Y            41 p            58 6
    //     8 I            25 Z            42 q            59 7
    //     9 J            26 a            43 r            60 8
    //    10 K            27 b            44 s            61 9
    //    11 L            28 c            45 t            62 +
    //    12 M            29 d            46 u            63 /
    //    13 N            30 e            47 v
    //    14 O            31 f            48 w         (pad) =
    //    15 P            32 g            49 x
    //    16 Q            33 h            50 y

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

    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const padding = '=';

    var output: std.ArrayList(u8) = try .initCapacity(allocator, std.math.divCeil(usize, input.len * 4, 3) catch {
        unreachable;
    });

    const byte_groups = input.len / 3;
    std.debug.print("byte_groups: {d}\n", .{byte_groups});
    const extra_bytes = input.len % 3;
    std.debug.print("extra_bytes: {d}\n", .{extra_bytes});
    var i: usize = 0;
    while (i < byte_groups * 3) {
        const inputBytes = [_]u8{ input[i], input[i + 1], input[i + 2] };
        std.debug.print("byte 1: {d} byte 2: {d}, byte 3: {d}\n", .{ inputBytes[0], inputBytes[1], inputBytes[2] });
        const first = inputBytes[0] >> 2;
        const second = ((inputBytes[0] & 0b11) << 4) | (inputBytes[1] >> 4);
        const third = ((inputBytes[1] & 0b1111) << 2) | (inputBytes[2] >> 6);
        const fourth = inputBytes[2] & 0b111111;
        std.debug.print("cutup: {d} {d} {d} {d}\n", .{ first, second, third, fourth });
        try output.appendSlice(allocator, &[_]u8{ alphabet[first], alphabet[second], alphabet[third], alphabet[fourth] });
        i += 3;
    }
    if (extra_bytes == 0) return output.items;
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

    return output.items;
}

test "simple test" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqualSlices(u8, try encrypt(gpa, @constCast("googlegooglegooglegoogle\n")), "Z29vZ2xlZ29vZ2xlZ29vZ2xlZ29vZ2xlCg==");
    try std.testing.expectEqualSlices(u8, try encrypt(gpa, @constCast("google\n")), "Z29vZ2xlCg==");
}
