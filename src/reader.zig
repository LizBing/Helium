const Reader = struct {
    bytes: []const u8,
    pos: usize = 0,

    pub fn remaining(self: *const Reader) usize {
        return self.bytes.len - self.pos;
    }

    pub fn readByte(self: *Reader) error{UnexpectedEof}!u8 {
        if (self.pos >= self.bytes.len) {
            return error.UnexpectedEof;
        }

        defer self.pos += 1;
        return self.bytes[self.pos];
    }

    pub fn readBytes(
        self: *Reader,
        len: usize,
    ) error{UnexpectedEof}![]const u8 {
        if (len > self.remaining()) {
            return error.UnexpectedEof;
        }

        const new_pos = self.pos + len;
        defer self.pos = new_pos;

        return self.bytes[self.pos..new_pos];
    }
};

const std = @import("std");

test "read wasm magic" {
    const data = [_]u8{ 0x00, 0x61, 0x73, 0x6D };

    var reader = Reader{ .bytes = &data };

    const max_int = std.math.maxInt(usize);

    try std.testing.expectEqual(4, reader.remaining());
    try std.testing.expectEqual(0x00, try reader.readByte());
    try std.testing.expectError(error.UnexpectedEof, reader.readBytes(max_int));
    try std.testing.expectEqualSlices(u8, "asm", try reader.readBytes(3));
    try std.testing.expectEqual(0, reader.remaining());
    try std.testing.expectError(error.UnexpectedEof, reader.readByte());
}
