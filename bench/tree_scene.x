mod bench

import libc
import cpui.core as core

// Port of cpui-bench's Files app (tools/cpui-bench/src/main.rs, Files::ui), line for line:
//
//   ui.scroll().fill().children(|ui| {
//       ui.tree(&mut self.selected).children(|tree| {
//           for f in 0..100 {
//               let folder = tree.item((f, usize::MAX), format_args!("文件夹 {f}"));
//               folder.default_open(true).children(|tree| {
//                   for i in 0..100 {
//                       tree.item((f, i), format_args!("file-{f}-{i}.rs")).show();
//                   }
//               });
//           }
//       });
//   });
//
// All 10,100 items are declared in every frame; the tree builds the rows near view. The value
// (f, i) is (f << 32) | i, with usize::MAX as 0xffffffff. A label is formatted on the stack and
// written to the frame's strings at once, where format_args! is written piece by piece.

pub type bench_tree_state_t:core.app_t = struct {
    core.tree_option_t selected
    int ui_calls
}

pub fn bench_tree_state_new(f32 viewport_height):bench_tree_state_t {
    return bench_tree_state_t{}
}

pub fn bench_tree_state_deinit(ptr<bench_tree_state_t> s):void {
}

// The value of item (f, i).
fn bench_tree_key(int f, u64 i):u64 {
    return ((f as u64) << 32) | i
}

// Writes `v` (at least 0) in decimal into `buf` at `at`; returns where it ends.
fn bench_tree_put_int(anyptr buf, int at, int v):int {
    var len = 1
    var rest = v
    for rest >= 10 {
        rest = rest / 10
        len += 1
    }
    var end = at + len
    var k = end
    rest = v
    for k > at {
        k -= 1
        var p = ((buf as int + k) as anyptr) as ptr<u8>
        *p = (48 + rest % 10) as u8
        rest = rest / 10
    }
    return end
}

// Copies `s` into `buf` at `at`; returns where it ends.
fn bench_tree_put_str(anyptr buf, int at, string s):int {
    libc.memmove((buf as int + at) as anyptr, s.ref(), s.len() as u64)
    return at + s.len()
}

// format_args!("文件夹 {f}") into the frame's strings; returns where it starts.
fn bench_tree_folder_label(ptr<core.ui_core_t> ui, int f):u32 {
    var start = ui.text_mark()
    [u8; 32] buf = []
    var b = &buf[0] as anyptr
    var n = bench_tree_put_str(b, 0, '文件夹 ')
    n = bench_tree_put_int(b, n, f)
    ui.write_bytes(b, n)
    return start
}

// format_args!("file-{f}-{i}.rs") into the frame's strings; returns where it starts.
fn bench_tree_file_label(ptr<core.ui_core_t> ui, int f, int i):u32 {
    var start = ui.text_mark()
    [u8; 32] buf = []
    var b = &buf[0] as anyptr
    var n = bench_tree_put_str(b, 0, 'file-')
    n = bench_tree_put_int(b, n, f)
    n = bench_tree_put_str(b, n, '-')
    n = bench_tree_put_int(b, n, i)
    n = bench_tree_put_str(b, n, '.rs')
    ui.write_bytes(b, n)
    return start
}

pub fn bench_tree_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.tree_view(&self.selected).children(fn(ptr<core.tree_ui_t> tree) {
            var f = 0
            for f < BENCH_FILE_FOLDERS {
                var folder = tree.item_written(bench_tree_key(f, 0xffffffff as u64), bench_tree_folder_label(tree.ui, f))
                folder.default_open(true).children(fn(ptr<core.tree_ui_t> tree) {
                    var i = 0
                    for i < BENCH_FILES_PER_FOLDER {
                        tree.item_written(bench_tree_key(f, i as u64), bench_tree_file_label(tree.ui, f, i)).show()
                        i += 1
                    }
                })
                f += 1
            }
        })
    })
}

pub fn bench_tree_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_tree_state_t>
    s.ui(ui)
}

// What the last frame showed, read after it for the report: the scroll offset, how many items the
// tree declared, and the rows it built as [first, end) of the declared ones.
pub type bench_tree_report_t = struct {
    f32 offset
    int declared
    int built
    int first_row
    int end_row
}

pub fn bench_tree_report(ptr<core.ui_core_t> ui):bench_tree_report_t {
    var out = bench_tree_report_t{}
    if ui.scroll_areas.len() > 0 { out.offset = ui.scroll_offset(ui.scroll_areas[0].id) }
    var lines = ui.ctx.tree_lines.len()
    out.declared = lines
    out.first_row = -1
    var a = 0
    for a < ui.ctx.access.len() {
        if ui.ctx.access[a].role == core.ACCESS_ROLE_TREE_ITEM {
            out.built += 1
            var id = ui.ctx.access[a].id
            var row = 0
            for row < lines {
                if ui.ctx.tree_lines[row].item == id { break }
                row += 1
            }
            if row < lines {
                // The rows in view are one run; a far row built as the tree's Tab stop (tree.rs)
                // starts no run of its own.
                if out.first_row < 0 || row != out.end_row { out.first_row = row }
                out.end_row = row + 1
            }
        }
        a += 1
    }
    if out.first_row < 0 { out.first_row = 0 }
    return out
}
