use macroquad::prelude::*;

use crate::palette::{self, Colors};

/// Grid dimension: the playfield is GRID x GRID cells, plus one slot
/// below it for the text bar (so the window holds GRID + 1 cell rows).
pub const GRID: usize = 7;

/// Empty space (logical px) kept around the grid and text bar so nothing
/// touches the window edge.
pub const MARGIN: f32 = 20.0;

/// Gap between neighboring cells (device px): each cell is drawn
/// CELL_PAD smaller than its slot and centered in it, so the
/// background shows through between tiles.
pub const CELL_PAD: f32 = 10.0;

/// Font size of the status text (logical px).
pub const TEXT_SIZE: f32 = 30.0;

/// Horizontal text scroll speed in logical px/second; multiplied by
/// frame time so the speed is framerate-independent.
pub const SCROLL_SPEED: f32 = 80.0;

pub struct DisplayState {
    pub grid: [[Colors; GRID]; GRID],
    pub text: (String, Colors),
}

impl DisplayState {
    pub fn new() -> Self {
        Self {
            grid: [[Colors::Midnight; GRID]; GRID],
            text: ("PIX5O".to_string(), Colors::Midnight),
        }
    }

    /// Measured text metrics in logical px: `width`, plus `offset_y`/
    /// `height`, which describe where the glyphs sit relative to the
    /// baseline (draw_text renders the text in
    /// `Rect::new(x, y - offset_y, width, height)`).
    pub fn text_dims(&self) -> TextDimensions {
        measure_text(&self.text.0, None, TEXT_SIZE as u16, 1.0)
    }
}

pub struct Layout {
    /// Device-to-logical pixel ratio. Grid geometry is computed in device
    /// pixels and divided by this only at the draw call, so 1px lines stay
    /// exactly one physical pixel wide regardless of display scaling.
    pub scale: f32,
    /// Cell slot size in device pixels.
    pub cell: f32,
    /// Top-left corner of the grid in device pixels.
    pub origin: Vec2,
}

impl Layout {
    pub fn compute() -> Self {
        let scale = screen_dpi_scale();
        let w = screen_width() * scale;
        let h = screen_height() * scale;
        let margin = MARGIN * scale;
        // GRID cell rows plus one slot for the text bar.
        let cell = ((w - 2.0 * margin) / GRID as f32)
            .min((h - 2.0 * margin) / (GRID + 1) as f32)
            .floor();
        Self {
            scale,
            cell,
            origin: vec2(((w - cell * GRID as f32) / 2.0).floor(), margin),
        }
    }

    /// Cell under a device-pixel point, if any.
    pub fn cell_at(&self, x: f32, y: f32) -> Option<(usize, usize)> {
        let col = ((x - self.origin.x) / self.cell).floor() as i32;
        let row = ((y - self.origin.y) / self.cell).floor() as i32;
        if (0..GRID as i32).contains(&row) && (0..GRID as i32).contains(&col) {
            Some((row as usize, col as usize))
        } else {
            None
        }
    }

    /// Slot of the text bar in device pixels: one cell-slot tall, GRID
    /// slots wide, directly below the grid row. Same shape as a grid
    /// cell, stretched to the grid's width.
    pub fn text_bar_slot(&self) -> Rect {
        Rect::new(
            self.origin.x,
            self.origin.y + GRID as f32 * self.cell,
            GRID as f32 * self.cell,
            self.cell,
        )
    }
}

/// Horizontal position of the text inside the bar: centered while it
/// fits, scrolling offset otherwise.
pub fn text_x(scroll_offset: f32, text_width: f32, bar_width: f32) -> f32 {
    if text_width <= bar_width - 2.0 * MARGIN {
        (bar_width - text_width) / 2.0
    } else {
        scroll_offset
    }
}

/// Offscreen buffer the scrolling text renders into, so text longer
/// than the bar is clipped to the bar instead of spilling over the
/// grid.
pub struct TextBar {
    target: RenderTarget,
    /// Inner (outlined) size of the bar in logical px.
    size: Vec2,
}

impl TextBar {
    pub fn new(layout: &Layout) -> Self {
        let s = layout.scale;
        let slot = layout.text_bar_slot();
        let size = vec2(slot.w - CELL_PAD * s, slot.h - CELL_PAD * s) / s;
        let target = render_target((size.x * s) as u32, (size.y * s) as u32);
        Self { target, size }
    }

    pub fn width(&self) -> f32 {
        self.size.x
    }
}

pub fn draw(display: &DisplayState, layout: &Layout, bar: &TextBar, scroll: &mut f32) {
    draw_grid(display, layout);
    draw_text_bar(display, layout, bar, scroll);
}

fn draw_grid(display: &DisplayState, layout: &Layout) {
    let s = layout.scale;
    let pad = CELL_PAD * s;
    let size = layout.cell - pad;
    for (row, cells) in display.grid.iter().enumerate() {
        for (col, color) in cells.iter().enumerate() {
            let x = layout.origin.x + col as f32 * layout.cell + pad / 2.0;
            let y = layout.origin.y + row as f32 * layout.cell + pad / 2.0;
            draw_rectangle(x / s, y / s, size / s, size / s, color.color());
            draw_rect_outline(
                x / s,
                y / s,
                size / s,
                size / s,
                1.0 / s,
                palette::hex(palette::CREAM),
            );
        }
    }
}

fn draw_text_bar(display: &DisplayState, layout: &Layout, bar: &TextBar, scroll: &mut f32) {
    let (string, bg_color) = &display.text;
    let dims = display.text_dims();
    let width = dims.width;
    if width > bar.size.x - 2.0 * MARGIN {
        *scroll -= SCROLL_SPEED * get_frame_time();
        if *scroll < -width {
            *scroll = bar.size.x;
        }
    }

    // Render the text into the bar's offscreen buffer, which clips it
    // to the bar's bounds. The camera maps the buffer's logical pixel
    // space (y down, like the screen) onto the render target.
    set_camera(&Camera2D {
        zoom: vec2(2.0 / bar.size.x, 2.0 / bar.size.y),
        target: bar.size / 2.0,
        render_target: Some(bar.target.clone()),
        ..Default::default()
    });
    // The bar's background is the color chosen in display.text; the
    // text itself is always cream.
    clear_background(bg_color.color());
    draw_text(
        string,
        text_x(*scroll, width, bar.size.x),
        // Vertically center the glyphs: draw_text's y is the baseline,
        // and the glyphs span from y - offset_y down to y - offset_y +
        // height, so solve for the baseline that centers that span.
        bar.size.y / 2.0 - dims.height / 2.0 + dims.offset_y,
        TEXT_SIZE,
        palette::hex(palette::CREAM),
    );
    set_default_camera();

    // Blit the buffer onto the bar slot's inner rect, then outline it
    // like a grid cell, only stretched to the grid's full width.
    let s = layout.scale;
    let slot = layout.text_bar_slot();
    let (x, y) = (
        (slot.x + CELL_PAD * s / 2.0) / s,
        (slot.y + CELL_PAD * s / 2.0) / s,
    );
    draw_texture_ex(
        &bar.target.texture,
        x,
        y,
        WHITE,
        DrawTextureParams {
            dest_size: Some(bar.size),
            ..Default::default()
        },
    );
    draw_rect_outline(
        x,
        y,
        bar.size.x,
        bar.size.y,
        1.0 / s,
        palette::hex(palette::CREAM),
    );
}

fn draw_rect_outline(x: f32, y: f32, w: f32, h: f32, thickness: f32, color: Color) {
    draw_rectangle(x, y, w, thickness, color);
    draw_rectangle(x, y + h - thickness, w, thickness, color);
    draw_rectangle(x, y, thickness, h, color);
    draw_rectangle(x + w - thickness, y, thickness, h, color);
}
