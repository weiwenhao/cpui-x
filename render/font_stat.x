mod render

// Where struct stat of Linux has st_mode and st_uid, u32 each: the layout arm64 and riscv64 share.
const FONT_STAT_MODE = 16
const FONT_STAT_UID = 24
