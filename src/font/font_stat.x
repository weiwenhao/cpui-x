#!target linux
mod font

// Where struct stat of Linux has st_mode and st_uid, u32 each.
#target amd64
const FONT_STAT_MODE = 24
#target amd64
const FONT_STAT_UID = 28

#target arm64, riscv64
const FONT_STAT_MODE = 16
#target arm64, riscv64
const FONT_STAT_UID = 24
