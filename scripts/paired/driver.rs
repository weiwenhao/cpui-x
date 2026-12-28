use std::hash::Hasher;
use std::hint::black_box;
use std::time::Instant;

include!("reference.rs");

const COUNT: usize = 1048576;

fn main() {
    let mut words = vec![0u64; COUNT];
    let mut rects = vec![Rect::default(); COUNT];
    let mut targets = vec![0f32; COUNT];
    for index in 0..COUNT {
        words[index] = index as u64 * 2654435761;
        rects[index] = Rect::new(((index * 37) % 997) as f32, ((index * 13) % 701) as f32, 84.0, 46.0);
        targets[index] = ((index / 13) % 2) as f32;
    }
    let clip = Rect::new(40.0, 20.0, 780.0, 560.0);
    for _ in 0..2 {
        let words = black_box(&words);
        let rects = black_box(&rects);
        let targets = black_box(&targets);
        let mut hasher = FxHasher::default();
        let start = Instant::now();
        for index in 0..COUNT {
            hasher.write_u64(words[index]);
        }
        let digest = black_box(hasher.finish());
        println!("hash {} {}", start.elapsed().as_nanos(), digest);

        let mut sum = 0.0f64;
        let start = Instant::now();
        for index in 0..COUNT {
            let cut = rects[index].intersect(clip);
            sum += (cut.x + cut.y + cut.w * cut.h) as f64;
        }
        let sum = black_box(sum);
        println!("rect {} {}", start.elapsed().as_nanos(), sum as u64);

        let mut transition = Transition::at(0.0);
        let mut sum = 0.0f64;
        let start = Instant::now();
        for index in 0..COUNT {
            sum += transition.step(targets[index], 0.015625, 0.125) as f64;
        }
        let sum = black_box(sum);
        println!("transition {} {}", start.elapsed().as_nanos(), (sum * 64.0) as u64);
    }
}
