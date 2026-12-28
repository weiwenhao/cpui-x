mod foundation

import allocator.types.{allocatable}
import libc
import objc

// text.x: between the strings of nax and of Foundation. This file is not generated.

const UTF8 = 4

// An NSString with the text of `s`, lent as any other: it lives until the pool is emptied.
pub fn text(string s):ns_string_t {
    var made = ns_string_t.alloc().init_with_bytes_length_encoding(s.to_cstr() as anyptr, s.len() as uint, UTF8)
    return objc.autorelease(made as anyptr) as ns_string_t
}

// A copy of the text that `a` owns, empty for null. To be freed with `deinit`.
pub fn ns_string_t.to_string_alloc(self, allocatable a):string {
    if self == null { return string.alloc(a, 0 as anyptr, 0) }
    return string.alloc(a, self.utf8_string() as anyptr, self.length_of_bytes_using_encoding(UTF8) as int)
}
