use macroquad::prelude::*;

use crate::display::{self, Layout};

pub struct InteractState {
    pub grid: [[bool; display::GRID]; display::GRID],
    pub text: bool,
    pub w: bool,
    pub a: bool,
    pub s: bool,
    pub d: bool,
}

impl InteractState {
    pub fn new() -> Self {
        Self {
            grid: [[false; display::GRID]; display::GRID],
            text: false,
            w: false,
            a: false,
            s: false,
            d: false,
        }
    }

    /// Latches interaction flags to true: grid cells and text bar on
    /// click, WASD keys on press.
    pub fn poll(&mut self, layout: &Layout) {
        if is_mouse_button_pressed(MouseButton::Left) {
            let (mx, my) = mouse_position();
            if let Some((row, col)) = layout.cell_at(mx * layout.scale, my * layout.scale) {
                self.grid[row][col] = true;
            }

            // The bar slot is the click target: one cell-slot tall, GRID
            // slots wide, directly below the grid.
            let slot = layout.text_bar_slot();
            let (sx, sy) = (slot.x / layout.scale, slot.y / layout.scale);
            let (sw, sh) = (slot.w / layout.scale, slot.h / layout.scale);
            if mx >= sx && mx <= sx + sw && my >= sy && my <= sy + sh {
                self.text = true;
            }
        }

        for (key, flag) in [
            (KeyCode::W, &mut self.w),
            (KeyCode::A, &mut self.a),
            (KeyCode::S, &mut self.s),
            (KeyCode::D, &mut self.d),
        ] {
            if is_key_pressed(key) {
                *flag = true;
            }
        }
    }

    /// Read one cell's interaction flag and reset it to false.
    pub fn take_cell(&mut self, row: usize, col: usize) -> bool {
        self.grid
            .get_mut(row)
            .and_then(|r| r.get_mut(col))
            .map(std::mem::take)
            .unwrap_or(false)
    }

    /// Read the text-bar interaction flag and reset it to false.
    pub fn take_text(&mut self) -> bool {
        std::mem::take(&mut self.text)
    }

    /// Read one WASD key's interaction flag and reset it to false.
    /// Returns None for unknown key names.
    pub fn take_key(&mut self, key: &str) -> Option<bool> {
        let flag = match key {
            "w" | "W" => &mut self.w,
            "a" | "A" => &mut self.a,
            "s" | "S" => &mut self.s,
            "d" | "D" => &mut self.d,
            _ => return None,
        };
        Some(std::mem::take(flag))
    }
}
