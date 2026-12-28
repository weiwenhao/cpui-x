use harfrust::{Buffer, Direction, Feature, Script, ShapeOptions, ShapePlan, ShaperFont, Tag};
use skrifa::Font;

fn main() {
    if let Some(path) = std::env::args().nth(1) {
        let font = Font::new(std::fs::read(path).unwrap(), 0).unwrap();
        let cases = std::fs::read_to_string("scripts/paired/harfrust/compare.x").unwrap();
        for line in cases.lines().filter(|line| line.trim().starts_with("sample(system, '")) {
            let mut fields = line.split('\'');
            let text = fields.nth(1).unwrap();
            let (script, direction) = match fields.nth(1).unwrap() {
                "arab" => (Script::ARABIC, Direction::RightToLeft),
                "latn" => (Script::LATIN, Direction::LeftToRight),
                tag => panic!("unknown script {tag}"),
            };
            shape(&font, script, direction, &[text]);
        }
        return;
    }
    let source = std::fs::read_to_string("tests/text_shaping_test.x").unwrap();
    for (name, script, direction, texts) in [
        ("arabic", Script::ARABIC, Direction::RightToLeft, &["سلام", "لام", "مسلم"][..]),
        ("markfont", Script::LATIN, Direction::LeftToRight, &["e\u{301}", "e\u{301}\u{301}", "ee\u{301}", "e?\u{301}"][..]),
        ("markfont", Script::ARABIC, Direction::RightToLeft, &["e\u{301}", "e\u{301}\u{301}"][..]),
    ] {
        let marker = format!("] {name} = [");
        let array = source.split_once(&marker).unwrap().1.split_once(']').unwrap().0;
        let bytes: Vec<u8> = array.split_terminator(',').map(|byte| byte.trim().parse().unwrap()).collect();
        let font = Font::new(bytes, 0).unwrap();
        shape(&font, script, direction, texts);
    }
}

fn shape(font: &Font, script: Script, direction: Direction, texts: &[&str]) {
    let shaper = ShaperFont::new(font).with_scale(i32::from(font.units_per_em()) * 64);
    let features = [b"liga", b"calt", b"kern"].map(|tag| Feature::new(Tag::new(tag), 1, ..));
    let plan = ShapePlan::new(font, direction, Some(script), None, &features);
    let mut buffer = Buffer::default();
    for text in texts {
        buffer.clear();
        buffer.push_str(text);
        buffer.set_direction(direction);
        buffer.set_script(Some(script));
        let options = ShapeOptions::new().plan(Some(&plan)).features(&features);
        harfrust::shape(&shaper, &mut buffer, options).unwrap();
        println!("{direction:?} {text}");
        for (info, pos) in buffer.glyph_infos().iter().zip(buffer.glyph_positions()) {
            println!("{} {} {} {} {}", info.glyph_id, info.cluster, pos.x_advance, pos.x_offset, pos.y_offset);
        }
    }
}
