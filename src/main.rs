use macroquad::prelude::*;

mod display;
mod interact;
mod palette;

use display::{DisplayState, Layout, TextBar};
use interact::InteractState;

fn window_conf() -> Conf {
    Conf {
        window_title: "PIX5O".to_owned(),
        window_width: 500,
        window_height: 500,
        window_resizable: false,
        ..Default::default()
    }
}

#[macroquad::main(window_conf)]
async fn main() {
    let display = DisplayState::new();
    let mut interact = InteractState::new();
    let layout = Layout::compute();
    let bar = TextBar::new(&layout);
    let mut scroll = bar.width();

    loop {
        clear_background(palette::hex(palette::BG));

        interact.poll(&layout);
        display::draw(&display, &layout, &bar, &mut scroll);

        next_frame().await;
    }
}
