use macroquad::prelude::*;

// https://lospec.com/palette-list/slso8
pub const BG: u32 = 0x0d2b45;
pub const NAVY: u32 = 0x203c56;
pub const SLATE_PURPLE: u32 = 0x544e68;
pub const DUSTY_ROSE: u32 = 0x8d697a;
pub const TERRACOTTA: u32 = 0xd08159;
pub const ORANGE: u32 = 0xffaa5e;
pub const PEACH: u32 = 0xffd4a3;
pub const CREAM: u32 = 0xffecd6;

pub fn hex(color: u32) -> Color {
    Color::from_hex(color)
}

#[derive(Clone, Copy)]
pub enum Colors {
    Blank,
    Red,
    Yellow,
    Blue,
    Green,
}

impl Colors {
    pub fn color(self) -> Color {
        match self {
            Colors::Blank => hex(BG),
            Colors::Red => hex(TERRACOTTA),
            Colors::Yellow => hex(ORANGE),
            Colors::Blue => hex(NAVY),
            Colors::Green => hex(DUSTY_ROSE),
        }
    }

    /// Text sits on the background and needs more contrast than cells,
    /// so blank text renders cream (the palette's lightest tone)
    /// instead of the background color.
    pub fn text_color(self) -> Color {
        match self {
            Colors::Blank => hex(CREAM),
            other => other.color(),
        }
    }

    /// Name of this color, as accepted by `Colors::from_name` (and
    /// therefore by the scripting API).
    pub fn name(self) -> &'static str {
        match self {
            Colors::Blank => "Blank",
            Colors::Red => "Red",
            Colors::Yellow => "Yellow",
            Colors::Blue => "Blue",
            Colors::Green => "Green",
        }
    }

    /// Parse a color name as written in a script. Case-insensitive.
    pub fn from_name(name: &str) -> Option<Self> {
        match name.to_ascii_lowercase().as_str() {
            "blank" => Some(Colors::Blank),
            "red" => Some(Colors::Red),
            "yellow" => Some(Colors::Yellow),
            "blue" => Some(Colors::Blue),
            "green" => Some(Colors::Green),
            _ => None,
        }
    }
}
