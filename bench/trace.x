mod bench

import allocator as ac

// Pure port of cpui-bench's window trace and process-output logic:
// - trace lines emitted by CPUI_TRACE:
//     "cpui: window shown at <ms> ms"
//     "cpui: frame drawn=... damaged=... repaint=..."
//     "cpui: event <debug name>"
// - startup disturbance classification (STARTUP_EVENTS),
// - occluded last-value, frames and event counts,
// - macOS `footprint -p <pid> -f bytes` and `ps -o time= -p <pid>` parsing,
// - window/binary budget decisions and verdicts.
// Spawning the child, sleeping, sampling and killing it are backend hooks.

pub type bench_event_count_t = struct {
    string name
    int count
}

pub type bench_idle_trace_t = struct {
    int frames
    vec<bench_event_count_t> events
}

pub type bench_footprint_t = struct {
    bool ok
    f64 current_mb
    f64 peak_mb
}

pub type bench_cpu_t = struct {
    bool ok
    f64 ms
}

pub type bench_window_stats_t = struct {
    bool has_shown
    f64 shown_ms
    f64 startup_peak_mb
    bool startup_disturbed
    f64 idle_mb
    f64 cpu_ms
    int frames
    vec<bench_event_count_t> events
    bool occluded
}

fn bench_trace_space(u8 b):bool {
    return b == 32 || b == 9 || b == 10 || b == 13 || b == 11 || b == 12
}

// Rust str::lines(): split on '\n', strip a trailing '\r', no extra line for
// the final newline. Returns the line end (without newline) and next start.
fn bench_trace_scan_line(string s, int start, ptr<int> out_end, ptr<int> out_next):void {
    var nl = start
    for nl < s.len() {
        if s[nl] == 10 {
            break
        }
        nl += 1
    }
    var end = nl
    if end > start && s[end - 1] == 13 {
        end -= 1
    }
    *out_end = end
    if nl < s.len() {
        *out_next = nl + 1
    } else {
        *out_next = s.len()
    }
}

fn bench_trace_span_prefix(string s, int a, int b, string prefix):bool {
    if b - a < prefix.len() {
        return false
    }
    var i = 0
    for i < prefix.len() {
        if s[a + i] != prefix[i] {
            return false
        }
        i += 1
    }
    return true
}

fn bench_trace_trim_start(string s, int a, int b):int {
    var i = a
    for i < b {
        if !bench_trace_space(s[i]) {
            break
        }
        i += 1
    }
    return i
}

fn bench_trace_trim_end(string s, int a, int b):int {
    var i = b
    for i > a {
        if !bench_trace_space(s[i - 1]) {
            break
        }
        i -= 1
    }
    return i
}

fn bench_trace_line_word(string s, int a, int b, int index, ptr<int> out_a, ptr<int> out_b):bool {
    var count = 0
    var i = a
    for i < b {
        if !bench_trace_space(s[i]) {
            break
        }
        i += 1
    }
    for i < b {
        var ws = i
        for i < b {
            if bench_trace_space(s[i]) {
                break
            }
            i += 1
        }
        if count == index {
            *out_a = ws
            *out_b = i
            return true
        }
        count += 1
        for i < b {
            if !bench_trace_space(s[i]) {
                break
            }
            i += 1
        }
    }
    return false
}

pub fn bench_trace_line_count(string trace):int {
    var count = 0
    var pos = 0
    for pos < trace.len() {
        var end = 0
        var next = 0
        bench_trace_scan_line(trace, pos, &end, &next)
        count += 1
        pos = next
    }
    return count
}

fn bench_trace_scan(string trace, int skip, ptr<int> out_frames, ptr<vec<bench_event_count_t>> out_events):void {
    var frames = 0
    var events = vec<bench_event_count_t>.alloc(&ac.heap, bench_event_count_t{name: '', count: 0}, 0)
    var event_prefix = 'cpui: event '
    var line_index = 0
    var pos = 0
    for pos < trace.len() {
        var end = 0
        var next = 0
        bench_trace_scan_line(trace, pos, &end, &next)
        if line_index >= skip {
            if bench_trace_span_prefix(trace, pos, end, 'cpui: frame') {
                frames += 1
            }
            if bench_trace_span_prefix(trace, pos, end, event_prefix) {
                var name = bench_text_slice(trace, pos + event_prefix.len(), end)
                var found = false
                var j = 0
                for j < events.len() {
                    var current = events[j]
                    if current.name == name {
                        current.count += 1
                        events[j] = current
                        found = true
                        name.deinit()
                        break
                    }
                    j += 1
                }
                if !found {
                    events.push(bench_event_count_t{name: name, count: 1})
                }
            }
        }
        line_index += 1
        pos = next
    }
    *out_frames = frames
    *out_events = events
}

pub fn bench_events_empty():vec<bench_event_count_t> {
    return vec<bench_event_count_t>.alloc(&ac.heap, bench_event_count_t{name: '', count: 0}, 0)
}

pub fn bench_events_deinit(vec<bench_event_count_t> events):void {
    var i = 0
    for i < events.len() {
        var name = events[i].name
        name.deinit()
        i += 1
    }
    events.deinit()
}

pub fn bench_trace_frames(string trace):int {
    var frames = 0
    var events = bench_events_empty()
    bench_trace_scan(trace, 0, &frames, &events)
    bench_events_deinit(events)
    return frames
}

pub fn bench_trace_events(string trace):vec<bench_event_count_t> {
    var frames = 0
    var events = bench_events_empty()
    bench_trace_scan(trace, 0, &frames, &events)
    return events
}

// `skip` is the startup line count: the reference takes
// `startup.lines().count()` after 2 s and then reads the tail of the log.
pub fn bench_trace_idle(string trace, int skip_lines):bench_idle_trace_t {
    var frames = 0
    var events = vec<bench_event_count_t>.alloc(&ac.heap, bench_event_count_t{name: '', count: 0}, 0)
    bench_trace_scan(trace, skip_lines, &frames, &events)
    return bench_idle_trace_t{frames: frames, events: events}
}

// disturbed_at_startup(): any "cpui: event " line that is not the special
// "loop running at ..." line and does not start with one of STARTUP_EVENTS.
pub fn bench_disturbed_at_startup(string trace):bool {
    var prefix = 'cpui: event '
    var pos = 0
    for pos < trace.len() {
        var end = 0
        var next = 0
        bench_trace_scan_line(trace, pos, &end, &next)
        if bench_trace_span_prefix(trace, pos, end, prefix) {
            var ra = pos + prefix.len()
            if !bench_trace_span_prefix(trace, ra, end, 'loop ') {
                var known = false
                var i = 0
                for i < bench_startup_event_count() {
                    if bench_trace_span_prefix(trace, ra, end, bench_startup_event(i)) {
                        known = true
                        break
                    }
                    i += 1
                }
                if !known {
                    return true
                }
            }
        }
        pos = next
    }
    return false
}

// First "cpui: window shown at <ms> ms" line whose value parses as f64.
pub fn bench_trace_shown_ms(string trace):bench_f64_parse_t {
    var prefix = 'cpui: window shown at '
    var pos = 0
    for pos < trace.len() {
        var end = 0
        var next = 0
        bench_trace_scan_line(trace, pos, &end, &next)
        if bench_trace_span_prefix(trace, pos, end, prefix) && end - pos >= prefix.len() + 3 {
            if trace[end - 3] == 32 && trace[end - 2] == 109 && trace[end - 1] == 115 {
                var number = bench_text_slice(trace, pos + prefix.len(), end - 3)
                var parsed = bench_text_parse_f64(number)
                number.deinit()
                if parsed.ok {
                    return parsed
                }
            }
        }
        pos = next
    }
    return bench_f64_parse_t{ok: false, value: 0.0}
}

// Last "cpui: event Occluded <bool>" in the whole trace equals true.
pub fn bench_trace_occluded(string trace):bool {
    var prefix = 'cpui: event Occluded '
    var last = false
    var pos = 0
    for pos < trace.len() {
        var end = 0
        var next = 0
        bench_trace_scan_line(trace, pos, &end, &next)
        if bench_trace_span_prefix(trace, pos, end, prefix) && end - pos == prefix.len() + 4 {
            last = trace[pos + prefix.len()] == 116 && trace[pos + prefix.len() + 1] == 114 && trace[pos + prefix.len() + 2] == 117 && trace[pos + prefix.len() + 3] == 101
        } else if bench_trace_span_prefix(trace, pos, end, prefix) {
            last = false
        }
        pos = next
    }
    return last
}

// ---- window budgets (cpui-bench main loop) ----

pub fn bench_window_disturbed(bench_window_stats_t s):bool {
    return s.events.len() > 0
}

pub fn bench_window_started(bench_window_stats_t s):bool {
    return s.has_shown && s.shown_ms <= BENCH_BUDGET_SHOWN_MS && (s.startup_disturbed || s.startup_peak_mb <= BENCH_BUDGET_STARTUP_MB)
}

pub fn bench_window_within_idle(bench_window_stats_t s):bool {
    return s.idle_mb <= BENCH_BUDGET_IDLE_MB && s.cpu_ms <= BENCH_BUDGET_IDLE_CPU_MS && s.frames == 0
}

pub fn bench_window_passes(bench_window_stats_t s):bool {
    return bench_window_started(s) && (bench_window_disturbed(s) || bench_window_within_idle(s))
}

// Exact reference order: over, disturbed, pass (occluded), pass.
pub fn bench_window_verdict(bench_window_stats_t s):string {
    if !bench_window_passes(s) {
        return 'over'
    }
    if bench_window_disturbed(s) || s.startup_disturbed {
        return 'disturbed'
    }
    if s.occluded {
        return 'pass (occluded)'
    }
    return 'pass'
}

pub fn bench_binary_passes(f64 size_mb):bool {
    return size_mb <= BENCH_BUDGET_BINARY_MB
}

pub fn bench_bytes_to_mb(f64 bytes):f64 {
    return bytes / 1048576.0
}

// footprint()'s parser: find the first line (after trim_start) starting with
// each key; the second whitespace token is bytes; both keys are required.
pub fn bench_parse_footprint(string out):bench_footprint_t {
    var current_seen = false
    var current_ok = false
    var current_mb = 0.0
    var peak_seen = false
    var peak_ok = false
    var peak_mb = 0.0
    var pos = 0
    for pos < out.len() {
        var end = 0
        var next = 0
        bench_trace_scan_line(out, pos, &end, &next)
        var ts = bench_trace_trim_start(out, pos, end)
        if !current_seen && bench_trace_span_prefix(out, ts, end, 'phys_footprint:') {
            current_seen = true
            var wa = 0
            var wb = 0
            if bench_trace_line_word(out, ts, end, 1, &wa, &wb) {
                var word = bench_text_slice(out, wa, wb)
                var parsed = bench_text_parse_f64(word)
                word.deinit()
                if parsed.ok {
                    current_ok = true
                    current_mb = parsed.value / 1048576.0
                }
            }
        }
        if !peak_seen && bench_trace_span_prefix(out, ts, end, 'phys_footprint_peak:') {
            peak_seen = true
            var wa = 0
            var wb = 0
            if bench_trace_line_word(out, ts, end, 1, &wa, &wb) {
                var word = bench_text_slice(out, wa, wb)
                var parsed = bench_text_parse_f64(word)
                word.deinit()
                if parsed.ok {
                    peak_ok = true
                    peak_mb = parsed.value / 1048576.0
                }
            }
        }
        pos = next
    }
    // Windows x64 codegen workaround: boolean results entering a returned
    // struct go through a branch, never `field = comparison` (setcc clobbers
    // the hidden sret pointer in RAX).
    var res = bench_footprint_t{ok: false, current_mb: current_mb, peak_mb: peak_mb}
    if current_ok && peak_ok {
        res.ok = true
    }
    return res
}

// ps -o time= -p pid -> trim, split at first ':', parse both f64,
// (minutes * 60 + seconds) * 1000 ms.
pub fn bench_parse_cpu_ms(string out):bench_cpu_t {
    var a = bench_trace_trim_start(out, 0, out.len())
    var b = bench_trace_trim_end(out, a, out.len())
    var colon = -1
    var i = a
    for i < b {
        if out[i] == 58 {
            colon = i
            break
        }
        i += 1
    }
    if colon < 0 {
        return bench_cpu_t{ok: false, ms: 0.0}
    }
    var minutes_text = bench_text_slice(out, a, colon)
    var seconds_text = bench_text_slice(out, colon + 1, b)
    var minutes = bench_text_parse_f64(minutes_text)
    var seconds = bench_text_parse_f64(seconds_text)
    minutes_text.deinit()
    seconds_text.deinit()
    if !minutes.ok || !seconds.ok {
        return bench_cpu_t{ok: false, ms: 0.0}
    }
    return bench_cpu_t{ok: true, ms: (minutes.value * 60.0 + seconds.value) * 1000.0}
}
