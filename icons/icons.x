mod icons

import allocator as ac

// Port of crates/cpui-icons/src/lib.rs model: grid constants, Shape, Category,
// icon name ids/names/categories/keywords/documentation, and search helpers.

pub const ICON_GRID = 24.0

pub const ICON_STROKE_WIDTH = 2.0
pub const ICON_MAX_SHAPES = 40

pub const ICON_SHAPE_LINE = 0
pub const ICON_SHAPE_CIRCLE = 1
pub const ICON_SHAPE_ARC = 2

pub type icon_shape_t = struct {
    int kind
    f32 ax
    f32 ay
    f32 bx
    f32 by
    f32 radius
    f32 start
    f32 end
}

pub fn icon_shape_line(f32 ax, f32 ay, f32 bx, f32 by):icon_shape_t {
    return icon_shape_t{kind: ICON_SHAPE_LINE, ax: ax, ay: ay, bx: bx, by: by}
}
pub fn icon_shape_circle(f32 cx, f32 cy, f32 radius):icon_shape_t {
    return icon_shape_t{kind: ICON_SHAPE_CIRCLE, ax: cx, ay: cy, radius: radius}
}
pub fn icon_shape_arc(f32 cx, f32 cy, f32 radius, f32 start, f32 end):icon_shape_t {
    return icon_shape_t{kind: ICON_SHAPE_ARC, ax: cx, ay: cy, radius: radius, start: start, end: end}
}

pub const CATEGORY_ARROWS = 0
pub const CATEGORY_ACTIONS = 1
pub const CATEGORY_STATUS = 2
pub const CATEGORY_FILES = 3
pub const CATEGORY_TEXT = 4
pub const CATEGORY_LAYOUT = 5
pub const CATEGORY_MEDIA = 6
pub const CATEGORY_COMMUNICATION = 7
pub const CATEGORY_DEVICES = 8
pub const CATEGORY_DEVELOPMENT = 9
pub const CATEGORY_ACCOUNT = 10
pub const CATEGORY_PLACES = 11
pub const CATEGORY_COMMERCE = 12
pub const CATEGORY_TIME = 13
pub const CATEGORY_NATURE = 14
pub const CATEGORY_DESIGN = 15
pub const CATEGORY_SYMBOLS = 16

pub fn icon_category_count():int { return 17 }
pub fn icon_category_at(int i):int { if i < 0 || i >= 17 { return -1 }; return i }
pub fn icon_category_name(int cat):string {
    if cat == 0 { return 'Arrows' }
    if cat == 1 { return 'Actions' }
    if cat == 2 { return 'Status' }
    if cat == 3 { return 'Files and folders' }
    if cat == 4 { return 'Text and formatting' }
    if cat == 5 { return 'Layout' }
    if cat == 6 { return 'Media' }
    if cat == 7 { return 'Communication' }
    if cat == 8 { return 'Devices' }
    if cat == 9 { return 'Development' }
    if cat == 10 { return 'Account and security' }
    if cat == 11 { return 'Places' }
    if cat == 12 { return 'Commerce' }
    if cat == 13 { return 'Time' }
    if cat == 14 { return 'Weather and nature' }
    if cat == 15 { return 'Design' }
    if cat == 16 { return 'Shapes and symbols' }
    return ''
}

pub const ICON_ALARM_CLOCK = 0
pub const ICON_ALERT = 1
pub const ICON_ALIGN_CENTER = 2
pub const ICON_ALIGN_JUSTIFY = 3
pub const ICON_ALIGN_LEFT = 4
pub const ICON_ALIGN_RIGHT = 5
pub const ICON_ANGLE_BRACKETS = 6
pub const ICON_ARCHIVE = 7
pub const ICON_ARROW_DOWN = 8
pub const ICON_ARROW_DOWN_LEFT = 9
pub const ICON_ARROW_LEFT = 10
pub const ICON_ARROW_LEFT_RIGHT = 11
pub const ICON_ARROW_RIGHT = 12
pub const ICON_ARROW_UP = 13
pub const ICON_ARROW_UP_RIGHT = 14
pub const ICON_ASTERISK = 15
pub const ICON_AT_SIGN = 16
pub const ICON_AWARD = 17
pub const ICON_BAN = 18
pub const ICON_BATTERY = 19
pub const ICON_BATTERY_LOW = 20
pub const ICON_BELL = 21
pub const ICON_BELL_OFF = 22
pub const ICON_BLUETOOTH = 23
pub const ICON_BOLD = 24
pub const ICON_BOOKMARK = 25
pub const ICON_BRACES = 26
pub const ICON_BRACKETS = 27
pub const ICON_BRUSH = 28
pub const ICON_BUG = 29
pub const ICON_BUILDING = 30
pub const ICON_CALENDAR = 31
pub const ICON_CALENDAR_CHECK = 32
pub const ICON_CALLOUT = 33
pub const ICON_CAMERA = 34
pub const ICON_CARD = 35
pub const ICON_CHECK = 36
pub const ICON_CHEVRON_DOWN = 37
pub const ICON_CHEVRON_LEFT = 38
pub const ICON_CHEVRON_RIGHT = 39
pub const ICON_CHEVRON_UP = 40
pub const ICON_CHEVRON_UP_DOWN = 41
pub const ICON_CHEVRONS_LEFT = 42
pub const ICON_CHEVRONS_RIGHT = 43
pub const ICON_CIRCLE = 44
pub const ICON_CLEAR_RESULTS = 45
pub const ICON_CLIPBOARD = 46
pub const ICON_CLIPBOARD_CHECK = 47
pub const ICON_CLOCK = 48
pub const ICON_CLOSE = 49
pub const ICON_CLOUD = 50
pub const ICON_CLOUD_RAIN = 51
pub const ICON_CODE = 52
pub const ICON_COFFEE = 53
pub const ICON_COLLAPSE_ALL = 54
pub const ICON_COLLAPSE_DOWN = 55
pub const ICON_COLLAPSE_LEFT = 56
pub const ICON_COLLAPSE_RIGHT = 57
pub const ICON_COLLAPSE_UP = 58
pub const ICON_COMMIT = 59
pub const ICON_COMPARE = 60
pub const ICON_COMPASS = 61
pub const ICON_CONTAINERS = 62
pub const ICON_CONTRAST = 63
pub const ICON_COPY = 64
pub const ICON_CPU = 65
pub const ICON_CREDIT_CARD = 66
pub const ICON_CROP = 67
pub const ICON_CUBE = 68
pub const ICON_DATABASE = 69
pub const ICON_DETAILS = 70
pub const ICON_DIAGRAM = 71
pub const ICON_DIVIDER = 72
pub const ICON_DOLLAR_SIGN = 73
pub const ICON_DOWNLOAD = 74
pub const ICON_DOWNLOAD_LINE = 75
pub const ICON_DROPLET = 76
pub const ICON_EDIT = 77
pub const ICON_ERASER = 78
pub const ICON_ERROR = 79
pub const ICON_EXPAND = 80
pub const ICON_EXPAND_ALL = 81
pub const ICON_EXTERNAL_LINK = 82
pub const ICON_EYE = 83
pub const ICON_EYE_OFF = 84
pub const ICON_FAST_FORWARD = 85
pub const ICON_FILE = 86
pub const ICON_FILE_ARCHIVE = 87
pub const ICON_FILE_AUDIO = 88
pub const ICON_FILE_BINARY = 89
pub const ICON_FILE_CODE = 90
pub const ICON_FILE_CONFIG = 91
pub const ICON_FILE_DATA = 92
pub const ICON_FILE_DOCKER = 93
pub const ICON_FILE_FONT = 94
pub const ICON_FILE_GIT = 95
pub const ICON_FILE_IMAGE = 96
pub const ICON_FILE_INFO = 97
pub const ICON_FILE_JSON = 98
pub const ICON_FILE_KEY = 99
pub const ICON_FILE_LICENSE = 100
pub const ICON_FILE_LOCK = 101
pub const ICON_FILE_MARKDOWN = 102
pub const ICON_FILE_OPEN = 103
pub const ICON_FILE_PACKAGE = 104
pub const ICON_FILE_PLUS = 105
pub const ICON_FILE_SHELL = 106
pub const ICON_FILE_TEXT = 107
pub const ICON_FILE_VIDEO = 108
pub const ICON_FILES = 109
pub const ICON_FILM = 110
pub const ICON_FILTER = 111
pub const ICON_FLAG = 112
pub const ICON_FLAME = 113
pub const ICON_FLOATING_WINDOW = 114
pub const ICON_FOLDER = 115
pub const ICON_FOLDER_OPEN = 116
pub const ICON_FOLDER_PLUS = 117
pub const ICON_FOLDERS = 118
pub const ICON_FONT = 119
pub const ICON_FORMAT = 120
pub const ICON_GEAR = 121
pub const ICON_GIFT = 122
pub const ICON_GIT_BRANCH = 123
pub const ICON_GLOBE = 124
pub const ICON_GRIP_HORIZONTAL = 125
pub const ICON_GRIP_VERTICAL = 126
pub const ICON_HARD_DRIVE = 127
pub const ICON_HASH = 128
pub const ICON_HEADING1 = 129
pub const ICON_HEADING2 = 130
pub const ICON_HEADING3 = 131
pub const ICON_HEADPHONES = 132
pub const ICON_HEART = 133
pub const ICON_HELP = 134
pub const ICON_HIGHLIGHT = 135
pub const ICON_HISTORY = 136
pub const ICON_HOME = 137
pub const ICON_HOURGLASS = 138
pub const ICON_IGNORED_FILES = 139
pub const ICON_IMAGE = 140
pub const ICON_INBOX = 141
pub const ICON_INDENT = 142
pub const ICON_INFINITY = 143
pub const ICON_INFO = 144
pub const ICON_INFO_LETTER = 145
pub const ICON_INLINE_MATH = 146
pub const ICON_ITALIC = 147
pub const ICON_KEY = 148
pub const ICON_KEY_VALUE = 149
pub const ICON_KEYBOARD = 150
pub const ICON_LAPTOP = 151
pub const ICON_LAYERS = 152
pub const ICON_LEAF = 153
pub const ICON_LIGHTBULB = 154
pub const ICON_LINK = 155
pub const ICON_LIST = 156
pub const ICON_LIST_ORDERED = 157
pub const ICON_LIST_TREE = 158
pub const ICON_LOADER = 159
pub const ICON_LOCATE = 160
pub const ICON_LOCK = 161
pub const ICON_LOCK_KEYHOLE = 162
pub const ICON_LOG_IN = 163
pub const ICON_LOG_OUT = 164
pub const ICON_MAIL = 165
pub const ICON_MAP = 166
pub const ICON_MAP_PIN = 167
pub const ICON_MARKDOWN = 168
pub const ICON_MENU = 169
pub const ICON_MESSAGE_CIRCLE = 170
pub const ICON_MESSAGE_SQUARE = 171
pub const ICON_MIC = 172
pub const ICON_MIC_OFF = 173
pub const ICON_MINUS = 174
pub const ICON_MINUS_CIRCLE = 175
pub const ICON_MODULES = 176
pub const ICON_MONITOR = 177
pub const ICON_MOON = 178
pub const ICON_MORE = 179
pub const ICON_MOUSE = 180
pub const ICON_MOVE = 181
pub const ICON_MUSIC = 182
pub const ICON_MUSIC_NOTE = 183
pub const ICON_NAVIGATION = 184
pub const ICON_OUTDENT = 185
pub const ICON_PACKAGE = 186
pub const ICON_PALETTE = 187
pub const ICON_PANEL_BOTTOM = 188
pub const ICON_PANEL_BOTTOM_TO_EDITOR = 189
pub const ICON_PANEL_RIGHT = 190
pub const ICON_PANEL_RIGHT_TO_EDITOR = 191
pub const ICON_PAPERCLIP = 192
pub const ICON_PAUSE = 193
pub const ICON_PEN_TOOL = 194
pub const ICON_PERCENT = 195
pub const ICON_PHONE = 196
pub const ICON_PIN = 197
pub const ICON_PIPETTE = 198
pub const ICON_PLAY = 199
pub const ICON_PLAY_SQUARE = 200
pub const ICON_PLUS = 201
pub const ICON_PLUS_CIRCLE = 202
pub const ICON_POWER = 203
pub const ICON_PRINTER = 204
pub const ICON_PROMPT = 205
pub const ICON_QUOTE = 206
pub const ICON_RECEIPT = 207
pub const ICON_REDO = 208
pub const ICON_REFRESH = 209
pub const ICON_REGEX = 210
pub const ICON_REPEAT = 211
pub const ICON_REPLACE = 212
pub const ICON_REPLACE_ALL = 213
pub const ICON_RETURN_KEY = 214
pub const ICON_REWIND = 215
pub const ICON_ROCKET = 216
pub const ICON_ROLLBACK = 217
pub const ICON_ROTATE_CCW = 218
pub const ICON_RSS = 219
pub const ICON_SAVE = 220
pub const ICON_SCISSORS = 221
pub const ICON_SEARCH = 222
pub const ICON_SEND = 223
pub const ICON_SERVER = 224
pub const ICON_SETTINGS = 225
pub const ICON_SHARE = 226
pub const ICON_SHIELD = 227
pub const ICON_SHIELD_CHECK = 228
pub const ICON_SHOPPING_BAG = 229
pub const ICON_SHOPPING_CART = 230
pub const ICON_SHRINK = 231
pub const ICON_SHUFFLE = 232
pub const ICON_SIDEBAR = 233
pub const ICON_SIDEBAR_COLLAPSED = 234
pub const ICON_SIGMA = 235
pub const ICON_SINGLE_COLUMN = 236
pub const ICON_SKIP_BACK = 237
pub const ICON_SKIP_FORWARD = 238
pub const ICON_SMARTPHONE = 239
pub const ICON_SMILE = 240
pub const ICON_SNOWFLAKE = 241
pub const ICON_SORT = 242
pub const ICON_SPARKLE = 243
pub const ICON_SPLIT_VIEW = 244
pub const ICON_SQUARE_CHECK = 245
pub const ICON_STAR = 246
pub const ICON_STOP = 247
pub const ICON_STRIKETHROUGH = 248
pub const ICON_SUCCESS = 249
pub const ICON_SUN = 250
pub const ICON_SYMBOL_FIELD = 251
pub const ICON_SYMLINK = 252
pub const ICON_SYNC = 253
pub const ICON_TABLE = 254
pub const ICON_TABLE_OF_CONTENTS = 255
pub const ICON_TABLET = 256
pub const ICON_TAG = 257
pub const ICON_TERMINAL = 258
pub const ICON_TEXT = 259
pub const ICON_THUMBS_DOWN = 260
pub const ICON_THUMBS_UP = 261
pub const ICON_TIMER = 262
pub const ICON_TRASH = 263
pub const ICON_TRIANGLE = 264
pub const ICON_TRUCK = 265
pub const ICON_TYPE = 266
pub const ICON_UMBRELLA = 267
pub const ICON_UNDERLINE = 268
pub const ICON_UNDO = 269
pub const ICON_UNLINK = 270
pub const ICON_UNLOCK = 271
pub const ICON_UPLOAD = 272
pub const ICON_UPLOAD_LINE = 273
pub const ICON_USB = 274
pub const ICON_USER = 275
pub const ICON_USER_CHECK = 276
pub const ICON_USER_MINUS = 277
pub const ICON_USER_PLUS = 278
pub const ICON_USERS = 279
pub const ICON_VIDEO = 280
pub const ICON_VOLUME = 281
pub const ICON_VOLUME_HIGH = 282
pub const ICON_VOLUME_OFF = 283
pub const ICON_WALLET = 284
pub const ICON_WARNING = 285
pub const ICON_WHOLE_WORD = 286
pub const ICON_WIFI = 287
pub const ICON_WIFI_OFF = 288
pub const ICON_WINDOW_MAXIMIZE = 289
pub const ICON_WINDOW_RESTORE = 290
pub const ICON_WORKTREE = 291
pub const ICON_WRENCH = 292
pub const ICON_ZAP = 293
pub const ICON_ZIPPER = 294
pub const ICON_ZOOM_IN = 295
pub const ICON_ZOOM_OUT = 296

pub fn icon_count():int { return 297 }
pub fn icon_valid(int id):bool { return id >= 0 && id < 297 }
pub fn icon_name(int id):string {
    if id == 0 { return 'AlarmClock' }
    if id == 1 { return 'Alert' }
    if id == 2 { return 'AlignCenter' }
    if id == 3 { return 'AlignJustify' }
    if id == 4 { return 'AlignLeft' }
    if id == 5 { return 'AlignRight' }
    if id == 6 { return 'AngleBrackets' }
    if id == 7 { return 'Archive' }
    if id == 8 { return 'ArrowDown' }
    if id == 9 { return 'ArrowDownLeft' }
    if id == 10 { return 'ArrowLeft' }
    if id == 11 { return 'ArrowLeftRight' }
    if id == 12 { return 'ArrowRight' }
    if id == 13 { return 'ArrowUp' }
    if id == 14 { return 'ArrowUpRight' }
    if id == 15 { return 'Asterisk' }
    if id == 16 { return 'AtSign' }
    if id == 17 { return 'Award' }
    if id == 18 { return 'Ban' }
    if id == 19 { return 'Battery' }
    if id == 20 { return 'BatteryLow' }
    if id == 21 { return 'Bell' }
    if id == 22 { return 'BellOff' }
    if id == 23 { return 'Bluetooth' }
    if id == 24 { return 'Bold' }
    if id == 25 { return 'Bookmark' }
    if id == 26 { return 'Braces' }
    if id == 27 { return 'Brackets' }
    if id == 28 { return 'Brush' }
    if id == 29 { return 'Bug' }
    if id == 30 { return 'Building' }
    if id == 31 { return 'Calendar' }
    if id == 32 { return 'CalendarCheck' }
    if id == 33 { return 'Callout' }
    if id == 34 { return 'Camera' }
    if id == 35 { return 'Card' }
    if id == 36 { return 'Check' }
    if id == 37 { return 'ChevronDown' }
    if id == 38 { return 'ChevronLeft' }
    if id == 39 { return 'ChevronRight' }
    if id == 40 { return 'ChevronUp' }
    if id == 41 { return 'ChevronUpDown' }
    if id == 42 { return 'ChevronsLeft' }
    if id == 43 { return 'ChevronsRight' }
    if id == 44 { return 'Circle' }
    if id == 45 { return 'ClearResults' }
    if id == 46 { return 'Clipboard' }
    if id == 47 { return 'ClipboardCheck' }
    if id == 48 { return 'Clock' }
    if id == 49 { return 'Close' }
    if id == 50 { return 'Cloud' }
    if id == 51 { return 'CloudRain' }
    if id == 52 { return 'Code' }
    if id == 53 { return 'Coffee' }
    if id == 54 { return 'CollapseAll' }
    if id == 55 { return 'CollapseDown' }
    if id == 56 { return 'CollapseLeft' }
    if id == 57 { return 'CollapseRight' }
    if id == 58 { return 'CollapseUp' }
    if id == 59 { return 'Commit' }
    if id == 60 { return 'Compare' }
    if id == 61 { return 'Compass' }
    if id == 62 { return 'Containers' }
    if id == 63 { return 'Contrast' }
    if id == 64 { return 'Copy' }
    if id == 65 { return 'Cpu' }
    if id == 66 { return 'CreditCard' }
    if id == 67 { return 'Crop' }
    if id == 68 { return 'Cube' }
    if id == 69 { return 'Database' }
    if id == 70 { return 'Details' }
    if id == 71 { return 'Diagram' }
    if id == 72 { return 'Divider' }
    if id == 73 { return 'DollarSign' }
    if id == 74 { return 'Download' }
    if id == 75 { return 'DownloadLine' }
    if id == 76 { return 'Droplet' }
    if id == 77 { return 'Edit' }
    if id == 78 { return 'Eraser' }
    if id == 79 { return 'Error' }
    if id == 80 { return 'Expand' }
    if id == 81 { return 'ExpandAll' }
    if id == 82 { return 'ExternalLink' }
    if id == 83 { return 'Eye' }
    if id == 84 { return 'EyeOff' }
    if id == 85 { return 'FastForward' }
    if id == 86 { return 'File' }
    if id == 87 { return 'FileArchive' }
    if id == 88 { return 'FileAudio' }
    if id == 89 { return 'FileBinary' }
    if id == 90 { return 'FileCode' }
    if id == 91 { return 'FileConfig' }
    if id == 92 { return 'FileData' }
    if id == 93 { return 'FileDocker' }
    if id == 94 { return 'FileFont' }
    if id == 95 { return 'FileGit' }
    if id == 96 { return 'FileImage' }
    if id == 97 { return 'FileInfo' }
    if id == 98 { return 'FileJson' }
    if id == 99 { return 'FileKey' }
    if id == 100 { return 'FileLicense' }
    if id == 101 { return 'FileLock' }
    if id == 102 { return 'FileMarkdown' }
    if id == 103 { return 'FileOpen' }
    if id == 104 { return 'FilePackage' }
    if id == 105 { return 'FilePlus' }
    if id == 106 { return 'FileShell' }
    if id == 107 { return 'FileText' }
    if id == 108 { return 'FileVideo' }
    if id == 109 { return 'Files' }
    if id == 110 { return 'Film' }
    if id == 111 { return 'Filter' }
    if id == 112 { return 'Flag' }
    if id == 113 { return 'Flame' }
    if id == 114 { return 'FloatingWindow' }
    if id == 115 { return 'Folder' }
    if id == 116 { return 'FolderOpen' }
    if id == 117 { return 'FolderPlus' }
    if id == 118 { return 'Folders' }
    if id == 119 { return 'Font' }
    if id == 120 { return 'Format' }
    if id == 121 { return 'Gear' }
    if id == 122 { return 'Gift' }
    if id == 123 { return 'GitBranch' }
    if id == 124 { return 'Globe' }
    if id == 125 { return 'GripHorizontal' }
    if id == 126 { return 'GripVertical' }
    if id == 127 { return 'HardDrive' }
    if id == 128 { return 'Hash' }
    if id == 129 { return 'Heading1' }
    if id == 130 { return 'Heading2' }
    if id == 131 { return 'Heading3' }
    if id == 132 { return 'Headphones' }
    if id == 133 { return 'Heart' }
    if id == 134 { return 'Help' }
    if id == 135 { return 'Highlight' }
    if id == 136 { return 'History' }
    if id == 137 { return 'Home' }
    if id == 138 { return 'Hourglass' }
    if id == 139 { return 'IgnoredFiles' }
    if id == 140 { return 'Image' }
    if id == 141 { return 'Inbox' }
    if id == 142 { return 'Indent' }
    if id == 143 { return 'Infinity' }
    if id == 144 { return 'Info' }
    if id == 145 { return 'InfoLetter' }
    if id == 146 { return 'InlineMath' }
    if id == 147 { return 'Italic' }
    if id == 148 { return 'Key' }
    if id == 149 { return 'KeyValue' }
    if id == 150 { return 'Keyboard' }
    if id == 151 { return 'Laptop' }
    if id == 152 { return 'Layers' }
    if id == 153 { return 'Leaf' }
    if id == 154 { return 'Lightbulb' }
    if id == 155 { return 'Link' }
    if id == 156 { return 'List' }
    if id == 157 { return 'ListOrdered' }
    if id == 158 { return 'ListTree' }
    if id == 159 { return 'Loader' }
    if id == 160 { return 'Locate' }
    if id == 161 { return 'Lock' }
    if id == 162 { return 'LockKeyhole' }
    if id == 163 { return 'LogIn' }
    if id == 164 { return 'LogOut' }
    if id == 165 { return 'Mail' }
    if id == 166 { return 'Map' }
    if id == 167 { return 'MapPin' }
    if id == 168 { return 'Markdown' }
    if id == 169 { return 'Menu' }
    if id == 170 { return 'MessageCircle' }
    if id == 171 { return 'MessageSquare' }
    if id == 172 { return 'Mic' }
    if id == 173 { return 'MicOff' }
    if id == 174 { return 'Minus' }
    if id == 175 { return 'MinusCircle' }
    if id == 176 { return 'Modules' }
    if id == 177 { return 'Monitor' }
    if id == 178 { return 'Moon' }
    if id == 179 { return 'More' }
    if id == 180 { return 'Mouse' }
    if id == 181 { return 'Move' }
    if id == 182 { return 'Music' }
    if id == 183 { return 'MusicNote' }
    if id == 184 { return 'Navigation' }
    if id == 185 { return 'Outdent' }
    if id == 186 { return 'Package' }
    if id == 187 { return 'Palette' }
    if id == 188 { return 'PanelBottom' }
    if id == 189 { return 'PanelBottomToEditor' }
    if id == 190 { return 'PanelRight' }
    if id == 191 { return 'PanelRightToEditor' }
    if id == 192 { return 'Paperclip' }
    if id == 193 { return 'Pause' }
    if id == 194 { return 'PenTool' }
    if id == 195 { return 'Percent' }
    if id == 196 { return 'Phone' }
    if id == 197 { return 'Pin' }
    if id == 198 { return 'Pipette' }
    if id == 199 { return 'Play' }
    if id == 200 { return 'PlaySquare' }
    if id == 201 { return 'Plus' }
    if id == 202 { return 'PlusCircle' }
    if id == 203 { return 'Power' }
    if id == 204 { return 'Printer' }
    if id == 205 { return 'Prompt' }
    if id == 206 { return 'Quote' }
    if id == 207 { return 'Receipt' }
    if id == 208 { return 'Redo' }
    if id == 209 { return 'Refresh' }
    if id == 210 { return 'Regex' }
    if id == 211 { return 'Repeat' }
    if id == 212 { return 'Replace' }
    if id == 213 { return 'ReplaceAll' }
    if id == 214 { return 'ReturnKey' }
    if id == 215 { return 'Rewind' }
    if id == 216 { return 'Rocket' }
    if id == 217 { return 'Rollback' }
    if id == 218 { return 'RotateCcw' }
    if id == 219 { return 'Rss' }
    if id == 220 { return 'Save' }
    if id == 221 { return 'Scissors' }
    if id == 222 { return 'Search' }
    if id == 223 { return 'Send' }
    if id == 224 { return 'Server' }
    if id == 225 { return 'Settings' }
    if id == 226 { return 'Share' }
    if id == 227 { return 'Shield' }
    if id == 228 { return 'ShieldCheck' }
    if id == 229 { return 'ShoppingBag' }
    if id == 230 { return 'ShoppingCart' }
    if id == 231 { return 'Shrink' }
    if id == 232 { return 'Shuffle' }
    if id == 233 { return 'Sidebar' }
    if id == 234 { return 'SidebarCollapsed' }
    if id == 235 { return 'Sigma' }
    if id == 236 { return 'SingleColumn' }
    if id == 237 { return 'SkipBack' }
    if id == 238 { return 'SkipForward' }
    if id == 239 { return 'Smartphone' }
    if id == 240 { return 'Smile' }
    if id == 241 { return 'Snowflake' }
    if id == 242 { return 'Sort' }
    if id == 243 { return 'Sparkle' }
    if id == 244 { return 'SplitView' }
    if id == 245 { return 'SquareCheck' }
    if id == 246 { return 'Star' }
    if id == 247 { return 'Stop' }
    if id == 248 { return 'Strikethrough' }
    if id == 249 { return 'Success' }
    if id == 250 { return 'Sun' }
    if id == 251 { return 'SymbolField' }
    if id == 252 { return 'Symlink' }
    if id == 253 { return 'Sync' }
    if id == 254 { return 'Table' }
    if id == 255 { return 'TableOfContents' }
    if id == 256 { return 'Tablet' }
    if id == 257 { return 'Tag' }
    if id == 258 { return 'Terminal' }
    if id == 259 { return 'Text' }
    if id == 260 { return 'ThumbsDown' }
    if id == 261 { return 'ThumbsUp' }
    if id == 262 { return 'Timer' }
    if id == 263 { return 'Trash' }
    if id == 264 { return 'Triangle' }
    if id == 265 { return 'Truck' }
    if id == 266 { return 'Type' }
    if id == 267 { return 'Umbrella' }
    if id == 268 { return 'Underline' }
    if id == 269 { return 'Undo' }
    if id == 270 { return 'Unlink' }
    if id == 271 { return 'Unlock' }
    if id == 272 { return 'Upload' }
    if id == 273 { return 'UploadLine' }
    if id == 274 { return 'Usb' }
    if id == 275 { return 'User' }
    if id == 276 { return 'UserCheck' }
    if id == 277 { return 'UserMinus' }
    if id == 278 { return 'UserPlus' }
    if id == 279 { return 'Users' }
    if id == 280 { return 'Video' }
    if id == 281 { return 'Volume' }
    if id == 282 { return 'VolumeHigh' }
    if id == 283 { return 'VolumeOff' }
    if id == 284 { return 'Wallet' }
    if id == 285 { return 'Warning' }
    if id == 286 { return 'WholeWord' }
    if id == 287 { return 'Wifi' }
    if id == 288 { return 'WifiOff' }
    if id == 289 { return 'WindowMaximize' }
    if id == 290 { return 'WindowRestore' }
    if id == 291 { return 'Worktree' }
    if id == 292 { return 'Wrench' }
    if id == 293 { return 'Zap' }
    if id == 294 { return 'Zipper' }
    if id == 295 { return 'ZoomIn' }
    if id == 296 { return 'ZoomOut' }
    return ''
}
pub fn icon_doc(int id):string {
    if id == 0 { return 'An alarm clock.' }
    if id == 1 { return 'An exclamation mark in a circle: alert.' }
    if id == 2 { return 'Lines centered: align center.' }
    if id == 3 { return 'Lines of equal length: justify.' }
    if id == 4 { return 'Lines aligned to the left edge.' }
    if id == 5 { return 'Lines aligned to the right edge.' }
    if id == 6 { return 'Angle brackets without a slash: source code or markup.' }
    if id == 7 { return 'A box with a lid: archive.' }
    if id == 8 { return 'An arrow pointing down.' }
    if id == 9 { return 'An arrow pointing down and left: pull.' }
    if id == 10 { return 'An arrow pointing left.' }
    if id == 11 { return 'Two opposite arrows: swap left and right.' }
    if id == 12 { return 'An arrow pointing right.' }
    if id == 13 { return 'An arrow pointing up.' }
    if id == 14 { return 'An arrow pointing up and to the right: open, or push.' }
    if id == 15 { return 'An asterisk.' }
    if id == 16 { return 'An at sign.' }
    if id == 17 { return 'A medal with two loose ribbons: an award, license or certificate.' }
    if id == 18 { return 'A circle with a slash: not allowed.' }
    if id == 19 { return 'A battery: power.' }
    if id == 20 { return 'A nearly empty battery: low power.' }
    if id == 21 { return 'A bell: notifications.' }
    if id == 22 { return 'A struck-through bell: notifications off.' }
    if id == 23 { return 'The Bluetooth rune: Bluetooth.' }
    if id == 24 { return 'A bold letter B.' }
    if id == 25 { return 'A ribbon with a notch: bookmark.' }
    if id == 26 { return 'Curly braces: module.' }
    if id == 27 { return 'Square brackets: section.' }
    if id == 28 { return 'A paint brush.' }
    if id == 29 { return 'A bug: a defect or debugging.' }
    if id == 30 { return 'An office building.' }
    if id == 31 { return 'A calendar.' }
    if id == 32 { return 'A calendar with a check mark: a scheduled or done date.' }
    if id == 33 { return 'An i in a rounded square: a callout.' }
    if id == 34 { return 'A camera: photo.' }
    if id == 35 { return 'A card with a header: type.' }
    if id == 36 { return 'A check mark.' }
    if id == 37 { return 'A chevron pointing down.' }
    if id == 38 { return 'A chevron pointing left.' }
    if id == 39 { return 'A chevron pointing right.' }
    if id == 40 { return 'A chevron pointing up.' }
    if id == 41 { return 'A chevron up above a chevron down: select.' }
    if id == 42 { return 'Two chevrons pointing left: take the other side.' }
    if id == 43 { return 'Two chevrons pointing right: take this side.' }
    if id == 44 { return 'A circle.' }
    if id == 45 { return 'Lines of results with a cross: clear search results.' }
    if id == 46 { return 'A clipboard: paste.' }
    if id == 47 { return 'A clipboard with a check: copied or done.' }
    if id == 48 { return 'A clock.' }
    if id == 49 { return 'A cross: close.' }
    if id == 50 { return 'A cloud: remote.' }
    if id == 51 { return 'A cloud with rain.' }
    if id == 52 { return 'Angle brackets around a slash: code.' }
    if id == 53 { return 'A tapered cup with two wisps of steam: coffee or a hot drink.' }
    if id == 54 { return 'Stacked cards: collapse all.' }
    if id == 55 { return 'A chevron pointing down at a line: collapse downwards.' }
    if id == 56 { return 'A chevron pointing left at a line: collapse to the left.' }
    if id == 57 { return 'A chevron pointing right at a line: collapse to the right.' }
    if id == 58 { return 'A chevron pointing up at a line: collapse upwards.' }
    if id == 59 { return 'A node on a line: commit.' }
    if id == 60 { return 'A box split into two columns: compare side by side.' }
    if id == 61 { return 'A compass: explore.' }
    if id == 62 { return 'Stacked containers on a hull: containers.' }
    if id == 63 { return 'A half-filled circle: appearance.' }
    if id == 64 { return 'Copy.' }
    if id == 65 { return 'A chip with pins: processor.' }
    if id == 66 { return 'A credit card: payment.' }
    if id == 67 { return 'Crop marks: crop an image.' }
    if id == 68 { return 'A cube: function.' }
    if id == 69 { return 'A cylinder: database.' }
    if id == 70 { return 'A chevron over indented lines: collapsible details.' }
    if id == 71 { return 'Two boxes joined by a line: a diagram.' }
    if id == 72 { return 'A long line between two short ones: a divider.' }
    if id == 73 { return 'A dollar sign: money or price.' }
    if id == 74 { return 'Download.' }
    if id == 75 { return 'An arrow dropping onto a line: download.' }
    if id == 76 { return 'A water drop.' }
    if id == 77 { return 'A pencil: edit.' }
    if id == 78 { return 'An eraser: clear or erase.' }
    if id == 79 { return 'A cross in a circle: error.' }
    if id == 80 { return 'Arrows to opposite corners: expand.' }
    if id == 81 { return 'A card with a plus under a back layer: expand all.' }
    if id == 82 { return 'Open externally.' }
    if id == 83 { return 'An eye: show.' }
    if id == 84 { return 'A struck-out eye: hide.' }
    if id == 85 { return 'Two triangles pointing right: fast forward.' }
    if id == 86 { return 'A file.' }
    if id == 87 { return 'A file with a zipper: an archive.' }
    if id == 88 { return 'A file with a music note: audio.' }
    if id == 89 { return 'A file with two rows of dots: a binary or library.' }
    if id == 90 { return 'A file with angle brackets: source code.' }
    if id == 91 { return 'A file with a gear: configuration.' }
    if id == 92 { return 'A file with two key and value rows: data.' }
    if id == 93 { return 'A file with stacked containers on a hull: Docker.' }
    if id == 94 { return 'A file with a letter A: a font.' }
    if id == 95 { return 'A file with a branch graph: a Git file.' }
    if id == 96 { return 'A file with mountains and a sun: an image.' }
    if id == 97 { return 'A file with a letter i: a readme.' }
    if id == 98 { return 'A file with curly braces: JSON.' }
    if id == 99 { return 'A file with a key: environment variables or secrets.' }
    if id == 100 { return 'A file with a ribboned badge: a license.' }
    if id == 101 { return 'A file with a padlock: a lock file, certificate or key.' }
    if id == 102 { return 'A file with a hash sign: Markdown.' }
    if id == 103 { return 'A file with an arrow pointing out: open a file.' }
    if id == 104 { return 'A file with a cube: a package manifest.' }
    if id == 105 { return 'A file with a plus: new file.' }
    if id == 106 { return 'A file with a prompt: a shell script.' }
    if id == 107 { return 'A file with lines of text: a document or log.' }
    if id == 108 { return 'A file with a play triangle: video.' }
    if id == 109 { return 'Two stacked sheets: files.' }
    if id == 110 { return 'A film strip: film.' }
    if id == 111 { return 'A funnel: filter.' }
    if id == 112 { return 'A flag: mark or report.' }
    if id == 113 { return 'A flame: fire, hot or trending.' }
    if id == 114 { return 'A card floating in a window: dialog.' }
    if id == 115 { return 'A folder.' }
    if id == 116 { return 'An open folder with its front tipped forward.' }
    if id == 117 { return 'A folder with a plus sign: new folder.' }
    if id == 118 { return 'A stack of folders: a box under two shorter layers.' }
    if id == 119 { return 'A letter A: a font.' }
    if id == 120 { return 'Indented lines: format code.' }
    if id == 121 { return 'A gear: settings.' }
    if id == 122 { return 'A gift box: a present or reward.' }
    if id == 123 { return 'Two commits joined by a curve: a Git branch.' }
    if id == 124 { return 'A globe: web.' }
    if id == 125 { return 'Two rows of dots: drag handle.' }
    if id == 126 { return 'Two columns of dots: drag handle.' }
    if id == 127 { return 'A drive box: disk storage.' }
    if id == 128 { return 'A number sign.' }
    if id == 129 { return 'An H with a 1: first-level heading.' }
    if id == 130 { return 'An H with a 2: second-level heading.' }
    if id == 131 { return 'An H with a 3: third-level heading.' }
    if id == 132 { return 'A pair of headphones: listening.' }
    if id == 133 { return 'A heart: favorite.' }
    if id == 134 { return 'A question mark in a circle: help.' }
    if id == 135 { return 'A letter A over a line: highlighted text.' }
    if id == 136 { return 'A clock with a backward arrow: history.' }
    if id == 137 { return 'A house: home.' }
    if id == 138 { return 'An hourglass: waiting.' }
    if id == 139 { return 'A file struck through: ignored files.' }
    if id == 140 { return 'Mountains and a sun in a frame: an image.' }
    if id == 141 { return 'A tray with a slot: inbox.' }
    if id == 142 { return 'Lines with an arrow pointing right: indent.' }
    if id == 143 { return 'An infinity sign.' }
    if id == 144 { return 'An i in a circle: information.' }
    if id == 145 { return 'A letter i: information or a readme.' }
    if id == 146 { return 'A cross between two bars: inline math.' }
    if id == 147 { return 'A slanted letter I: italic.' }
    if id == 148 { return 'A key with one tooth: a password, secret or access.' }
    if id == 149 { return 'Two rows of a dot and a line: keys and values.' }
    if id == 150 { return 'A keyboard: shortcuts.' }
    if id == 151 { return 'An open laptop: computer.' }
    if id == 152 { return 'Stacked layers.' }
    if id == 153 { return 'A leaf: nature or eco.' }
    if id == 154 { return 'A light bulb: an idea or tip.' }
    if id == 155 { return 'Two chain links: a link.' }
    if id == 156 { return 'A list.' }
    if id == 157 { return 'Lines numbered 1 and 2: an ordered list.' }
    if id == 158 { return 'An indented list: tree view.' }
    if id == 159 { return 'A ring with a gap: loading.' }
    if id == 160 { return 'A circle with four ticks: locate.' }
    if id == 161 { return 'A closed lock.' }
    if id == 162 { return 'A closed lock with a keyhole.' }
    if id == 163 { return 'An arrow entering a door: sign in.' }
    if id == 164 { return 'An arrow leaving a door: sign out.' }
    if id == 165 { return 'An envelope: mail.' }
    if id == 166 { return 'A folded map.' }
    if id == 167 { return 'A map pin: a location.' }
    if id == 168 { return 'An M and a down arrow in a box: Markdown.' }
    if id == 169 { return 'Three horizontal lines: menu.' }
    if id == 170 { return 'A round speech bubble: message.' }
    if id == 171 { return 'A square speech bubble: message.' }
    if id == 172 { return 'A microphone: voice input.' }
    if id == 173 { return 'A struck-through microphone: muted input.' }
    if id == 174 { return 'A minus sign.' }
    if id == 175 { return 'A minus in a circle: remove.' }
    if id == 176 { return 'Four squares in a grid: modules.' }
    if id == 177 { return 'A screen on a stand: desktop display.' }
    if id == 178 { return 'A moon: dark.' }
    if id == 179 { return 'Three dots: more.' }
    if id == 180 { return 'A computer mouse: pointer device.' }
    if id == 181 { return 'Arrows in four directions: move.' }
    if id == 182 { return 'Two beamed notes: music.' }
    if id == 183 { return 'A single eighth note: audio.' }
    if id == 184 { return 'A navigation arrow: current direction.' }
    if id == 185 { return 'Lines with an arrow pointing left: outdent.' }
    if id == 186 { return 'A taped box with an open lid: package.' }
    if id == 187 { return 'A painter’s palette: colors or theme.' }
    if id == 188 { return 'A window with a bottom panel.' }
    if id == 189 { return 'A bottom panel with an arrow up: move to the editor.' }
    if id == 190 { return 'A window with a right panel.' }
    if id == 191 { return 'A right panel with an arrow left: move to the editor.' }
    if id == 192 { return 'A paper clip: attachment.' }
    if id == 193 { return 'Pause.' }
    if id == 194 { return 'A pen nib: the vector pen tool.' }
    if id == 195 { return 'A percent sign.' }
    if id == 196 { return 'A handset: call.' }
    if id == 197 { return 'A pushpin: pin.' }
    if id == 198 { return 'An eyedropper: pick a color.' }
    if id == 199 { return 'Play.' }
    if id == 200 { return 'A play triangle in a rounded square: video.' }
    if id == 201 { return 'A plus sign.' }
    if id == 202 { return 'A plus in a circle: add.' }
    if id == 203 { return 'A power symbol: turn on or off.' }
    if id == 204 { return 'A printer: print.' }
    if id == 205 { return 'A prompt without a box: a shell script.' }
    if id == 206 { return 'Lines beside a bar: a block quote.' }
    if id == 207 { return 'A receipt: a bill or invoice.' }
    if id == 208 { return 'Redo.' }
    if id == 209 { return 'Refresh.' }
    if id == 210 { return 'A dot and an asterisk: a regular expression.' }
    if id == 211 { return 'Two arrows in a loop: repeat.' }
    if id == 212 { return 'An arrow bending down into a text box: replace.' }
    if id == 213 { return 'An arrow bending down into stacked text boxes: replace all.' }
    if id == 214 { return 'A return arrow: enter.' }
    if id == 215 { return 'Two triangles pointing left: rewind.' }
    if id == 216 { return 'A rocket: launch or deploy.' }
    if id == 217 { return 'An arrow turning back to the left: roll back.' }
    if id == 218 { return 'A circular arrow turning counterclockwise: rotate left.' }
    if id == 219 { return 'A dot with two waves: feed.' }
    if id == 220 { return 'A floppy disk: save.' }
    if id == 221 { return 'Scissors: cut.' }
    if id == 222 { return 'A magnifier: search.' }
    if id == 223 { return 'A paper plane: send.' }
    if id == 224 { return 'Two stacked units: server.' }
    if id == 225 { return 'Two sliders with knobs: settings.' }
    if id == 226 { return 'Three connected nodes: share.' }
    if id == 227 { return 'A shield: security.' }
    if id == 228 { return 'A shield with a check mark: protected.' }
    if id == 229 { return 'A shopping bag.' }
    if id == 230 { return 'A shopping cart.' }
    if id == 231 { return 'Arrows from opposite corners: shrink.' }
    if id == 232 { return 'Two crossing arrows: shuffle.' }
    if id == 233 { return 'A window with a left sidebar.' }
    if id == 234 { return 'A window with a collapsed left sidebar.' }
    if id == 235 { return 'A sigma: a math formula.' }
    if id == 236 { return 'A window split into top and bottom.' }
    if id == 237 { return 'A triangle against a bar: previous track.' }
    if id == 238 { return 'A triangle against a bar: next track.' }
    if id == 239 { return 'A phone screen: mobile.' }
    if id == 240 { return 'A smiling face: happy or feedback.' }
    if id == 241 { return 'A snowflake: cold or frozen.' }
    if id == 242 { return 'Up and down arrows: sort.' }
    if id == 243 { return 'Two four-pointed stars: generate.' }
    if id == 244 { return 'A window split into two halves.' }
    if id == 245 { return 'A check mark in a rounded square: a task.' }
    if id == 246 { return 'A star.' }
    if id == 247 { return 'A square: stop.' }
    if id == 248 { return 'A letter S struck through.' }
    if id == 249 { return 'A check mark in a circle: success.' }
    if id == 250 { return 'A sun: light.' }
    if id == 251 { return 'A circle with a dot: variable.' }
    if id == 252 { return 'A short arrow pointing up and right: a symbolic link.' }
    if id == 253 { return 'Two arrows chasing around a circle: sync.' }
    if id == 254 { return 'A box with a header row, two rows and a column: a table or spreadsheet.' }
    if id == 255 { return 'Lines with alternate ones indented: a table of contents.' }
    if id == 256 { return 'A tablet screen: tablet.' }
    if id == 257 { return 'A tag: label.' }
    if id == 258 { return 'A prompt in a box: terminal.' }
    if id == 259 { return 'Three lines, the last short: text.' }
    if id == 260 { return 'A thumb pointing down: dislike or reject.' }
    if id == 261 { return 'A thumb pointing up: like or approve.' }
    if id == 262 { return 'A stopwatch: a timer.' }
    if id == 263 { return 'A trash can: delete.' }
    if id == 264 { return 'A triangle.' }
    if id == 265 { return 'A delivery truck: shipping.' }
    if id == 266 { return 'A letter T: text type.' }
    if id == 267 { return 'An umbrella: rain protection.' }
    if id == 268 { return 'An underlined U: underline.' }
    if id == 269 { return 'Undo.' }
    if id == 270 { return 'A broken chain link: unlink.' }
    if id == 271 { return 'An open lock.' }
    if id == 272 { return 'Upload.' }
    if id == 273 { return 'An arrow rising from a line: upload.' }
    if id == 274 { return 'A USB plug: connector.' }
    if id == 275 { return 'A person: user.' }
    if id == 276 { return 'A person with a check mark: a verified user.' }
    if id == 277 { return 'A person with a minus: remove a user.' }
    if id == 278 { return 'A person with a plus: add a user.' }
    if id == 279 { return 'Two people: a group.' }
    if id == 280 { return 'A video camera: video.' }
    if id == 281 { return 'A speaker with one wave: volume.' }
    if id == 282 { return 'A speaker with two waves: loud volume.' }
    if id == 283 { return 'A speaker with a cross: muted sound.' }
    if id == 284 { return 'A wallet: balance or funds.' }
    if id == 285 { return 'An exclamation mark in a triangle: warning.' }
    if id == 286 { return 'Letters on a bracket: match whole words.' }
    if id == 287 { return 'A dot with three waves: wireless network.' }
    if id == 288 { return 'Struck-through waves: no network.' }
    if id == 289 { return 'A square: maximize the window.' }
    if id == 290 { return 'Two overlapping squares: restore the window.' }
    if id == 291 { return 'Two boxes joined by a bent line: a worktree checked out from the same repository.' }
    if id == 292 { return 'A wrench: tools or maintenance.' }
    if id == 293 { return 'A lightning bolt: power or speed.' }
    if id == 294 { return 'A box with a zipper: a compressed archive.' }
    if id == 295 { return 'A magnifier with a plus: zoom in.' }
    if id == 296 { return 'A magnifier with a minus: zoom out.' }
    return ''
}
pub fn icon_category(int id):int {
    if id == 0 { return 13 }
    if id == 1 { return 2 }
    if id == 2 { return 4 }
    if id == 3 { return 4 }
    if id == 4 { return 4 }
    if id == 5 { return 4 }
    if id == 6 { return 9 }
    if id == 7 { return 1 }
    if id == 8 { return 0 }
    if id == 9 { return 0 }
    if id == 10 { return 0 }
    if id == 11 { return 0 }
    if id == 12 { return 0 }
    if id == 13 { return 0 }
    if id == 14 { return 0 }
    if id == 15 { return 16 }
    if id == 16 { return 16 }
    if id == 17 { return 16 }
    if id == 18 { return 2 }
    if id == 19 { return 8 }
    if id == 20 { return 8 }
    if id == 21 { return 7 }
    if id == 22 { return 7 }
    if id == 23 { return 8 }
    if id == 24 { return 4 }
    if id == 25 { return 1 }
    if id == 26 { return 9 }
    if id == 27 { return 9 }
    if id == 28 { return 15 }
    if id == 29 { return 9 }
    if id == 30 { return 11 }
    if id == 31 { return 13 }
    if id == 32 { return 13 }
    if id == 33 { return 4 }
    if id == 34 { return 6 }
    if id == 35 { return 5 }
    if id == 36 { return 1 }
    if id == 37 { return 0 }
    if id == 38 { return 0 }
    if id == 39 { return 0 }
    if id == 40 { return 0 }
    if id == 41 { return 0 }
    if id == 42 { return 0 }
    if id == 43 { return 0 }
    if id == 44 { return 16 }
    if id == 45 { return 1 }
    if id == 46 { return 1 }
    if id == 47 { return 1 }
    if id == 48 { return 13 }
    if id == 49 { return 1 }
    if id == 50 { return 9 }
    if id == 51 { return 14 }
    if id == 52 { return 9 }
    if id == 53 { return 16 }
    if id == 54 { return 0 }
    if id == 55 { return 0 }
    if id == 56 { return 0 }
    if id == 57 { return 0 }
    if id == 58 { return 0 }
    if id == 59 { return 9 }
    if id == 60 { return 5 }
    if id == 61 { return 11 }
    if id == 62 { return 9 }
    if id == 63 { return 14 }
    if id == 64 { return 1 }
    if id == 65 { return 8 }
    if id == 66 { return 12 }
    if id == 67 { return 15 }
    if id == 68 { return 9 }
    if id == 69 { return 8 }
    if id == 70 { return 4 }
    if id == 71 { return 9 }
    if id == 72 { return 4 }
    if id == 73 { return 12 }
    if id == 74 { return 1 }
    if id == 75 { return 1 }
    if id == 76 { return 14 }
    if id == 77 { return 1 }
    if id == 78 { return 15 }
    if id == 79 { return 2 }
    if id == 80 { return 0 }
    if id == 81 { return 0 }
    if id == 82 { return 1 }
    if id == 83 { return 1 }
    if id == 84 { return 1 }
    if id == 85 { return 6 }
    if id == 86 { return 3 }
    if id == 87 { return 3 }
    if id == 88 { return 3 }
    if id == 89 { return 3 }
    if id == 90 { return 3 }
    if id == 91 { return 3 }
    if id == 92 { return 3 }
    if id == 93 { return 3 }
    if id == 94 { return 3 }
    if id == 95 { return 3 }
    if id == 96 { return 3 }
    if id == 97 { return 3 }
    if id == 98 { return 3 }
    if id == 99 { return 3 }
    if id == 100 { return 3 }
    if id == 101 { return 3 }
    if id == 102 { return 3 }
    if id == 103 { return 3 }
    if id == 104 { return 3 }
    if id == 105 { return 3 }
    if id == 106 { return 3 }
    if id == 107 { return 3 }
    if id == 108 { return 3 }
    if id == 109 { return 3 }
    if id == 110 { return 6 }
    if id == 111 { return 1 }
    if id == 112 { return 11 }
    if id == 113 { return 14 }
    if id == 114 { return 5 }
    if id == 115 { return 3 }
    if id == 116 { return 3 }
    if id == 117 { return 3 }
    if id == 118 { return 3 }
    if id == 119 { return 4 }
    if id == 120 { return 4 }
    if id == 121 { return 1 }
    if id == 122 { return 12 }
    if id == 123 { return 9 }
    if id == 124 { return 11 }
    if id == 125 { return 1 }
    if id == 126 { return 1 }
    if id == 127 { return 8 }
    if id == 128 { return 16 }
    if id == 129 { return 4 }
    if id == 130 { return 4 }
    if id == 131 { return 4 }
    if id == 132 { return 6 }
    if id == 133 { return 16 }
    if id == 134 { return 2 }
    if id == 135 { return 4 }
    if id == 136 { return 13 }
    if id == 137 { return 11 }
    if id == 138 { return 13 }
    if id == 139 { return 3 }
    if id == 140 { return 6 }
    if id == 141 { return 7 }
    if id == 142 { return 4 }
    if id == 143 { return 16 }
    if id == 144 { return 2 }
    if id == 145 { return 2 }
    if id == 146 { return 4 }
    if id == 147 { return 4 }
    if id == 148 { return 10 }
    if id == 149 { return 9 }
    if id == 150 { return 8 }
    if id == 151 { return 8 }
    if id == 152 { return 15 }
    if id == 153 { return 14 }
    if id == 154 { return 16 }
    if id == 155 { return 1 }
    if id == 156 { return 4 }
    if id == 157 { return 4 }
    if id == 158 { return 5 }
    if id == 159 { return 2 }
    if id == 160 { return 1 }
    if id == 161 { return 10 }
    if id == 162 { return 10 }
    if id == 163 { return 1 }
    if id == 164 { return 1 }
    if id == 165 { return 7 }
    if id == 166 { return 11 }
    if id == 167 { return 11 }
    if id == 168 { return 4 }
    if id == 169 { return 5 }
    if id == 170 { return 7 }
    if id == 171 { return 7 }
    if id == 172 { return 6 }
    if id == 173 { return 6 }
    if id == 174 { return 1 }
    if id == 175 { return 1 }
    if id == 176 { return 5 }
    if id == 177 { return 8 }
    if id == 178 { return 14 }
    if id == 179 { return 1 }
    if id == 180 { return 8 }
    if id == 181 { return 0 }
    if id == 182 { return 6 }
    if id == 183 { return 6 }
    if id == 184 { return 11 }
    if id == 185 { return 4 }
    if id == 186 { return 9 }
    if id == 187 { return 15 }
    if id == 188 { return 5 }
    if id == 189 { return 5 }
    if id == 190 { return 5 }
    if id == 191 { return 5 }
    if id == 192 { return 7 }
    if id == 193 { return 6 }
    if id == 194 { return 15 }
    if id == 195 { return 16 }
    if id == 196 { return 7 }
    if id == 197 { return 1 }
    if id == 198 { return 15 }
    if id == 199 { return 6 }
    if id == 200 { return 6 }
    if id == 201 { return 1 }
    if id == 202 { return 1 }
    if id == 203 { return 1 }
    if id == 204 { return 1 }
    if id == 205 { return 9 }
    if id == 206 { return 4 }
    if id == 207 { return 12 }
    if id == 208 { return 0 }
    if id == 209 { return 0 }
    if id == 210 { return 9 }
    if id == 211 { return 0 }
    if id == 212 { return 1 }
    if id == 213 { return 1 }
    if id == 214 { return 0 }
    if id == 215 { return 6 }
    if id == 216 { return 9 }
    if id == 217 { return 0 }
    if id == 218 { return 0 }
    if id == 219 { return 7 }
    if id == 220 { return 1 }
    if id == 221 { return 1 }
    if id == 222 { return 1 }
    if id == 223 { return 1 }
    if id == 224 { return 8 }
    if id == 225 { return 1 }
    if id == 226 { return 1 }
    if id == 227 { return 10 }
    if id == 228 { return 10 }
    if id == 229 { return 12 }
    if id == 230 { return 12 }
    if id == 231 { return 0 }
    if id == 232 { return 0 }
    if id == 233 { return 5 }
    if id == 234 { return 5 }
    if id == 235 { return 4 }
    if id == 236 { return 5 }
    if id == 237 { return 6 }
    if id == 238 { return 6 }
    if id == 239 { return 8 }
    if id == 240 { return 16 }
    if id == 241 { return 14 }
    if id == 242 { return 0 }
    if id == 243 { return 14 }
    if id == 244 { return 5 }
    if id == 245 { return 4 }
    if id == 246 { return 16 }
    if id == 247 { return 6 }
    if id == 248 { return 4 }
    if id == 249 { return 2 }
    if id == 250 { return 14 }
    if id == 251 { return 9 }
    if id == 252 { return 3 }
    if id == 253 { return 0 }
    if id == 254 { return 4 }
    if id == 255 { return 4 }
    if id == 256 { return 8 }
    if id == 257 { return 9 }
    if id == 258 { return 8 }
    if id == 259 { return 4 }
    if id == 260 { return 16 }
    if id == 261 { return 16 }
    if id == 262 { return 13 }
    if id == 263 { return 1 }
    if id == 264 { return 16 }
    if id == 265 { return 12 }
    if id == 266 { return 4 }
    if id == 267 { return 14 }
    if id == 268 { return 4 }
    if id == 269 { return 0 }
    if id == 270 { return 1 }
    if id == 271 { return 10 }
    if id == 272 { return 1 }
    if id == 273 { return 1 }
    if id == 274 { return 8 }
    if id == 275 { return 10 }
    if id == 276 { return 10 }
    if id == 277 { return 10 }
    if id == 278 { return 10 }
    if id == 279 { return 10 }
    if id == 280 { return 6 }
    if id == 281 { return 6 }
    if id == 282 { return 6 }
    if id == 283 { return 6 }
    if id == 284 { return 12 }
    if id == 285 { return 2 }
    if id == 286 { return 4 }
    if id == 287 { return 8 }
    if id == 288 { return 8 }
    if id == 289 { return 5 }
    if id == 290 { return 5 }
    if id == 291 { return 9 }
    if id == 292 { return 9 }
    if id == 293 { return 14 }
    if id == 294 { return 3 }
    if id == 295 { return 1 }
    if id == 296 { return 1 }
    return -1
}
pub fn icon_by_name(string name):int {
    if name == 'AlarmClock' { return 0 }
    if name == 'Alert' { return 1 }
    if name == 'AlignCenter' { return 2 }
    if name == 'AlignJustify' { return 3 }
    if name == 'AlignLeft' { return 4 }
    if name == 'AlignRight' { return 5 }
    if name == 'AngleBrackets' { return 6 }
    if name == 'Archive' { return 7 }
    if name == 'ArrowDown' { return 8 }
    if name == 'ArrowDownLeft' { return 9 }
    if name == 'ArrowLeft' { return 10 }
    if name == 'ArrowLeftRight' { return 11 }
    if name == 'ArrowRight' { return 12 }
    if name == 'ArrowUp' { return 13 }
    if name == 'ArrowUpRight' { return 14 }
    if name == 'Asterisk' { return 15 }
    if name == 'AtSign' { return 16 }
    if name == 'Award' { return 17 }
    if name == 'Ban' { return 18 }
    if name == 'Battery' { return 19 }
    if name == 'BatteryLow' { return 20 }
    if name == 'Bell' { return 21 }
    if name == 'BellOff' { return 22 }
    if name == 'Bluetooth' { return 23 }
    if name == 'Bold' { return 24 }
    if name == 'Bookmark' { return 25 }
    if name == 'Braces' { return 26 }
    if name == 'Brackets' { return 27 }
    if name == 'Brush' { return 28 }
    if name == 'Bug' { return 29 }
    if name == 'Building' { return 30 }
    if name == 'Calendar' { return 31 }
    if name == 'CalendarCheck' { return 32 }
    if name == 'Callout' { return 33 }
    if name == 'Camera' { return 34 }
    if name == 'Card' { return 35 }
    if name == 'Check' { return 36 }
    if name == 'ChevronDown' { return 37 }
    if name == 'ChevronLeft' { return 38 }
    if name == 'ChevronRight' { return 39 }
    if name == 'ChevronUp' { return 40 }
    if name == 'ChevronUpDown' { return 41 }
    if name == 'ChevronsLeft' { return 42 }
    if name == 'ChevronsRight' { return 43 }
    if name == 'Circle' { return 44 }
    if name == 'ClearResults' { return 45 }
    if name == 'Clipboard' { return 46 }
    if name == 'ClipboardCheck' { return 47 }
    if name == 'Clock' { return 48 }
    if name == 'Close' { return 49 }
    if name == 'Cloud' { return 50 }
    if name == 'CloudRain' { return 51 }
    if name == 'Code' { return 52 }
    if name == 'Coffee' { return 53 }
    if name == 'CollapseAll' { return 54 }
    if name == 'CollapseDown' { return 55 }
    if name == 'CollapseLeft' { return 56 }
    if name == 'CollapseRight' { return 57 }
    if name == 'CollapseUp' { return 58 }
    if name == 'Commit' { return 59 }
    if name == 'Compare' { return 60 }
    if name == 'Compass' { return 61 }
    if name == 'Containers' { return 62 }
    if name == 'Contrast' { return 63 }
    if name == 'Copy' { return 64 }
    if name == 'Cpu' { return 65 }
    if name == 'CreditCard' { return 66 }
    if name == 'Crop' { return 67 }
    if name == 'Cube' { return 68 }
    if name == 'Database' { return 69 }
    if name == 'Details' { return 70 }
    if name == 'Diagram' { return 71 }
    if name == 'Divider' { return 72 }
    if name == 'DollarSign' { return 73 }
    if name == 'Download' { return 74 }
    if name == 'DownloadLine' { return 75 }
    if name == 'Droplet' { return 76 }
    if name == 'Edit' { return 77 }
    if name == 'Eraser' { return 78 }
    if name == 'Error' { return 79 }
    if name == 'Expand' { return 80 }
    if name == 'ExpandAll' { return 81 }
    if name == 'ExternalLink' { return 82 }
    if name == 'Eye' { return 83 }
    if name == 'EyeOff' { return 84 }
    if name == 'FastForward' { return 85 }
    if name == 'File' { return 86 }
    if name == 'FileArchive' { return 87 }
    if name == 'FileAudio' { return 88 }
    if name == 'FileBinary' { return 89 }
    if name == 'FileCode' { return 90 }
    if name == 'FileConfig' { return 91 }
    if name == 'FileData' { return 92 }
    if name == 'FileDocker' { return 93 }
    if name == 'FileFont' { return 94 }
    if name == 'FileGit' { return 95 }
    if name == 'FileImage' { return 96 }
    if name == 'FileInfo' { return 97 }
    if name == 'FileJson' { return 98 }
    if name == 'FileKey' { return 99 }
    if name == 'FileLicense' { return 100 }
    if name == 'FileLock' { return 101 }
    if name == 'FileMarkdown' { return 102 }
    if name == 'FileOpen' { return 103 }
    if name == 'FilePackage' { return 104 }
    if name == 'FilePlus' { return 105 }
    if name == 'FileShell' { return 106 }
    if name == 'FileText' { return 107 }
    if name == 'FileVideo' { return 108 }
    if name == 'Files' { return 109 }
    if name == 'Film' { return 110 }
    if name == 'Filter' { return 111 }
    if name == 'Flag' { return 112 }
    if name == 'Flame' { return 113 }
    if name == 'FloatingWindow' { return 114 }
    if name == 'Folder' { return 115 }
    if name == 'FolderOpen' { return 116 }
    if name == 'FolderPlus' { return 117 }
    if name == 'Folders' { return 118 }
    if name == 'Font' { return 119 }
    if name == 'Format' { return 120 }
    if name == 'Gear' { return 121 }
    if name == 'Gift' { return 122 }
    if name == 'GitBranch' { return 123 }
    if name == 'Globe' { return 124 }
    if name == 'GripHorizontal' { return 125 }
    if name == 'GripVertical' { return 126 }
    if name == 'HardDrive' { return 127 }
    if name == 'Hash' { return 128 }
    if name == 'Heading1' { return 129 }
    if name == 'Heading2' { return 130 }
    if name == 'Heading3' { return 131 }
    if name == 'Headphones' { return 132 }
    if name == 'Heart' { return 133 }
    if name == 'Help' { return 134 }
    if name == 'Highlight' { return 135 }
    if name == 'History' { return 136 }
    if name == 'Home' { return 137 }
    if name == 'Hourglass' { return 138 }
    if name == 'IgnoredFiles' { return 139 }
    if name == 'Image' { return 140 }
    if name == 'Inbox' { return 141 }
    if name == 'Indent' { return 142 }
    if name == 'Infinity' { return 143 }
    if name == 'Info' { return 144 }
    if name == 'InfoLetter' { return 145 }
    if name == 'InlineMath' { return 146 }
    if name == 'Italic' { return 147 }
    if name == 'Key' { return 148 }
    if name == 'KeyValue' { return 149 }
    if name == 'Keyboard' { return 150 }
    if name == 'Laptop' { return 151 }
    if name == 'Layers' { return 152 }
    if name == 'Leaf' { return 153 }
    if name == 'Lightbulb' { return 154 }
    if name == 'Link' { return 155 }
    if name == 'List' { return 156 }
    if name == 'ListOrdered' { return 157 }
    if name == 'ListTree' { return 158 }
    if name == 'Loader' { return 159 }
    if name == 'Locate' { return 160 }
    if name == 'Lock' { return 161 }
    if name == 'LockKeyhole' { return 162 }
    if name == 'LogIn' { return 163 }
    if name == 'LogOut' { return 164 }
    if name == 'Mail' { return 165 }
    if name == 'Map' { return 166 }
    if name == 'MapPin' { return 167 }
    if name == 'Markdown' { return 168 }
    if name == 'Menu' { return 169 }
    if name == 'MessageCircle' { return 170 }
    if name == 'MessageSquare' { return 171 }
    if name == 'Mic' { return 172 }
    if name == 'MicOff' { return 173 }
    if name == 'Minus' { return 174 }
    if name == 'MinusCircle' { return 175 }
    if name == 'Modules' { return 176 }
    if name == 'Monitor' { return 177 }
    if name == 'Moon' { return 178 }
    if name == 'More' { return 179 }
    if name == 'Mouse' { return 180 }
    if name == 'Move' { return 181 }
    if name == 'Music' { return 182 }
    if name == 'MusicNote' { return 183 }
    if name == 'Navigation' { return 184 }
    if name == 'Outdent' { return 185 }
    if name == 'Package' { return 186 }
    if name == 'Palette' { return 187 }
    if name == 'PanelBottom' { return 188 }
    if name == 'PanelBottomToEditor' { return 189 }
    if name == 'PanelRight' { return 190 }
    if name == 'PanelRightToEditor' { return 191 }
    if name == 'Paperclip' { return 192 }
    if name == 'Pause' { return 193 }
    if name == 'PenTool' { return 194 }
    if name == 'Percent' { return 195 }
    if name == 'Phone' { return 196 }
    if name == 'Pin' { return 197 }
    if name == 'Pipette' { return 198 }
    if name == 'Play' { return 199 }
    if name == 'PlaySquare' { return 200 }
    if name == 'Plus' { return 201 }
    if name == 'PlusCircle' { return 202 }
    if name == 'Power' { return 203 }
    if name == 'Printer' { return 204 }
    if name == 'Prompt' { return 205 }
    if name == 'Quote' { return 206 }
    if name == 'Receipt' { return 207 }
    if name == 'Redo' { return 208 }
    if name == 'Refresh' { return 209 }
    if name == 'Regex' { return 210 }
    if name == 'Repeat' { return 211 }
    if name == 'Replace' { return 212 }
    if name == 'ReplaceAll' { return 213 }
    if name == 'ReturnKey' { return 214 }
    if name == 'Rewind' { return 215 }
    if name == 'Rocket' { return 216 }
    if name == 'Rollback' { return 217 }
    if name == 'RotateCcw' { return 218 }
    if name == 'Rss' { return 219 }
    if name == 'Save' { return 220 }
    if name == 'Scissors' { return 221 }
    if name == 'Search' { return 222 }
    if name == 'Send' { return 223 }
    if name == 'Server' { return 224 }
    if name == 'Settings' { return 225 }
    if name == 'Share' { return 226 }
    if name == 'Shield' { return 227 }
    if name == 'ShieldCheck' { return 228 }
    if name == 'ShoppingBag' { return 229 }
    if name == 'ShoppingCart' { return 230 }
    if name == 'Shrink' { return 231 }
    if name == 'Shuffle' { return 232 }
    if name == 'Sidebar' { return 233 }
    if name == 'SidebarCollapsed' { return 234 }
    if name == 'Sigma' { return 235 }
    if name == 'SingleColumn' { return 236 }
    if name == 'SkipBack' { return 237 }
    if name == 'SkipForward' { return 238 }
    if name == 'Smartphone' { return 239 }
    if name == 'Smile' { return 240 }
    if name == 'Snowflake' { return 241 }
    if name == 'Sort' { return 242 }
    if name == 'Sparkle' { return 243 }
    if name == 'SplitView' { return 244 }
    if name == 'SquareCheck' { return 245 }
    if name == 'Star' { return 246 }
    if name == 'Stop' { return 247 }
    if name == 'Strikethrough' { return 248 }
    if name == 'Success' { return 249 }
    if name == 'Sun' { return 250 }
    if name == 'SymbolField' { return 251 }
    if name == 'Symlink' { return 252 }
    if name == 'Sync' { return 253 }
    if name == 'Table' { return 254 }
    if name == 'TableOfContents' { return 255 }
    if name == 'Tablet' { return 256 }
    if name == 'Tag' { return 257 }
    if name == 'Terminal' { return 258 }
    if name == 'Text' { return 259 }
    if name == 'ThumbsDown' { return 260 }
    if name == 'ThumbsUp' { return 261 }
    if name == 'Timer' { return 262 }
    if name == 'Trash' { return 263 }
    if name == 'Triangle' { return 264 }
    if name == 'Truck' { return 265 }
    if name == 'Type' { return 266 }
    if name == 'Umbrella' { return 267 }
    if name == 'Underline' { return 268 }
    if name == 'Undo' { return 269 }
    if name == 'Unlink' { return 270 }
    if name == 'Unlock' { return 271 }
    if name == 'Upload' { return 272 }
    if name == 'UploadLine' { return 273 }
    if name == 'Usb' { return 274 }
    if name == 'User' { return 275 }
    if name == 'UserCheck' { return 276 }
    if name == 'UserMinus' { return 277 }
    if name == 'UserPlus' { return 278 }
    if name == 'Users' { return 279 }
    if name == 'Video' { return 280 }
    if name == 'Volume' { return 281 }
    if name == 'VolumeHigh' { return 282 }
    if name == 'VolumeOff' { return 283 }
    if name == 'Wallet' { return 284 }
    if name == 'Warning' { return 285 }
    if name == 'WholeWord' { return 286 }
    if name == 'Wifi' { return 287 }
    if name == 'WifiOff' { return 288 }
    if name == 'WindowMaximize' { return 289 }
    if name == 'WindowRestore' { return 290 }
    if name == 'Worktree' { return 291 }
    if name == 'Wrench' { return 292 }
    if name == 'Zap' { return 293 }
    if name == 'Zipper' { return 294 }
    if name == 'ZoomIn' { return 295 }
    if name == 'ZoomOut' { return 296 }
    return -1
}
pub fn icon_category_size(int cat):int {
    if cat < 0 || cat >= 17 { return 0 }
    var total = 0
    if cat == 0 { total = 33 }
    if cat == 1 { total = 44 }
    if cat == 2 { total = 9 }
    if cat == 3 { total = 31 }
    if cat == 4 { total = 31 }
    if cat == 5 { total = 16 }
    if cat == 6 { total = 20 }
    if cat == 7 { total = 9 }
    if cat == 8 { total = 17 }
    if cat == 9 { total = 20 }
    if cat == 10 { total = 11 }
    if cat == 11 { total = 8 }
    if cat == 12 { total = 8 }
    if cat == 13 { total = 7 }
    if cat == 14 { total = 11 }
    if cat == 15 { total = 7 }
    if cat == 16 { total = 15 }
    return total
}
pub fn icon_of_category(int cat, ptr<vec<int>> out):int {
    var n = 0
    if cat == 13 { out.push(0); n += 1 }
    if cat == 2 { out.push(1); n += 1 }
    if cat == 4 { out.push(2); n += 1 }
    if cat == 4 { out.push(3); n += 1 }
    if cat == 4 { out.push(4); n += 1 }
    if cat == 4 { out.push(5); n += 1 }
    if cat == 9 { out.push(6); n += 1 }
    if cat == 1 { out.push(7); n += 1 }
    if cat == 0 { out.push(8); n += 1 }
    if cat == 0 { out.push(9); n += 1 }
    if cat == 0 { out.push(10); n += 1 }
    if cat == 0 { out.push(11); n += 1 }
    if cat == 0 { out.push(12); n += 1 }
    if cat == 0 { out.push(13); n += 1 }
    if cat == 0 { out.push(14); n += 1 }
    if cat == 16 { out.push(15); n += 1 }
    if cat == 16 { out.push(16); n += 1 }
    if cat == 16 { out.push(17); n += 1 }
    if cat == 2 { out.push(18); n += 1 }
    if cat == 8 { out.push(19); n += 1 }
    if cat == 8 { out.push(20); n += 1 }
    if cat == 7 { out.push(21); n += 1 }
    if cat == 7 { out.push(22); n += 1 }
    if cat == 8 { out.push(23); n += 1 }
    if cat == 4 { out.push(24); n += 1 }
    if cat == 1 { out.push(25); n += 1 }
    if cat == 9 { out.push(26); n += 1 }
    if cat == 9 { out.push(27); n += 1 }
    if cat == 15 { out.push(28); n += 1 }
    if cat == 9 { out.push(29); n += 1 }
    if cat == 11 { out.push(30); n += 1 }
    if cat == 13 { out.push(31); n += 1 }
    if cat == 13 { out.push(32); n += 1 }
    if cat == 4 { out.push(33); n += 1 }
    if cat == 6 { out.push(34); n += 1 }
    if cat == 5 { out.push(35); n += 1 }
    if cat == 1 { out.push(36); n += 1 }
    if cat == 0 { out.push(37); n += 1 }
    if cat == 0 { out.push(38); n += 1 }
    if cat == 0 { out.push(39); n += 1 }
    if cat == 0 { out.push(40); n += 1 }
    if cat == 0 { out.push(41); n += 1 }
    if cat == 0 { out.push(42); n += 1 }
    if cat == 0 { out.push(43); n += 1 }
    if cat == 16 { out.push(44); n += 1 }
    if cat == 1 { out.push(45); n += 1 }
    if cat == 1 { out.push(46); n += 1 }
    if cat == 1 { out.push(47); n += 1 }
    if cat == 13 { out.push(48); n += 1 }
    if cat == 1 { out.push(49); n += 1 }
    if cat == 9 { out.push(50); n += 1 }
    if cat == 14 { out.push(51); n += 1 }
    if cat == 9 { out.push(52); n += 1 }
    if cat == 16 { out.push(53); n += 1 }
    if cat == 0 { out.push(54); n += 1 }
    if cat == 0 { out.push(55); n += 1 }
    if cat == 0 { out.push(56); n += 1 }
    if cat == 0 { out.push(57); n += 1 }
    if cat == 0 { out.push(58); n += 1 }
    if cat == 9 { out.push(59); n += 1 }
    if cat == 5 { out.push(60); n += 1 }
    if cat == 11 { out.push(61); n += 1 }
    if cat == 9 { out.push(62); n += 1 }
    if cat == 14 { out.push(63); n += 1 }
    if cat == 1 { out.push(64); n += 1 }
    if cat == 8 { out.push(65); n += 1 }
    if cat == 12 { out.push(66); n += 1 }
    if cat == 15 { out.push(67); n += 1 }
    if cat == 9 { out.push(68); n += 1 }
    if cat == 8 { out.push(69); n += 1 }
    if cat == 4 { out.push(70); n += 1 }
    if cat == 9 { out.push(71); n += 1 }
    if cat == 4 { out.push(72); n += 1 }
    if cat == 12 { out.push(73); n += 1 }
    if cat == 1 { out.push(74); n += 1 }
    if cat == 1 { out.push(75); n += 1 }
    if cat == 14 { out.push(76); n += 1 }
    if cat == 1 { out.push(77); n += 1 }
    if cat == 15 { out.push(78); n += 1 }
    if cat == 2 { out.push(79); n += 1 }
    if cat == 0 { out.push(80); n += 1 }
    if cat == 0 { out.push(81); n += 1 }
    if cat == 1 { out.push(82); n += 1 }
    if cat == 1 { out.push(83); n += 1 }
    if cat == 1 { out.push(84); n += 1 }
    if cat == 6 { out.push(85); n += 1 }
    if cat == 3 { out.push(86); n += 1 }
    if cat == 3 { out.push(87); n += 1 }
    if cat == 3 { out.push(88); n += 1 }
    if cat == 3 { out.push(89); n += 1 }
    if cat == 3 { out.push(90); n += 1 }
    if cat == 3 { out.push(91); n += 1 }
    if cat == 3 { out.push(92); n += 1 }
    if cat == 3 { out.push(93); n += 1 }
    if cat == 3 { out.push(94); n += 1 }
    if cat == 3 { out.push(95); n += 1 }
    if cat == 3 { out.push(96); n += 1 }
    if cat == 3 { out.push(97); n += 1 }
    if cat == 3 { out.push(98); n += 1 }
    if cat == 3 { out.push(99); n += 1 }
    if cat == 3 { out.push(100); n += 1 }
    if cat == 3 { out.push(101); n += 1 }
    if cat == 3 { out.push(102); n += 1 }
    if cat == 3 { out.push(103); n += 1 }
    if cat == 3 { out.push(104); n += 1 }
    if cat == 3 { out.push(105); n += 1 }
    if cat == 3 { out.push(106); n += 1 }
    if cat == 3 { out.push(107); n += 1 }
    if cat == 3 { out.push(108); n += 1 }
    if cat == 3 { out.push(109); n += 1 }
    if cat == 6 { out.push(110); n += 1 }
    if cat == 1 { out.push(111); n += 1 }
    if cat == 11 { out.push(112); n += 1 }
    if cat == 14 { out.push(113); n += 1 }
    if cat == 5 { out.push(114); n += 1 }
    if cat == 3 { out.push(115); n += 1 }
    if cat == 3 { out.push(116); n += 1 }
    if cat == 3 { out.push(117); n += 1 }
    if cat == 3 { out.push(118); n += 1 }
    if cat == 4 { out.push(119); n += 1 }
    if cat == 4 { out.push(120); n += 1 }
    if cat == 1 { out.push(121); n += 1 }
    if cat == 12 { out.push(122); n += 1 }
    if cat == 9 { out.push(123); n += 1 }
    if cat == 11 { out.push(124); n += 1 }
    if cat == 1 { out.push(125); n += 1 }
    if cat == 1 { out.push(126); n += 1 }
    if cat == 8 { out.push(127); n += 1 }
    if cat == 16 { out.push(128); n += 1 }
    if cat == 4 { out.push(129); n += 1 }
    if cat == 4 { out.push(130); n += 1 }
    if cat == 4 { out.push(131); n += 1 }
    if cat == 6 { out.push(132); n += 1 }
    if cat == 16 { out.push(133); n += 1 }
    if cat == 2 { out.push(134); n += 1 }
    if cat == 4 { out.push(135); n += 1 }
    if cat == 13 { out.push(136); n += 1 }
    if cat == 11 { out.push(137); n += 1 }
    if cat == 13 { out.push(138); n += 1 }
    if cat == 3 { out.push(139); n += 1 }
    if cat == 6 { out.push(140); n += 1 }
    if cat == 7 { out.push(141); n += 1 }
    if cat == 4 { out.push(142); n += 1 }
    if cat == 16 { out.push(143); n += 1 }
    if cat == 2 { out.push(144); n += 1 }
    if cat == 2 { out.push(145); n += 1 }
    if cat == 4 { out.push(146); n += 1 }
    if cat == 4 { out.push(147); n += 1 }
    if cat == 10 { out.push(148); n += 1 }
    if cat == 9 { out.push(149); n += 1 }
    if cat == 8 { out.push(150); n += 1 }
    if cat == 8 { out.push(151); n += 1 }
    if cat == 15 { out.push(152); n += 1 }
    if cat == 14 { out.push(153); n += 1 }
    if cat == 16 { out.push(154); n += 1 }
    if cat == 1 { out.push(155); n += 1 }
    if cat == 4 { out.push(156); n += 1 }
    if cat == 4 { out.push(157); n += 1 }
    if cat == 5 { out.push(158); n += 1 }
    if cat == 2 { out.push(159); n += 1 }
    if cat == 1 { out.push(160); n += 1 }
    if cat == 10 { out.push(161); n += 1 }
    if cat == 10 { out.push(162); n += 1 }
    if cat == 1 { out.push(163); n += 1 }
    if cat == 1 { out.push(164); n += 1 }
    if cat == 7 { out.push(165); n += 1 }
    if cat == 11 { out.push(166); n += 1 }
    if cat == 11 { out.push(167); n += 1 }
    if cat == 4 { out.push(168); n += 1 }
    if cat == 5 { out.push(169); n += 1 }
    if cat == 7 { out.push(170); n += 1 }
    if cat == 7 { out.push(171); n += 1 }
    if cat == 6 { out.push(172); n += 1 }
    if cat == 6 { out.push(173); n += 1 }
    if cat == 1 { out.push(174); n += 1 }
    if cat == 1 { out.push(175); n += 1 }
    if cat == 5 { out.push(176); n += 1 }
    if cat == 8 { out.push(177); n += 1 }
    if cat == 14 { out.push(178); n += 1 }
    if cat == 1 { out.push(179); n += 1 }
    if cat == 8 { out.push(180); n += 1 }
    if cat == 0 { out.push(181); n += 1 }
    if cat == 6 { out.push(182); n += 1 }
    if cat == 6 { out.push(183); n += 1 }
    if cat == 11 { out.push(184); n += 1 }
    if cat == 4 { out.push(185); n += 1 }
    if cat == 9 { out.push(186); n += 1 }
    if cat == 15 { out.push(187); n += 1 }
    if cat == 5 { out.push(188); n += 1 }
    if cat == 5 { out.push(189); n += 1 }
    if cat == 5 { out.push(190); n += 1 }
    if cat == 5 { out.push(191); n += 1 }
    if cat == 7 { out.push(192); n += 1 }
    if cat == 6 { out.push(193); n += 1 }
    if cat == 15 { out.push(194); n += 1 }
    if cat == 16 { out.push(195); n += 1 }
    if cat == 7 { out.push(196); n += 1 }
    if cat == 1 { out.push(197); n += 1 }
    if cat == 15 { out.push(198); n += 1 }
    if cat == 6 { out.push(199); n += 1 }
    if cat == 6 { out.push(200); n += 1 }
    if cat == 1 { out.push(201); n += 1 }
    if cat == 1 { out.push(202); n += 1 }
    if cat == 1 { out.push(203); n += 1 }
    if cat == 1 { out.push(204); n += 1 }
    if cat == 9 { out.push(205); n += 1 }
    if cat == 4 { out.push(206); n += 1 }
    if cat == 12 { out.push(207); n += 1 }
    if cat == 0 { out.push(208); n += 1 }
    if cat == 0 { out.push(209); n += 1 }
    if cat == 9 { out.push(210); n += 1 }
    if cat == 0 { out.push(211); n += 1 }
    if cat == 1 { out.push(212); n += 1 }
    if cat == 1 { out.push(213); n += 1 }
    if cat == 0 { out.push(214); n += 1 }
    if cat == 6 { out.push(215); n += 1 }
    if cat == 9 { out.push(216); n += 1 }
    if cat == 0 { out.push(217); n += 1 }
    if cat == 0 { out.push(218); n += 1 }
    if cat == 7 { out.push(219); n += 1 }
    if cat == 1 { out.push(220); n += 1 }
    if cat == 1 { out.push(221); n += 1 }
    if cat == 1 { out.push(222); n += 1 }
    if cat == 1 { out.push(223); n += 1 }
    if cat == 8 { out.push(224); n += 1 }
    if cat == 1 { out.push(225); n += 1 }
    if cat == 1 { out.push(226); n += 1 }
    if cat == 10 { out.push(227); n += 1 }
    if cat == 10 { out.push(228); n += 1 }
    if cat == 12 { out.push(229); n += 1 }
    if cat == 12 { out.push(230); n += 1 }
    if cat == 0 { out.push(231); n += 1 }
    if cat == 0 { out.push(232); n += 1 }
    if cat == 5 { out.push(233); n += 1 }
    if cat == 5 { out.push(234); n += 1 }
    if cat == 4 { out.push(235); n += 1 }
    if cat == 5 { out.push(236); n += 1 }
    if cat == 6 { out.push(237); n += 1 }
    if cat == 6 { out.push(238); n += 1 }
    if cat == 8 { out.push(239); n += 1 }
    if cat == 16 { out.push(240); n += 1 }
    if cat == 14 { out.push(241); n += 1 }
    if cat == 0 { out.push(242); n += 1 }
    if cat == 14 { out.push(243); n += 1 }
    if cat == 5 { out.push(244); n += 1 }
    if cat == 4 { out.push(245); n += 1 }
    if cat == 16 { out.push(246); n += 1 }
    if cat == 6 { out.push(247); n += 1 }
    if cat == 4 { out.push(248); n += 1 }
    if cat == 2 { out.push(249); n += 1 }
    if cat == 14 { out.push(250); n += 1 }
    if cat == 9 { out.push(251); n += 1 }
    if cat == 3 { out.push(252); n += 1 }
    if cat == 0 { out.push(253); n += 1 }
    if cat == 4 { out.push(254); n += 1 }
    if cat == 4 { out.push(255); n += 1 }
    if cat == 8 { out.push(256); n += 1 }
    if cat == 9 { out.push(257); n += 1 }
    if cat == 8 { out.push(258); n += 1 }
    if cat == 4 { out.push(259); n += 1 }
    if cat == 16 { out.push(260); n += 1 }
    if cat == 16 { out.push(261); n += 1 }
    if cat == 13 { out.push(262); n += 1 }
    if cat == 1 { out.push(263); n += 1 }
    if cat == 16 { out.push(264); n += 1 }
    if cat == 12 { out.push(265); n += 1 }
    if cat == 4 { out.push(266); n += 1 }
    if cat == 14 { out.push(267); n += 1 }
    if cat == 4 { out.push(268); n += 1 }
    if cat == 0 { out.push(269); n += 1 }
    if cat == 1 { out.push(270); n += 1 }
    if cat == 10 { out.push(271); n += 1 }
    if cat == 1 { out.push(272); n += 1 }
    if cat == 1 { out.push(273); n += 1 }
    if cat == 8 { out.push(274); n += 1 }
    if cat == 10 { out.push(275); n += 1 }
    if cat == 10 { out.push(276); n += 1 }
    if cat == 10 { out.push(277); n += 1 }
    if cat == 10 { out.push(278); n += 1 }
    if cat == 10 { out.push(279); n += 1 }
    if cat == 6 { out.push(280); n += 1 }
    if cat == 6 { out.push(281); n += 1 }
    if cat == 6 { out.push(282); n += 1 }
    if cat == 6 { out.push(283); n += 1 }
    if cat == 12 { out.push(284); n += 1 }
    if cat == 2 { out.push(285); n += 1 }
    if cat == 4 { out.push(286); n += 1 }
    if cat == 8 { out.push(287); n += 1 }
    if cat == 8 { out.push(288); n += 1 }
    if cat == 5 { out.push(289); n += 1 }
    if cat == 5 { out.push(290); n += 1 }
    if cat == 9 { out.push(291); n += 1 }
    if cat == 9 { out.push(292); n += 1 }
    if cat == 14 { out.push(293); n += 1 }
    if cat == 3 { out.push(294); n += 1 }
    if cat == 1 { out.push(295); n += 1 }
    if cat == 1 { out.push(296); n += 1 }
    return n
}
pub fn icon_keywords_into(int id, ptr<vec<string>> out):int {
    if id == 0 { out.push('alarm'); out.push('clock'); out.push('reminder'); out.push('wake'); return 4 }
    if id == 1 { out.push('exclamation'); out.push('circle'); out.push('error'); out.push('attention'); return 4 }
    if id == 2 { out.push('align'); out.push('center'); out.push('text'); out.push('paragraph'); return 4 }
    if id == 3 { out.push('align'); out.push('justify'); out.push('text'); out.push('paragraph'); return 4 }
    if id == 4 { out.push('align'); out.push('left'); out.push('text'); out.push('paragraph'); return 4 }
    if id == 5 { out.push('align'); out.push('right'); out.push('text'); out.push('paragraph'); return 4 }
    if id == 6 { out.push('angle'); out.push('brackets'); out.push('code'); out.push('markup'); return 4 }
    if id == 7 { out.push('archive'); out.push('box'); out.push('store'); out.push('storage'); return 4 }
    if id == 8 { out.push('arrow'); out.push('down'); return 2 }
    if id == 9 { out.push('arrow'); out.push('pull'); out.push('incoming'); out.push('diagonal'); return 4 }
    if id == 10 { out.push('arrow'); out.push('left'); out.push('back'); return 3 }
    if id == 11 { out.push('swap'); out.push('exchange'); out.push('horizontal'); out.push('transfer'); return 4 }
    if id == 12 { out.push('arrow'); out.push('right'); out.push('forward'); return 3 }
    if id == 13 { out.push('arrow'); out.push('up'); return 2 }
    if id == 14 { out.push('arrow'); out.push('diagonal'); out.push('external'); out.push('open'); out.push('push'); return 5 }
    if id == 15 { out.push('asterisk'); out.push('star'); out.push('required'); out.push('wildcard'); return 4 }
    if id == 16 { out.push('at'); out.push('mention'); out.push('email'); return 3 }
    if id == 17 { out.push('award'); out.push('medal'); out.push('license'); out.push('certificate'); out.push('badge'); return 5 }
    if id == 18 { out.push('ban'); out.push('block'); out.push('forbidden'); out.push('disabled'); return 4 }
    if id == 19 { out.push('battery'); out.push('power'); out.push('charge'); out.push('energy'); return 4 }
    if id == 20 { out.push('battery'); out.push('low'); out.push('power'); out.push('charge'); return 4 }
    if id == 21 { out.push('notification'); out.push('alert'); return 2 }
    if id == 22 { out.push('notification'); out.push('mute'); out.push('silent'); out.push('off'); return 4 }
    if id == 23 { out.push('bluetooth'); out.push('wireless'); out.push('pairing'); return 3 }
    if id == 24 { out.push('bold'); out.push('strong'); out.push('text'); out.push('format'); return 4 }
    if id == 25 { out.push('bookmark'); out.push('mark'); out.push('save'); return 3 }
    if id == 26 { out.push('braces'); out.push('module'); out.push('namespace'); out.push('object'); return 4 }
    if id == 27 { out.push('brackets'); out.push('section'); out.push('array'); out.push('config'); return 4 }
    if id == 28 { out.push('brush'); out.push('paint'); out.push('art'); out.push('style'); return 4 }
    if id == 29 { out.push('bug'); out.push('debug'); out.push('defect'); out.push('issue'); return 4 }
    if id == 30 { out.push('building'); out.push('office'); out.push('company'); out.push('organization'); return 4 }
    if id == 31 { out.push('date'); return 1 }
    if id == 32 { out.push('calendar'); out.push('scheduled'); out.push('done'); out.push('event'); return 4 }
    if id == 33 { out.push('callout'); out.push('note'); out.push('info'); out.push('admonition'); return 4 }
    if id == 34 { out.push('camera'); out.push('photo'); out.push('picture'); out.push('capture'); return 4 }
    if id == 35 { out.push('card'); out.push('type'); out.push('class'); out.push('struct'); return 4 }
    if id == 36 { out.push('tick'); out.push('done'); return 2 }
    if id == 37 { out.push('chevron'); out.push('down'); out.push('expand'); return 3 }
    if id == 38 { out.push('chevron'); out.push('left'); out.push('previous'); return 3 }
    if id == 39 { out.push('chevron'); out.push('right'); out.push('next'); return 3 }
    if id == 40 { out.push('chevron'); out.push('up'); out.push('collapse'); return 3 }
    if id == 41 { out.push('chevron'); out.push('select'); out.push('dropdown'); out.push('popup'); return 4 }
    if id == 42 { out.push('chevrons'); out.push('left'); out.push('apply'); out.push('back'); return 4 }
    if id == 43 { out.push('chevrons'); out.push('right'); out.push('apply'); out.push('forward'); return 4 }
    if id == 44 { out.push('circle'); out.push('shape'); out.push('round'); return 3 }
    if id == 45 { out.push('clear'); out.push('results'); out.push('search'); out.push('dismiss'); return 4 }
    if id == 46 { out.push('clipboard'); out.push('paste'); out.push('board'); return 3 }
    if id == 47 { out.push('clipboard'); out.push('copied'); out.push('done'); out.push('task'); return 4 }
    if id == 48 { out.push('time'); return 1 }
    if id == 49 { out.push('cross'); out.push('x'); out.push('dismiss'); return 3 }
    if id == 50 { out.push('cloud'); out.push('remote'); out.push('online'); return 3 }
    if id == 51 { out.push('rain'); out.push('weather'); out.push('cloud'); out.push('storm'); return 4 }
    if id == 52 { out.push('code'); out.push('source'); out.push('brackets'); out.push('editor'); return 4 }
    if id == 53 { out.push('coffee'); out.push('cup'); out.push('tea'); out.push('steam'); out.push('break'); return 5 }
    if id == 54 { out.push('collapse'); out.push('fold'); out.push('stack'); out.push('cards'); return 4 }
    if id == 55 { out.push('collapse'); out.push('panel'); out.push('down'); return 3 }
    if id == 56 { out.push('collapse'); out.push('panel'); out.push('left'); out.push('sidebar'); return 4 }
    if id == 57 { out.push('collapse'); out.push('panel'); out.push('right'); out.push('sidebar'); return 4 }
    if id == 58 { out.push('collapse'); out.push('panel'); out.push('up'); return 3 }
    if id == 59 { out.push('commit'); out.push('node'); out.push('git'); out.push('revision'); return 4 }
    if id == 60 { out.push('compare'); out.push('diff'); out.push('side'); out.push('columns'); return 4 }
    if id == 61 { out.push('explore'); out.push('direction'); out.push('navigation'); out.push('north'); return 4 }
    if id == 62 { out.push('containers'); out.push('stack'); out.push('shipping'); out.push('deploy'); return 4 }
    if id == 63 { out.push('appearance'); out.push('theme'); out.push('contrast'); out.push('dark'); out.push('light'); return 5 }
    if id == 64 { out.push('duplicate'); out.push('clipboard'); return 2 }
    if id == 65 { out.push('cpu'); out.push('processor'); out.push('chip'); out.push('hardware'); return 4 }
    if id == 66 { out.push('card'); out.push('payment'); out.push('pay'); out.push('bank'); return 4 }
    if id == 67 { out.push('crop'); out.push('trim'); out.push('cut'); out.push('image'); return 4 }
    if id == 68 { out.push('cube'); out.push('function'); out.push('method'); out.push('box'); return 4 }
    if id == 69 { out.push('database'); out.push('cylinder'); out.push('storage'); out.push('data'); out.push('sql'); return 5 }
    if id == 70 { out.push('details'); out.push('collapse'); out.push('disclosure'); out.push('toggle'); return 4 }
    if id == 71 { out.push('diagram'); out.push('flowchart'); out.push('chart'); out.push('graph'); return 4 }
    if id == 72 { out.push('divider'); out.push('separator'); out.push('rule'); out.push('horizontal'); return 4 }
    if id == 73 { out.push('dollar'); out.push('money'); out.push('price'); out.push('currency'); return 4 }
    if id == 74 { out.push('save'); return 1 }
    if id == 75 { out.push('download'); out.push('save'); out.push('fetch'); out.push('pull'); return 4 }
    if id == 76 { out.push('water'); out.push('drop'); out.push('liquid'); out.push('humidity'); return 4 }
    if id == 77 { out.push('pencil'); out.push('write'); return 2 }
    if id == 78 { out.push('eraser'); out.push('erase'); out.push('clear'); out.push('remove'); return 4 }
    if id == 79 { out.push('cross'); out.push('circle'); out.push('failure'); return 3 }
    if id == 80 { out.push('fullscreen'); out.push('maximize'); out.push('enlarge'); return 3 }
    if id == 81 { out.push('expand'); out.push('all'); out.push('unfold'); out.push('open'); return 4 }
    if id == 82 { out.push('open'); out.push('link'); return 2 }
    if id == 83 { out.push('show'); out.push('visible'); out.push('view'); return 3 }
    if id == 84 { out.push('hide'); out.push('hidden'); return 2 }
    if id == 85 { out.push('forward'); out.push('fast'); out.push('seek'); return 3 }
    if id == 86 { out.push('document'); return 1 }
    if id == 87 { out.push('file'); out.push('archive'); out.push('zip'); out.push('compressed'); return 4 }
    if id == 88 { out.push('file'); out.push('audio'); out.push('music'); out.push('sound'); return 4 }
    if id == 89 { out.push('file'); out.push('binary'); out.push('executable'); out.push('library'); return 4 }
    if id == 90 { out.push('file'); out.push('code'); out.push('source'); out.push('program'); return 4 }
    if id == 91 { out.push('file'); out.push('config'); out.push('settings'); out.push('gear'); return 4 }
    if id == 92 { out.push('file'); out.push('data'); out.push('keys'); out.push('values'); return 4 }
    if id == 93 { out.push('file'); out.push('docker'); out.push('container'); out.push('compose'); return 4 }
    if id == 94 { out.push('file'); out.push('font'); out.push('typeface'); out.push('type'); return 4 }
    if id == 95 { out.push('file'); out.push('git'); out.push('branch'); out.push('ignore'); return 4 }
    if id == 96 { out.push('file'); out.push('image'); out.push('picture'); out.push('photo'); return 4 }
    if id == 97 { out.push('file'); out.push('readme'); out.push('info'); out.push('about'); return 4 }
    if id == 98 { out.push('file'); out.push('json'); out.push('braces'); out.push('data'); return 4 }
    if id == 99 { out.push('file'); out.push('key'); out.push('env'); out.push('secret'); return 4 }
    if id == 100 { out.push('file'); out.push('license'); out.push('badge'); out.push('legal'); return 4 }
    if id == 101 { out.push('file'); out.push('lock'); out.push('certificate'); out.push('secure'); return 4 }
    if id == 102 { out.push('file'); out.push('markdown'); out.push('hash'); out.push('heading'); return 4 }
    if id == 103 { out.push('file'); out.push('open'); out.push('external'); return 3 }
    if id == 104 { out.push('file'); out.push('package'); out.push('manifest'); out.push('dependencies'); return 4 }
    if id == 105 { out.push('file'); out.push('new'); out.push('add'); out.push('create'); return 4 }
    if id == 106 { out.push('file'); out.push('shell'); out.push('script'); out.push('terminal'); return 4 }
    if id == 107 { out.push('file'); out.push('text'); out.push('document'); out.push('log'); return 4 }
    if id == 108 { out.push('file'); out.push('video'); out.push('movie'); out.push('media'); return 4 }
    if id == 109 { out.push('documents'); out.push('pages'); out.push('explorer'); return 3 }
    if id == 110 { out.push('film'); out.push('movie'); out.push('cinema'); out.push('reel'); return 4 }
    if id == 111 { out.push('funnel'); return 1 }
    if id == 112 { out.push('flag'); out.push('report'); out.push('mark'); out.push('milestone'); return 4 }
    if id == 113 { out.push('fire'); out.push('hot'); out.push('trending'); out.push('burn'); return 4 }
    if id == 114 { out.push('dialog'); out.push('modal'); out.push('popup'); out.push('window'); return 4 }
    if id == 115 { out.push('directory'); return 1 }
    if id == 116 { out.push('folder'); out.push('open'); out.push('directory'); out.push('expanded'); return 4 }
    if id == 117 { out.push('folder'); out.push('new'); out.push('add'); out.push('directory'); return 4 }
    if id == 118 { out.push('folders'); out.push('stack'); out.push('project'); out.push('workspace'); return 4 }
    if id == 119 { out.push('font'); out.push('typeface'); out.push('letter'); out.push('type'); return 4 }
    if id == 120 { out.push('format'); out.push('indent'); out.push('lines'); out.push('prettify'); return 4 }
    if id == 121 { out.push('settings'); out.push('cog'); out.push('preferences'); out.push('gear'); return 4 }
    if id == 122 { out.push('gift'); out.push('present'); out.push('reward'); out.push('bonus'); return 4 }
    if id == 123 { out.push('git'); out.push('branch'); out.push('merge'); out.push('version'); return 4 }
    if id == 124 { out.push('web'); out.push('internet'); out.push('browser'); out.push('world'); return 4 }
    if id == 125 { out.push('grip'); out.push('drag'); out.push('handle'); out.push('reorder'); return 4 }
    if id == 126 { out.push('grip'); out.push('drag'); out.push('handle'); out.push('reorder'); return 4 }
    if id == 127 { out.push('drive'); out.push('disk'); out.push('storage'); out.push('hardware'); return 4 }
    if id == 128 { out.push('hash'); out.push('number'); out.push('pound'); out.push('channel'); return 4 }
    if id == 129 { out.push('heading'); out.push('title'); out.push('h1'); return 3 }
    if id == 130 { out.push('heading'); out.push('subtitle'); out.push('h2'); return 3 }
    if id == 131 { out.push('heading'); out.push('section'); out.push('h3'); return 3 }
    if id == 132 { out.push('headphones'); out.push('audio'); out.push('listen'); out.push('headset'); return 4 }
    if id == 133 { out.push('favorite'); out.push('like'); return 2 }
    if id == 134 { out.push('question'); return 1 }
    if id == 135 { out.push('highlight'); out.push('mark'); out.push('text'); out.push('color'); return 4 }
    if id == 136 { out.push('history'); out.push('log'); out.push('recent'); out.push('time'); return 4 }
    if id == 137 { out.push('house'); return 1 }
    if id == 138 { out.push('hourglass'); out.push('wait'); out.push('loading'); out.push('time'); return 4 }
    if id == 139 { out.push('ignored'); out.push('file'); out.push('hidden'); out.push('exclude'); return 4 }
    if id == 140 { out.push('image'); out.push('picture'); out.push('photo'); out.push('landscape'); return 4 }
    if id == 141 { out.push('inbox'); out.push('tray'); out.push('messages'); out.push('received'); return 4 }
    if id == 142 { out.push('indent'); out.push('increase'); out.push('text'); out.push('tab'); return 4 }
    if id == 143 { out.push('infinity'); out.push('infinite'); out.push('loop'); out.push('unlimited'); return 4 }
    if id == 144 { out.push('information'); out.push('about'); return 2 }
    if id == 145 { out.push('information'); out.push('readme'); out.push('letter'); return 3 }
    if id == 146 { out.push('math'); out.push('inline'); out.push('formula'); out.push('variable'); return 4 }
    if id == 147 { out.push('italic'); out.push('emphasis'); out.push('text'); out.push('format'); return 4 }
    if id == 148 { out.push('key'); out.push('password'); out.push('access'); out.push('secret'); out.push('env'); return 5 }
    if id == 149 { out.push('keys'); out.push('values'); out.push('data'); out.push('properties'); return 4 }
    if id == 150 { out.push('keyboard'); out.push('shortcuts'); out.push('keys'); out.push('keybindings'); return 4 }
    if id == 151 { out.push('laptop'); out.push('computer'); out.push('notebook'); out.push('device'); return 4 }
    if id == 152 { out.push('layers'); out.push('stack'); out.push('levels'); out.push('arrange'); return 4 }
    if id == 153 { out.push('leaf'); out.push('nature'); out.push('eco'); out.push('plant'); return 4 }
    if id == 154 { out.push('idea'); out.push('tip'); out.push('hint'); out.push('light'); return 4 }
    if id == 155 { out.push('link'); out.push('url'); out.push('chain'); out.push('hyperlink'); return 4 }
    if id == 156 { out.push('items'); return 1 }
    if id == 157 { out.push('list'); out.push('ordered'); out.push('numbered'); return 3 }
    if id == 158 { out.push('tree'); out.push('hierarchy'); out.push('outline'); out.push('indent'); return 4 }
    if id == 159 { out.push('loading'); out.push('spinner'); out.push('progress'); out.push('busy'); return 4 }
    if id == 160 { out.push('target'); out.push('crosshair'); out.push('focus'); out.push('find'); return 4 }
    if id == 161 { out.push('locked'); out.push('secure'); return 2 }
    if id == 162 { out.push('locked'); out.push('secure'); out.push('keyhole'); out.push('private'); return 4 }
    if id == 163 { out.push('login'); out.push('signin'); out.push('enter'); return 3 }
    if id == 164 { out.push('logout'); out.push('signout'); out.push('exit'); out.push('leave'); return 4 }
    if id == 165 { out.push('envelope'); out.push('email'); return 2 }
    if id == 166 { out.push('map'); out.push('route'); out.push('directions'); out.push('atlas'); return 4 }
    if id == 167 { out.push('location'); out.push('place'); out.push('marker'); out.push('address'); return 4 }
    if id == 168 { out.push('markdown'); out.push('document'); out.push('text'); return 3 }
    if id == 169 { out.push('hamburger'); out.push('lines'); return 2 }
    if id == 170 { out.push('message'); out.push('chat'); out.push('comment'); out.push('bubble'); return 4 }
    if id == 171 { out.push('message'); out.push('chat'); out.push('comment'); out.push('feedback'); return 4 }
    if id == 172 { out.push('microphone'); out.push('voice'); out.push('record'); out.push('audio'); return 4 }
    if id == 173 { out.push('microphone'); out.push('mute'); out.push('voice'); out.push('off'); return 4 }
    if id == 174 { out.push('subtract'); out.push('remove'); return 2 }
    if id == 175 { out.push('remove'); out.push('subtract'); out.push('delete'); out.push('minus'); return 4 }
    if id == 176 { out.push('modules'); out.push('grid'); out.push('blocks'); out.push('extensions'); return 4 }
    if id == 177 { out.push('monitor'); out.push('display'); out.push('screen'); out.push('desktop'); return 4 }
    if id == 178 { out.push('dark'); out.push('night'); return 2 }
    if id == 179 { out.push('dots'); out.push('ellipsis'); return 2 }
    if id == 180 { out.push('mouse'); out.push('pointer'); out.push('click'); out.push('device'); return 4 }
    if id == 181 { out.push('move'); out.push('drag'); out.push('pan'); out.push('position'); return 4 }
    if id == 182 { out.push('music'); out.push('note'); out.push('song'); out.push('audio'); return 4 }
    if id == 183 { out.push('music'); out.push('note'); out.push('audio'); out.push('sound'); return 4 }
    if id == 184 { out.push('navigation'); out.push('direction'); out.push('gps'); out.push('cursor'); return 4 }
    if id == 185 { out.push('outdent'); out.push('decrease'); out.push('text'); out.push('dedent'); return 4 }
    if id == 186 { out.push('package'); out.push('box'); out.push('dependency'); out.push('shipping'); return 4 }
    if id == 187 { out.push('colors'); out.push('theme'); out.push('paint'); out.push('art'); return 4 }
    if id == 188 { out.push('panel'); out.push('bottom'); out.push('layout'); out.push('dock'); return 4 }
    if id == 189 { out.push('panel'); out.push('move'); out.push('editor'); out.push('up'); return 4 }
    if id == 190 { out.push('panel'); out.push('right'); out.push('layout'); out.push('dock'); return 4 }
    if id == 191 { out.push('panel'); out.push('move'); out.push('editor'); out.push('left'); return 4 }
    if id == 192 { out.push('attachment'); out.push('attach'); out.push('clip'); out.push('file'); return 4 }
    if id == 193 { out.push('media'); return 1 }
    if id == 194 { out.push('pen'); out.push('vector'); out.push('draw'); out.push('bezier'); return 4 }
    if id == 195 { out.push('percent'); out.push('percentage'); out.push('ratio'); out.push('discount'); return 4 }
    if id == 196 { out.push('phone'); out.push('call'); out.push('telephone'); out.push('contact'); return 4 }
    if id == 197 { out.push('pin'); out.push('attach'); out.push('keep'); return 3 }
    if id == 198 { out.push('eyedropper'); out.push('color'); out.push('picker'); out.push('sample'); return 4 }
    if id == 199 { out.push('media'); out.push('start'); return 2 }
    if id == 200 { out.push('play'); out.push('video'); out.push('movie'); out.push('media'); return 4 }
    if id == 201 { out.push('add'); out.push('new'); return 2 }
    if id == 202 { out.push('add'); out.push('new'); out.push('create'); out.push('plus'); return 4 }
    if id == 203 { out.push('power'); out.push('shutdown'); out.push('on'); out.push('off'); return 4 }
    if id == 204 { out.push('print'); out.push('printer'); out.push('paper'); return 3 }
    if id == 205 { out.push('prompt'); out.push('shell'); out.push('script'); out.push('command'); return 4 }
    if id == 206 { out.push('quote'); out.push('blockquote'); out.push('citation'); return 3 }
    if id == 207 { out.push('receipt'); out.push('bill'); out.push('invoice'); out.push('order'); return 4 }
    if id == 208 { out.push('repeat'); return 1 }
    if id == 209 { out.push('reload'); out.push('sync'); return 2 }
    if id == 210 { out.push('regex'); out.push('regular'); out.push('expression'); out.push('pattern'); return 4 }
    if id == 211 { out.push('repeat'); out.push('loop'); out.push('cycle'); out.push('again'); return 4 }
    if id == 212 { out.push('replace'); out.push('substitute'); out.push('swap'); out.push('text'); return 4 }
    if id == 213 { out.push('replace'); out.push('all'); out.push('substitute'); out.push('bulk'); return 4 }
    if id == 214 { out.push('enter'); out.push('return'); out.push('key'); out.push('newline'); return 4 }
    if id == 215 { out.push('rewind'); out.push('back'); out.push('seek'); return 3 }
    if id == 216 { out.push('rocket'); out.push('launch'); out.push('deploy'); out.push('release'); return 4 }
    if id == 217 { out.push('rollback'); out.push('revert'); out.push('reset'); out.push('back'); return 4 }
    if id == 218 { out.push('rotate'); out.push('counterclockwise'); out.push('turn'); out.push('reset'); return 4 }
    if id == 219 { out.push('rss'); out.push('feed'); out.push('subscribe'); out.push('news'); return 4 }
    if id == 220 { out.push('save'); out.push('disk'); out.push('store'); out.push('floppy'); return 4 }
    if id == 221 { out.push('cut'); out.push('scissors'); out.push('trim'); return 3 }
    if id == 222 { out.push('magnifier'); out.push('find'); return 2 }
    if id == 223 { out.push('send'); out.push('submit'); out.push('message'); out.push('plane'); return 4 }
    if id == 224 { out.push('server'); out.push('host'); out.push('remote'); out.push('machine'); return 4 }
    if id == 225 { out.push('sliders'); out.push('preferences'); out.push('options'); out.push('adjust'); return 4 }
    if id == 226 { out.push('share'); out.push('network'); out.push('connect'); out.push('send'); return 4 }
    if id == 227 { out.push('security'); out.push('protection'); out.push('safe'); out.push('guard'); return 4 }
    if id == 228 { out.push('security'); out.push('verified'); out.push('protected'); out.push('safe'); return 4 }
    if id == 229 { out.push('bag'); out.push('shop'); out.push('buy'); out.push('store'); return 4 }
    if id == 230 { out.push('cart'); out.push('shop'); out.push('buy'); out.push('checkout'); return 4 }
    if id == 231 { out.push('fullscreen'); out.push('exit'); out.push('minimize'); out.push('reduce'); return 4 }
    if id == 232 { out.push('shuffle'); out.push('random'); out.push('mix'); return 3 }
    if id == 233 { out.push('sidebar'); out.push('panel'); out.push('layout'); out.push('left'); return 4 }
    if id == 234 { out.push('sidebar'); out.push('collapsed'); out.push('hidden'); out.push('layout'); return 4 }
    if id == 235 { out.push('math'); out.push('formula'); out.push('sum'); out.push('equation'); return 4 }
    if id == 236 { out.push('rows'); out.push('unified'); out.push('diff'); out.push('layout'); return 4 }
    if id == 237 { out.push('previous'); out.push('skip'); out.push('back'); out.push('track'); return 4 }
    if id == 238 { out.push('next'); out.push('skip'); out.push('forward'); out.push('track'); return 4 }
    if id == 239 { out.push('smartphone'); out.push('mobile'); out.push('phone'); out.push('device'); return 4 }
    if id == 240 { out.push('smile'); out.push('happy'); out.push('emoji'); out.push('feedback'); return 4 }
    if id == 241 { out.push('snow'); out.push('cold'); out.push('winter'); out.push('freeze'); return 4 }
    if id == 242 { out.push('order'); return 1 }
    if id == 243 { out.push('sparkle'); out.push('magic'); out.push('ai'); out.push('generate'); return 4 }
    if id == 244 { out.push('split'); out.push('columns'); out.push('preview'); out.push('layout'); return 4 }
    if id == 245 { out.push('task'); out.push('todo'); out.push('checkbox'); out.push('done'); return 4 }
    if id == 246 { out.push('favorite'); out.push('rating'); return 2 }
    if id == 247 { out.push('stop'); out.push('media'); out.push('halt'); out.push('square'); return 4 }
    if id == 248 { out.push('strikethrough'); out.push('strike'); out.push('delete'); out.push('text'); return 4 }
    if id == 249 { out.push('check'); out.push('circle'); out.push('done'); return 3 }
    if id == 250 { out.push('light'); out.push('day'); return 2 }
    if id == 251 { out.push('field'); out.push('variable'); out.push('constant'); out.push('property'); return 4 }
    if id == 252 { out.push('symlink'); out.push('link'); out.push('shortcut'); out.push('alias'); return 4 }
    if id == 253 { out.push('sync'); out.push('exchange'); out.push('remote'); return 3 }
    if id == 254 { out.push('table'); out.push('grid'); out.push('cells'); out.push('spreadsheet'); out.push('csv'); return 5 }
    if id == 255 { out.push('contents'); out.push('toc'); out.push('outline'); out.push('index'); return 4 }
    if id == 256 { out.push('tablet'); out.push('ipad'); out.push('device'); out.push('screen'); return 4 }
    if id == 257 { out.push('tag'); out.push('label'); out.push('release'); return 3 }
    if id == 258 { out.push('terminal'); out.push('console'); out.push('shell'); out.push('prompt'); return 4 }
    if id == 259 { out.push('text'); out.push('paragraph'); out.push('heading'); out.push('lines'); return 4 }
    if id == 260 { out.push('dislike'); out.push('reject'); out.push('bad'); out.push('no'); return 4 }
    if id == 261 { out.push('like'); out.push('approve'); out.push('good'); out.push('yes'); return 4 }
    if id == 262 { out.push('timer'); out.push('stopwatch'); out.push('countdown'); out.push('duration'); return 4 }
    if id == 263 { out.push('delete'); out.push('remove'); out.push('bin'); return 3 }
    if id == 264 { out.push('triangle'); out.push('shape'); return 2 }
    if id == 265 { out.push('truck'); out.push('delivery'); out.push('shipping'); out.push('transport'); return 4 }
    if id == 266 { out.push('type'); out.push('font'); out.push('text'); out.push('typography'); return 4 }
    if id == 267 { out.push('umbrella'); out.push('rain'); out.push('protection'); out.push('insurance'); return 4 }
    if id == 268 { out.push('underline'); out.push('text'); out.push('format'); return 3 }
    if id == 269 { out.push('revert'); return 1 }
    if id == 270 { out.push('unlink'); out.push('broken'); out.push('disconnect'); out.push('detach'); return 4 }
    if id == 271 { out.push('unlocked'); out.push('open'); return 2 }
    if id == 272 { out.push('send'); return 1 }
    if id == 273 { out.push('upload'); out.push('send'); out.push('publish'); out.push('push'); return 4 }
    if id == 274 { out.push('usb'); out.push('plug'); out.push('connector'); out.push('port'); return 4 }
    if id == 275 { out.push('person'); out.push('account'); out.push('profile'); return 3 }
    if id == 276 { out.push('user'); out.push('verified'); out.push('approved'); out.push('friend'); return 4 }
    if id == 277 { out.push('user'); out.push('remove'); out.push('delete'); return 3 }
    if id == 278 { out.push('user'); out.push('add'); out.push('invite'); out.push('new'); return 4 }
    if id == 279 { out.push('people'); out.push('group'); out.push('team'); out.push('members'); return 4 }
    if id == 280 { out.push('video'); out.push('camera'); out.push('record'); out.push('movie'); return 4 }
    if id == 281 { out.push('volume'); out.push('speaker'); out.push('sound'); out.push('audio'); return 4 }
    if id == 282 { out.push('volume'); out.push('speaker'); out.push('loud'); out.push('sound'); return 4 }
    if id == 283 { out.push('volume'); out.push('mute'); out.push('speaker'); out.push('silent'); return 4 }
    if id == 284 { out.push('wallet'); out.push('money'); out.push('balance'); out.push('funds'); return 4 }
    if id == 285 { out.push('caution'); out.push('exclamation'); return 2 }
    if id == 286 { out.push('word'); out.push('whole'); out.push('match'); out.push('search'); return 4 }
    if id == 287 { out.push('wifi'); out.push('wireless'); out.push('network'); out.push('signal'); return 4 }
    if id == 288 { out.push('wifi'); out.push('offline'); out.push('disconnected'); out.push('network'); return 4 }
    if id == 289 { out.push('window'); out.push('maximize'); out.push('square'); out.push('fullscreen'); return 4 }
    if id == 290 { out.push('window'); out.push('restore'); out.push('unmaximize'); return 3 }
    if id == 291 { out.push('worktree'); out.push('git'); out.push('checkout'); out.push('branch'); return 4 }
    if id == 292 { out.push('wrench'); out.push('tool'); out.push('fix'); out.push('maintenance'); return 4 }
    if id == 293 { out.push('lightning'); out.push('power'); out.push('fast'); out.push('energy'); return 4 }
    if id == 294 { out.push('zipper'); out.push('archive'); out.push('zip'); out.push('compressed'); return 4 }
    if id == 295 { out.push('zoom'); out.push('magnify'); out.push('enlarge'); out.push('bigger'); return 4 }
    if id == 296 { out.push('zoom'); out.push('magnify'); out.push('reduce'); out.push('smaller'); return 4 }
    return -1
}
pub fn icon_keyword_count(int id):int {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var n = icon_keywords_into(id, &out)
    out.deinit()
    return n
}
fn icon_lower(ptr<vec<u8>> out, string s):void {
    var i = 0
    for i < s.len() {
        var c = s[i]
        if c >= 65 && c <= 90 { c = c + 32 }
        out.push(c)
        i += 1
    }
}

// Case-insensitive substring match against the icon name and keywords.
pub fn icon_matches(int id, string query):bool {
    if !icon_valid(id) { return false }
    var q = vec<u8>.alloc(&ac.heap, 0, 0)
    icon_lower(&q, query)
    if q.len() == 0 { q.deinit(); return true }
    var name = vec<u8>.alloc(&ac.heap, 0, 0)
    icon_lower(&name, icon_name(id))
    var hit = icon_contains(name, q)
    var kws = vec<string>.alloc(&ac.heap, '', 0)
    icon_keywords_into(id, &kws)
    var i = 0
    for i < kws.len() {
        if !hit {
            var kw = vec<u8>.alloc(&ac.heap, 0, 0)
            icon_lower(&kw, kws[i])
            hit = icon_contains(kw, q)
            kw.deinit()
        }
        i += 1
    }
    kws.deinit()
    name.deinit()
    q.deinit()
    return hit
}

fn icon_contains(vec<u8> hay, vec<u8> needle):bool {
    if needle.len() == 0 { return true }
    if needle.len() > hay.len() { return false }
    var i = 0
    for i + needle.len() <= hay.len() {
        var j = 0
        var same = true
        for j < needle.len() {
            if hay[i + j] != needle[j] { same = false; break }
            j += 1
        }
        if same { return true }
        i += 1
    }
    return false
}
