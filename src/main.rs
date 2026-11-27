use macroquad::prelude::*;

mod display;
mod interact;
mod palette;
mod script;

use display::{Layout, TextBar};
use script::ScriptHost;

fn window_conf() -> Conf {
    Conf {
        window_title: "Snake".to_owned(),
        window_width: 500,
        window_height: 500,
        window_resizable: false,
        ..Default::default()
    }
}

#[macroquad::main(window_conf)]
async fn main() {
    let mut host = ScriptHost::new();
    let layout = Layout::compute();
    let bar = TextBar::new(&layout);
    let mut scroll = bar.width();

    loop {
        clear_background(palette::hex(palette::BG));

        host.interact_mut().poll(&layout);
        if is_key_pressed(KeyCode::E) {
            host.pick_script();
        }
        host.run();
        display::draw(&host.display(), &layout, &bar, &mut scroll);

        next_frame().await;
    }
}
