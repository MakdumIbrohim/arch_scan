use crate::crypto::PdfSecurity;
use pdf_writer::types::TextRenderingMode;
use pdf_writer::{Content, Finish, Name, Pdf, Rect, Ref, Str};
use serde::{Deserialize, Serialize};
use std::fs::File;
use std::io::{BufWriter, Cursor, Write};
use std::path::Path;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum PaperSize {
    A4,
    Letter,
    F4,
    Legal,
    Fit,
}

impl Default for PaperSize {
    fn default() -> Self {
        PaperSize::A4
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum PdfQuality {
    Original,
    High,
    Medium,
    Low,
}

impl Default for PdfQuality {
    fn default() -> Self {
        PdfQuality::High
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct PdfConfig {
    #[serde(default)]
    pub paper_size: PaperSize,
    #[serde(default)]
    pub quality: PdfQuality,
    #[serde(default)]
    pub margin_pt: f32,
    #[serde(default)]
    pub watermark: Option<String>,
    #[serde(default)]
    pub password: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OcrTextItem {
    pub text: String,
    /// Normalized x coordinate (0.0 to 1.0 from left)
    pub x: f32,
    /// Normalized y coordinate (0.0 to 1.0 from bottom of page)
    pub y: f32,
    pub font_size: f32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PageSpec {
    pub image_path: String,
    #[serde(default)]
    pub ocr_items: Vec<OcrTextItem>,
}

/// Generate multi-page PDF from a list of image file paths
pub fn create_pdf_from_images<P: AsRef<Path>>(
    image_paths: &[P],
    output_path: P,
) -> Result<(), String> {
    let specs: Vec<PageSpec> = image_paths
        .iter()
        .map(|p| PageSpec {
            image_path: p.as_ref().to_string_lossy().to_string(),
            ocr_items: Vec::new(),
        })
        .collect();

    create_searchable_pdf(&specs, output_path)
}

/// Generate Searchable Multi-Page PDF with default settings
pub fn create_searchable_pdf<P: AsRef<Path>>(
    pages: &[PageSpec],
    output_path: P,
) -> Result<(), String> {
    create_searchable_pdf_with_config(pages, &PdfConfig::default(), output_path)
}

/// Generate Searchable Multi-Page PDF with custom PaperSize & Quality
pub fn create_searchable_pdf_with_config<P: AsRef<Path>>(
    pages: &[PageSpec],
    config: &PdfConfig,
    output_path: P,
) -> Result<(), String> {
    if pages.is_empty() {
        return Err("No pages provided for PDF generation".to_string());
    }

    let mut pdf = Pdf::new();
    let mut page_refs = Vec::new();
    let mut alloc = 1;

    let catalog_ref = Ref::new(alloc);
    alloc += 1;
    let pages_ref = Ref::new(alloc);
    alloc += 1;
    let font_ref = Ref::new(alloc);
    alloc += 1;

    // Optional Password Protection Setup (Revision 2 PDF Standard Security)
    let security_info = if let Some(ref pw) = config.password {
        let trimmed = pw.trim();
        if !trimmed.is_empty() {
            let sec_ref = Ref::new(alloc);
            alloc += 1;
            let file_id: [u8; 16] = [
                0x41, 0x72, 0x63, 0x68, 0x53, 0x63, 0x61, 0x6e,
                0x43, 0x6f, 0x72, 0x65, 0x50, 0x64, 0x66, 0x31,
            ];
            let sec = PdfSecurity::new(trimmed, &file_id);
            pdf.set_file_id((file_id.to_vec(), file_id.to_vec()));

            // Register /Encrypt dictionary object
            let mut enc_dict = pdf.indirect(sec_ref).dict();
            enc_dict.pair(Name(b"Filter"), Name(b"Standard"));
            enc_dict.pair(Name(b"V"), 1);
            enc_dict.pair(Name(b"R"), 2);
            enc_dict.pair(Name(b"O"), Str(&sec.o_val));
            enc_dict.pair(Name(b"U"), Str(&sec.u_val));
            enc_dict.pair(Name(b"P"), sec.p_val);
            enc_dict.finish();

            Some((sec_ref, sec))
        } else {
            None
        }
    } else {
        None
    };

    // Standard Type1 Helvetica font
    let font_name = Name(b"F1");
    pdf.type1_font(font_ref).base_font(Name(b"Helvetica"));

    struct PageRenderData {
        page_ref: Ref,
        content_ref: Ref,
        image_ref: Ref,
        page_w: f32,
        page_h: f32,
        img_draw_w: f32,
        img_draw_h: f32,
        offset_x: f32,
        offset_y: f32,
        jpeg_data: Vec<u8>,
        orig_w: u32,
        orig_h: u32,
        ocr_items: Vec<OcrTextItem>,
    }

    let mut render_pages = Vec::new();
    let (jpeg_quality, max_dim): (u8, Option<u32>) = match config.quality {
        PdfQuality::Original => (95, None),
        PdfQuality::High => (90, Some(2480)),
        PdfQuality::Medium => (70, Some(1654)),
        PdfQuality::Low => (48, Some(1240)),
    };
    let margin = config.margin_pt.clamp(0.0, 72.0);

    for spec in pages {
        let mut img = image::open(&spec.image_path)
            .map_err(|e| format!("Failed to open image '{}': {}", spec.image_path, e))?;

        if let Some(limit) = max_dim {
            let (orig_w, orig_h) = (img.width(), img.height());
            if orig_w > limit || orig_h > limit {
                img = img.resize(limit, limit, image::imageops::FilterType::Triangle);
            }
        }

        let (w, h) = (img.width(), img.height());

        // Encode to JPEG using selected compression quality
        let rgb = img.to_rgb8();
        let mut jpeg_buf = Cursor::new(Vec::new());
        let mut encoder =
            image::codecs::jpeg::JpegEncoder::new_with_quality(&mut jpeg_buf, jpeg_quality);
        encoder
            .encode(rgb.as_raw(), w, h, image::ExtendedColorType::Rgb8)
            .map_err(|e| format!("Failed to encode JPEG: {}", e))?;
        let jpeg_data = jpeg_buf.into_inner();

        // Calculate layout & paper geometry (in PDF points, 1 pt = 1/72 in)
        let fit_in_box = |pw: f32, ph: f32| -> (f32, f32, f32, f32, f32, f32) {
            let avail_w = (pw - margin * 2.0).max(1.0);
            let avail_h = (ph - margin * 2.0).max(1.0);
            let scale = (avail_w / w as f32).min(avail_h / h as f32);
            let dw = w as f32 * scale;
            let dh = h as f32 * scale;
            let ox = (pw - dw) / 2.0;
            let oy = (ph - dh) / 2.0;
            (pw, ph, dw, dh, ox, oy)
        };

        let (page_w, page_h, img_draw_w, img_draw_h, offset_x, offset_y) = match config.paper_size {
            PaperSize::A4 => fit_in_box(595.28, 841.89),
            PaperSize::Letter => fit_in_box(612.0, 792.0),
            PaperSize::F4 => fit_in_box(609.45, 935.43),
            PaperSize::Legal => fit_in_box(612.0, 1008.0),
            PaperSize::Fit => {
                let pw = 595.28f32;
                let aspect = w as f32 / h as f32;
                let dw = (pw - margin * 2.0).max(1.0);
                let dh = dw / aspect;
                let ph = dh + margin * 2.0;
                (pw, ph, dw, dh, margin, margin)
            }
        };

        let page_ref = Ref::new(alloc);
        alloc += 1;
        let content_ref = Ref::new(alloc);
        alloc += 1;
        let image_ref = Ref::new(alloc);
        alloc += 1;

        page_refs.push(page_ref);
        render_pages.push(PageRenderData {
            page_ref,
            content_ref,
            image_ref,
            page_w,
            page_h,
            img_draw_w,
            img_draw_h,
            offset_x,
            offset_y,
            jpeg_data,
            orig_w: w,
            orig_h: h,
            ocr_items: spec.ocr_items.clone(),
        });
    }

    // Catalog & Pages
    pdf.catalog(catalog_ref).pages(pages_ref);
    let mut pages_node = pdf.pages(pages_ref);
    pages_node.count(page_refs.len() as i32);
    pages_node.kids(page_refs.iter().copied());
    pages_node.finish();

    let image_name = Name(b"Im0");

    for p in &render_pages {
        // Page definition
        let mut page = pdf.page(p.page_ref);
        page.parent(pages_ref);
        page.media_box(Rect::new(0.0, 0.0, p.page_w, p.page_h));
        page.contents(p.content_ref);

        let mut resources = page.resources();
        let mut xobjs = resources.x_objects();
        xobjs.pair(image_name, p.image_ref);
        xobjs.finish();

        let mut fonts = resources.fonts();
        fonts.pair(font_name, font_ref);
        fonts.finish();

        resources.finish();
        page.finish();

        // Page content stream
        let mut content = Content::new();

        // 1. Draw page image bitmap at scaled offset position
        content.save_state();
        content.transform([
            p.img_draw_w,
            0.0,
            0.0,
            p.img_draw_h,
            p.offset_x,
            p.offset_y,
        ]);
        content.x_object(image_name);
        content.restore_state();

        // 2. Overlay invisible text layer for search & copy
        if !p.ocr_items.is_empty() {
            content.save_state();
            content.set_text_rendering_mode(TextRenderingMode::Invisible);
            for item in &p.ocr_items {
                let text_x = p.offset_x + (item.x.clamp(0.0, 1.0) * p.img_draw_w);
                let text_y = p.offset_y + (item.y.clamp(0.0, 1.0) * p.img_draw_h);
                let size = if item.font_size > 0.0 {
                    item.font_size
                } else {
                    12.0
                };

                content.begin_text();
                content.set_font(font_name, size);
                content.next_line(text_x, text_y);
                content.show(Str(item.text.as_bytes()));
                content.end_text();
            }
            content.restore_state();
        }

        // 3. Draw diagonal semi-transparent watermark text if configured
        if let Some(ref wm) = config.watermark {
            let trimmed = wm.trim();
            if !trimmed.is_empty() {
                content.save_state();
                content.begin_text();
                content.set_font(font_name, 32.0);
                content.next_line(p.page_w * 0.15, p.page_h * 0.45);
                content.show(Str(trimmed.as_bytes()));
                content.end_text();
                content.restore_state();
            }
        }

        let content_bytes = content.finish();
        let final_content = if let Some((_, ref sec)) = security_info {
            sec.encrypt_stream(p.content_ref.get() as u32, 0, &content_bytes)
        } else {
            content_bytes
        };
        pdf.stream(p.content_ref, &final_content);

        // Image XObject
        let final_jpeg = if let Some((_, ref sec)) = security_info {
            sec.encrypt_stream(p.image_ref.get() as u32, 0, &p.jpeg_data)
        } else {
            p.jpeg_data.clone()
        };
        let mut image_stream = pdf.image_xobject(p.image_ref, &final_jpeg);
        image_stream.width(p.orig_w as i32);
        image_stream.height(p.orig_h as i32);
        image_stream.color_space().device_rgb();
        image_stream.bits_per_component(8);
        image_stream.filter(pdf_writer::Filter::DctDecode);
        image_stream.finish();
    }

    let mut finished_bytes = pdf.finish();
    if let Some((sec_ref, _)) = security_info {
        if let Some(pos) = finished_bytes.windows(8).rposition(|w| w == b"trailer\n") {
            let insert_pos = pos + 8;
            if finished_bytes[insert_pos..].starts_with(b"<<") {
                let inject = format!("<</Encrypt {} 0 R ", sec_ref.get());
                finished_bytes.splice(insert_pos..insert_pos + 2, inject.as_bytes().iter().copied());
            }
        }
    }

    let file = File::create(output_path).map_err(|e| format!("Failed to create PDF file: {}", e))?;
    let mut writer = BufWriter::new(file);
    writer
        .write_all(&finished_bytes)
        .map_err(|e| format!("Failed to write PDF: {}", e))?;

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{Rgb, RgbImage};
    use std::fs;

    #[test]
    fn test_pdf_compression_and_paper_sizes() {
        let dir = std::env::temp_dir().join("arch_scan_pdf_test");
        let _ = fs::create_dir_all(&dir);
        let img_path = dir.join("large_sample.png");
        // Create a 2000x2800 synthetic image with a gradient pattern
        let mut img = RgbImage::new(2000, 2800);
        for (x, y, pixel) in img.enumerate_pixels_mut() {
            *pixel = Rgb([(x % 255) as u8, (y % 255) as u8, ((x + y) % 255) as u8]);
        }
        img.save(&img_path).unwrap();

        let pages = vec![PageSpec {
            image_path: img_path.to_string_lossy().to_string(),
            ocr_items: vec![],
        }];

        let high_pdf = dir.join("out_high_f4.pdf");
        let low_pdf = dir.join("out_low_legal.pdf");

        create_searchable_pdf_with_config(
            &pages,
            &PdfConfig {
                paper_size: PaperSize::F4,
                quality: PdfQuality::High,
                margin_pt: 28.35,
                watermark: None,
                password: None,
            },
            &high_pdf,
        )
        .unwrap();

        create_searchable_pdf_with_config(
            &pages,
            &PdfConfig {
                paper_size: PaperSize::Legal,
                quality: PdfQuality::Low,
                margin_pt: 0.0,
                watermark: None,
                password: None,
            },
            &low_pdf,
        )
        .unwrap();

        let high_size = fs::metadata(&high_pdf).unwrap().len();
        let low_size = fs::metadata(&low_pdf).unwrap().len();
        assert!(low_size > 0 && high_size > low_size);

        let _ = fs::remove_dir_all(&dir);
    }
}
