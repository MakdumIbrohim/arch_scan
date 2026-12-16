use arch_scan_core::enhancement::{apply_filter, FilterType};
use arch_scan_core::perspective::{warp_perspective, Point};
use image::{DynamicImage, RgbImage};
use std::fs;
use std::hint::black_box;
use std::time::Instant;

const W: usize = 899;
const H: usize = 1600;

fn rust_grayscale_bw(rgb: &[u8]) -> Vec<u8> {
    let mut out = vec![0u8; rgb.len()];
    let mut hist = [0u32; 256];
    let total = (W * H) as f64;
    for i in (0..rgb.len()).step_by(3) {
        let g = ((77u32 * rgb[i] as u32 + 150u32 * rgb[i + 1] as u32 + 29u32 * rgb[i + 2] as u32) >> 8) as u8;
        hist[g as usize] += 1;
        out[i] = g;
    }
    let mut sum = 0.0f64;
    for t in 0..256 {
        sum += (t as f64) * (hist[t] as f64);
    }
    let mut sum_b = 0.0f64;
    let mut w_b = 0.0f64;
    let mut max_var = 0.0f64;
    let mut threshold = 128u8;
    for t in 0..256 {
        w_b += hist[t] as f64;
        if w_b == 0.0 {
            continue;
        }
        let w_f = total - w_b;
        if w_f == 0.0 {
            break;
        }
        sum_b += (t as f64) * (hist[t] as f64);
        let m_b = sum_b / w_b;
        let m_f = (sum - sum_b) / w_f;
        let diff = m_b - m_f;
        let between = w_b * w_f * diff * diff;
        if between > max_var {
            max_var = between;
            threshold = t as u8;
        }
    }
    for i in (0..rgb.len()).step_by(3) {
        let v = if out[i] >= threshold { 255 } else { 0 };
        out[i] = v;
        out[i + 1] = v;
        out[i + 2] = v;
    }
    out
}

fn rust_magic_color(rgb: &[u8]) -> Vec<u8> {
    let mut out = vec![0u8; rgb.len()];
    let contrast = 1.35f64;
    let brightness = 18.0f64;
    for i in (0..rgb.len()).step_by(3) {
        let r = ((rgb[i] as f64 - 128.0) * contrast + 128.0 + brightness).clamp(0.0, 255.0) as u8;
        let g = ((rgb[i + 1] as f64 - 128.0) * contrast + 128.0 + brightness).clamp(0.0, 255.0) as u8;
        let b = ((rgb[i + 2] as f64 - 128.0) * contrast + 128.0 + brightness).clamp(0.0, 255.0) as u8;
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
    }
    out
}

fn rust_perspective_warp(rgb: &[u8]) -> Vec<u8> {
    let mut out = vec![0u8; rgb.len()];
    let (h00, h01, h02) = (0.892f64, -0.011f64, 140.0f64);
    let (h10, h11, h12) = (-0.014f64, 0.908f64, 180.0f64);
    let (h20, h21, h22) = (-0.000004f64, -0.000003f64, 1.0f64);

    for y in 0..H {
        let row_offset = y * W * 3;
        let yf = y as f64;
        for x in 0..W {
            let xf = x as f64;
            let denom = h20 * xf + h21 * yf + h22;
            let sx = (h00 * xf + h01 * yf + h02) / denom;
            let sy = (h10 * xf + h11 * yf + h12) / denom;
            let x0 = sx.floor() as isize;
            let y0 = sy.floor() as isize;
            if x0 >= 0 && x0 < (W as isize - 1) && y0 >= 0 && y0 < (H as isize - 1) {
                let dx = sx - x0 as f64;
                let dy = sy - y0 as f64;
                let w00 = (1.0 - dx) * (1.0 - dy);
                let w10 = dx * (1.0 - dy);
                let w01 = (1.0 - dx) * dy;
                let w11 = dx * dy;
                let i00 = ((y0 as usize) * W + (x0 as usize)) * 3;
                let i10 = i00 + 3;
                let i01 = i00 + W * 3;
                let i11 = i01 + 3;
                let dst = row_offset + x * 3;
                out[dst] = (rgb[i00] as f64 * w00 + rgb[i10] as f64 * w10 + rgb[i01] as f64 * w01 + rgb[i11] as f64 * w11) as u8;
                out[dst + 1] = (rgb[i00 + 1] as f64 * w00 + rgb[i10 + 1] as f64 * w10 + rgb[i01 + 1] as f64 * w01 + rgb[i11 + 1] as f64 * w11) as u8;
                out[dst + 2] = (rgb[i00 + 2] as f64 * w00 + rgb[i10 + 2] as f64 * w10 + rgb[i01 + 2] as f64 * w01 + rgb[i11 + 2] as f64 * w11) as u8;
            }
        }
    }
    out
}

fn bench_ms<F: FnMut()>(mut f: F, warmup: usize, runs: usize) -> f64 {
    for _ in 0..warmup {
        f();
    }
    let mut sum = 0.0;
    for _ in 0..runs {
        let t0 = Instant::now();
        f();
        sum += t0.elapsed().as_secs_f64() * 1000.0;
    }
    sum / runs as f64
}

fn main() {
    let rgb_path = "../../artikel_penelitian/eksperimen/output/real_doc.rgb";
    let bytes = fs::read(rgb_path).expect("failed to read real_doc.rgb");

    println!("=== APPLES-TO-APPLES RUST (--release, 10 runs, 899x1600 Real Photo RGB) ===");
    let r_bw = bench_ms(|| { black_box(rust_grayscale_bw(&bytes)); }, 1, 10);
    let r_magic = bench_ms(|| { black_box(rust_magic_color(&bytes)); }, 1, 10);
    let r_warp = bench_ms(|| { black_box(rust_perspective_warp(&bytes)); }, 1, 10);
    println!("Rust Grayscale/B&W (Otsu)  : {:.2} ms", r_bw);
    println!("Rust Magic Color           : {:.2} ms", r_magic);
    println!("Rust Perspective Warp      : {:.2} ms", r_warp);

    let rgb = RgbImage::from_raw(W as u32, H as u32, bytes).expect("invalid rgb dimensions");
    let dyn_img = DynamicImage::ImageRgb8(rgb);
    let corners: [Point; 4] = [
        Point::new(0.0, 0.085 * H as f32),
        Point::new(W as f32, 0.145 * H as f32),
        Point::new(W as f32, 0.525 * H as f32),
        Point::new(0.0, 0.515 * H as f32),
    ];
    let prod_bw = bench_ms(|| { black_box(apply_filter(&dyn_img, FilterType::BlackAndWhite)); }, 1, 5);
    let prod_magic = bench_ms(|| { black_box(apply_filter(&dyn_img, FilterType::MagicColor)); }, 1, 5);
    let prod_warp = bench_ms(|| { black_box(warp_perspective(&dyn_img, &corners, W as u32, H as u32)); }, 1, 5);
    println!("\n=== ARCH_SCAN_CORE PRODUCTION FUNCTIONS (5 runs, 2480x3508) ===");
    println!("arch_scan_core Adaptive B&W: {:.2} ms", prod_bw);
    println!("arch_scan_core Magic Color : {:.2} ms", prod_magic);
    println!("arch_scan_core Warp        : {:.2} ms", prod_warp);
}
