mod bench

// Table port of tools/cpui-bench/src/main.rs frame_timings() and its constants.
// Values use f64 because Nax x float literals are f64; backend hooks convert
// sizes to f32 when constructing Offscreen/Options. Scene ids are the stable
// identifiers used by reports and by the CPUI-vs-cpui-x comparison harness.

pub const BENCH_FRAMES = 240
pub const BENCH_WARMUP = 20
pub const BENCH_REFRESH_US = 16667

pub const BENCH_SMALL_WIDTH = 800.0
pub const BENCH_SMALL_HEIGHT = 600.0
pub const BENCH_FULL_6K_WIDTH = 2764.0
pub const BENCH_FULL_6K_HEIGHT = 1660.0

pub const BENCH_TREE_BUDGET = 2.3
pub const BENCH_SELECT_BUDGET = 0.12
pub const BENCH_TEXTAREA_BUDGET = 2.25
pub const BENCH_CARDS_BUDGET = 0.75
pub const BENCH_CARDS_6K_BUDGET = 2.1

pub const BENCH_BUDGET_IDLE_MB = 30.0
pub const BENCH_BUDGET_IDLE_CPU_MS = 30.0
pub const BENCH_BUDGET_STARTUP_MB = 30.0
pub const BENCH_BUDGET_SHOWN_MS = 100.0
pub const BENCH_BUDGET_BINARY_MB = 3.0

pub const BENCH_SCENE_IDLE = 0
pub const BENCH_SCENE_HOVER = 1
pub const BENCH_SCENE_TYPING = 2
pub const BENCH_SCENE_FULL_FRAME = 3
pub const BENCH_SCENE_ARABIC_FULL = 4
pub const BENCH_SCENE_LIST_SCROLL = 5
pub const BENCH_SCENE_TREE_SCROLL = 6
pub const BENCH_SCENE_SELECT_OPEN = 7
pub const BENCH_SCENE_TEXTAREA_TYPING = 8
pub const BENCH_SCENE_LIST_SCROLL_6K = 9
pub const BENCH_SCENE_LIST_FULL_6K = 10
pub const BENCH_SCENE_LIST_SUBPIXEL_6K = 11
pub const BENCH_SCENE_CARDS_SCROLL = 12
pub const BENCH_SCENE_CARDS_SCROLL_6K = 13
pub const BENCH_SCENE_COUNT = 14

pub const BENCH_APP_HELLO = 0
pub const BENCH_APP_ARABIC = 1
pub const BENCH_APP_LIST = 2
pub const BENCH_APP_CARDS = 3
pub const BENCH_APP_FILES = 4
pub const BENCH_APP_CHOICES = 5
pub const BENCH_APP_NOTES = 6

pub const BENCH_DRIVE_NONE = 0
pub const BENCH_DRIVE_HOVER = 1
pub const BENCH_DRIVE_TYPING = 2
pub const BENCH_DRIVE_SCROLL = 3
pub const BENCH_DRIVE_SELECT = 4
pub const BENCH_DRIVE_TEXTAREA = 5

pub const BENCH_POINTER_KEEP = 0
pub const BENCH_POINTER_FIXED = 1
pub const BENCH_POINTER_HELLO_BUTTON = 2
pub const BENCH_POINTER_INPUT = 3
pub const BENCH_POINTER_CHOICE_FIELD = 4
pub const BENCH_POINTER_CHOICE_OPTION = 5

pub const BENCH_KEYS_NONE = 0
// typing 800x600 clears with [End] + 19 Backspace.
pub const BENCH_KEYS_END_AND_BACKSPACE = 1
// typing the 10,000-line input clears with 19 Backspace (no End).
pub const BENCH_KEYS_BACKSPACE = 2

pub const BENCH_WINDOW_COUNT = 2
pub const BENCH_WINDOW_HELLO = 0
pub const BENCH_WINDOW_LIST = 1

pub type bench_scene_t = struct {
    int id
    string name
    f64 budget_ms
    int app
    f64 width
    f64 height
    bool full_redraw
    int drive
    bool subpixel
}

pub type bench_input_plan_t = struct {
    int pointer_kind
    int pointer_slot
    f64 pointer_x
    f64 pointer_y
    bool pressed
    bool released
    bool scroll
    f64 scroll_y
    int keys
    bool push_char
    bool subpixel_rgb
}

fn bench_scene_make(int id, string name, f64 budget, int app, f64 w, f64 h, bool full, int drive, bool subpixel):bench_scene_t {
    return bench_scene_t{id: id, name: name, budget_ms: budget, app: app, width: w, height: h, full_redraw: full, drive: drive, subpixel: subpixel}
}

pub fn bench_scene_count():int {
    return BENCH_SCENE_COUNT
}

pub fn bench_scene_valid(int scene):bool {
    return scene >= 0 && scene < BENCH_SCENE_COUNT
}

pub fn bench_scene(int scene):bench_scene_t {
    if scene == BENCH_SCENE_IDLE {
        return bench_scene_make(scene, 'idle frame 800×600', 0.01, BENCH_APP_HELLO, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_NONE, false)
    } else if scene == BENCH_SCENE_HOVER {
        return bench_scene_make(scene, 'hover 800×600', 0.05, BENCH_APP_HELLO, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_HOVER, false)
    } else if scene == BENCH_SCENE_TYPING {
        return bench_scene_make(scene, 'typing 800×600', 0.2, BENCH_APP_HELLO, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_TYPING, false)
    } else if scene == BENCH_SCENE_FULL_FRAME {
        return bench_scene_make(scene, 'full frame 800×600', 0.25, BENCH_APP_HELLO, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, true, BENCH_DRIVE_NONE, false)
    } else if scene == BENCH_SCENE_ARABIC_FULL {
        return bench_scene_make(scene, 'Arabic full frame 800×600', 0.35, BENCH_APP_ARABIC, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, true, BENCH_DRIVE_NONE, false)
    } else if scene == BENCH_SCENE_LIST_SCROLL {
        return bench_scene_make(scene, 'list scroll 800×600', 0.5, BENCH_APP_LIST, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_SCROLL, false)
    } else if scene == BENCH_SCENE_TREE_SCROLL {
        return bench_scene_make(scene, 'tree scroll 10,000 rows', BENCH_TREE_BUDGET, BENCH_APP_FILES, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_SCROLL, false)
    } else if scene == BENCH_SCENE_SELECT_OPEN {
        return bench_scene_make(scene, 'open select 1,000 options', BENCH_SELECT_BUDGET, BENCH_APP_CHOICES, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_SELECT, false)
    } else if scene == BENCH_SCENE_TEXTAREA_TYPING {
        return bench_scene_make(scene, 'typing 10,000-line input', BENCH_TEXTAREA_BUDGET, BENCH_APP_NOTES, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_TEXTAREA, false)
    } else if scene == BENCH_SCENE_LIST_SCROLL_6K {
        return bench_scene_make(scene, 'list scroll 6K', 1.25, BENCH_APP_LIST, BENCH_FULL_6K_WIDTH, BENCH_FULL_6K_HEIGHT, false, BENCH_DRIVE_SCROLL, false)
    } else if scene == BENCH_SCENE_LIST_FULL_6K {
        return bench_scene_make(scene, 'list full frame 6K', 1.35, BENCH_APP_LIST, BENCH_FULL_6K_WIDTH, BENCH_FULL_6K_HEIGHT, true, BENCH_DRIVE_SCROLL, false)
    } else if scene == BENCH_SCENE_LIST_SUBPIXEL_6K {
        return bench_scene_make(scene, 'subpixel list frame 6K', 2.0, BENCH_APP_LIST, BENCH_FULL_6K_WIDTH, BENCH_FULL_6K_HEIGHT, true, BENCH_DRIVE_SCROLL, true)
    } else if scene == BENCH_SCENE_CARDS_SCROLL {
        return bench_scene_make(scene, 'cards scroll 800×600', BENCH_CARDS_BUDGET, BENCH_APP_CARDS, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_SCROLL, false)
    } else if scene == BENCH_SCENE_CARDS_SCROLL_6K {
        return bench_scene_make(scene, 'cards scroll 6K', BENCH_CARDS_6K_BUDGET, BENCH_APP_CARDS, BENCH_FULL_6K_WIDTH, BENCH_FULL_6K_HEIGHT, false, BENCH_DRIVE_SCROLL, false)
    }
    return bench_scene_make(scene, '', 0.0, BENCH_APP_HELLO, BENCH_SMALL_WIDTH, BENCH_SMALL_HEIGHT, false, BENCH_DRIVE_NONE, false)
}

pub fn bench_scene_name(int scene):string {
    var spec = bench_scene(scene)
    return spec.name
}

pub fn bench_scene_budget(int scene):f64 {
    var spec = bench_scene(scene)
    return spec.budget_ms
}

pub fn bench_scene_index(string name):int {
    var i = 0
    for i < BENCH_SCENE_COUNT {
        var spec = bench_scene(i)
        if spec.name == name {
            return i
        }
        i += 1
    }
    return -1
}

fn bench_input_plan_empty():bench_input_plan_t {
    return bench_input_plan_t{pointer_kind: BENCH_POINTER_KEEP, pointer_slot: 0, pointer_x: 0.0, pointer_y: 0.0, pressed: false, released: false, scroll: false, scroll_y: 0.0, keys: BENCH_KEYS_NONE, push_char: false, subpixel_rgb: false}
}

// Pure input schedule: step(&mut ctx, &app, i) for frame i. Coordinates that
// depend on widget layout are symbolic pointer kinds the backend hook resolves
// (center of Hello buttons/input, Choices field; option y = field.bottom +
// 24 + slot*32, x = field.x + 40).
pub fn bench_input_plan(int scene, int frame):bench_input_plan_t {
    var spec = bench_scene(scene)
    var out = bench_input_plan_empty()
    out.subpixel_rgb = spec.subpixel
    if spec.drive == BENCH_DRIVE_SCROLL {
        out.pointer_kind = BENCH_POINTER_FIXED
        out.pointer_x = 200.0
        out.pointer_y = 300.0
        out.scroll = true
        out.scroll_y = 7.0
        // Long runs for a profiler (FRAMES) turn back before the end of the content.
        if (frame / 2000) % 2 == 1 { out.scroll_y = -7.0 }
        return out
    }
    if spec.drive == BENCH_DRIVE_HOVER {
        out.pointer_kind = BENCH_POINTER_HELLO_BUTTON
        out.pointer_slot = frame % 2
        return out
    }
    if spec.drive == BENCH_DRIVE_TYPING || spec.drive == BENCH_DRIVE_TEXTAREA {
        if frame < 3 {
            return out
        }
        if frame == 3 {
            out.pointer_kind = BENCH_POINTER_INPUT
            out.pressed = true
            return out
        }
        if frame == 4 {
            out.released = true
            return out
        }
        if frame % 24 == 0 {
            if spec.drive == BENCH_DRIVE_TYPING {
                out.keys = BENCH_KEYS_END_AND_BACKSPACE
            } else {
                out.keys = BENCH_KEYS_BACKSPACE
            }
        } else {
            out.push_char = true
        }
        return out
    }
    if spec.drive == BENCH_DRIVE_SELECT {
        if frame < 3 {
            return out
        }
        if frame == 3 {
            out.pointer_kind = BENCH_POINTER_CHOICE_FIELD
            out.pressed = true
            return out
        }
        if frame == 4 {
            out.released = true
            return out
        }
        out.pointer_kind = BENCH_POINTER_CHOICE_OPTION
        out.pointer_slot = frame % 2
        return out
    }
    return out
}

// Window scenes in cpui-bench main.rs: ["hello", "list"].
pub fn bench_window_count():int {
    return BENCH_WINDOW_COUNT
}

pub fn bench_window_name(int index):string {
    if index == BENCH_WINDOW_LIST {
        return 'list'
    }
    return 'hello'
}

pub fn bench_window_app(string name):int {
    if name == 'list' {
        return BENCH_APP_LIST
    }
    return BENCH_APP_HELLO
}

// Options.title = format!("cpui-bench {name}").
pub fn bench_window_title(string name):string {
    var b = bench_buf_new()
    b.push_str('cpui-bench ')
    b.push_str(name)
    return b.finish()
}

pub fn bench_window_is_measured_name(string name):bool {
    return name == 'hello' || name == 'list'
}

pub fn bench_startup_event_count():int {
    return 5
}

// STARTUP_EVENTS = ["Resized", "ScaleFactorChanged", "Focused", "Occluded",
// "Moved"]: events the window system sends at startup; others are disturbance.
pub fn bench_startup_event(int index):string {
    if index == 0 {
        return 'Resized'
    } else if index == 1 {
        return 'ScaleFactorChanged'
    } else if index == 2 {
        return 'Focused'
    } else if index == 3 {
        return 'Occluded'
    } else if index == 4 {
        return 'Moved'
    }
    return ''
}
