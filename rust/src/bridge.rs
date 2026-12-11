use crate::detection::{detect_corners_from_luma_bytes, detect_document_corners};
use crate::enhancement::{apply_filter, apply_rotation, FilterType};
use crate::pdf::{
    create_pdf_from_images, create_searchable_pdf, create_searchable_pdf_with_config, PageSpec,
    PdfConfig,
};
use crate::perspective::{warp_perspective, Point};
use image::GenericImageView;
use std::ffi::CStr;
use std::os::raw::c_char;

#[no_mangle]
pub extern "C" fn arch_scan_version() -> i32 {
    100
}

/// Detect 4 document corners in an image.
/// `out_points` must point to an array of 8 floats (4 * (x, y)).
/// Returns 0 on success, -1 on invalid path, -2 on load error.
#[no_mangle]
pub extern "C" fn arch_scan_detect_corners(
    image_path: *const c_char,
    out_points: *mut f32,
) -> i32 {
    if image_path.is_null() || out_points.is_null() {
        return -1;
    }

    let c_str = unsafe { CStr::from_ptr(image_path) };
    let path_str = match c_str.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let img = match image::open(path_str) {
        Ok(i) => i,
        Err(_) => return -2,
    };

    let corners = detect_document_corners(&img);
    unsafe {
        *out_points.add(0) = corners[0].x;
        *out_points.add(1) = corners[0].y;
        *out_points.add(2) = corners[1].x;
        *out_points.add(3) = corners[1].y;
        *out_points.add(4) = corners[2].x;
        *out_points.add(5) = corners[2].y;
        *out_points.add(6) = corners[3].x;
        *out_points.add(7) = corners[3].y;
    }

    0
}

/// Fast live corner detection directly from an 8-bit grayscale luma buffer.
/// `out_points` must point to an array of 8 floats (4 * (x, y)).
/// Returns 0 on success, -1 on invalid arguments.
#[no_mangle]
pub extern "C" fn arch_scan_detect_corners_luma(
    luma_ptr: *const u8,
    width: i32,
    height: i32,
    out_points: *mut f32,
) -> i32 {
    if luma_ptr.is_null() || out_points.is_null() || width <= 0 || height <= 0 {
        return -1;
    }

    let len = (width as usize).saturating_mul(height as usize);
    let result = std::panic::catch_unwind(|| {
        let slice = unsafe { std::slice::from_raw_parts(luma_ptr, len) };
        detect_corners_from_luma_bytes(slice, width as u32, height as u32)
    });

    match result {
        Ok(corners) => {
            unsafe {
                *out_points.add(0) = corners[0].x;
                *out_points.add(1) = corners[0].y;
                *out_points.add(2) = corners[1].x;
                *out_points.add(3) = corners[1].y;
                *out_points.add(4) = corners[2].x;
                *out_points.add(5) = corners[2].y;
                *out_points.add(6) = corners[3].x;
                *out_points.add(7) = corners[3].y;
            }
            0
        }
        Err(_) => -2,
    }
}

/// Process a single scanned page: perspective crop + rotation + enhancement filter.
/// `points` points to 8 normalized floats [0.0..1.0]: [tl_x, tl_y, tr_x, tr_y, br_x, br_y, bl_x, bl_y].
/// Returns 0 on success, negative error code otherwise.
#[no_mangle]
pub extern "C" fn arch_scan_process_page(
    input_path: *const c_char,
    output_path: *const c_char,
    points: *const f32,
    filter_id: i32,
    rotation_deg: i32,
) -> i32 {
    if input_path.is_null() || output_path.is_null() || points.is_null() {
        return -1;
    }

    let in_str = match unsafe { CStr::from_ptr(input_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let out_str = match unsafe { CStr::from_ptr(output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let img = match image::open(in_str) {
        Ok(i) => i,
        Err(_) => return -2,
    };

    let (w, h) = img.dimensions();
    let wf = w as f32;
    let hf = h as f32;

    // Denormalize points to image pixel coordinates
    let corners = unsafe {
        [
            Point::new(*points.add(0) * wf, *points.add(1) * hf),
            Point::new(*points.add(2) * wf, *points.add(3) * hf),
            Point::new(*points.add(4) * wf, *points.add(5) * hf),
            Point::new(*points.add(6) * wf, *points.add(7) * hf),
        ]
    };

    // Calculate target width and height based on top/bottom and left/right distances
    let top_w = ((corners[1].x - corners[0].x).powi(2) + (corners[1].y - corners[0].y).powi(2)).sqrt();
    let bot_w = ((corners[2].x - corners[3].x).powi(2) + (corners[2].y - corners[3].y).powi(2)).sqrt();
    let left_h = ((corners[3].x - corners[0].x).powi(2) + (corners[3].y - corners[0].y).powi(2)).sqrt();
    let right_h = ((corners[2].x - corners[1].x).powi(2) + (corners[2].y - corners[1].y).powi(2)).sqrt();

    let target_w = (top_w.max(bot_w).round() as u32).max(100);
    let target_h = (left_h.max(right_h).round() as u32).max(100);

    // 1. Warp perspective with graceful fallback
    let warped = match warp_perspective(&img, &corners, target_w, target_h) {
        Some(w) => w,
        None => img.clone(),
    };

    // 2. Rotate if needed
    let rotated = apply_rotation(&warped, rotation_deg);

    // 3. Apply enhancement filter
    let enhanced = apply_filter(&rotated, FilterType::from(filter_id));

    // 4. Save to output path
    if enhanced.save(out_str).is_err() {
        return -4;
    }

    0
}

/// Generate PDF from a JSON array of image file paths: `["/path/1.jpg", "/path/2.jpg"]`.
/// Returns 0 on success, negative error code otherwise.
#[no_mangle]
pub extern "C" fn arch_scan_generate_pdf(
    images_json: *const c_char,
    output_pdf_path: *const c_char,
) -> i32 {
    if images_json.is_null() || output_pdf_path.is_null() {
        return -1;
    }

    let json_str = match unsafe { CStr::from_ptr(images_json) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let out_str = match unsafe { CStr::from_ptr(output_pdf_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let paths: Vec<String> = match serde_json::from_str(json_str) {
        Ok(p) => p,
        Err(_) => return -2,
    };

    match create_pdf_from_images(&paths, out_str.to_string()) {
        Ok(_) => 0,
        Err(_) => -3,
    }
}

/// Generate Searchable PDF with OCR metadata:
/// `pages_json` = `[{"image_path": "...", "ocr_items": [{"text": "...", "x": 0.1, "y": 0.8, "font_size": 12.0}]}]`
#[no_mangle]
pub extern "C" fn arch_scan_generate_searchable_pdf(
    pages_json: *const c_char,
    output_pdf_path: *const c_char,
) -> i32 {
    if pages_json.is_null() || output_pdf_path.is_null() {
        return -1;
    }

    let json_str = match unsafe { CStr::from_ptr(pages_json) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let out_str = match unsafe { CStr::from_ptr(output_pdf_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let specs: Vec<PageSpec> = match serde_json::from_str(json_str) {
        Ok(s) => s,
        Err(_) => return -2,
    };

    match create_searchable_pdf(&specs, out_str.to_string()) {
        Ok(_) => 0,
        Err(_) => -3,
    }
}

/// Generate Searchable PDF with custom configuration (Paper size & Compression quality):
/// `config_json` = `{"paper_size": "A4", "quality": "High"}`
#[no_mangle]
pub extern "C" fn arch_scan_generate_pdf_configured(
    pages_json: *const c_char,
    config_json: *const c_char,
    output_pdf_path: *const c_char,
) -> i32 {
    if pages_json.is_null() || output_pdf_path.is_null() {
        return -1;
    }

    let pages_str = match unsafe { CStr::from_ptr(pages_json) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let out_str = match unsafe { CStr::from_ptr(output_pdf_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let specs: Vec<PageSpec> = match serde_json::from_str(pages_str) {
        Ok(s) => s,
        Err(_) => return -2,
    };

    let config: PdfConfig = if !config_json.is_null() {
        if let Ok(c_str) = unsafe { CStr::from_ptr(config_json) }.to_str() {
            serde_json::from_str(c_str).unwrap_or_default()
        } else {
            PdfConfig::default()
        }
    } else {
        PdfConfig::default()
    };

    match create_searchable_pdf_with_config(&specs, &config, out_str.to_string()) {
        Ok(_) => 0,
        Err(_) => -3,
    }
}

/// Stitch 2-sided ID Card (Front and Back images) into one composite image
#[no_mangle]
pub extern "C" fn arch_scan_stitch_id_card(
    front_path: *const c_char,
    back_path: *const c_char,
    output_path: *const c_char,
) -> i32 {
    if front_path.is_null() || back_path.is_null() || output_path.is_null() {
        return -1;
    }
    let f_str = match unsafe { CStr::from_ptr(front_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let b_str = match unsafe { CStr::from_ptr(back_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let out_str = match unsafe { CStr::from_ptr(output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let front = match image::open(f_str) {
        Ok(i) => i,
        Err(_) => return -2,
    };
    let back = match image::open(b_str) {
        Ok(i) => i,
        Err(_) => return -2,
    };

    let composite = crate::enhancement::stitch_id_card(&front, &back);
    if composite.save(out_str).is_err() {
        return -3;
    }

    0
}

/// Stitch an array of image file paths into a single long vertical JPEG image:
/// `images_json` = `["/path/1.jpg", "/path/2.jpg", ...]`
#[no_mangle]
pub extern "C" fn arch_scan_stitch_long_image(
    images_json: *const c_char,
    output_path: *const c_char,
) -> i32 {
    if images_json.is_null() || output_path.is_null() {
        return -1;
    }
    let json_str = match unsafe { CStr::from_ptr(images_json) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let out_str = match unsafe { CStr::from_ptr(output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let paths: Vec<String> = match serde_json::from_str(json_str) {
        Ok(p) => p,
        Err(_) => return -2,
    };

    let mut images = Vec::new();
    for p in &paths {
        match image::open(p) {
            Ok(img) => images.push(img),
            Err(_) => return -2,
        }
    }

    match crate::enhancement::stitch_long_image(&images) {
        Ok(res) => {
            if res.save(out_str).is_err() {
                -4
            } else {
                0
            }
        }
        Err(_) => -3,
    }
}

/// Composite an overlay image (such as a signature) onto a base image
#[no_mangle]
pub extern "C" fn arch_scan_composite_overlay(
    base_path: *const c_char,
    overlay_path: *const c_char,
    output_path: *const c_char,
    norm_x: f32,
    norm_y: f32,
    scale: f32,
) -> i32 {
    if base_path.is_null() || overlay_path.is_null() || output_path.is_null() {
        return -1;
    }
    let b_str = match unsafe { CStr::from_ptr(base_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let o_str = match unsafe { CStr::from_ptr(overlay_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let out_str = match unsafe { CStr::from_ptr(output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let base = match image::open(b_str) {
        Ok(img) => img,
        Err(_) => return -2,
    };
    let overlay = match image::open(o_str) {
        Ok(img) => img,
        Err(_) => return -2,
    };

    let result = crate::enhancement::composite_overlay(&base, &overlay, norm_x, norm_y, scale);
    if result.save(out_str).is_err() {
        -3
    } else {
        0
    }
}

/// Inpaint / Smart Erase unwanted elements (fingers, scribbles, stamps) using a binary mask image
#[no_mangle]
pub extern "C" fn arch_scan_inpaint_mask(
    base_path: *const c_char,
    mask_path: *const c_char,
    output_path: *const c_char,
) -> i32 {
    if base_path.is_null() || mask_path.is_null() || output_path.is_null() {
        return -1;
    }
    let b_str = match unsafe { CStr::from_ptr(base_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let m_str = match unsafe { CStr::from_ptr(mask_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let out_str = match unsafe { CStr::from_ptr(output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let base = match image::open(b_str) {
        Ok(img) => img,
        Err(_) => return -2,
    };
    let mask = match image::open(m_str) {
        Ok(img) => img,
        Err(_) => return -2,
    };

    let inpainted = crate::enhancement::inpaint_mask(&base, &mask);
    if inpainted.save(out_str).is_err() {
        -3
    } else {
        0
    }
}

/// Split an open book image into Left and Right page images (Book Mode)
/// Returns 0 on success, negative error code otherwise.
#[no_mangle]
pub extern "C" fn arch_scan_split_book(
    input_path: *const c_char,
    left_output_path: *const c_char,
    right_output_path: *const c_char,
    split_ratio: f32,
) -> i32 {
    if input_path.is_null() || left_output_path.is_null() || right_output_path.is_null() {
        return -1;
    }

    let in_str = match unsafe { CStr::from_ptr(input_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let l_str = match unsafe { CStr::from_ptr(left_output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };
    let r_str = match unsafe { CStr::from_ptr(right_output_path) }.to_str() {
        Ok(s) => s,
        Err(_) => return -1,
    };

    let img = match image::open(in_str) {
        Ok(img) => img,
        Err(_) => return -2,
    };

    let (left_img, right_img) = crate::enhancement::split_book_image(&img, split_ratio);

    if left_img.save(l_str).is_err() {
        return -3;
    }
    if right_img.save(r_str).is_err() {
        return -4;
    }

    0
}

