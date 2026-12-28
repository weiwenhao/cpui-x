//! `scripts/paired/ui_scenes.x` line by line in Rust: screens of ordinary applications, each frame of which changes
//! something, where cpui-bench mostly scrolls. `scripts/paired/ui_scenes.py` runs both and compares times and pixels.
//!
//! ONLY=3 runs scene 3 alone; CHECK=1 hashes every frame, not those of HASHED alone; DUMP=dir writes frame DUMP_AT (one
//! of those hashed) as raw pixels; START=1 stops after the first frame, saying when main began and what the frame took.

use std::collections::BTreeSet;
use std::time::{Duration, Instant};

use cpui::*;

const WARMUP: usize = 20;
const FRAMES: usize = 240;
const HASHED: [usize; 5] = [2, 25, 61, 130, 259];
const POOL: usize = 4096;

const NAMES: [&str; 46] = [
    "launcher_type", "launcher_select", "chat_append", "log_tail", "dashboard_live", "dashboard_idle",
    "table_scroll", "table_hover", "table_resort", "settings_toggle", "tabs_switch",
    "text_new", "text_rewrap", "text_counter", "text_sizes", "rich_text", "editor_type", "editor_select",
    "images_scroll", "images_resize", "icons_recolor", "cards_hover", "cards_full", "gradients", "opacity_fade",
    "board_zoom", "chart_path", "loading",
    "dialog_toggle", "menu_hover", "toasts", "accordion_toggle", "combobox_filter",
    "slider_drag", "split_drag", "calendar_months", "color_picker", "reorder_drag", "tree_toggle", "widgets_scroll",
    "theme_switch", "layout_resize", "widgets_more", "panels_cycle", "drag_drop", "label_select",
];

const WORDS: [&str; 24] = [
    "layout", "render", "窗口", "文字", "glyph", "cache", "滚动", "列表", "color", "阴影", "frame", "输入", "button",
    "图标", "scene", "动画", "of", "the", "and", "a", "fast", "with", "，", "to",
];
const APP_A: [&str; 12] = [
    "Safari", "Siri", "Snipaste", "Stocks", "Screen", "Settings", "Calendar", "Camera", "Music", "Notes", "Mail", "Maps",
];
const APP_B: [&str; 5] = ["Pro", "Studio", "Beta", "Lite", "浏览器"];
const ICONS: [IconName; 16] = [
    IconName::Search, IconName::Folder, IconName::File, IconName::User, IconName::Settings, IconName::Mail,
    IconName::Inbox, IconName::Plus, IconName::Cube, IconName::Warning, IconName::Monitor, IconName::Leaf,
    IconName::Building, IconName::Ban, IconName::CreditCard, IconName::Eraser,
];

/// What the scenes show; none of it changes.
struct Data {
    pool: Vec<String>,
    names: Vec<String>,
    lower: Vec<String>,
    icons: Vec<Bitmap>,
    noise: Vec<usize>,
    options: Vec<(usize, String)>,
}

#[derive(Default)]
struct State {
    query: String,
    shown: Vec<usize>,
    name: String,
    doc: String,
    on: [bool; 16],
    value: f64,
    high: f64,
    seats: i32,
    choice: usize,
    tab: usize,
    page: usize,
    split: f32,
    day: Option<Date>,
    time: Option<Time>,
    color: Option<Color>,
    items: Vec<usize>,
    open: BTreeSet<usize>,
    picked: Option<usize>,
    toasted: usize,
    stay: Option<(Date, Date)>,
    align: Option<usize>,
    marks: Vec<usize>,
    picks: Vec<usize>,
    at: (f32, f32),
    /// Where the input goes.
    a: Rect,
}

struct Scenes {
    id: usize,
    tick: usize,
    d: Data,
    s: State,
}

fn data() -> Data {
    let mut x: usize = 12345;
    let mut next = move || {
        x = (x * 1103515245 + 12345) & 0x7fffffff;
        x >> 8
    };
    let mut pool = Vec::with_capacity(POOL);
    for _ in 0..POOL {
        let mut s = String::new();
        for w in 0..14 {
            if w > 0 {
                s.push(' ');
            }
            s.push_str(WORDS[next() % 24]);
        }
        pool.push(s);
    }
    let names: Vec<String> = (0..60).map(|i| format!("{} {}", APP_A[i % 12], APP_B[i / 12])).collect();
    let icons = (0..60usize)
        .map(|k| {
            let mut px = Vec::with_capacity(128 * 128 * 4);
            for y in 0..128usize {
                for x in 0..128usize {
                    let (dx, dy) = (x as i32 - 64, y as i32 - 64);
                    let inside = dx * dx + dy * dy < 3600;
                    px.extend([(x * 2 + k * 37) as u8, (y * 2 + k * 11) as u8, (k * 53) as u8, if inside { 255 } else { 0 }]);
                }
            }
            Bitmap::from_rgba(128, 128, px).unwrap()
        })
        .collect();
    let noise = (0..1024).map(|_| next() % 100).collect();
    let options = (0..200).map(|i| (i, format!("{} {i}", APP_A[i % 12]))).collect();
    Data { lower: names.iter().map(|n| n.to_ascii_lowercase()).collect(), pool, names, icons, noise, options }
}

fn gray(v: u32) -> Color {
    Color::hex(v * 0x10101)
}

// ---- Applications ----

fn launcher(ui: &mut Ui<'_>, d: &Data, s: &mut State, selected: usize) {
    s.shown.clear();
    for pass in 0..2 {
        for (i, n) in d.lower.iter().enumerate() {
            let at = n.find(&s.query);
            if (pass == 0 && at == Some(0)) || (pass == 1 && at.is_some_and(|a| a > 0)) {
                s.shown.push(i);
            }
        }
    }
    let top = s.shown.get(selected).copied().unwrap_or(0);
    let panel = ui.column().fill().bg(gray(0xf6)).rounded(26.0).border(1.0, Color::hex(0).alpha(0.12));
    panel.overflow_hidden().children(|ui| {
        ui.row().w_fill().h(56.0).px(20.0).gap(12.0).items_center().children(|ui| {
            ui.icon(IconName::Search).size(26.0).text_color(gray(0x70));
            ui.text_input(&mut s.query).placeholder("聚焦搜索").autofocus().w(200.0);
            ui.row().h(32.0).px(4.0).items_center().bg(gray(0xff)).rounded(8.0).children(|ui| {
                ui.text(&d.names[top]).text_size(26.0).text_color(gray(0x3c)).truncate();
                ui.text(" — 打开").text_size(17.0).text_color(gray(0xad)).truncate();
            });
            ui.spacer();
            ui.image(&d.icons[top]).size(32.0, 32.0);
        });
        ui.row().w_fill().h(1.0).mx(20.0).bg(gray(0xdc));
        ui.column().fill().pt(10.0).children(|ui| {
            ui.list(s.shown.len()).row_height(56.0).fill().show(|ui, i| {
                let app = s.shown[i];
                let bg = if i == selected { gray(0xdf) } else { gray(0xff).alpha(0.0) };
                ui.row().w_fill().h_fill().mx(10.0).px(11.0).gap(14.0).items_center().rounded(24.0).bg(bg).children(|ui| {
                    ui.image(&d.icons[app]).size(36.0, 36.0);
                    ui.text(&d.names[app]).text_size(17.0).text_color(gray(0x26)).truncate();
                    ui.spacer();
                    if i == selected {
                        ui.text("在访达中显示").text_size(13.0).text_color(gray(0x8a)).truncate();
                        ui.row().px(7.0).h(22.0).items_center().bg(gray(0xff)).rounded(6.0).children(|ui| {
                            ui.text("tab").text_size(13.0).text_color(gray(0x6e)).truncate();
                        });
                    }
                });
            });
        });
    });
}

fn chat(ui: &mut Ui<'_>, d: &Data, t: usize) {
    let th = ui.theme();
    ui.column().fill().p(16.0).gap(10.0).justify_end().overflow_hidden().children(|ui| {
        for m in t..t + 9 {
            let mine = m % 3 == 0;
            ui.row().w_fill().gap(10.0).children(|ui| {
                if mine {
                    ui.spacer();
                } else {
                    ui.avatar(APP_A[m % 12]);
                }
                let bg = if mine { th.selection } else { th.surface };
                ui.column().max_w(420.0).px(12.0).py(8.0).gap(4.0).rounded(12.0).bg(bg).children(|ui| {
                    ui.text(APP_A[m % 12]).text_sm().muted();
                    ui.text(&d.pool[(m * 7) % POOL]);
                });
            });
        }
    });
}

fn dashboard(ui: &mut Ui<'_>, d: &Data, t: usize) {
    let th = ui.theme();
    ui.column().fill().p(20.0).gap(14.0).bg(th.background).children(|ui| {
        ui.heading("Overview");
        ui.grid_cols(4).w_fill().gap(12.0).children(|ui| {
            for k in 0..8 {
                ui.column().w_fill().p(12.0).gap(6.0).bg(th.surface).rounded(8.0).border(1.0, th.border).children(|ui| {
                    ui.text(&d.names[k]).text_sm().muted();
                    ui.text(format_args!("{}", (t * (k * 37 + 13) + k * 911) % 100000)).text_size(24.0).font_bold();
                    ui.progress(((t + k * 9) % 100) as f64 / 100.0).w_fill();
                });
            }
        });
        ui.column().w_fill().children(|ui| {
            for r in 0..10 {
                let bg = if r % 2 == 0 { th.surface } else { th.background };
                ui.row().w_fill().h(28.0).px(8.0).gap(12.0).items_center().bg(bg).children(|ui| {
                    ui.icon(ICONS[r]).size(16.0);
                    ui.text(&d.names[r + 8]).w(150.0).truncate();
                    ui.text(format_args!("{} ms", (t * (r + 3) + r * 71) % 997)).mono().w(90.0).truncate();
                    ui.badge(if (t / 8 + r) % 3 == 0 { "slow" } else { "ok" });
                    ui.text(&d.pool[r]).muted().truncate();
                });
            }
        });
    });
}

fn table(ui: &mut Ui<'_>, d: &Data, s: &mut State, shift: usize) {
    let columns = [
        TableColumn::new("名称").w_fill(),
        TableColumn::new("Kind").w(90.0),
        TableColumn::new("Size").w(90.0),
        TableColumn::new("Changed").w(110.0),
        TableColumn::new("Note").w(200.0),
    ];
    ui.column().fill().p(12.0).children(|ui| {
        let table = ui.table(&columns, 1000).row_height(28.0).h_fill().selected(&mut s.picked).show(|row, i| {
            let k = (i * 7 + shift * 131) % 1000;
            row.text(&d.names[k % 60]);
            row.text(APP_B[k % 5]).muted();
            row.text(format_args!("{} KB", 12 + k * 7)).mono();
            row.text(format_args!("{} min", k % 60));
            row.text(&d.pool[k]).truncate();
        });
        s.a = table.response().rect();
    });
}

fn settings(ui: &mut Ui<'_>, s: &mut State, t: usize) {
    for k in 0..16 {
        s.on[k] = (t / 6 + k) % 3 == 0;
    }
    s.choice = t / 24 % 3;
    ui.scroll().fill().children(|ui| {
        ui.column().w_fill().p(24.0).gap(12.0).children(|ui| {
            ui.heading("Settings");
            ui.field("Name").description("As on the passport").children(|ui| {
                ui.text_input(&mut s.name).placeholder("Your name").w_fill();
            });
            ui.field("Appearance").children(|ui| {
                ui.segmented(&mut s.choice).children(|g| {
                    g.item(0, "Light");
                    g.item(1, "Dark");
                    g.item(2, "System");
                });
            });
            ui.grid_cols(2).w_fill().gap(10.0).children(|ui| {
                for k in 0..8 {
                    ui.switch(&mut s.on[k], APP_A[k]);
                }
                for k in 8..14 {
                    ui.checkbox(&mut s.on[k], WORDS[k]);
                }
            });
            ui.radio_group(&mut s.choice).children(|g| {
                g.item(0, "Free");
                g.item(1, "Pro");
                g.item(2, "Team");
            });
            s.value = (t % 100) as f64;
            ui.slider(&mut s.value, 0.0..=100.0).w_fill();
            ui.number_input(&mut s.seats, 0..=50);
            ui.row().gap(8.0).children(|ui| {
                ui.button("Save").primary();
                ui.button("Cancel").outline();
                ui.button("Reset").ghost();
                ui.button("Delete").danger();
            });
        });
    });
}

fn paragraphs(ui: &mut Ui<'_>, d: &Data, from: usize, n: usize) {
    for j in 0..n {
        ui.text(&d.pool[(from + j) % POOL]).w_fill();
    }
}

fn tabs(ui: &mut Ui<'_>, d: &Data, s: &mut State, t: usize) {
    s.tab = t % 3;
    let names = [(0, "General"), (1, "文章"), (2, "Icons")];
    ui.column().fill().p(16.0).gap(12.0).children(|ui| {
        ui.tabs(&mut s.tab, &names);
        match t % 3 {
            0 => settings(ui, s, t),
            1 => paragraphs(ui, d, 100, 12),
            _ => icons(ui, 0, 120),
        }
    });
}

// ---- Text ----

fn rich(ui: &mut Ui<'_>, d: &Data, t: usize) {
    ui.column().fill().p(20.0).gap(10.0).children(|ui| {
        for j in 0..8 {
            ui.rich_text(|r| {
                r.text(&d.pool[j]);
                r.bold(" bold ");
                r.text(&d.pool[(t * 8 + j) % POOL]);
                r.code("let x = 1;");
                r.link("the link", 1);
                r.italic(" italic");
            })
            .w_fill();
        }
    });
}

// ---- Painting ----

fn icons(ui: &mut Ui<'_>, t: usize, n: usize) {
    ui.grid_cols(20).w_fill().gap(8.0).children(|ui| {
        for k in 0..n {
            let c = if t == 0 { 0x404040 } else { (t * 7919 + k * 104729) % 0xffffff };
            ui.icon(ICONS[k % 16]).size(28.0).text_color(Color::hex(c as u32));
        }
    });
}

fn images(ui: &mut Ui<'_>, d: &Data, columns: u32, n: usize, side: f32) {
    ui.grid_cols(columns).w_fill().p(12.0).gap(12.0).children(|ui| {
        for k in 0..n {
            ui.column().w_fill().gap(4.0).items_center().children(|ui| {
                ui.image(&d.icons[k % 60]).size(side, side);
                ui.text(&d.names[k % 60]).text_sm().truncate();
            });
        }
    });
}

fn cards(ui: &mut Ui<'_>, d: &Data) {
    let th = ui.theme();
    ui.grid_cols(6).fill().p(16.0).gap(12.0).children(|ui| {
        for k in 0..24 {
            let card = ui.column().w_fill().h(124.0).p(12.0).gap(6.0).rounded(14.0).bg(th.background);
            let card = card.border(1.0, th.border).box_shadow(BoxShadow::new(12.0, th.shadow).offset(0.0, 4.0));
            card.hover(|s| s.bg(th.selection)).children(|ui| {
                ui.icon(ICONS[k % 16]).size(22.0);
                ui.text(&d.names[k]).font_bold().truncate();
                ui.text(&d.pool[k]).text_sm().muted().line_clamp(2);
            });
        }
    });
}

fn gradients(ui: &mut Ui<'_>, t: usize) {
    ui.grid_cols(6).fill().p(16.0).gap(12.0).children(|ui| {
        for k in 0..24 {
            let from = Color::hex(((k * 104729 + 0x3366ff) % 0xffffff) as u32);
            let to = Color::hex(((k * 7919 + 0xff8844) % 0xffffff) as u32);
            let fill = Gradient::linear(((t * 3 + k * 15) % 360) as f32, from, to);
            ui.column().w_fill().h(124.0).rounded(12.0).bg_gradient(fill);
        }
    });
}

fn board(ui: &mut Ui<'_>, d: &Data, t: usize) {
    let th = ui.theme();
    let zoom = 0.5 + (t % 60) as f32 * 0.01;
    ui.stack().fill().scale(zoom).translate((t % 40) as f32, (t % 25) as f32).children(|ui| {
        for k in 0..40 {
            let (x, y) = ((k % 8 * 150) as f32, (k / 8 * 120) as f32);
            let node = ui.column().absolute().left(x).top(y).w(130.0).h(90.0).p(8.0).gap(4.0).rounded(8.0);
            node.bg(th.surface).border(1.0, th.border).box_shadow(BoxShadow::new(8.0, th.shadow)).children(|ui| {
                ui.text(&d.names[k]).font_bold().truncate();
                ui.text(&d.pool[k]).text_sm().line_clamp(2);
            });
        }
    });
}

fn chart(ui: &mut Ui<'_>, d: &Data, t: usize) {
    ui.column().fill().p(20.0).children(|ui| {
        ui.canvas(760.0, 560.0).paint(|p| {
            let (w, h) = p.size();
            for g in 0..10 {
                let y = g as f32 * 56.0;
                p.line((0.0, y), (w, y), 1.0, gray(0xe0));
                p.text(Font::ui(12.0), (4.0, y + 4.0), format_args!("{}", 100 - g * 10), gray(0x80));
            }
            for (series, color) in [0x2563eb, 0xdc2626, 0x16a34a].into_iter().enumerate() {
                let mut line = Path::new();
                let mut area = Path::new();
                area.move_to(0.0, h);
                for i in 0..190 {
                    let v = d.noise[(t + i + series * 300) % 1024] as f32;
                    let (x, y) = (i as f32 * 4.0, 60.0 + series as f32 * 150.0 + v);
                    if i == 0 {
                        line.move_to(x, y);
                    } else {
                        line.line_to(x, y);
                    }
                    area.line_to(x, y);
                }
                area.line_to(756.0, h);
                area.close();
                p.fill_path(&area, FillRule::NonZero, Color::hex(color).alpha(0.1));
                p.stroke_path(&line, StrokeStyle::new(2.0), Color::hex(color));
            }
        });
    });
}

fn loading(ui: &mut Ui<'_>) {
    ui.column().fill().p(24.0).gap(16.0).children(|ui| {
        ui.row().gap(16.0).children(|ui| {
            for k in 0..6 {
                ui.spinner().size(16.0 + k as f32 * 8.0);
            }
        });
        for _ in 0..4 {
            ui.progress(None).w_fill();
        }
        for _ in 0..5 {
            ui.row().w_fill().gap(12.0).children(|ui| {
                ui.skeleton().w(48.0).h(48.0).rounded(24.0);
                ui.column().w_fill().gap(8.0).children(|ui| {
                    ui.skeleton().w_fill().h(16.0);
                    ui.skeleton().w(300.0).h(16.0);
                });
            });
        }
    });
}

// ---- Popups and controls ----

fn menu(ui: &mut Ui<'_>, s: &mut State) {
    ui.column().fill().p(20.0).children(|ui| {
        let more = ui.button("Options").outline().icon_end(IconName::ChevronDown).response();
        s.a = more.rect();
        ui.dropdown_menu(&more).children(|ui| {
            ui.menu_label("My account");
            for k in 0..10 {
                ui.menu_item(APP_A[k]).icon(ICONS[k]);
            }
            ui.menu_separator();
            ui.menu_item("Sign out").danger();
        });
    });
}

fn accordion(ui: &mut Ui<'_>, d: &Data, s: &mut State, t: usize) {
    ui.column().fill().p(20.0).gap(8.0).children(|ui| {
        for k in 0..6 {
            s.on[k] = (t / 10 + k) % 2 == 0;
            ui.collapsible(APP_A[k]).open(&mut s.on[k]).children(|ui| {
                ui.text(&d.pool[k]).muted();
                ui.text(&d.pool[k + 6]).muted();
            });
        }
    });
}

fn sliders(ui: &mut Ui<'_>, s: &mut State) {
    ui.column().fill().p(24.0).gap(16.0).children(|ui| {
        let r = ui.slider(&mut s.value, 0.0..=100.0).w(500.0).response();
        s.a = r.rect();
        ui.text(format_args!("{}", s.value as i32)).text_size(40.0);
        s.high = 100.0 - s.value;
        ui.slider(&mut s.high, 0.0..=100.0).w(500.0);
        ui.progress(s.value / 100.0).w(500.0);
        ui.number_input(&mut s.seats, 0..=500);
    });
}

fn split(ui: &mut Ui<'_>, d: &Data, s: &mut State, t: usize) {
    s.split = 200.0 + (t * 3 % 300) as f32;
    ui.resizable(&mut s.split)
        .min(100.0)
        .max(700.0)
        .first(|ui| {
            ui.column().fill().p(12.0).gap(8.0).overflow_hidden().children(|ui| paragraphs(ui, d, 0, 8));
        })
        .second(|ui| {
            ui.column().fill().p(12.0).gap(8.0).overflow_hidden().children(|ui| paragraphs(ui, d, 8, 8));
        });
}

fn reorder(ui: &mut Ui<'_>, d: &Data, s: &mut State) {
    let th = ui.theme();
    ui.column().fill().p(20.0).children(|ui| {
        ui.reorderable(&mut s.items, |&i| i as u64).w_fill().gap(4.0).show(|ui, &mut i, _| {
            ui.row().w_fill().h(36.0).px(12.0).gap(10.0).items_center().rounded(8.0).bg(th.surface).children(|ui| {
                ui.icon(ICONS[i]).size(18.0);
                ui.text(&d.names[i]);
            });
        });
    });
}

fn tree(ui: &mut Ui<'_>, d: &Data, s: &mut State, t: usize) {
    s.open.clear();
    for f in 0..10 {
        if (t / 4 + f) % 3 == 0 {
            s.open.insert(f + 1);
        }
    }
    ui.scroll().fill().p(12.0).children(|ui| {
        ui.tree(&mut s.picked).expanded(&mut s.open).children(|tree| {
            for f in 0..10 {
                tree.item(f + 1, &d.names[f]).icon(IconName::Folder).children(|tree| {
                    for k in 0..12 {
                        tree.item(100 + f * 20 + k, &d.names[12 + k]).icon(IconName::File).show();
                    }
                });
            }
        });
    });
}

fn widgets(ui: &mut Ui<'_>, d: &Data, s: &mut State) {
    let (first, last) = (Date::new(2026, 3, 2), Time::new(9, 30));
    s.day = first;
    s.time = last;
    ui.scroll().fill().children(|ui| {
        ui.column().w_fill().p(20.0).gap(14.0).children(|ui| {
            for block in 0..12usize {
                ui.key(block, |ui| {
                    ui.title(APP_A[block]);
                    ui.breadcrumb().children(|b| {
                        b.item("主页");
                        b.current("设置");
                    });
                    ui.steps(1).children(|p| {
                        p.item("Account");
                        p.item("Profile").description("Name and photo");
                        p.item("Review");
                    });
                    ui.row().gap(8.0).items_center().children(|ui| {
                        ui.badge("Plain");
                        ui.badge("Design").success();
                        ui.kbd("⌘K");
                        ui.avatar("Ada Lovelace");
                        ui.avatar("Grace Hopper").small();
                        ui.toggle(&mut s.on[0], "Bold");
                    });
                    ui.alert("Check your connection and try again.").title("Upload failed").danger();
                    ui.card().children(|ui| {
                        ui.text(&d.pool[block]);
                        ui.separator();
                        ui.text(&d.pool[block + 20]).text_sm().muted();
                    });
                    ui.description_list().children(|l| {
                        l.item("状态").text("已发货");
                        l.item("Weight").text("1.2 kg");
                    });
                    ui.pagination(&mut s.page, 10);
                    ui.row().gap(8.0).children(|ui| {
                        ui.date_picker(&mut s.day);
                        ui.time_input(&mut s.time);
                        ui.number_input(&mut s.seats, 0..=500);
                    });
                    ui.range_slider(&mut s.value, &mut s.high, 0.0..=100.0).w(300.0);
                    ui.select(&mut s.choice, &d.options).w(200.0);
                    ui.sidebar_label("Mail");
                    ui.sidebar_item(&mut s.tab, 0, "Inbox").icon(IconName::Inbox).badge("3");
                    ui.sidebar_item(&mut s.tab, 1, "Files").icon(IconName::Folder);
                    ui.empty("No files").description("Drop files here").icon(IconName::Folder);
                });
            }
        });
    });
}

fn more_widgets(ui: &mut Ui<'_>, d: &Data, s: &mut State) {
    let th = ui.theme();
    s.stay = Date::new(2026, 3, 2).zip(Date::new(2026, 3, 9));
    ui.scroll().fill().children(|ui| {
        ui.column().w_fill().p(20.0).gap(14.0).children(|ui| {
            for block in 0..6usize {
                ui.key(block, |ui| {
                    ui.menu_bar().children(|ui| {
                        for k in 0..3 {
                            ui.menu(APP_A[k]).children(|ui| {
                                ui.menu_item("New");
                            });
                        }
                    });
                    ui.accordion().default_open(0).children(|a| {
                        for k in 0..2 {
                            a.item(APP_A[k]).children(|ui| {
                                ui.text(&d.pool[block + k]).muted();
                            });
                        }
                    });
                    ui.avatar_group().max(3).children(|ui| {
                        for k in 0..5 {
                            ui.avatar(APP_A[k]);
                        }
                    });
                    ui.form().children(|ui| {
                        ui.field("Name").children(|ui| {
                            ui.text_input(&mut s.name).placeholder("Jane Doe");
                        });
                        ui.field("Seats").children(|ui| {
                            ui.number_input(&mut s.seats, 0..=50).w(120.0);
                        });
                    });
                    ui.flow().gap(6.0).children(|ui| {
                        for k in 0..30 {
                            ui.badge(WORDS[k % 24]);
                        }
                    });
                    ui.grid(140.0).w_fill().gap(8.0).children(|ui| {
                        for k in 0..9 {
                            ui.container(Style::column().p(10.0).bg(th.selection).rounded(8.0)).children(|ui| {
                                ui.text(&d.names[k]);
                            });
                        }
                    });
                    ui.row().gap(10.0).items_center().children(|ui| {
                        ui.toggle_group(&mut s.align).children(|g| {
                            g.item(0, "Left");
                            g.item(1, "Center");
                        });
                        ui.multi_toggle_group(&mut s.marks).children(|g| {
                            g.item(0, "Bold");
                            g.item(1, "Italic");
                        });
                        ui.radio(&mut s.choice, 0, "Free");
                        ui.radio(&mut s.choice, 1, "Pro");
                    });
                    ui.calendar_range(&mut s.stay);
                    ui.date_range_picker(&mut s.stay);
                    ui.multi_combobox(&mut s.picks, &d.options).w(280.0);
                    ui.reveal("more", true).children(|ui, _| {
                        ui.text(&d.pool[block + 30]);
                    });
                });
            }
        });
    });
    ui.floating_panel(&mut s.at).title("Layers").children(|ui| {
        for k in 0..3 {
            ui.text(APP_A[k]).text_sm();
        }
    });
    ui.overlay(Place::At(600.0, 20.0)).p(8.0).rounded(6.0).bg(th.selection).children(|ui| {
        ui.text("Hint");
    });
}

/// One kind of panel after another opens for 24 frames and closes again: a sheet, a drawer, a question, a popover, a
/// hover card and a context menu.
fn panels(ui: &mut Ui<'_>, d: &Data, s: &mut State, t: usize) {
    let (kind, step) = (t / 40 % 6, t % 40);
    if kind < 3 {
        let key = ["sheet", "drawer", "ask"][kind];
        if step == 1 {
            ui.open_dialog(key);
        } else if step == 25 {
            ui.close_dialog(key);
        }
    }
    ui.column().fill().p(20.0).gap(12.0).children(|ui| {
        let more = ui.button("More").outline().response();
        ui.popover(&more).children(|ui| {
            ui.text("Popover").font_bold();
            ui.text(&d.pool[1]).text_sm().muted();
        });
        let name = ui.button("Name").ghost().response();
        ui.hover_card(&name).w(260.0).children(|ui| {
            ui.text("CPUI").font_bold();
            ui.text(&d.pool[2]).text_sm().muted();
        });
        let ((), area) = ui.column().w_fill().gap(8.0).children_with_response(|ui| paragraphs(ui, d, 0, 12));
        ui.context_menu(&area).children(|ui| {
            for k in 0..5 {
                ui.menu_item(APP_A[k]).icon(ICONS[k]);
            }
            ui.submenu("Recent").children(|ui| {
                ui.menu_item("main.rs");
            });
        });
        s.a = [more.rect(), name.rect(), area.rect()][kind.max(3) - 3];
    });
    ui.sheet("sheet").title("Panel").size(280.0).children(|ui| paragraphs(ui, d, 20, 6));
    ui.drawer("drawer").title("Goal").children(|ui| paragraphs(ui, d, 30, 3));
    ui.alert_dialog("ask", "Delete this file?").description(&d.pool[5]).danger();
}

fn drag_drop(ui: &mut Ui<'_>, d: &Data) {
    let th = ui.theme();
    ui.grid_cols(4).w_fill().p(20.0).gap(16.0).children(|ui| {
        for k in 0..12 {
            let card = ui.row().w_fill().h(100.0).center().rounded(10.0).border(1.0, th.border);
            let ((), r) = card.children_with_response(|ui| {
                ui.text(&d.names[k]);
            });
            if k == 0 {
                ui.drag_source(&r, || 7usize);
            } else if ui.drop_target::<usize>(&r).hovered() {
                ui.overlay_for(&r, Place::Below(r.rect())).p(6.0).rounded(6.0).bg(th.selection).children(|ui| {
                    ui.text("Drop here");
                });
            }
        }
    });
    if ui.is_dragging() {
        ui.drag_preview(|ui| {
            ui.badge("1 item");
        });
    }
}

impl App for Scenes {
    fn ui(&mut self, ui: &mut Ui<'_>) {
        let (t, d, s) = (self.tick, &self.d, &mut self.s);
        match self.id {
            0 => {
                s.query = ["s", "sa", "saf", "sa", "s", "c"][t % 6].to_owned();
                launcher(ui, d, s, 0);
            }
            1 => launcher(ui, d, s, t % 6),
            2 => chat(ui, d, t),
            3 => {
                ui.list(1000 + t).row_height(20.0).fill().stick_to_end().show(|ui, i| {
                    ui.row().w_fill().h_fill().px(8.0).gap(10.0).children(|ui| {
                        ui.text(format_args!("{i}")).mono().muted().w(60.0);
                        ui.text(&d.pool[i % POOL]).mono().truncate();
                    });
                });
            }
            4 => dashboard(ui, d, t),
            5 => dashboard(ui, d, 0),
            6 | 7 => table(ui, d, s, 0),
            8 => table(ui, d, s, t),
            9 => settings(ui, s, t),
            10 => tabs(ui, d, s, t),
            11 => {
                ui.column().fill().p(20.0).gap(10.0).children(|ui| paragraphs(ui, d, t * 14, 14));
            }
            12 => {
                let width = 400.0 + (t % 200) as f32;
                ui.column().w(width).p(20.0).gap(10.0).children(|ui| paragraphs(ui, d, 0, 12));
            }
            13 => {
                ui.column().fill().p(20.0).gap(10.0).children(|ui| {
                    ui.text(format_args!("{}.{} s", t / 60, t % 60)).text_size(40.0);
                    paragraphs(ui, d, 0, 12);
                });
            }
            14 => {
                ui.column().fill().p(20.0).gap(4.0).children(|ui| {
                    for j in 0..14 {
                        ui.text(&d.pool[j]).text_size(12.0 + ((t + j * 3) % 40) as f32 * 0.5).truncate();
                    }
                });
            }
            15 => rich(ui, d, t),
            16 | 17 => {
                ui.column().fill().p(16.0).children(|ui| {
                    let r = ui.textarea(&mut s.doc).w_fill().h_fill().response();
                    s.a = r.rect();
                });
            }
            18 => {
                ui.scroll().fill().children(|ui| images(ui, d, 8, 480, 64.0));
            }
            19 => images(ui, d, 8, 40, 40.0 + (t % 16) as f32),
            20 => {
                ui.column().fill().p(16.0).children(|ui| icons(ui, t + 1, 240));
            }
            21 | 22 => cards(ui, d),
            23 => gradients(ui, t),
            24 => {
                let up = if t % 60 < 30 { t % 60 } else { 60 - t % 60 };
                ui.column().fill().opacity(0.2 + up as f32 * 0.025).children(|ui| dashboard(ui, d, 0));
            }
            25 => board(ui, d, t),
            26 => chart(ui, d, t),
            27 => loading(ui),
            28 => {
                if t % 24 == 0 {
                    ui.open_dialog("d");
                } else if t % 24 == 12 {
                    ui.close_dialog("d");
                }
                dashboard(ui, d, 0);
                ui.dialog("d").title("打开这个文件？").children(|ui| {
                    ui.text(&d.pool[3]);
                    ui.button("好").primary();
                });
            }
            29 => menu(ui, s),
            30 => {
                if t % 10 == 1 && s.toasted != t {
                    s.toasted = t;
                    ui.toast(APP_A[t / 10 % 12]).description(&d.pool[t]).success();
                }
                dashboard(ui, d, 0);
            }
            31 => accordion(ui, d, s, t),
            32 => {
                ui.column().fill().p(20.0).children(|ui| {
                    let r = ui.combobox(&mut s.choice, &d.options).w(300.0).response();
                    s.a = r.rect();
                });
            }
            33 => sliders(ui, s),
            34 => split(ui, d, s, t),
            35 => {
                s.day = Date::new(2026, 1, 15).map(|x| x.add_months((t % 36) as i32));
                ui.column().fill().p(20.0).children(|ui| {
                    ui.key(t % 36, |ui| {
                        ui.calendar(&mut s.day);
                    });
                });
            }
            36 => {
                let mut c = Color::hex(((t * 40503) % 0xffffff) as u32);
                ui.column().fill().p(20.0).children(|ui| {
                    s.a = ui.color_picker(&mut c).response().rect();
                });
                s.color = Some(c);
            }
            37 => reorder(ui, d, s),
            38 => tree(ui, d, s, t),
            39 => widgets(ui, d, s),
            40 => {
                let th = if t % 2 == 0 { Theme::light() } else { Theme::dark() };
                ui.with_theme(th, |ui| dashboard(ui, d, 0));
            }
            42 => more_widgets(ui, d, s),
            43 => panels(ui, d, s, t),
            44 => drag_drop(ui, d),
            45 => {
                ui.column().fill().p(20.0).gap(10.0).children(|ui| {
                    for j in 0..14 {
                        let r = ui.text(&d.pool[j]).w_fill().selectable().response();
                        if j == t / 48 % 5 * 3 {
                            s.a = r.rect();
                        }
                    }
                });
            }
            _ => {
                ui.column().w(500.0 + (t % 300) as f32).h_fill().children(|ui| dashboard(ui, d, 0));
            }
        }
    }
}

/// The input of frame `i`.
fn drive(id: usize, input: &mut Input, app: &Scenes, i: usize) {
    let a = app.s.a;
    let center = (a.x + a.w / 2.0, a.y + a.h / 2.0);
    match id {
        6 | 18 | 39 | 42 => {
            input.pointer = Some((200.0, 300.0));
            input.scroll = 7.0;
        }
        7 => input.pointer = Some((200.0, 60.0 + (i % 17) as f32 * 28.0)),
        21 => input.pointer = Some((70.0 + (i % 6) as f32 * 130.0, 80.0 + (i / 6 % 4) as f32 * 136.0)),
        16 | 29 | 32 | 36 if i == 3 => (input.pointer, input.pressed, input.down) = (Some(center), true, true),
        16 | 29 | 32 | 36 if i == 4 => (input.released, input.down) = (true, false),
        16 | 32 if i > 4 => {
            if i % 8 == 0 {
                input.keys.extend([Key::Backspace; 7]);
            } else {
                input.text.push(if id == 16 { '字' } else { ['s', 'a', 'f', 'a', 'r', 'i', ' '][i % 8 - 1] });
            }
        }
        29 if i > 4 => input.pointer = Some((a.x + 40.0, a.y + a.h + 50.0 + (i % 10) as f32 * 30.0)),
        17 if i == 3 => (input.pointer, input.pressed, input.down) = (Some((100.0, 60.0)), true, true),
        17 if i > 3 => input.pointer = Some((100.0 + (i * 7 % 500) as f32, 60.0 + (i * 5 % 480) as f32)),
        33 if i == 3 => (input.pointer, input.pressed, input.down) = (Some((a.x + 20.0, center.1)), true, true),
        33 if i > 3 => input.pointer = Some((a.x + 20.0 + (i * 4 % 450) as f32, center.1)),
        37 if i == 3 => (input.pointer, input.pressed, input.down) = (Some((200.0, 40.0)), true, true),
        37 if i > 3 => input.pointer = Some((200.0, 40.0 + (i * 4 % 440) as f32)),
        43 => {
            let (kind, step) = (i / 40 % 6, i % 40);
            input.pointer = Some(if kind > 2 && (3..25).contains(&step) { center } else { (700.0, 580.0) });
            let presses = kind == 3 || kind == 5;
            if kind == 5 && step == 3 {
                input.secondary = true;
            } else if presses && (step == 3 || step == 25) {
                (input.pressed, input.down) = (true, true);
            } else if presses && (step == 4 || step == 26) {
                (input.released, input.down) = (true, false);
            }
        }
        44 if i == 3 => (input.pointer, input.pressed, input.down) = (Some((100.0, 70.0)), true, true),
        44 if i > 3 => input.pointer = Some((100.0 + (i * 9 % 640) as f32, 70.0 + (i * 5 % 330) as f32)),
        // A drag over one text after the other, which stays selected for a while; then a press beside them.
        45 => {
            let step = i % 48;
            if step > 1 && step < 32 {
                input.pointer = Some((20.0 + (step * 11) as f32, center.1));
            }
            if step == 41 {
                input.pointer = Some((790.0, 595.0));
            }
            if step == 2 || step == 42 {
                (input.pressed, input.down) = (true, true);
            } else if step == 32 || step == 43 {
                (input.released, input.down) = (true, false);
            }
        }
        _ => {}
    }
}

fn hash(pixels: &[u32]) -> u64 {
    let mut h: u64 = 0xcbf29ce484222325;
    for &p in pixels {
        h = (h ^ (p & 0xffffff) as u64).wrapping_mul(0x100000001b3);
    }
    h
}

fn run(id: usize, entered: u128) {
    let start_only = std::env::var("START").is_ok();
    let d = data();
    let mut s = State { items: (0..12).collect(), high: 80.0, at: (480.0, 200.0), value: 20.0, seats: 5, ..State::default() };
    if id == 1 {
        s.query = "s".to_owned();
    }
    if id == 16 || id == 17 {
        for i in 0..200 {
            s.doc.push_str(&d.pool[i]);
            s.doc.push('\n');
        }
    }
    let mut app = Scenes { id, tick: 0, d, s };
    let launcher = id < 2;
    let mut theme = Theme::light();
    if launcher {
        theme.background = gray(0xff).alpha(0.0);
    }
    let made = Instant::now();
    let (w, h) = if launcher { (640.0, 468.0) } else { (800.0, 600.0) };
    let target = if launcher { Offscreen::new_transparent(w, h, 2.0) } else { Offscreen::new(w, h, 2.0) };
    let mut target = target.unwrap();
    let mut ctx = Context::new(theme);
    let dump = std::env::var("DUMP").ok();
    let every = std::env::var("CHECK").is_ok();
    let at = std::env::var("DUMP_AT").ok().and_then(|v| v.parse().ok()).unwrap_or(130);
    let mut times = Vec::with_capacity(FRAMES);
    let mut hashes = String::new();
    let mut first = 0.0;
    let base = Instant::now();
    // PACE=16667 waits so many microseconds before each frame, as a window does.
    let pace: u64 = std::env::var("PACE").ok().and_then(|v| v.parse().ok()).unwrap_or(0);
    for i in 0..WARMUP + FRAMES {
        ctx.input.time = Some(base + Duration::from_micros(16_667) * i as u32);
        drive(id, &mut ctx.input, &app, i);
        app.tick = i;
        if id == 22 {
            target.invalidate();
        }
        if pace > 0 {
            std::thread::sleep(Duration::from_micros(pace));
        }
        let start = Instant::now();
        ctx.frame(&mut target, &mut app);
        let ms = start.elapsed().as_secs_f64() * 1000.0;
        if i == 0 {
            first = made.elapsed().as_secs_f64() * 1000.0;
        }
        if start_only {
            println!("START|{entered}|{first:.6}");
            return;
        }
        if i >= WARMUP {
            times.push(ms);
        }
        if every || HASHED.contains(&i) {
            let snap = target.snapshot();
            hashes.push_str(&format!("{:x} ", hash(&snap.pixels)));
            if let Some(dir) = dump.as_ref().filter(|_| at == i) {
                let raw: Vec<u8> = snap.pixels.iter().flat_map(|p| p.to_le_bytes()).collect();
                std::fs::write(format!("{dir}/r_{id}_{i}_{}x{}.raw", snap.width, snap.height), raw).unwrap();
            }
        }
    }
    times.sort_by(f64::total_cmp);
    println!(
        "SCENE|{id}|{}|{:.6}|{:.6}|{first:.3}|{}",
        NAMES[id],
        times[times.len() / 2],
        times[times.len() * 95 / 100],
        hashes.trim_end()
    );
}

fn main() {
    // The wall clock: ui_scenes.py knows when it started the program.
    let entered = std::time::UNIX_EPOCH.elapsed().unwrap().as_nanos();
    let only = std::env::var("ONLY").ok().and_then(|v| v.parse::<usize>().ok());
    for id in 0..NAMES.len() {
        if only.is_none_or(|o| o == id) {
            run(id, entered);
        }
    }
}
