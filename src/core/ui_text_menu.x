mod core

// Port of crates/cpui/src/ui/text_menu.rs: the edit menu a right click opens on a text input or
// selectable text. The text sets ui.popup.text_menu as it is built (TextMenu::input from a text
// input, TextMenu::label from selectable text); Ui::text_menu, run at the end of the build, shows
// it as a context menu unless the app gives the text one of its own, and leaves the chosen
// command in ctx.edit_command for the input to run (ui.take_edit_command).

// context.rs EditCommand, in the order of TextMenu::commands.
pub const EDIT_COMMAND_CUT = 0
pub const EDIT_COMMAND_COPY = 1
pub const EDIT_COMMAND_PASTE = 2
pub const EDIT_COMMAND_SELECT_ALL = 3

// TextMenu: the text it is for, whether that is an input, which of cut, copy, paste and select
// all apply, and the theme the text was built under, which the menu takes.
pub type text_menu_t = struct {
    u64 target
    bool editable
    ui_text_input_edit_commands_t commands
    theme_t theme
}

// TextMenu::input: the menu of a text input, which the input brings up to date as it is built.
pub fn text_menu_input(u64 target, ui_text_input_edit_commands_t commands, theme_t theme):text_menu_t {
    return text_menu_t{target: target, editable: true, commands: commands, theme: theme}
}

// TextMenu::label: the menu of selectable text: copy, once some is selected, and select all.
pub fn text_menu_label(u64 target, theme_t theme):text_menu_t {
    var commands = ui_text_input_edit_commands_t{select_all: true}
    return text_menu_t{target: target, editable: false, commands: commands, theme: theme}
}

// menu.commands[command as usize]
fn text_menu_command_on(ptr<text_menu_t> menu, int command):bool {
    if command == EDIT_COMMAND_CUT { return menu.commands.cut }
    if command == EDIT_COMMAND_COPY { return menu.commands.copy }
    if command == EDIT_COMMAND_PASTE { return menu.commands.paste }
    return menu.commands.select_all
}

// ctx.edit_command.take_if(|(target, _)| *target == id): the command chosen in the edit menu of
// `id`, or -1.
pub fn ui_core_t.take_edit_command(*self, u64 id):int {
    if !self.ctx.edit_command.some || self.ctx.edit_command.target != id { return -1 }
    self.ctx.edit_command.some = false
    return self.ctx.edit_command.command
}

// Ui::text_menu: shows the edit menu of the text input or selectable text a right click was on,
// unless the app gives it a context menu of its own, and sends the chosen command to it.
pub fn ui_core_t.text_menu(*self):void {
    if !self.popup.has_text_menu { return }
    // Selectable text follows its selection, which it updates after building.
    if !self.popup.text_menu.editable {
        var selection = self.ctx.text_selection
        self.popup.text_menu.commands.copy = selection.some && selection.id == self.popup.text_menu.target && selection.cursor.has_selection()
    }
    var menu = self.popup.text_menu
    // The app's own takes its place.
    var i = 0
    var n = self.popup.context_menu_targets.len()
    for i < n {
        if self.popup.context_menu_targets[i] == menu.target {
            self.popup.has_text_menu = false
            return
        }
        i += 1
    }
    // Gone with its text.
    var declared = false
    i = 0
    n = self.widgets.len()
    for i < n {
        if self.widgets[i].id == menu.target {
            declared = true
            break
        }
        i += 1
    }
    if !declared {
        self.ui_context_menu_remove(menu.target)
        self.popup.has_text_menu = false
        return
    }
    var target = self.respond(menu.target, !self.disabled)
    var chosen = -1
    // self.with_theme(menu.theme, ...)
    var theme_scope = self.with_theme_begin(menu.theme)
    self.key_enter_str('cpui-text-menu')
    var scope = self.context_menu(target).begin()
    var shown = scope.shown
    if shown {
        var command = EDIT_COMMAND_CUT
        for command <= EDIT_COMMAND_SELECT_ALL {
            var skip = !menu.editable && (command == EDIT_COMMAND_CUT || command == EDIT_COMMAND_PASTE)
            if !skip {
                if command == EDIT_COMMAND_SELECT_ALL { self.menu_separator() }
                var item = self.menu_item(text_menu_text(&self.locale, command))
                item = item.shortcut(shortcut_command(keycode_char(text_menu_key(command)), self.is_apple))
                if item.disabled(!text_menu_command_on(&menu, command)).clicked() { chosen = command }
            }
            command += 1
        }
    }
    self.context_menu_end(&scope)
    self.key_leave()
    self.with_theme_end(theme_scope)
    if !shown {
        self.popup.has_text_menu = false
        // Escape closes the menu alone: the input keeps the keyboard.
        if menu.editable && ui_menu_has_key(self.ctx.input.keys, KEY_ESCAPE) {
            self.ctx.focus.focus_set = true
            self.ctx.focus.focus = menu.target
        }
    }
    if chosen >= 0 {
        self.ctx.edit_command = context_edit_command_t{some: true, target: menu.target, command: chosen}
        // The input keeps the keyboard, as after its keys.
        if menu.editable {
            self.ctx.focus.focus_set = true
            self.ctx.focus.focus = menu.target
        }
    }
}

// The locale's name of each command.
fn text_menu_text(ptr<locale_t> l, int command):string {
    if command == EDIT_COMMAND_CUT { return l.cut }
    if command == EDIT_COMMAND_COPY { return l.copy }
    if command == EDIT_COMMAND_PASTE { return l.paste }
    return l.select_all
}

// The letter of each command's shortcut.
fn text_menu_key(int command):int {
    if command == EDIT_COMMAND_CUT { return 120 }
    if command == EDIT_COMMAND_COPY { return 99 }
    if command == EDIT_COMMAND_PASTE { return 118 }
    return 97
}
