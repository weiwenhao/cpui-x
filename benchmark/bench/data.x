mod bench

// Deterministic content from the cpui-bench scene definitions. The full-sized
// Notes text is built on demand so callers can keep tests tiny; the constants
// below match the reference app declarations.

pub const BENCH_LIST_ROWS = 100000
pub const BENCH_LIST_ROW_HEIGHT = 28.0
pub const BENCH_CARD_COUNT = 200
pub const BENCH_FILE_FOLDERS = 100
pub const BENCH_FILES_PER_FOLDER = 100
pub const BENCH_FILE_ROWS = 10000
pub const BENCH_CHOICE_COUNT = 1000
pub const BENCH_CHOICE_FIELD_WIDTH = 240.0
pub const BENCH_NOTE_LINES = 10000
pub const BENCH_NOTE_TEXTAREA_LINES = 20
pub const BENCH_HELLO_BUTTON_COUNT = 2

pub fn bench_hello_heading():string {
    return '你好，CPUI'
}

pub fn bench_hello_body():string {
    return 'CPU 渲染的立即模式 UI 框架：不创建 GPU 上下文，常驻内存更少。'
}

pub fn bench_hello_placeholder():string {
    return '输入文字'
}

pub fn bench_hello_other_button():string {
    return '另一个按钮'
}

pub fn bench_hello_agree_label():string {
    return '我已了解'
}

pub fn bench_hello_send_label():string {
    return '发送'
}

pub fn bench_arabic_heading():string {
    return 'مرحبا بالعالم'
}

pub fn bench_arabic_paragraph():string {
    return 'النص العربي يتصل حرفًا بحرف، ويُكتب من اليمين إلى اليسار؛ الأرقام مثل 2026 والكلمات مثل CPUI تبقى من اليسار إلى اليمين. تُعرض الواجهة على المعالج المركزي، ولا يُعاد رسم إلا ما تغيّر منها.'
}

pub fn bench_arabic_hebrew():string {
    return 'שלום עולם, טקסט בעברית עם ניקוד: שָׁלוֹם, ומספרים כמו 123.'
}

pub fn bench_list_heading():string {
    return '100000 行'
}

// ui.text(i + 1) in List (muted row number).
pub fn bench_list_row_number(int i):string {
    return bench_text_int(i + 1)
}

// ui.text(format_args!("第 {} 行：CPU 合成，只画看得见的部分", i + 1)).
pub fn bench_list_row_text(int i):string {
    var b = bench_buf_new()
    b.push_str('第 ')
    b.push_int(i + 1)
    b.push_str(' 行：CPU 合成，只画看得见的部分')
    return b.finish()
}

// The current List widget paints one label per row; combine the row number and
// text so the List 100,000-row scene carries the same visible content.
pub fn bench_list_row_label(int i):string {
    var b = bench_buf_new()
    b.push_int(i + 1)
    b.push_str(' ')
    var text = bench_list_row_text(i)
    b.push_str(text)
    text.deinit()
    return b.finish()
}

pub fn bench_card_body():string {
    return 'CPU 合成：滚动时复制已经画好的像素，只画新露出的部分'
}

// ui.heading(format_args!("第 {} 条", i + 1)).
pub fn bench_card_title(int i):string {
    var b = bench_buf_new()
    b.push_str('第 ')
    b.push_int(i + 1)
    b.push_str(' 条')
    return b.finish()
}

// tree.item((f, usize::MAX), format_args!("文件夹 {f}")).
pub fn bench_folder_label(int f):string {
    var b = bench_buf_new()
    b.push_str('文件夹 ')
    b.push_int(f)
    return b.finish()
}

// tree.item((f, i), format_args!("file-{f}-{i}.rs")).
pub fn bench_file_name(int f, int i):string {
    var b = bench_buf_new()
    b.push_str('file-')
    b.push_int(f)
    b.push_str('-')
    b.push_int(i)
    b.push_str('.rs')
    return b.finish()
}

// Choices options: (i, format!("选项 {i}")) for 0..1000.
pub fn bench_choice_label(int i):string {
    var b = bench_buf_new()
    b.push_str('选项 ')
    b.push_int(i)
    return b.finish()
}

// Notes text: format!("第 {i} 行：只重排改动的段落") for 0..10000, joined "\n".
pub fn bench_note_line(int i):string {
    var b = bench_buf_new()
    b.push_str('第 ')
    b.push_int(i)
    b.push_str(' 行：只重排改动的段落')
    return b.finish()
}

pub fn bench_notes_text(int line_count):string {
    var b = bench_buf_new()
    var i = 0
    for i < line_count {
        var line = bench_note_line(i)
        b.push_str(line)
        line.deinit()
        if i + 1 < line_count {
            b.push_byte(10 as u8)
        }
        i += 1
    }
    return b.finish()
}

pub fn bench_typed_char():string {
    return '字'
}
