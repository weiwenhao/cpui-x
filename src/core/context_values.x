mod core


// Small Context-owned value types from cpui/src/context.rs.
pub type context_focus_request_t = struct {
    u64 id
    bool keyboard
}
pub type context_dialog_state_t = struct {
    u64 seen
    // Context::clicks when it opened: a click continuing that double click is not one outside it.
    u32 clicks
    bool has_opening
    bool opening
    bool has_restore
    bool restore_has_id
    u64 restore_id
    bool restore_keyboard
}
pub type context_dialog_focus_t = struct {
    u64 dialog
    u64 target
    u32 scrim
    u32 panel
    bool keyboard
}

// context.rs ThemeScope: nodes built under a scoped theme.
pub type context_theme_scope_t = struct {
    u32 node_start
    u32 node_end
    theme_t theme
    paint_ink_t ink
}
