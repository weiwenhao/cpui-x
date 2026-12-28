mod core

import cpui.render as render

// The scans a text input runs over its whole text or all its lines each frame, as nax asm:
// the common ends of the text before and after an edit (Wrapped::rewrap), where a paragraph
// starts and ends, the lines' partition points and the shift of the lines after an edit,
// hashing the lines for damage, and counting and finding characters for a password's dots and a
// length limit.
//
// Lines are text_wrap_range_t {int start, int end}: 16 bytes. Input lines are
// ui_core_range_t {u32 start, u32 end}: 8 bytes, written as one little-endian word.

// common_prefix: the length of the bytes `a` and `b` start with in common, of `n`; blocks of 32
// bytes and 8-byte words first, then bytes.
pub asm ui_text_input_common_prefix(anyptr a, anyptr b, int n):int {
    i64 i = 0
    i64 words = SHR n, 3
    words = SHL words, 3
    i64 blocks = SHR n, 5
    blocks = SHL blocks, 5
next_block:
    BGE i, blocks, next_word
    anyptr p32 = ADD a, i
    anyptr q32 = ADD b, i
    u64 a0 = LD [p32]
    u64 b0 = LD [q32]
    u64 a1 = LD [p32 + 8]
    u64 b1 = LD [q32 + 8]
    u64 a2 = LD [p32 + 16]
    u64 b2 = LD [q32 + 16]
    u64 a3 = LD [p32 + 24]
    u64 b3 = LD [q32 + 24]
    a0 = XOR a0, b0
    a1 = XOR a1, b1
    a2 = XOR a2, b2
    a3 = XOR a3, b3
    a0 = OR a0, a1
    a2 = OR a2, a3
    a0 = OR a0, a2
    BNE a0, 0, next_word
    i = ADD i, 32
    JMP next_block
next_word:
    BGE i, words, next_byte
    u64 x = LD [a + i]
    u64 y = LD [b + i]
    BNE x, y, next_byte
    i = ADD i, 8
    JMP next_word
next_byte:
    BGE i, n, done
    u8 p = LD [a + i]
    u8 q = LD [b + i]
    BNE p, q, done
    i = ADD i, 1
    JMP next_byte
done:
    RET i
}

// common_suffix: the length of the bytes ending at `a_end` and `b_end` in common, of `n`.
pub asm ui_text_input_common_suffix(anyptr a_end, anyptr b_end, int n):int {
    i64 i = 0
next_block:
    i64 further = ADD i, 32
    BLT n, further, next_word
    anyptr p32 = SUB a_end, further
    anyptr q32 = SUB b_end, further
    u64 a0 = LD [p32]
    u64 b0 = LD [q32]
    u64 a1 = LD [p32 + 8]
    u64 b1 = LD [q32 + 8]
    u64 a2 = LD [p32 + 16]
    u64 b2 = LD [q32 + 16]
    u64 a3 = LD [p32 + 24]
    u64 b3 = LD [q32 + 24]
    a0 = XOR a0, b0
    a1 = XOR a1, b1
    a2 = XOR a2, b2
    a3 = XOR a3, b3
    a0 = OR a0, a1
    a2 = OR a2, a3
    a0 = OR a0, a2
    BNE a0, 0, next_word
    i = MOV further
    JMP next_block
next_word:
    i64 next = ADD i, 8
    BLT n, next, next_byte
    anyptr pa = SUB a_end, next
    anyptr pb = SUB b_end, next
    u64 x = LD [pa]
    u64 y = LD [pb]
    BNE x, y, next_byte
    i = MOV next
    JMP next_word
next_byte:
    BGE i, n, done
    i64 k = ADD i, 1
    anyptr qa = SUB a_end, k
    anyptr qb = SUB b_end, k
    u8 p = LD [qa]
    u8 q = LD [qb]
    BNE p, q, done
    i = MOV k
    JMP next_byte
done:
    RET i
}

// text[..pos].rfind('\n').map_or(0, |i| i + 1): where the paragraph holding `pos` starts.
pub asm ui_text_input_line_start(anyptr data, int pos):int {
    i64 i = pos
    i64 zero = 0
next:
    BGE zero, i, start
    i64 k = SUB i, 1
    u8 c = LD [data + k]
    BEQ c, 10, found
    i = MOV k
    JMP next
found:
    RET i
start:
    RET zero
}

// text[pos..].find('\n').map_or(len, |i| pos + i): where the paragraph holding `pos` ends.
pub asm ui_text_input_line_end(anyptr data, int pos, int len):int {
    i64 i = pos
next:
    BGE i, len, done
    u8 c = LD [data + i]
    BEQ c, 10, done
    i = ADD i, 1
    JMP next
done:
    RET i
}

// lines.partition_point(|&(a, _)| a < pos), the lines sorted by their starts.
pub asm ui_text_input_lines_before(anyptr lines, int count, int pos):int {
    i64 lo = 0
    i64 hi = count
next:
    BGE lo, hi, done
    i64 mid = ADD lo, hi
    mid = SHR mid, 1
    i64 off = SHL mid, 4
    i64 a = LD [lines + off]
    BLT a, pos, right
    hi = MOV mid
    JMP next
right:
    lo = ADD mid, 1
    JMP next
done:
    RET lo
}

// lines.partition_point(|&(a, _)| a <= pos)
pub asm ui_text_input_lines_through(anyptr lines, int count, int pos):int {
    i64 lo = 0
    i64 hi = count
next:
    BGE lo, hi, done
    i64 mid = ADD lo, hi
    mid = SHR mid, 1
    i64 off = SHL mid, 4
    i64 a = LD [lines + off]
    BLE a, pos, right
    hi = MOV mid
    JMP next
right:
    lo = ADD mid, 1
    JMP next
done:
    RET lo
}

// for line in &mut lines[from..count] { line.0 += delta; line.1 += delta }
pub asm ui_text_input_lines_shift(anyptr lines, int from, int count, int delta) {
    i64 off = SHL from, 4
    anyptr p = ADD lines, off
    i64 end_off = SHL count, 4
    anyptr end = ADD lines, end_off
    anyptr last = SUB end, 32
next_two:
    BGT p, last, next
    i64 a0 = LD [p]
    i64 b0 = LD [p + 8]
    i64 a1 = LD [p + 16]
    i64 b1 = LD [p + 24]
    a0 = ADD a0, delta
    b0 = ADD b0, delta
    a1 = ADD a1, delta
    b1 = ADD b1, delta
    [p] = ST a0
    [p + 8] = ST b0
    [p + 16] = ST a1
    [p + 24] = ST b1
    p = ADD p, 32
    JMP next_two
next:
    BGE p, end, done
    i64 a = LD [p]
    i64 b = LD [p + 8]
    a = ADD a, delta
    b = ADD b, delta
    [p] = ST a
    [p + 8] = ST b
    p = ADD p, 16
    JMP next
done:
    RET
}

// for &(a, b) in input_lines { (a - base, b - base).hash(h) }: FxHash of one word a line.
pub asm ui_text_input_hash_lines(u64 hash, anyptr lines, int count, int base):u64 {
    u64 seed = 0x517cc1b727220a95
    i64 i = 0
next:
    BGE i, count, done
    u32 a = LD [lines]
    u32 b = LD [lines + 4]
    i64 wa = UEXT a
    i64 wb = UEXT b
    wa = SUB wa, base
    wb = SUB wb, base
    wb = SHL wb, 32
    wa = OR wa, wb
    hash = render.ROTL64 hash, 5
    hash = XOR hash, wa
    hash = MUL hash, seed
    lines = ADD lines, 8
    i = ADD i, 1
    JMP next
done:
    RET hash
}

// value.chars().count(): the bytes that start a character.
pub asm ui_text_input_count_chars(anyptr data, int len):int {
    i64 i = 0
    i64 n = 0
next:
    BGE i, len, done
    u8 c = LD [data + i]
    i64 w = UEXT c
    w = AND w, 192
    i = ADD i, 1
    BEQ w, 128, next
    n = ADD n, 1
    JMP next
done:
    RET n
}

// value.char_indices().nth(nth).map_or(len, |(i, _)| i)
pub asm ui_text_input_char_offset(anyptr data, int len, int nth):int {
    i64 i = 0
    i64 n = 0
next:
    BGE i, len, done
    u8 c = LD [data + i]
    i64 w = UEXT c
    w = AND w, 192
    BEQ w, 128, inside
    BEQ n, nth, done
    n = ADD n, 1
inside:
    i = ADD i, 1
    JMP next
done:
    RET i
}

// text.contains(['\n', '\r']) over `len` bytes.
pub asm ui_text_input_has_break(anyptr data, int len):int {
    i64 i = 0
    i64 yes = 1
next:
    BGE i, len, none
    u8 c = LD [data + i]
    BEQ c, 10, found
    BEQ c, 13, found
    i = ADD i, 1
    JMP next
found:
    RET yes
none:
    i64 no = 0
    RET no
}
