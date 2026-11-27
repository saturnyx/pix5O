use macroquad::prelude::*;

mod display;
mod interact;
mod palette;
mod script;

use display::{Layout, TextBar};
use script::ScriptHost;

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
    let mut host = ScriptHost::new();

    // Web: the page URL names the game to run, e.g.
    // domain.com/pix5O/snake runs games/snake.lua from the repo.
    // Fetched straight from the repo's API; if the browser blocks that
    // (CORS), web/serve.py offers a server-side /proxy/<name> route.
    // Until one arrives (or without one), the embedded script.lua runs.
    #[cfg(target_arch = "wasm32")]
    {
        if let Some(name) = script::web::page_script_name() {
            let direct = script::web::raw_url(&name);
            let proxied = format!("proxy/{name}");
            let source = match load_string(&direct).await {
                Ok(source) => Some(source),
                Err(direct_err) => match load_string(&proxied).await {
                    Ok(source) => Some(source),
                    Err(proxy_err) => {
                        eprintln!(
                            "script '{name}' unavailable via {direct} ({direct_err}) \
                             or {proxied} ({proxy_err}); running embedded script"
                        );
                        None
                    }
                },
            };
            if let Some(source) = source {
                host.set_script(&name, source);
            }
        }
    }

    let layout = Layout::compute();
    let bar = TextBar::new(&layout);
    let mut scroll = bar.width();

    loop {
        clear_background(palette::bg());

        host.interact_mut().poll(&layout);
        // Native only: web runs the script embedded at build time.
        #[cfg(not(target_arch = "wasm32"))]
        if is_key_pressed(KeyCode::E) {
            host.pick_script();
        }
        host.run();
        display::draw(&host.display(), &layout, &bar, &mut scroll);

        next_frame().await;
    }
}
