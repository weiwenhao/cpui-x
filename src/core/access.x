mod core

import allocator as ac
import libc
import cpui.src.render

// Port of crates/cpui/src/access.rs without the AccessKit dependency.
//
// Widgets record an access_t in Context::access (ctx.access) as they are
// declared, through Ui::describe; accessibility() builds the tree update from
// those records after layout, and accessibility_action queues a request from
// assistive technology that apply_access_request hands to a later pass.
// AccessKit's Role/Action/AriaCurrent/Live/SortDirection become integer tags
// and Node/TreeUpdate become the plain access_tree_node_t/access_tree_t values
// a platform adapter copies into its own accessibility layer.

// ---- Roles (accesskit::Role tags used by cpui) ----

pub const ACCESS_ROLE_ALERT = 0
pub const ACCESS_ROLE_BUTTON = 1
pub const ACCESS_ROLE_CHECK_BOX = 2
pub const ACCESS_ROLE_COLUMN_HEADER = 3
pub const ACCESS_ROLE_COMBO_BOX = 4
pub const ACCESS_ROLE_DEFINITION = 5
pub const ACCESS_ROLE_DESCRIPTION_LIST = 6
pub const ACCESS_ROLE_DIALOG = 7
pub const ACCESS_ROLE_GROUP = 8
pub const ACCESS_ROLE_HEADING = 9
pub const ACCESS_ROLE_IMAGE = 10
pub const ACCESS_ROLE_LABEL = 11
pub const ACCESS_ROLE_LINK = 12
pub const ACCESS_ROLE_LIST = 13
pub const ACCESS_ROLE_LIST_BOX = 14
pub const ACCESS_ROLE_LIST_BOX_OPTION = 15
pub const ACCESS_ROLE_LIST_ITEM = 16
pub const ACCESS_ROLE_MENU = 17
pub const ACCESS_ROLE_MENU_BAR = 18
pub const ACCESS_ROLE_MENU_ITEM = 19
pub const ACCESS_ROLE_MENU_ITEM_CHECK_BOX = 20
pub const ACCESS_ROLE_METER = 21
pub const ACCESS_ROLE_MULTILINE_TEXT_INPUT = 22
pub const ACCESS_ROLE_NAVIGATION = 23
pub const ACCESS_ROLE_PASSWORD_INPUT = 24
pub const ACCESS_ROLE_PROGRESS_INDICATOR = 25
pub const ACCESS_ROLE_RADIO_BUTTON = 26
pub const ACCESS_ROLE_RADIO_GROUP = 27
pub const ACCESS_ROLE_ROW = 28
pub const ACCESS_ROLE_SLIDER = 29
pub const ACCESS_ROLE_SPIN_BUTTON = 30
pub const ACCESS_ROLE_SPLITTER = 31
pub const ACCESS_ROLE_STATUS = 32
pub const ACCESS_ROLE_SWITCH = 33
pub const ACCESS_ROLE_TAB = 34
pub const ACCESS_ROLE_TAB_LIST = 35
pub const ACCESS_ROLE_TABLE = 36
pub const ACCESS_ROLE_TERM = 37
pub const ACCESS_ROLE_TEXT_INPUT = 38
pub const ACCESS_ROLE_TITLE_BAR = 39
pub const ACCESS_ROLE_TOOLTIP = 40
pub const ACCESS_ROLE_TREE = 41
pub const ACCESS_ROLE_TREE_ITEM = 42
pub const ACCESS_ROLE_WINDOW = 43

// ---- Actions (bit flags, order-independent unlike AccessKit's enum) ----

pub const ACCESS_ACTION_CLICK = 1
pub const ACCESS_ACTION_FOCUS = 2
pub const ACCESS_ACTION_SET_VALUE = 4
pub const ACCESS_ACTION_INCREMENT = 8
pub const ACCESS_ACTION_DECREMENT = 16

pub fn access_action_bit(int action):u32 {
    if action == ACCESS_ACTION_CLICK { return 1 }
    if action == ACCESS_ACTION_FOCUS { return 2 }
    if action == ACCESS_ACTION_SET_VALUE { return 4 }
    if action == ACCESS_ACTION_INCREMENT { return 8 }
    if action == ACCESS_ACTION_DECREMENT { return 16 }
    return 0
}

// ---- Helper enums replacing accesskit's AriaCurrent/Live/SortDirection ----

pub const ACCESS_ARIA_CURRENT_FALSE = 0
pub const ACCESS_ARIA_CURRENT_TRUE = 1
pub const ACCESS_ARIA_CURRENT_PAGE = 2
pub const ACCESS_ARIA_CURRENT_STEP = 3
pub const ACCESS_ARIA_CURRENT_LOCATION = 4
pub const ACCESS_ARIA_CURRENT_DATE = 5
pub const ACCESS_ARIA_CURRENT_TIME = 6

pub const ACCESS_LIVE_OFF = 0
pub const ACCESS_LIVE_POLITE = 1
pub const ACCESS_LIVE_ASSERTIVE = 2

pub const ACCESS_SORT_NONE = 0
pub const ACCESS_SORT_ASCENDING = 1
pub const ACCESS_SORT_DESCENDING = 2

// Toggled: absent, Off, On, Mixed.
pub const ACCESS_TOGGLED_OFF = 0
pub const ACCESS_TOGGLED_ON = 1
pub const ACCESS_TOGGLED_MIXED = 2

// Data carried by an Assistive request.
pub const ACCESS_DATA_NONE = 0
pub const ACCESS_DATA_TEXT = 1
pub const ACCESS_DATA_NUMERIC = 2

// Pending request kinds in the queue.
pub const ACCESS_REQUEST_CLICK = 0
pub const ACCESS_REQUEST_FOCUS = 1
pub const ACCESS_REQUEST_SET_VALUE = 2
pub const ACCESS_REQUEST_STEP = 3

pub fn access_root_id():u64 { return 18446744073709551615 as u64 }

fn access_key_label(int named, bool is_apple):string {
    if named == KEY_BACKSPACE { if is_apple { return '⌫' }; return 'Backspace' }
    if named == KEY_DELETE { if is_apple { return '⌦' }; return 'Delete' }
    if named == KEY_INSERT { return 'Insert' }
    if named == KEY_LEFT || named == KEY_WORD_LEFT { if is_apple { return '←' }; return 'Left' }
    if named == KEY_RIGHT || named == KEY_WORD_RIGHT { if is_apple { return '→' }; return 'Right' }
    if named == KEY_UP { if is_apple { return '↑' }; return 'Up' }
    if named == KEY_DOWN { if is_apple { return '↓' }; return 'Down' }
    if named == KEY_HOME { if is_apple { return '↖' }; return 'Home' }
    if named == KEY_END { if is_apple { return '↘' }; return 'End' }
    if named == KEY_ENTER { if is_apple { return '↩' }; return 'Enter' }
    if named == KEY_TAB { if is_apple { return '⇥' }; return 'Tab' }
    if named == KEY_SPACE { return 'Space' }
    if named == KEY_ESCAPE { if is_apple { return '⎋' }; return 'Esc' }
    if named == KEY_PAGE_UP { if is_apple { return '⇞' }; return 'PageUp' }
    if named == KEY_PAGE_DOWN { if is_apple { return '⇟' }; return 'PageDown' }
    if named == KEY_SELECT_ALL { return 'A' }
    if named == KEY_COPY { return 'C' }
    if named == KEY_CUT { return 'X' }
    if named == KEY_UNDO || named == KEY_REDO { return 'Z' }
    if named == KEY_F1 { return 'F1' }
    if named == KEY_F2 { return 'F2' }
    if named == KEY_F3 { return 'F3' }
    if named == KEY_F4 { return 'F4' }
    if named == KEY_F5 { return 'F5' }
    if named == KEY_F6 { return 'F6' }
    if named == KEY_F7 { return 'F7' }
    if named == KEY_F8 { return 'F8' }
    if named == KEY_F9 { return 'F9' }
    if named == KEY_F10 { return 'F10' }
    if named == KEY_F11 { return 'F11' }
    if named == KEY_F12 { return 'F12' }
    return ''
}

// Port of CPUI's Display for Shortcut (apple/non-apple modifier symbols and
// key_label table). Used when building an AccessKit node's keyboard shortcut.
pub fn access_shortcut_string(shortcut_t shortcut, bool is_apple):string {
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var m = shortcut.mods
    if is_apple {
        if m.ctrl { push_text(&buf, '⌃') }
        if m.alt { push_text(&buf, '⌥') }
        if m.shift { push_text(&buf, '⇧') }
        if m.cmd { push_text(&buf, '⌘') }
    } else {
        if m.cmd { push_text(&buf, 'Cmd+') }
        if m.ctrl { push_text(&buf, 'Ctrl+') }
        if m.alt { push_text(&buf, 'Alt+') }
        if m.shift { push_text(&buf, 'Shift+') }
    }
    if shortcut.key.kind == 0 {
        var c = shortcut.key.ch
        if c >= 97 && c <= 122 { c = c - 32 }
        // Encode scalar as UTF-8.
        if c < 128 {
            buf.push(c as u8)
        } else if c < 2048 {
            buf.push((192 + c / 64) as u8)
            buf.push((128 + c % 64) as u8)
        } else if c < 65536 {
            buf.push((224 + c / 4096) as u8)
            buf.push((128 + (c / 64) % 64) as u8)
            buf.push((128 + c % 64) as u8)
        } else {
            buf.push((240 + c / 262144) as u8)
            buf.push((128 + (c / 4096) % 64) as u8)
            buf.push((128 + (c / 64) % 64) as u8)
            buf.push((128 + c % 64) as u8)
        }
    } else {
        push_text(&buf, access_key_label(shortcut.key.named, is_apple))
    }
    var out = ''
    if buf.len() > 0 { out = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    return out
}


// ---- Access (access.rs) ----

// A widget visible to assistive technology. A zeroed record is Access::new's:
// every range 0..0, every option None and every flag false.
pub type access_t = struct {
    u64 id
    u32 node
    int role
    // Name, as a range in Context::strings (as are the next four).
    ui_core_range_t label
    // Text content, input text or selected option.
    ui_core_range_t value
    ui_core_range_t placeholder
    // What the app says the control does, or a form field's help and error text.
    ui_core_range_t description
    // Describes the control where `description` is empty, unless it only repeats the name.
    ui_core_range_t tooltip
    // The widget this node stands for where their ids differ, as a combobox's input does.
    bool has_owner
    u64 owner
    bool invalid
    bool required
    bool has_toggled
    bool toggled
    // `toggled` reports neither on nor off.
    bool mixed
    bool has_selected
    bool selected
    // The current item of a set, such as the page a navigation link leads to.
    bool has_current
    int current
    bool has_expanded
    bool expanded
    // (value, min, max, step) of sliders and progress bars.
    bool has_numeric
    f64 numeric_value
    f64 numeric_min
    f64 numeric_max
    bool has_numeric_step
    f64 numeric_step
    bool modal
    // Focusable and selectable but not editable.
    bool read_only
    // Announced when it appears or changes.
    bool has_live
    int live
    bool disabled
    // A disabled control that still accepts focus, but no activation.
    bool focus_only
    bool has_shortcut
    shortcut_t shortcut
    bool has_sort
    int sort
    // Tree level, from 0 (accesskit is zero-based, unlike aria-level).
    bool has_level
    int level
    // For a list: how many items it has, including those not built.
    bool has_size_of_set
    int size_of_set
    // For a list item: its index among all, from 0.
    bool has_position_in_set
    int position_in_set
    // Bounds from its own hit areas rather than its node: a link inside a paragraph.
    bool own_rect
    // Speaks for its text, as a button does whatever its role: the text in it is not listed.
    bool speaks
}

// Access::new.
pub fn access_new(u64 id, u32 node, int role):access_t {
    return access_t{id: id, node: node, role: role}
}

// Whether this node is where widget `id` is described.
pub fn access_t.is_of(*self, u64 id):bool {
    return self.id == id || (self.has_owner && self.owner == id)
}

// Setters for the Option fields, as `access.field = Some(v)` in Rust.
pub fn access_t.set_owner(*self, u64 owner):void {
    self.has_owner = true
    self.owner = owner
}
pub fn access_t.set_toggled(*self, bool on):void {
    self.has_toggled = true
    self.toggled = on
}
pub fn access_t.set_selected(*self, bool on):void {
    self.has_selected = true
    self.selected = on
}
pub fn access_t.set_current(*self, int current):void {
    self.has_current = true
    self.current = current
}
pub fn access_t.set_expanded(*self, bool on):void {
    self.has_expanded = true
    self.expanded = on
}
// numeric = Some((value, min, max, None)).
pub fn access_t.set_numeric(*self, f64 value, f64 min, f64 max):void {
    self.has_numeric = true
    self.numeric_value = value
    self.numeric_min = min
    self.numeric_max = max
    self.has_numeric_step = false
    self.numeric_step = 0.0
}
// numeric = Some((value, min, max, Some(step))).
pub fn access_t.set_numeric_step(*self, f64 value, f64 min, f64 max, f64 step):void {
    self.set_numeric(value, min, max)
    self.has_numeric_step = true
    self.numeric_step = step
}
pub fn access_t.set_live(*self, int live):void {
    self.has_live = true
    self.live = live
}
pub fn access_t.set_shortcut(*self, shortcut_t shortcut):void {
    self.has_shortcut = true
    self.shortcut = shortcut
}
pub fn access_t.set_sort(*self, int sort):void {
    self.has_sort = true
    self.sort = sort
}
pub fn access_t.set_level(*self, int level):void {
    self.has_level = true
    self.level = level
}
pub fn access_t.set_size_of_set(*self, int size):void {
    self.has_size_of_set = true
    self.size_of_set = size
}
pub fn access_t.set_position_in_set(*self, int position):void {
    self.has_position_in_set = true
    self.position_in_set = position
}

// Roles whose text children form their name or value and are not listed.
pub fn access_speaks_for_children(int role):bool {
    if role == ACCESS_ROLE_BUTTON || role == ACCESS_ROLE_CHECK_BOX || role == ACCESS_ROLE_RADIO_BUTTON || role == ACCESS_ROLE_SWITCH {
        return true
    }
    if role == ACCESS_ROLE_COMBO_BOX || role == ACCESS_ROLE_LIST_BOX_OPTION || role == ACCESS_ROLE_MENU_ITEM || role == ACCESS_ROLE_MENU_ITEM_CHECK_BOX {
        return true
    }
    if role == ACCESS_ROLE_TAB || role == ACCESS_ROLE_LINK || role == ACCESS_ROLE_COLUMN_HEADER || role == ACCESS_ROLE_TREE_ITEM {
        return true
    }
    if role == ACCESS_ROLE_TEXT_INPUT || role == ACCESS_ROLE_MULTILINE_TEXT_INPUT || role == ACCESS_ROLE_PASSWORD_INPUT || role == ACCESS_ROLE_SPIN_BUTTON {
        return true
    }
    // Badges, keys and toasts put their text in their value.
    return role == ACCESS_ROLE_LABEL || role == ACCESS_ROLE_ALERT
}

pub fn access_role_is_editable(int role):bool {
    return role == ACCESS_ROLE_TEXT_INPUT || role == ACCESS_ROLE_MULTILINE_TEXT_INPUT || role == ACCESS_ROLE_PASSWORD_INPUT || role == ACCESS_ROLE_SPIN_BUTTON
}

// access::actions: what a role offers, as a mask of ACCESS_ACTION_* bits.
pub fn access_role_actions(int role):u32 {
    var click_focus = (ACCESS_ACTION_CLICK | ACCESS_ACTION_FOCUS) as u32
    if role == ACCESS_ROLE_BUTTON || role == ACCESS_ROLE_CHECK_BOX || role == ACCESS_ROLE_RADIO_BUTTON || role == ACCESS_ROLE_SWITCH || role == ACCESS_ROLE_LIST_BOX_OPTION || role == ACCESS_ROLE_MENU_ITEM || role == ACCESS_ROLE_MENU_ITEM_CHECK_BOX || role == ACCESS_ROLE_TAB || role == ACCESS_ROLE_LINK || role == ACCESS_ROLE_COLUMN_HEADER || role == ACCESS_ROLE_TREE_ITEM {
        return click_focus
    }
    // Rows are clickable; focus belongs to the table.
    if role == ACCESS_ROLE_ROW { return ACCESS_ACTION_CLICK as u32 }
    if role == ACCESS_ROLE_TABLE { return ACCESS_ACTION_FOCUS as u32 }
    if role == ACCESS_ROLE_COMBO_BOX { return click_focus }
    if role == ACCESS_ROLE_TEXT_INPUT || role == ACCESS_ROLE_MULTILINE_TEXT_INPUT || role == ACCESS_ROLE_PASSWORD_INPUT {
        return (ACCESS_ACTION_FOCUS | ACCESS_ACTION_SET_VALUE) as u32
    }
    if role == ACCESS_ROLE_SLIDER {
        return (ACCESS_ACTION_FOCUS | ACCESS_ACTION_INCREMENT | ACCESS_ACTION_DECREMENT) as u32
    }
    if role == ACCESS_ROLE_SPIN_BUTTON {
        return (ACCESS_ACTION_FOCUS | ACCESS_ACTION_SET_VALUE | ACCESS_ACTION_INCREMENT | ACCESS_ACTION_DECREMENT) as u32
    }
    // Splitters move with arrow keys, but the direction depends on orientation: no increment.
    if role == ACCESS_ROLE_TAB_LIST || role == ACCESS_ROLE_SPLITTER || role == ACCESS_ROLE_TITLE_BAR {
        return ACCESS_ACTION_FOCUS as u32
    }
    return 0
}

// Access::actions: none while disabled but Focus of a focus-only control, and
// no SetValue while read-only.
pub fn access_t.action_mask(*self):u32 {
    var mask = access_role_actions(self.role)
    if self.disabled {
        if self.focus_only {
            mask = mask & (ACCESS_ACTION_FOCUS as u32)
        } else {
            mask = 0
        }
    }
    if self.read_only {
        mask = mask & ((ACCESS_ACTION_CLICK | ACCESS_ACTION_FOCUS | ACCESS_ACTION_INCREMENT | ACCESS_ACTION_DECREMENT) as u32)
    }
    return mask
}

pub fn access_t.supports_action(*self, int action):bool {
    var bit = access_action_bit(action)
    return bit != 0 && (self.action_mask() & bit) != 0
}

// ---- Text helpers ----

// An owned copy of strings[start..end].
pub fn access_text_slice(string strings, u32 start, u32 end):string {
    var a = start as int
    var b = end as int
    if b > strings.len() { b = strings.len() }
    if b <= a {
        [u8; 1] zero = [0]
        return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
    }
    return string.alloc(&ac.heap, (strings.ref() as int + a) as anyptr, b - a)
}

// Rust char::is_whitespace (Unicode White_Space).
fn access_is_whitespace(int cp):bool {
    if cp >= 9 && cp <= 13 { return true }
    if cp == 32 || cp == 133 || cp == 160 || cp == 5760 { return true }
    if cp >= 8192 && cp <= 8202 { return true }
    return cp == 8232 || cp == 8233 || cp == 8239 || cp == 8287 || cp == 12288
}

// str::trim().is_empty() of the bytes at [start, end), read in place.
pub fn access_blank_at(anyptr base, int start, int end):bool {
    var i = start
    for i < end {
        var b0 = *((base as int + i) as anyptr as ptr<u8>) as int
        if b0 < 128 {
            if !access_is_whitespace(b0) { return false }
            i += 1
        } else if b0 >= 194 && b0 <= 223 && i + 1 < end {
            var b1 = *((base as int + i + 1) as anyptr as ptr<u8>) as int
            if !access_is_whitespace(((b0 & 31) << 6) | (b1 & 63)) { return false }
            i += 2
        } else if b0 >= 224 && b0 <= 239 && i + 2 < end {
            var c1 = *((base as int + i + 1) as anyptr as ptr<u8>) as int
            var c2 = *((base as int + i + 2) as anyptr as ptr<u8>) as int
            if !access_is_whitespace(((b0 & 15) << 12) | ((c1 & 63) << 6) | (c2 & 63)) { return false }
            i += 3
        } else {
            // Four-byte scalars are not white space.
            return false
        }
    }
    return true
}

// Numeric values of spin buttons become text as CPUI formats them:
// format!("{n:.0}") when n.fract() == 0, otherwise n.to_string(). '' when not finite.
pub fn access_format_f64(f64 n):string {
    if n != n { return '' }
    if n > 1.7976931348623157e308 || n < -1.7976931348623157e308 { return '' }
    if libc.trunc(n) == n { return i18n_f64_fixed0(n) }
    return i18n_f64_to_string(n)
}

// ---- The tree update (AccessKit's Node and TreeUpdate) ----

pub type access_tree_node_t = struct {
    u64 id
    int role
    render.rect_t bounds
    bool has_label
    string label
    bool has_value
    string value
    bool has_placeholder
    string placeholder
    bool has_description
    string description
    bool has_keyboard_shortcut
    string keyboard_shortcut
    bool invalid
    bool required
    bool has_toggled
    bool toggled
    bool mixed
    bool has_selected
    bool selected
    bool has_current
    int current
    bool has_expanded
    bool expanded
    bool has_numeric
    f64 numeric_value
    f64 numeric_min
    f64 numeric_max
    bool has_numeric_step
    f64 numeric_step
    bool read_only
    bool modal
    bool has_sort
    int sort
    bool has_level
    int level
    bool has_size_of_set
    int size_of_set
    bool has_position_in_set
    int position_in_set
    bool has_live
    int live
    bool disabled
    u32 action_mask
    vec<u64> children
}

pub fn access_tree_node_new(u64 id, int role):access_tree_node_t {
    return access_tree_node_t{id: id, role: role, children: vec<u64>.alloc(&ac.heap, 0, 0)}
}

// The shown records in access order, then the root Window record carrying the
// scale transform and the top-level children; focus is the root when the
// focused widget is not listed.
pub type access_tree_t = struct {
    vec<access_tree_node_t> nodes
    u64 root
    u64 focus
    string toolkit_name
    string toolkit_version
    f32 scale
}

pub fn access_tree_t.deinit(*self):void {
    for i in 0..self.nodes.len() {
        var node = &self.nodes[i]
        node.label.deinit()
        node.value.deinit()
        node.placeholder.deinit()
        node.description.deinit()
        node.keyboard_shortcut.deinit()
        node.children.deinit()
    }
    self.nodes.deinit()
}

pub const ACCESS_TOOLKIT_VERSION = '0.4.3'

// Index of the node with `id` in `tree.nodes`, or -1.
pub fn access_tree_t.find(*self, u64 id):int {
    for var i = 0; i < self.nodes.len(); i += 1 {
        if self.nodes[i].id == id { return i }
    }
    return -1
}

// ---- Requests from assistive technology (AccessRequest) ----

pub type access_request_t = struct {
    u64 id
    int kind
    // SetValue's text.
    string value
    // Step's key.
    int key
}

// AccessRequest::action.
pub fn access_request_action(access_request_t req):int {
    if req.kind == ACCESS_REQUEST_CLICK { return ACCESS_ACTION_CLICK }
    if req.kind == ACCESS_REQUEST_FOCUS { return ACCESS_ACTION_FOCUS }
    if req.kind == ACCESS_REQUEST_SET_VALUE { return ACCESS_ACTION_SET_VALUE }
    if req.key == KEY_UP { return ACCESS_ACTION_INCREMENT }
    return ACCESS_ACTION_DECREMENT
}

// ---- impl Context (access.rs) ----

// Context::cut: a link inside text that nothing shows, such as one an ellipsis cuts off.
fn context_core_t.access_cut(*self, ptr<access_t> a):bool {
    return a.own_rect && !self.has_rect(a.id)
}

// Context::access_target: the index in ctx.access of the first record of `id`
// shown above any modal (and not cut), if it supports `action`; else -1.
pub fn context_core_t.access_target(*self, u64 id, int action):int {
    var floor = self.modal_floor()
    var n = self.access.len()
    for var i = 0; i < n; i += 1 {
        var a = &self.access[i]
        if a.id == id && self.layer_of_node(a.node) >= floor && !self.access_cut(a) {
            if a.supports_action(action) { return i }
            return -1
        }
    }
    return -1
}

// Whether a record of this build has id `id` (`ctx.access.iter().any(|a| a.id == id)`).
pub fn context_core_t.access_has(*self, u64 id):bool {
    var n = self.access.len()
    for var i = 0; i < n; i += 1 {
        if self.access[i].id == id { return true }
    }
    return false
}

// Context::apply_assistive_focus: resolves assistive focus after the current
// layout has established availability and scope.
pub fn context_core_t.apply_assistive_focus(*self):(bool, u64) {
    if !self.has_assistive_focus { return (false, 0) }
    var id = self.assistive_focus
    self.has_assistive_focus = false
    self.assistive_focus = 0
    if self.access_target(id, ACCESS_ACTION_FOCUS) < 0 { return (false, 0) }
    self.request_focus(id, true)
    // Like an explicit app request, validated assistive focus wins over dialog entry defaults.
    self.has_entry_focus = false
    // An already focused target may have been scrolled away or focused by pointer.
    if !self.focus.focus_visible { self.focus.settle = true }
    self.focus.focus_visible = true
    self.focus.reveal_focus = true
    return (true, id)
}

// Context::accessibility_action: queues an action requested by assistive
// technology and returns whether it is supported. `data_kind` is
// ACCESS_DATA_NONE, ACCESS_DATA_TEXT (data_text) or ACCESS_DATA_NUMERIC
// (data_numeric). Applied next frame in the order they arrived.
pub fn context_core_t.accessibility_action(*self, u64 target, int action, int data_kind, string data_text, f64 data_numeric):bool {
    var at = self.access_target(target, action)
    if at < 0 { return false }
    var role = self.access[at].role
    var req = access_request_t{id: self.access[at].id}
    if action == ACCESS_ACTION_CLICK {
        req.kind = ACCESS_REQUEST_CLICK
    } else if action == ACCESS_ACTION_FOCUS {
        req.kind = ACCESS_REQUEST_FOCUS
    } else if action == ACCESS_ACTION_SET_VALUE {
        if data_kind == ACCESS_DATA_TEXT {
            if data_text.len() > 0 { req.value = string.alloc(&ac.heap, data_text.ref(), data_text.len()) }
        } else if data_kind == ACCESS_DATA_NUMERIC && role == ACCESS_ROLE_SPIN_BUTTON && data_numeric == data_numeric && data_numeric - data_numeric == 0.0 {
            // A shortest decimal can name a different integer above 2^53.
            req.value = access_format_f64(data_numeric)
        } else {
            return false
        }
        req.kind = ACCESS_REQUEST_SET_VALUE
    } else if action == ACCESS_ACTION_INCREMENT {
        // Sliders and number inputs step with Up and Down; Left and Right move the caret.
        req.kind = ACCESS_REQUEST_STEP
        req.key = KEY_UP
    } else if action == ACCESS_ACTION_DECREMENT {
        req.kind = ACCESS_REQUEST_STEP
        req.key = KEY_DOWN
    } else {
        return false
    }
    self.access_requests.push(req)
    return true
}

// Whether requests from assistive technology wait for a pass.
pub fn context_core_t.access_requests_pending(*self):bool {
    return self.access_request_head < self.access_requests.len()
}

// Context::apply_access_request: applies the oldest request whose target is
// still shown above any modal, unless this pass has typed input or a pointer
// click, which go first. Returns whether one was applied.
pub fn context_core_t.apply_access_request(*self):bool {
    if self.input.widget_keys().len() > 0 || self.input.widget_text().len() > 0 || self.input.widget_pasted() || self.has_clicked {
        return false
    }
    // An earlier request may have opened a modal or removed the target.
    var found = false
    var req = access_request_t{}
    for !found && self.access_request_head < self.access_requests.len() {
        req = self.access_requests[self.access_request_head]
        self.access_request_head += 1
        found = self.access_target(req.id, access_request_action(req)) >= 0
        if !found { req.value.deinit() }
    }
    if self.access_request_head >= self.access_requests.len() {
        frame_vec_clear(&self.access_requests)
        self.access_request_head = 0
    }
    if !found { return false }
    if req.kind == ACCESS_REQUEST_CLICK {
        // A single click, whatever the pointer counted last.
        self.has_clicked = true
        self.clicked = req.id
        self.clicks = 1
    } else if req.kind == ACCESS_REQUEST_FOCUS {
        self.has_assistive_focus = true
        self.assistive_focus = req.id
    } else if req.kind == ACCESS_REQUEST_SET_VALUE {
        self.has_access_value = true
        self.access_value_id = req.id
        self.access_value.deinit()
        self.access_value = req.value
    } else {
        self.focus.focus_set = true
        self.focus.focus = req.id
        self.input.keys.push(req.key)
    }
    return true
}

// `ctx.access_value.take_if(|(target, _)| *target == id)`: the text assistive
// technology set on widget `id` this pass, taken once. It is the caller's to free.
pub fn context_core_t.take_access_value(*self, u64 id):(bool, string) {
    if !self.has_access_value || self.access_value_id != id { return (false, '') }
    self.has_access_value = false
    var value = self.access_value
    self.access_value = ''
    return (true, value)
}

fn context_core_t.access_role_is_of(*self, u64 id):(bool, int) {
    var n = self.access.len()
    for var i = 0; i < n; i += 1 {
        if self.access[i].is_of(id) { return (true, self.access[i].role) }
    }
    return (false, 0)
}

// Context::role_of: the role of the record that describes widget `id`, itself
// or through the widget whose part it is, if one does.
pub fn context_core_t.role_of(*self, u64 id):(bool, int) {
    var own = self.access_role_is_of(id)
    if own[0] { return own }
    for var i = 0; i < self.focus.parts.len(); i += 1 {
        if self.focus.parts[i].part == id { return self.access_role_is_of(self.focus.parts[i].whole) }
    }
    for var i = 0; i < self.parts_before.len(); i += 1 {
        if self.parts_before[i].part == id { return self.access_role_is_of(self.parts_before[i].whole) }
    }
    return (false, 0)
}

// ---- Ui (ui.rs, ui/widget.rs) ----

// Ui::describe: records widget `id`, laid out as `node`, for assistive
// technology. The record is valid until the next describe.
pub fn ui_core_t.describe(*self, u64 id, u32 node, int role):ptr<access_t> {
    var a = frame_vec_append_zero(&self.ctx.access)
    a.id = id
    a.node = node
    a.role = role
    return a
}

// Ui::text_of: the text of a text node, or 0..0.
pub fn ui_core_t.text_of(*self, u32 node):ui_core_range_t {
    var el = self.built_element(node)
    if el.kind == UI_CORE_CONTENT_TEXT { return el.text }
    return ui_core_range_t{}
}

// The accessibility settings of an Element (ui/widget.rs): aria_label,
// aria_description, role, value and range, each set only when asked.
pub type access_element_t = struct {
    bool has_label
    ui_core_range_t label
    bool has_description
    ui_core_range_t description
    bool has_role
    int role
    bool has_value
    ui_core_range_t value
    bool has_range
    f64 range_value
    f64 range_min
    f64 range_max
    bool disabled
}

// Element::describe: applies `e` to the widget's description, the last record
// of `id` from index `described` of this frame's. A widget without one, such
// as a canvas, gets one for its first node.
pub fn ui_core_t.describe_element(*self, u64 id, int described, int first, access_element_t e):void {
    if !(e.has_label || e.has_description || e.has_role || e.has_value || e.has_range) { return }
    var at = -1
    var i = self.ctx.access.len() - 1
    for i >= described {
        if self.ctx.access[i].is_of(id) {
            at = i
            break
        }
        i -= 1
    }
    if at < 0 {
        if first >= self.tree.nodes.len() { return }
        var role = ACCESS_ROLE_IMAGE
        if e.has_role { role = e.role }
        var made = self.describe(id, first as u32, role)
        made.disabled = e.disabled || self.disabled
        at = self.ctx.access.len() - 1
    }
    var a = &self.ctx.access[at]
    if e.has_role { a.role = e.role }
    if e.has_label { a.label = e.label }
    if e.has_description { a.description = e.description }
    if e.has_value { a.value = e.value }
    if e.has_range { a.set_numeric(e.range_value, e.range_min, e.range_max) }
}

// Context::accessibility: this frame's accessibility tree as a full tree update. The tree is the caller's to free.
pub fn ui_core_t.accessibility(*self):access_tree_t {
    var ctx = &self.ctx
    var n = ctx.access.len()
    var count = self.tree.nodes.len()
    var floor = ctx.modal_floor()
    var none = layout_none()
    var base = self.strings.ref()
    // Find ancestors within the active layer. A modal can be declared inside a background
    // row or accordion item, but its accessibility subtree belongs above that background.
    var owner = vec<int>.alloc(&ac.heap, -1, count)
    for var i = 0; i < n; i += 1 {
        var a = &ctx.access[i]
        var slot = a.node as int
        if slot < count && owner[slot] == -1 && ctx.layer_of_node(a.node) >= floor { owner[slot] = i }
    }
    var parents = vec<int>.alloc(&ac.heap, -1, n)
    for var i = 0; i < n; i += 1 {
        var found = -1
        var node = ctx.access[i].node as int
        if node < count {
            var p = self.tree.nodes[node].parent
            for p != none {
                var k = owner[p as int]
                if k != -1 && k != i {
                    found = k
                    break
                }
                p = self.tree.nodes[p as int].parent
            }
        }
        parents[i] = found
    }
    owner.deinit()
    // Items under a repeated key share ids; adapters reject a tree that lists one twice, so
    // keep the first.
    var seen = id_index_new()
    var hidden = vec<bool>.alloc(&ac.heap, false, n)
    for var i = 0; i < n; i += 1 {
        var h = &ctx.access[i]
        var hide = ctx.layer_of_node(h.node) < floor || ctx.access_cut(h)
        if !hide {
            if seen.find(h.id) >= 0 {
                hide = true
            } else {
                seen.insert(h.id, i)
            }
        }
        hidden[i] = hide
    }
    seen.deinit()
    // Records anywhere inside a widget named by its text are hidden. Parents are recorded after
    // children, so walk each ancestor chain.
    var shown = vec<bool>.alloc(&ac.heap, false, n)
    for var i = 0; i < n; i += 1 {
        var s = &ctx.access[i]
        var show = !hidden[i]
        // Skip empty text (such as blank table cells).
        if show && (s.role == ACCESS_ROLE_LABEL || s.role == ACCESS_ROLE_HEADING) {
            if access_blank_at(base, s.label.start as int, s.label.end as int) && access_blank_at(base, s.value.start as int, s.value.end as int) {
                show = false
            }
        }
        if show {
            // An alert or a badge speaks for its text, but its close button is listed.
            var button = s.role == ACCESS_ROLE_BUTTON
            var ancestor = parents[i]
            for ancestor >= 0 {
                var role = ctx.access[ancestor].role
                var listed = button && (role == ACCESS_ROLE_ALERT || role == ACCESS_ROLE_LABEL)
                if hidden[ancestor] || ((access_speaks_for_children(role) || ctx.access[ancestor].speaks) && !listed) {
                    show = false
                    break
                }
                ancestor = parents[ancestor]
            }
        }
        shown[i] = show
    }
    // children[p] in access order: a count per parent, then each one's place.
    var starts = vec<int>.alloc(&ac.heap, 0, n + 1)
    var top_count = 0
    for var i = 0; i < n; i += 1 {
        if shown[i] {
            if parents[i] >= 0 {
                starts[parents[i] + 1] += 1
            } else {
                top_count += 1
            }
        }
    }
    for var i = 0; i < n; i += 1 {
        starts[i + 1] += starts[i]
    }
    var fill = vec<int>.alloc(&ac.heap, 0, n)
    var kids = vec<u64>.alloc(&ac.heap, 0, starts[n])
    var top = vec<u64>.alloc(&ac.heap, 0, 0)
    for var i = 0; i < n; i += 1 {
        if shown[i] {
            var p2 = parents[i]
            if p2 >= 0 {
                kids[starts[p2] + fill[p2]] = ctx.access[i].id
                fill[p2] += 1
            } else {
                top.push(ctx.access[i].id)
            }
        }
    }

    var out = access_tree_t{}
    out.toolkit_name = 'CPUI'
    out.toolkit_version = ACCESS_TOOLKIT_VERSION
    out.root = access_root_id()
    out.scale = self.layout_scale
    out.nodes = vec<access_tree_node_t>.alloc(&ac.heap, access_tree_node_t{}, 0)
    for var i = 0; i < n; i += 1 {
        if shown[i] {
            var a2 = &ctx.access[i]
            var node2 = access_tree_node_new(a2.id, a2.role)
            var r = render.rect_t{}
            if (a2.node as int) < count {
                r = self.tree.nodes[a2.node as int].rect
                if self.tree.transforms.len() > 0 { r = self.tree.window_rect(a2.node as int) }
            }
            if a2.own_rect {
                var full = ctx.full_rect_of(a2.id)
                if full[0] { r = full[1] }
            }
            node2.bounds = r
            if a2.label.end > a2.label.start {
                node2.has_label = true
                node2.label = self.text_slice(a2.label)
            }
            if a2.value.end > a2.value.start || access_role_is_editable(a2.role) {
                node2.has_value = true
                node2.value = self.text_slice(a2.value)
            }
            if a2.placeholder.end > a2.placeholder.start {
                node2.has_placeholder = true
                node2.placeholder = self.text_slice(a2.placeholder)
            }
            if a2.description.end > a2.description.start {
                node2.has_description = true
                node2.description = self.text_slice(a2.description)
            } else if a2.tooltip.end > a2.tooltip.start {
                var tip = self.text_slice(a2.tooltip)
                if tip != node2.label {
                    node2.has_description = true
                    node2.description = tip
                } else {
                    tip.deinit()
                }
            }
            if a2.has_shortcut {
                node2.has_keyboard_shortcut = true
                node2.keyboard_shortcut = access_shortcut_string(a2.shortcut, self.is_apple)
            }
            node2.invalid = a2.invalid
            node2.required = a2.required
            if a2.has_toggled {
                node2.has_toggled = true
                node2.toggled = a2.toggled
                node2.mixed = a2.mixed
            }
            if a2.has_selected {
                node2.has_selected = true
                node2.selected = a2.selected
            }
            if a2.has_current {
                node2.has_current = true
                node2.current = a2.current
            }
            if a2.has_expanded {
                node2.has_expanded = true
                node2.expanded = a2.expanded
            }
            if a2.has_numeric {
                node2.has_numeric = true
                node2.numeric_value = a2.numeric_value
                node2.numeric_min = a2.numeric_min
                node2.numeric_max = a2.numeric_max
                if a2.has_numeric_step {
                    node2.has_numeric_step = true
                    node2.numeric_step = a2.numeric_step
                }
            }
            node2.read_only = a2.read_only
            node2.modal = a2.modal
            if a2.has_sort {
                node2.has_sort = true
                node2.sort = a2.sort
            }
            if a2.has_level {
                node2.has_level = true
                node2.level = a2.level
            }
            if a2.has_size_of_set {
                node2.has_size_of_set = true
                node2.size_of_set = a2.size_of_set
            }
            if a2.has_position_in_set {
                node2.has_position_in_set = true
                node2.position_in_set = a2.position_in_set
            }
            if a2.has_live {
                node2.has_live = true
                node2.live = a2.live
            }
            node2.disabled = a2.disabled
            node2.action_mask = a2.action_mask()
            for var k2 = starts[i]; k2 < starts[i + 1]; k2 += 1 {
                node2.children.push(kids[k2])
            }
            out.nodes.push(node2)
        }
    }
    var root = access_tree_node_new(out.root, ACCESS_ROLE_WINDOW)
    root.children.deinit()
    root.children = top
    out.nodes.push(root)

    // Adapters reject focus on a record the tree leaves out, such as an input inside a widget
    // described as a button.
    out.focus = out.root
    if ctx.focus.focus_set {
        for var i = 0; i < n; i += 1 {
            if shown[i] && ctx.access[i].id == ctx.focus.focus {
                out.focus = ctx.focus.focus
                break
            }
        }
    }
    parents.deinit()
    hidden.deinit()
    shown.deinit()
    starts.deinit()
    fill.deinit()
    kids.deinit()
    return out
}
