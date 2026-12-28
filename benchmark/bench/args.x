mod bench

// Port of cpui-bench's ad-hoc CLI parsing:
//   --window NAME          child window process (any name; "list" is List, else Hello)
//   --at X,Y               --size W,H (logical pixels; invalid/missing values are ignored)
//   --skip-window          skip real window measurements
// The reference scans std::env::args() (argv[0] included) for the first exact
// flag and takes the following argument. This parser is pure and takes that list.

pub type bench_pair_t = struct {
    bool valid
    f32 x
    f32 y
}

pub type bench_args_t = struct {
    bool has_window
    string window_name
    bench_pair_t at
    bench_pair_t size
    bool skip_window
}

pub type bench_arg_t = struct {
    bool found
    string value
}

pub fn bench_pair_invalid():bench_pair_t {
    return bench_pair_t{valid: false, x: 0.0 as f32, y: 0.0 as f32}
}

// Rust pair(): split_once(',') then parse::<f32>() both sides. Anything else
// (missing comma, trailing comma, extra text) is invalid / None.
pub fn bench_parse_pair(string text):bench_pair_t {
    var comma = -1
    var i = 0
    for i < text.len() {
        if text[i] == 44 && comma < 0 {
            comma = i
        }
        i += 1
    }
    if comma < 0 {
        return bench_pair_invalid()
    }
    var left = bench_text_slice(text, 0, comma)
    var right = bench_text_slice(text, comma + 1, text.len())
    var a = bench_text_parse_f64(left)
    var b = bench_text_parse_f64(right)
    left.deinit()
    right.deinit()
    if !a.ok || !b.ok {
        return bench_pair_invalid()
    }
    return bench_pair_t{valid: true, x: a.value as f32, y: b.value as f32}
}

fn bench_args_index(vec<string> args, string key):int {
    var i = 0
    for i < args.len() {
        if args[i] == key {
            return i
        }
        i += 1
    }
    return -1
}

fn bench_args_value(vec<string> args, string key):bench_arg_t {
    var idx = bench_args_index(args, key)
    if idx < 0 || idx + 1 >= args.len() {
        return bench_arg_t{found: false, value: ''}
    }
    return bench_arg_t{found: true, value: args[idx + 1]}
}

pub fn bench_args_parse(vec<string> args):bench_args_t {
    // Windows x64 codegen workaround: set returned bool fields through
    // branches. Assigning `field = (comparison)` lets the backend's setcc
    // clobber AL, which holds the low byte of the hidden sret pointer in RAX.
    var out = bench_args_t{has_window: false, window_name: '', at: bench_pair_invalid(), size: bench_pair_invalid(), skip_window: false}
    var at_arg = bench_args_value(args, '--at')
    if at_arg.found {
        out.at = bench_parse_pair(at_arg.value)
    }
    var size_arg = bench_args_value(args, '--size')
    if size_arg.found {
        out.size = bench_parse_pair(size_arg.value)
    }
    var win_arg = bench_args_value(args, '--window')
    if win_arg.found {
        out.has_window = true
        out.window_name = win_arg.value
    }
    if bench_args_index(args, '--skip-window') >= 0 {
        out.skip_window = true
    }
    return out
}

// Options.size.unwrap_or(SMALL); Options.position = at.and_then(pair).
pub fn bench_args_window_size(bench_args_t args):bench_pair_t {
    if args.size.valid {
        return args.size
    }
    return bench_pair_t{valid: true, x: BENCH_SMALL_WIDTH as f32, y: BENCH_SMALL_HEIGHT as f32}
}
