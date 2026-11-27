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

/// All eight SLSO8 colors, named after the colors themselves.
#[derive(Clone, Copy)]
pub enum Colors {
    Midnight,
    Navy,
    SlatePurple,
    DustyRose,
    Terracotta,
    Orange,
    Peach,
    Cream,
}

impl Colors {
    pub fn color(self) -> Color {
        match self {
            Colors::Midnight => hex(BG),
            Colors::Navy => hex(NAVY),
            Colors::SlatePurple => hex(SLATE_PURPLE),
            Colors::DustyRose => hex(DUSTY_ROSE),
            Colors::Terracotta => hex(TERRACOTTA),
            Colors::Orange => hex(ORANGE),
            Colors::Peach => hex(PEACH),
            Colors::Cream => hex(CREAM),
        }
    }

    /// Name of this color, as accepted by `Colors::from_name` (and
    /// therefore by the scripting API).
    pub fn name(self) -> &'static str {
        match self {
            Colors::Midnight => "Midnight",
            Colors::Navy => "Navy",
            Colors::SlatePurple => "SlatePurple",
            Colors::DustyRose => "DustyRose",
            Colors::Terracotta => "Terracotta",
            Colors::Orange => "Orange",
            Colors::Peach => "Peach",
            Colors::Cream => "Cream",
        }
    }

    /// Parse a color name as written in a script. Case-insensitive and
    /// ignores spaces/underscores, so "slate purple", "SlatePurple"
    /// and "slate_purple" all match. Unknown names return None.
    pub fn from_name(name: &str) -> Option<Self> {
        let key: String = name
            .chars()
            .filter(|c| c.is_ascii_alphanumeric())
            .collect::<String>()
            .to_ascii_lowercase();
        match key.as_str() {
            "midnight" => Some(Colors::Midnight),
            "navy" => Some(Colors::Navy),
            "slatepurple" => Some(Colors::SlatePurple),
            "dustyrose" => Some(Colors::DustyRose),
            "terracotta" => Some(Colors::Terracotta),
            "orange" => Some(Colors::Orange),
            "peach" => Some(Colors::Peach),
            "cream" => Some(Colors::Cream),
            _ => None,
        }
    }

    /// Text sits on the Midnight background and needs contrast, so
    /// Midnight text renders cream (the palette's lightest tone)
    /// instead of the background color.
    pub fn text_color(self) -> Color {
        match self {
            Colors::Midnight => hex(CREAM),
            other => other.color(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_round_trip() {
        for name in [
            "Midnight",
            "Navy",
            "slate purple",
            "DustyRose",
            "TERRACOTTA",
            "orange",
            "peach",
            "cream",
        ] {
            let c = Colors::from_name(name).unwrap_or_else(|| panic!("{name}"));
            assert_eq!(c.name().to_ascii_lowercase(), {
                let k: String = name
                    .chars()
                    .filter(|c| c.is_ascii_alphanumeric())
                    .collect::<String>()
                    .to_ascii_lowercase();
                k
            });
        }
        assert!(Colors::from_name("Purple").is_none());
    }
}
