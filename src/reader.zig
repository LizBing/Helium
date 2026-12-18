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

    const LebByte = packed struct(u8) {
        payload: u7,
        continuation: bool,
    };

    pub fn readU32(self: *Reader) error{
        UnexpectedEof,
        IntegerTooLarge,
        IntegerRepresentationTooLong,
    }!u32 {
        const original_pos = self.pos;
        errdefer self.pos = original_pos;

        const step: u5 = 7;
        var count: u3 = 0;

        var res: u64 = 0;
        var continuation = true;
        while (continuation) : (count += 1) {
            if (count == 5) {
                return error.IntegerRepresentationTooLong;
            }

            const byte = try self.readByte();
            const leb: LebByte = @bitCast(byte);
            continuation = leb.continuation;

            res |= @as(u64, leb.payload) << (step * count);
        }
        if (res > std.math.maxInt(u32)) {
            return error.IntegerTooLarge;
        }

        return @intCast(res);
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

fn readLeb128FromSlice(slice: []const u8) error{
    UnexpectedEof,
    IntegerTooLarge,
    IntegerRepresentationTooLong,
}!u32 {
    var reader = Reader{ .bytes = slice };
    return reader.readU32();
}

test "LEB128 reading" {
    try std.testing.expectEqual(0, try readLeb128FromSlice(&[_]u8{0x00}));
    try std.testing.expectEqual(1, try readLeb128FromSlice(&[_]u8{0x01}));
    try std.testing.expectEqual(127, try readLeb128FromSlice(&[_]u8{0x7F}));
    try std.testing.expectEqual(128, try readLeb128FromSlice(&[_]u8{ 0x80, 0x01 }));
    try std.testing.expectEqual(300, try readLeb128FromSlice(&[_]u8{ 0xAC, 0x02 }));
    try std.testing.expectEqual(624485, try readLeb128FromSlice(&[_]u8{ 0xE5, 0x8E, 0x26 }));
    try std.testing.expectEqual(4294967295, try readLeb128FromSlice(&[_]u8{ 0xFF, 0xFF, 0xFF, 0xFF, 0x0F }));
    try std.testing.expectEqual(0, try readLeb128FromSlice(&[_]u8{ 0x80, 0x00 }));
    try std.testing.expectEqual(0, try readLeb128FromSlice(&[_]u8{ 0x80, 0x80, 0x80, 0x80, 0x00 }));
    try std.testing.expectError(error.UnexpectedEof, readLeb128FromSlice(&[_]u8{0x80}));
    try std.testing.expectError(error.IntegerTooLarge, readLeb128FromSlice(&[_]u8{ 0xFF, 0xFF, 0xFF, 0xFF, 0x10 }));
    try std.testing.expectError(error.IntegerRepresentationTooLong, readLeb128FromSlice(&[_]u8{ 0x80, 0x80, 0x80, 0x80, 0x80, 0x80 }));
}
