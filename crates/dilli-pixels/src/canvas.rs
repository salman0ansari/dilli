use crate::palette::Color::{self, Clear};

type Point = (i32, i32);

/// Coordinates name actual pixels; both ends of a line or box are included.
pub(crate) struct Canvas {
    w: i32,
    h: i32,
    pixels: Vec<Color>,
}

impl Canvas {
    pub(crate) fn new(width: u16, height: u16) -> Self {
        Self {
            w: width.into(),
            h: height.into(),
            pixels: vec![Clear; usize::from(width) * usize::from(height)],
        }
    }

    pub(crate) fn rgba(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(self.pixels.len() * 4);
        for pixel in &self.pixels {
            out.extend_from_slice(&pixel.rgba());
        }
        out
    }

    pub(crate) fn put(&mut self, x: i32, y: i32, c: Color) {
        debug_assert!(
            (0..self.w).contains(&x) && (0..self.h).contains(&y),
            "pixel ({x},{y}) is outside {}×{} canvas",
            self.w,
            self.h
        );
        self.pixels[(y * self.w + x) as usize] = c;
    }

    pub(crate) fn rect(&mut self, x0: i32, y0: i32, x1: i32, y1: i32, c: Color) {
        debug_assert!(
            x0 <= x1 && y0 <= y1,
            "empty rectangle ({x0},{y0}) to ({x1},{y1})"
        );
        debug_assert!(
            x0 >= 0 && y0 >= 0 && x1 < self.w && y1 < self.h,
            "rectangle ({x0},{y0}) to ({x1},{y1}) is outside {}×{} canvas",
            self.w,
            self.h
        );
        for y in y0..=y1 {
            self.pixels[(y * self.w + x0) as usize..=(y * self.w + x1) as usize].fill(c);
        }
    }

    pub(crate) fn line(&mut self, (mut x, mut y): Point, (x1, y1): Point, c: Color) {
        let dx = (x1 - x).abs();
        let dy = -(y1 - y).abs();
        let sx = (x1 - x).signum();
        let sy = (y1 - y).signum();
        let mut error = dx + dy;
        loop {
            self.put(x, y, c);
            if (x, y) == (x1, y1) {
                break;
            }
            let twice = error * 2;
            if twice >= dy {
                error += dy;
                x += sx;
            }
            if twice <= dx {
                error += dx;
                y += sy;
            }
        }
    }

    pub(crate) fn trace(&mut self, points: &[Point], c: Color) {
        for pair in points.windows(2) {
            self.line(pair[0], pair[1], c);
        }
    }

    pub(crate) fn oval(&mut self, x0: i32, y0: i32, x1: i32, y1: i32, c: Color) {
        // Doubled offsets keep even and odd diameters symmetric without floats.
        let w = (x1 - x0 + 1).pow(2);
        let h = (y1 - y0 + 1).pow(2);
        for y in y0..=y1 {
            let dy = (2 * y - y0 - y1).pow(2);
            for x in x0..=x1 {
                let dx = (2 * x - x0 - x1).pow(2);
                if dx * h + dy * w <= w * h {
                    self.put(x, y, c);
                }
            }
        }
    }

    /// Integer scan conversion. Count each shared vertex only once, by
    /// testing the upper endpoint inclusively and the lower one exclusively.
    pub(crate) fn poly<const N: usize>(&mut self, points: &[Point; N], c: Color) {
        let mut hits = [0; N];
        let y0 = points.iter().map(|p| p.1).min().unwrap();
        let y1 = points.iter().map(|p| p.1).max().unwrap();
        for y in y0..y1 {
            let mut count = 0;
            let mut prev = points[N - 1];
            for &next in points {
                let (a, b) = if prev.1 < next.1 {
                    (prev, next)
                } else {
                    (next, prev)
                };
                if a.1 <= y && y < b.1 {
                    hits[count] = a.0 + ((y - a.1) * (b.0 - a.0)).div_euclid(b.1 - a.1);
                    count += 1;
                }
                prev = next;
            }
            hits[..count].sort_unstable();
            for pair in hits[..count].as_chunks::<2>().0 {
                self.rect(pair[0], y, pair[1], y, c);
            }
        }
        self.line(points[N - 1], points[0], c);
        self.trace(points, c);
    }

    /// Project the local elevation of a building onto one of the two 2:1 faces.
    pub(crate) fn wall(&mut self, src: &Self, x: i32, y: i32, right: bool) {
        for v in 0..src.h {
            for u in 0..src.w {
                let color = src.pixels[(v * src.w + u) as usize];
                if color != Clear {
                    let rise = if right { -(u / 2) } else { u / 2 };
                    self.put(x + u, y + v + rise, color);
                }
            }
        }
    }

    pub(crate) fn flip(&mut self) {
        for row in self.pixels.chunks_exact_mut(self.w as usize) {
            row.reverse();
        }
    }
}
