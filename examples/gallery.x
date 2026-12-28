import allocator as ac
import libc
import cpui.src.core
import cpui.src.icons
import cpui.src.render

// The widgets on one page, in as many columns as the window has room for. Follows the gallery of CPUI.

const BLOCKS = 16
const COLUMN_MIN = 280.0   // the narrowest column
const GAP_X = 40.0         // between columns
const GAP_Y = 44.0         // between blocks
const FILES = 120

pub type gallery_t:core.app_t = struct {
    // The column of each block and its height in the last frame. A block keeps its column when it grows.
    int columns
    bool placed
    [int; 16] column
    [f32; 16] height

    vec<core.select_option_t> templates
    vec<core.select_option_t> zones
    vec<core.ui_tab_t> tabs
    vec<core.table_column_t> file_columns
    vec<string> files
    [int; FILES] shown   // those that the filter lets through
    int shown_len

    string name
    string note
    int template
    bool git
    core.date_t day
    bool notify
    bool motion
    f64 volume
    int density
    string query
    int row
    core.sort_t sort
    core.tree_option_t folder
    core.date_t due
    render.color_t color
    int zone
    int tab
    int threads
    int redraw
    int upload
    int page
    int step
    bool ask
    bool playing
    f64 played
    f64 seen
}

pub fn gallery_new():gallery_t {
    var g = gallery_t{name: '', note: '', query: '', git: true, notify: true, volume: 64.0, density: 1, row: 2, threads: 4, upload: 60, page: 3, step: 1}
    g.templates = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    g.templates.push(core.select_option(0, 'Empty window'))
    g.templates.push(core.select_option(1, 'Counter'))
    g.templates.push(core.select_option(2, 'Form'))
    g.zones = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    g.zones.push(core.select_option(0, 'UTC'))
    g.zones.push(core.select_option(1, 'Central European Time'))
    g.zones.push(core.select_option(2, 'China Standard Time'))
    g.zones.push(core.select_option(3, 'Pacific Time'))
    g.tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    g.tabs.push(core.ui_tab(0, 'main.x'))
    g.tabs.push(core.ui_tab(1, 'package.toml'))
    g.file_columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    g.file_columns.push(core.table_column_new('Name').sortable())
    g.file_columns.push(core.table_column_new('Size').w_px(88.0).align(core.ALIGN_END).sortable())
    [string; 6] stems = ['notes.md', 'photo.png', 'draft.txt', 'scan.pdf', 'backup.zip', 'sketch.svg']
    g.files = vec<string>.alloc(&ac.heap, '', 0)
    for i in 0..FILES { g.files.push(stems[i % 6]) }
    g.day = core.date_new(2026, 12, 28)
    g.due = core.date_new(2027, 1, 15)
    g.color = render.color_hex(0x2563eb)
    return g
}

// Sizes in KB that look like those of files.
fn file_size(int i):int { return (i * 7919 + 1301) % 9000 + 40 }

fn contains(string text, string part):bool {
    var starts = text.len() - part.len() + 1
    for at in 0..starts {
        var n = 0
        for n < part.len() && text[at + n] == part[n] { n += 1 }
        if n == part.len() { return true }
    }
    return false
}

pub fn gallery_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.menus(ui)
    var fit = ((ui.window_size()[0] - 80.0 + GAP_X) / (COLUMN_MIN + GAP_X)) as int
    if fit < 1 { fit = 1 }
    if fit > 4 { fit = 4 }
    if fit != self.columns {
        self.columns = fit
        self.placed = false
        for i in 0..BLOCKS { self.column[i] = i % fit }
    }
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.row().w_fill().px(40.0).py(36.0).gap(GAP_X).items_start().children(fn(ptr<core.ui_core_t> ui) {
            for c in 0..self.columns {
                ui.column().w_fill().gap(GAP_Y).children(fn(ptr<core.ui_core_t> ui) {
                    for i in 0..BLOCKS {
                        if self.column[i] != c { continue }
                        var shown = ui.column().w_fill().children_with_response(fn(ptr<core.ui_core_t> ui) {
                            ui.key(i as u64, fn(ptr<core.ui_core_t> ui) { self.block(ui, i) })
                        })
                        self.height[i] = shown.rect().h
                    }
                })
            }
        })
    })
    if !self.placed {
        self.place()
        ui.request_repaint()
    }
}

// Puts each block below the shortest column, once the heights are known.
fn gallery_t.place(*self):void {
    [f32; 4] tops = [0.0, 0.0, 0.0, 0.0]
    for i in 0..BLOCKS {
        if self.height[i] == 0.0 { return }
        var shortest = 0
        for c in 1..self.columns {
            if tops[c] < tops[shortest] { shortest = c }
        }
        self.column[i] = shortest
        tops[shortest] += self.height[i] + GAP_Y
    }
    self.placed = true
}

fn gallery_t.block(*self, ptr<core.ui_core_t> ui, int i):void {
    if i == 0 { self.chart(ui) }
    if i == 1 { self.project(ui) }
    if i == 2 { self.calendar(ui) }
    if i == 3 { self.preferences(ui) }
    if i == 4 { self.table(ui) }
    if i == 5 { self.scripts(ui) }
    if i == 6 { self.buttons(ui) }
    if i == 7 { self.explorer(ui) }
    if i == 8 { self.questions(ui) }
    if i == 9 { self.pickers(ui) }
    if i == 10 { self.overlays(ui) }
    if i == 11 { self.shortcuts(ui) }
    if i == 12 { self.code(ui) }
    if i == 13 { self.rendering(ui) }
    if i == 14 { self.people(ui) }
    if i == 15 { self.feedback(ui) }
}

// A block of the page: a line, a title with the function that draws it, then `body`.
fn block(ptr<core.ui_core_t> ui, string title, string name, fn(ptr<core.ui_core_t>):void body) {
    ui.column().w_fill().gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.separator()
        ui.row().w_fill().justify_between().items_center().children(fn(ptr<core.ui_core_t> ui) {
            ui.text(title).font_medium().show()
            ui.text(name).text_sm().mono().muted().show()
        })
        body(ui)
    })
}

// A label on the left and `control` on the right.
fn labelled(ptr<core.ui_core_t> ui, string label, fn(ptr<core.ui_core_t>):void control) {
    ui.row().w_fill().gap(12.0).items_center().justify_between().children(fn(ptr<core.ui_core_t> ui) {
        ui.text(label).text_sm().muted().show()
        control(ui)
    })
}

fn gallery_t.menus(*self, ptr<core.ui_core_t> ui):void {
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        ui.menu('File').children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('New').icon(core.icon_named(icons.ICON_PLUS)).show()
            ui.menu_item('Open…').show()
            ui.menu_separator()
            if ui.menu_item('Quit').clicked() { ui.quit() }
        })
        ui.menu('View').children(fn(ptr<core.ui_core_t> ui) {
            if ui.menu_item('Light').clicked() { ui.set_appearance(core.APPEARANCE_LIGHT) }
            if ui.menu_item('Dark').clicked() { ui.set_appearance(core.APPEARANCE_DARK) }
        })
    })
}

fn gallery_t.chart(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Waveform', 'ui.canvas', fn(ptr<core.ui_core_t> ui) {
        var time = self.played as f32
        ui.canvas(core.sizing_fill(), core.sizing_fixed(96.0)).paint(fn(ptr<core.painter_t> p) {
            var size = p.size()
            var ink = p.theme().foreground
            // Bars two pixels apart, as tall as two sines multiplied, one moving with time.
            var bars = (size[0] / 2.0) as int
            for i in 0..bars {
                var x = i as f32 / bars as f32
                var level = libc.sinf(x * 9.0 - time * 2.0) * libc.sinf(x * 53.0) * (1.0 - libc.fabsf(2.0 * x - 1.0))
                var h = libc.fabsf(level) * size[1]
                if h < 1.0 { h = 1.0 }
                p.rect(render.rect_new(i as f32 * 2.0, (size[1] - h) / 2.0, 1.0, h), ink)
            }
        })
        var now = ui.elapsed()
        if self.playing {
            // the next frame is asked for only while it plays
            self.played += now - self.seen
            ui.request_repaint()
        }
        self.seen = now
        ui.row().gap(12.0).items_center().children(fn(ptr<core.ui_core_t> ui) {
            var label = 'Play'
            var icon = icons.ICON_PLAY
            if self.playing { label = 'Pause'; icon = icons.ICON_PAUSE }
            if ui.button(label).icon(core.icon_named(icon)).outline().small().clicked() { self.playing = !self.playing }
            ui.text('Drawn straight into the frame.').text_sm().muted().show()
        })
    })
}

fn gallery_t.project(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'New project', 'ui.field', fn(ptr<core.ui_core_t> ui) {
        ui.field('Name').required().children(fn(ptr<core.ui_core_t> ui) { ui.text_input(&self.name).placeholder('my-app').show() })
        ui.field('Template').children(fn(ptr<core.ui_core_t> ui) { ui.select_box(&self.template, self.templates).show() })
        ui.field('Description').children(fn(ptr<core.ui_core_t> ui) { ui.textarea(&self.note).placeholder('Optional').show() })
        ui.checkbox_mut(&self.git, 'Create a Git repository').show()
        ui.row().w_fill().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            if ui.button('Cancel').outline().w_fill().clicked() { self.name = ''; self.note = '' }
            if ui.button('Create').primary().w_fill().clicked() {
                if self.name.len() == 0 { ui.toast('Enter a name first').warning().show() } else { ui.toast('Created').description(self.name).success().show() }
            }
        })
    })
}

fn gallery_t.calendar(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Calendar', 'ui.calendar', fn(ptr<core.ui_core_t> ui) { ui.calendar(&self.day).show() })
}

fn gallery_t.preferences(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Preferences', 'ui.switch', fn(ptr<core.ui_core_t> ui) {
        ui.switch_mut(&self.notify, 'Notify when a build finishes').show()
        ui.switch_mut(&self.motion, 'Reduce motion').show()
        ui.column().w_fill().gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            labelled(ui, 'Volume', fn(ptr<core.ui_core_t> ui) {
                var m = ui.text_mark()
                ui.write_int(self.volume as int)
                ui.text_written(m).text_sm().muted().show()
            })
            ui.slider_mut(&self.volume, 0.0, 100.0, true).w_fill().show()
        })
        ui.segmented(&self.density).small().children(fn(ptr<core.ui_segmented_ui_t> group) {
            group.item(0, 'Compact').show()
            group.item(1, 'Default').show()
            group.item(2, 'Roomy').show()
        })
    })
}

fn gallery_t.table(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Files', 'ui.table', fn(ptr<core.ui_core_t> ui) {
        ui.text_input(&self.query).placeholder('Filter').icon(core.icon_named(icons.ICON_SEARCH)).show()
        self.shown_len = 0
        for i in 0..FILES {
            if !contains(self.files[i], self.query) { continue }
            // sorted as they come: 120 of them
            var at = self.shown_len
            self.shown_len += 1
            for at > 0 && self.sort.has {
                var other = self.shown[at - 1]
                var order = file_size(i) - file_size(other)
                if self.sort.column == 0 { order = i % 6 - other % 6 }
                if self.sort.order(order) >= 0 { break }
                self.shown[at] = other
                at -= 1
            }
            self.shown[at] = i
        }
        ui.table(self.file_columns, self.shown_len).h_px(204.0).selected(&self.row).sort(&self.sort).show(fn(ptr<core.ui_table_row_t> row, int i) {
            var ui = row.ui
            var file = self.shown[i]
            var m = ui.text_mark()
            ui.write_int(file + 101)
            ui.write_str('-')
            ui.write_str(self.files[file])
            row.text_written(m).show()
            m = ui.text_mark()
            ui.write_int(file_size(file))
            ui.write_str(' KB')
            row.text_written(m).muted().show()
        })
    })
}

fn gallery_t.scripts(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Any script', 'ui.text', fn(ptr<core.ui_core_t> ui) {
        [string; 4] names = ['中文', '日本語', 'العربية', 'עברית']
        [string; 4] lines = ['只重绘改变的部分。', '変わった部分だけを描き直す。', 'يُكتب من اليمين إلى اليسار.', 'נכתב מימין לשמאל.']
        for i in 0..4 {
            ui.row().w_fill().gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(names[i]).text_sm().muted().w(core.sizing_fixed(52.0)).show()
                ui.text(lines[i]).text_sm().w_fill().selectable().show()
            })
        }
    })
}

fn gallery_t.buttons(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Buttons', 'ui.button', fn(ptr<core.ui_core_t> ui) {
        ui.flow().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.button('Primary').primary().show()
            ui.button('Secondary').show()
            ui.button('Outline').outline().show()
        })
        ui.flow().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.button('New').icon(core.icon_named(icons.ICON_PLUS)).small().show()
            ui.button('Ghost').icon_end(core.icon_named(icons.ICON_CHEVRON_RIGHT)).ghost().small().show()
            ui.button('Disabled').small().disabled(true).show()
            ui.button('Delete').danger().small().show()
        })
    })
}

fn gallery_t.explorer(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Explorer', 'ui.tree_view', fn(ptr<core.ui_core_t> ui) {
        ui.scroll().w_fill().h_px(196.0).children(fn(ptr<core.ui_core_t> ui) {
            var folder = core.icon_named(icons.ICON_FOLDER)
            var file = core.icon_named(icons.ICON_FILE)
            ui.tree_view(&self.folder).children(fn(ptr<core.tree_ui_t> tree) {
                tree.item(1, 'src').icon(folder).default_open(true).children(fn(ptr<core.tree_ui_t> tree) {
                    tree.item(2, 'main.x').icon(file).show()
                    tree.item(3, 'widgets').icon(folder).children(fn(ptr<core.tree_ui_t> tree) {
                        tree.item(4, 'button.x').icon(file).show()
                        tree.item(5, 'table.x').icon(file).show()
                    })
                })
                tree.item(6, 'assets').icon(folder).children(fn(ptr<core.tree_ui_t> tree) { tree.item(7, 'icon.png').icon(file).show() })
                tree.item(8, 'package.toml').icon(file).show()
                tree.item(9, 'README.md').icon(file).show()
            })
        })
    })
}

fn gallery_t.questions(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Questions', 'ui.accordion', fn(ptr<core.ui_core_t> ui) {
        // as tall as with any one answer open, so that opening another moves nothing
        ui.column().w_fill().h_px(176.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.accordion().default_open(0).children(fn(ptr<core.ui_accordion_ui_t> a) {
                [string; 3] asked = ['Does it need a GPU?', 'What is redrawn?', 'Where does it run?']
                [string; 3] answers = [
                    'No. Every pixel is drawn by the processor, so it runs where there is none.',
                    'Only what changed. A window that stays as it is costs nothing.',
                    'On macOS and Windows; on Linux it draws, but has no windows yet.',
                ]
                for i in 0..3 {
                    a.item(asked[i]).children(fn(ptr<core.ui_core_t> ui) { ui.text(answers[i]).text_sm().muted().show() })
                }
            })
        })
    })
}

fn gallery_t.pickers(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Pickers', 'ui.date_picker', fn(ptr<core.ui_core_t> ui) {
        ui.field('Due').children(fn(ptr<core.ui_core_t> ui) { ui.date_picker(&self.due).show() })
        ui.field('Time zone').children(fn(ptr<core.ui_core_t> ui) { ui.combobox(&self.zone, self.zones).w_fill().show() })
        ui.field('Color').children(fn(ptr<core.ui_core_t> ui) { ui.color_picker(&self.color).show() })
    })
}

fn gallery_t.overlays(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Overlays', 'ui.popover', fn(ptr<core.ui_core_t> ui) {
        ui.flow().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            var more = ui.button('Popover').outline().tooltip('Opens a popover').response()
            ui.popover(more).children(fn(ptr<core.ui_core_t> ui) {
                ui.text('Popover').font_semibold().show()
                ui.text('Click outside or press Esc to close.').text_sm().muted().show()
            })
            var menu = ui.button('Menu').icon_end(core.icon_named(icons.ICON_CHEVRON_DOWN)).outline().response()
            ui.dropdown_menu(menu).children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('Duplicate').icon(core.icon_named(icons.ICON_COPY)).show()
                ui.menu_item('Download').icon(core.icon_named(icons.ICON_DOWNLOAD)).show()
                ui.menu_separator()
                ui.menu_item('Delete').icon(core.icon_named(icons.ICON_TRASH)).danger().show()
            })
            if ui.button('Dialog').outline().clicked() { ui.open_dialog('delete') }
        })
        var area = ui.row().w_fill().h_px(64.0).center().rounded(ui.theme.radius).border(1.0, ui.theme.border)
        var target = area.children_with_response(fn(ptr<core.ui_core_t> ui) { ui.text('Right-click here').text_sm().muted().show() })
        ui.context_menu(target).children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('Copy').icon(core.icon_named(icons.ICON_COPY)).show()
            ui.menu_item('Rename').icon(core.icon_named(icons.ICON_EDIT)).show()
        })
    })
    ui.alert_dialog('delete', 'Delete this file?').description('The file is moved out of this folder. This cannot be undone.').danger().show()
}

fn gallery_t.shortcuts(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Shortcuts', 'ui.kbd', fn(ptr<core.ui_core_t> ui) {
        [string; 4] names = ['Search', 'Copy', 'Paste', 'Undo']
        [int; 4] keys = [107, 99, 118, 122]
        for i in 0..4 {
            labelled(ui, names[i], fn(ptr<core.ui_core_t> ui) {
                var is_apple = ui.ctx.input.is_apple
                var keys_text = core.access_shortcut_string(core.shortcut_command(core.keycode_char(keys[i]), is_apple), is_apple)
                ui.kbd(keys_text).show()
                keys_text.deinit()
            })
        }
    })
}

fn gallery_t.code(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Tabs', 'ui.tabs', fn(ptr<core.ui_core_t> ui) {
        ui.tabs(&self.tab, self.tabs).show()
        [string; 5] lines = ['pub fn counter_t.ui(*self, …) {', '    if ui.button(\'Click\').clicked() {', '        self.count += 1', '    }', '}']
        if self.tab == 1 { lines = ['[dependencies.cpui]', 'type = "local"', 'version = "v0.3.0"', 'path = "../cpui-x"', ''] }
        ui.column().w_fill().p(12.0).gap(2.0).rounded(ui.theme.radius).bg(ui.theme.muted).children(fn(ptr<core.ui_core_t> ui) {
            for i in 0..5 { ui.text(lines[i]).text_sm().mono().show() }
        })
    })
}

fn gallery_t.rendering(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Rendering', 'ui.number_input', fn(ptr<core.ui_core_t> ui) {
        labelled(ui, 'Threads', fn(ptr<core.ui_core_t> ui) { ui.number_input_num<int>(&self.threads, 1, 16).w(core.sizing_fixed(120.0)).show() })
        ui.radio(&self.redraw, 0, 'Only what changed').show()
        ui.radio(&self.redraw, 1, 'The whole window').show()
    })
}

fn gallery_t.people(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Steps', 'ui.steps', fn(ptr<core.ui_core_t> ui) {
        ui.steps(self.step).children(fn(ptr<core.ui_steps_ui_t> steps) {
            steps.item('Account').show()
            steps.item('Profile').show()
            steps.item('Review').show()
        })
        ui.row().w_fill().items_center().justify_between().children(fn(ptr<core.ui_core_t> ui) {
            ui.avatar_group().max(4).children(fn(ptr<core.ui_core_t> ui) {
                ui.avatar('Ada Lovelace').show()
                ui.avatar('Grace Hopper').show()
                ui.avatar('Alan Turing').show()
            })
            if ui.button('Next').outline().small().clicked() { self.step = (self.step + 1) % 4 }
        })
    })
}

fn gallery_t.feedback(*self, ptr<core.ui_core_t> ui):void {
    block(ui, 'Feedback', 'ui.toast', fn(ptr<core.ui_core_t> ui) {
        ui.flow().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            if ui.button('Upload').outline().small().clicked() {
                self.upload += 20
                if self.upload > 100 { self.upload = 0 }
            }
            if ui.button('Save').outline().small().clicked() { ui.toast('Saved').success().show() }
        })
        ui.column().w_fill().gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            labelled(ui, 'scan-004.pdf', fn(ptr<core.ui_core_t> ui) {
                var m = ui.text_mark()
                ui.write_int(self.upload)
                ui.write_str('%')
                ui.text_written(m).text_sm().muted().show()
            })
            ui.progress(self.upload as f64 / 100.0).w_fill().show()
        })
        ui.flow().gap(6.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.badge('Draft').show()
            ui.badge('Synced').success().show()
            ui.badge('Late').warning().show()
        })
    })
}

fn main() {
    var app = gallery_new()
    core.app_run(core.options_new('Gallery').size(1040.0, 760.0), core.app_runner_app_for(&app))
}
