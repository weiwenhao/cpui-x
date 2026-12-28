mod render

// Properties of characters, as tables of numbers in rising order:
//  - runs: the first character << 8 and what it is, which holds up to the next run. The first run begins at 0.
//  - ranges, for sets of characters: the first character << 11 and how many follow it.
// A `cp` below 0 is found behind the last character.

pub fn char_table_at(ptr<u32> table, int at):u32 {
    return *((table as anyptr as int + at * 4) as anyptr as ptr<u32>)
}

// The place of the last of the `count` numbers that is not above `key`, -1 if all are.
pub fn char_table_last(ptr<u32> table, int count, u32 key):int {
    var lo = 0
    var hi = count
    for lo < hi {
        var mid = (lo + hi) / 2
        if char_table_at(table, mid) <= key { lo = mid + 1 } else { hi = mid }
    }
    return lo - 1
}

// What `cp` is, with the first and the last character of its run.
pub fn char_run(ptr<u32> runs, int count, int cp):(int, int, int) {
    var at = char_table_last(runs, count, ((cp as u32) << 8) | 0xff)
    var run = char_table_at(runs, at)
    var last = 0xffffff
    if at + 1 < count { last = ((char_table_at(runs, at + 1) >> 8) as int) - 1 }
    return ((run & 0xff) as int, (run >> 8) as int, last)
}

pub fn char_run_kind(ptr<u32> runs, int count, int cp):int {
    var at = char_table_last(runs, count, ((cp as u32) << 8) | 0xff)
    return (char_table_at(runs, at) & 0xff) as int
}

pub fn char_in_ranges(ptr<u32> ranges, int count, int cp):bool {
    var at = char_table_last(ranges, count, ((cp as u32) << 11) | 0x7ff)
    if at < 0 { return false }
    var range = char_table_at(ranges, at)
    return (cp as u32) - (range >> 11) <= (range & 0x7ff)
}
