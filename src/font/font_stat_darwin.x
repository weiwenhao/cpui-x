#!target darwin
mod font

// Where struct stat of macOS has what font_read_unix.x reads (64-bit inodes).
const FONT_STAT_UID = 16
const FONT_STAT_MTIME = 48
const FONT_STAT_SIZE = 96

fn font_stat_mode(anyptr st):u32 { return (*((st as int + 4) as anyptr as ptr<u16>)) as u32 }

// The unwritten pages of a mapped file do not count as this process's memory here.
fn font_read_forget(anyptr data, int len) {}
