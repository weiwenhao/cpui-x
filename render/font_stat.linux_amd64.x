mod render

// Where struct stat of Linux has st_mode and st_uid, u32 each, on amd64: after a 64-bit st_nlink.
const FONT_STAT_MODE = 24
const FONT_STAT_UID = 28
