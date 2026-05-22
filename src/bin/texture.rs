use image::ImageReader;
use std::collections::HashMap;
use std::{env, fs};

const ALPHABET: [u8; 8] = [b'#', b'%', b'&', b'*', b'@', b'$', b'0', b'='];

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() != 3 {
        panic!("Usage: {} <input> <output>", args[0]);
    }

    let image = ImageReader::open(&args[1])
        .expect("Error opening input file")
        .decode()
        .expect("Error decoding image from input file")
        .into_rgb8();
    let (width, height) = image.dimensions();
    if (width, height) != (16, 16) {
        panic!("The image size must be exactly 16x16");
    }

    let mut colors = HashMap::new();
    let mut buf = Vec::new();
    for y in 0..height {
        for x in 0..width {
            let color = image.get_pixel(x, y).0;
            let alphabet = ALPHABET[colors.len() % ALPHABET.len()];
            let glyph = colors.entry(color).or_insert(alphabet);

            let [r, g, b] = color;
            buf.push(*glyph);
            buf.push(r);
            buf.push(g);
            buf.push(b);
        }
    }

    fs::write(&args[2], &buf).expect("Error writing to output file");
}
