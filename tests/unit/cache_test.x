import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui-render/src/cache/tests.rs: Generations, the generational cache.
//
// nax has no generic Generations<K, V>: each cache ports it for its own entries. These tests run
// through the glyph sprite generations (render/text_glyphs.x glyph_generations_t, the port of
// Generations<(GlyphKey, i16), Glyph>), whose cost per entry is its pixel bytes plus the entry's
// size. Rust's tests give every entry a cost of 1; here an entry without pixels costs ENTRY, so
// each byte limit is the Rust one times ENTRY. `get` is get_or_insert_with: the sprite when found
// (one in the old generation moves back), otherwise made and stored.

fn key_of(int key):r.glyph_key_t {
    return r.glyph_key_t{glyph: key as u16, size: 1 as u32}
}

fn entry():int {
    return @sizeof(r.glyph_sprite_entry_t)
}

// get_or_insert_with with `make` counting into `made`.
fn get(ptr<r.glyph_generations_t> cache, int key, ptr<int> made) {
    if cache.lookup_sprite(key_of(key), 0 as i16) != null { return }
    *made = *made + 1
    cache.store_sprite(key_of(key), 0 as i16, r.glyph_sprite_t{width: key as u16})
}

fn generations(int cap):r.glyph_generations_t {
    var cache = r.glyph_generations_new()
    cache.cap = cap * entry()
    cache.hard = cap * entry()
    return cache
}

fn per_frame(int cap):r.glyph_generations_t {
    var cache = r.glyph_generations_new()
    cache.cap = cap * entry()
    cache.hard = cap * 4 * entry()
    return cache
}

fn generations_keep_what_was_just_used() {
    // Entries moved back from the old generation are not rebuilt.
    var cache = generations(2)
    var made = 0
    [int; 6] keys = [1, 2, 3, 4, 1, 4]
    var i = 0
    for i < 6 {
        get(&cache, keys[i], &made)
        var found = cache.lookup_sprite(key_of(keys[i]), 0 as i16)
        tk.check(found != null && found.width as int == keys[i], 'generations_keep_what_was_just_used: value')
        i += 1
    }
    tk.check(made == 4, tk.cat('generations_keep_what_was_just_used: made ', tk.itoa(made)))
}

fn a_spike_generation_does_not_keep_its_bucket_table() {
    var cache = r.glyph_generations_new()
    cache.cap = 1 << 60
    cache.hard = 1 << 60
    var made = 0
    var key = 0
    for key < 1000 {
        get(&cache, key, &made)
        key += 1
    }
    var spike = cache.new_gen.buckets.len()
    cache.cap = 0
    cache.new_frame()
    key = 0
    for key < 4 {
        get(&cache, key, &made)
        key += 1
    }
    cache.new_frame()
    tk.check(cache.new_gen.buckets.len() < spike, tk.cat('a_spike_generation_does_not_keep_its_bucket_table: ', tk.itoa(cache.new_gen.buckets.len())))
}

fn frame_of(ptr<r.glyph_generations_t> cache, ptr<int> made) {
    var key = 0
    for key < 8 {
        get(cache, key, made)
        key += 1
    }
}

fn per_frame_generations_keep_a_frame_larger_than_one_generation() {
    // 8 entries per frame, room for 4: only per-frame rotation hits from the second frame on.
    var cache = per_frame(4)
    var made = 0
    var i = 0
    for i < 3 {
        cache.new_frame()
        frame_of(&cache, &made)
        i += 1
    }
    tk.check(made == 8, tk.cat('per_frame_generations_keep_a_frame_larger_than_one_generation: made ', tk.itoa(made)))

    // Four times the limit forces rotation within a frame.
    var small = per_frame(1)
    var made2 = 0
    var key = 0
    for key < 10 {
        get(&small, key, &made2)
        key += 1
    }
    tk.check(small.new_gen.bytes <= 5 * entry(), 'per_frame_generations_keep_a_frame_larger_than_one_generation: bounded')
}

fn main() {
    generations_keep_what_was_just_used()
    a_spike_generation_does_not_keep_its_bucket_table()
    per_frame_generations_keep_a_frame_larger_than_one_generation()
    tk.report('u_cache')
}
