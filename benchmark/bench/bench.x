mod bench

// Nax x-mode port of CPUI's tools/cpui-bench (reference: cpui 0.3.0).
//
// Pure benchmark logic lives here and can be built/tested without a UI:
//   text.x      byte-buffer / number formatting and parsing helpers (x mode has no fmt)
//   stats.x     frame-time statistics (min/mean/median/p50/p95/p99)
//   scenarios.x scenario table, budgets, refresh/frame counts and input schedules
//   data.x      deterministic scene labels/data generators
//   args.x      cpui-bench command line parsing (--window/--at/--size/--skip-window)
//   trace.x     CPUI_TRACE log parsing, window stats budgets, footprint/ps parsers
//   report.x    reference-compatible frame/window/binary report formatting
//   compare.x   same-scenario CPUI vs CPUI-X comparison model and report
//   timer.x     timespec_get-based nanosecond clock for real offscreen runs
//   font_file.x CJK system-font file loader for the single-face Hello scene
//   hello_scene.x  Hello app (state + app_runner Ui callback)
//   list_scene.x   100,000-row ui.list + ui_core scroll container scene
//   notes_scene.x  10,000-line textarea Notes scene
//   arabic_scene.x / tree_scene.x / select_scene.x / cards_scene.x
//               remaining scene apps (FontSystem Arabic, Files tree,
//               Ui::select 1000, 200-card Ui containers)
//   runner.x    real offscreen timing loop for all 14/14 scenes
//   backend.x   backend-dependent hook boundary (scene 0 delegated to runner.x)
//
// Measured numbers only come from runner.x's real app_runner + software
// renderer + sfnt loop; unsupported scenes and window/binary measurements stay
// explicitly unmeasured with their exact blockers.
