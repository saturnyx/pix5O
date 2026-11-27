//! Luau scripting bridge.
//!
//! Owns the game state and exposes it to a Luau script — `script.lua`
//! by default, or on native a file chosen via the OS dialog (E key) —
//! through two global tables:
//!
//! - `display` writes to the [`DisplayState`] the renderer reads.
//! - `interact` reads-and-resets ("takes") the [`InteractState`] flags
//!   the input poller latches each frame.
//!
//! The script is re-read and re-executed every frame, so edits hot-reload.
//! The Lua state itself persists across frames, so the script can keep
//! values in its own globals.

use std::cell::{Ref, RefCell, RefMut};
#[cfg(not(target_arch = "wasm32"))]
use std::fs;
use std::rc::Rc;

use luaur::{FromLuaMulti, IntoLuaMulti, Lua, MaybeSend, Table, Value};

use crate::display::{DisplayState, GRID};
use crate::interact::InteractState;
use crate::palette::Colors;

const DEFAULT_SCRIPT: &str = "script.lua";

/// On web there is no filesystem, so the script is embedded at build
/// time instead of read from disk.
#[cfg(target_arch = "wasm32")]
const EMBEDDED_SCRIPT: &str = include_str!("../script.lua");

/// Base URL of the game scripts on the repo's API, used on web to
/// fetch a script by name: `domain.com/pix5O/snake` in the browser
/// address bar fetches `<API>/games/snake.lua` at startup. The API
/// route negotiates CORS (the plain `/raw/branch/...` endpoint does
/// not, so browsers block it from other origins).
#[cfg(target_arch = "wasm32")]
const GAMES_API_BASE: &str = "https://codeberg.org/api/v1/repos/saturnyx/pix5O/raw";

/// Web-only bridge to the JS loader.
#[cfg(target_arch = "wasm32")]
pub mod web {
    // Page path segment naming a game script, if any: `domain.com/pix5O/snake`
    // yields `Some("snake")`. Answered by a JS plugin in `web/main.js`.
    #[link(wasm_import_module = "env")]
    unsafe extern "C" {
        fn pix50_page_script_name(ptr: *mut u8, max_len: i32) -> i32;
    }

    pub fn page_script_name() -> Option<String> {
        let mut buf = [0u8; 128];
        let len =
            unsafe { pix50_page_script_name(buf.as_mut_ptr(), buf.len() as i32) };
        if len <= 0 {
            return None;
        }
        Some(String::from_utf8_lossy(&buf[..len as usize]).into_owned())
    }

    /// API URL of one of the repo's game scripts, fetched with
    /// `macroquad::file::load_string` (an XHR through gl.js).
    pub fn raw_url(name: &str) -> String {
        format!("{}/games/{}.lua?ref=master", super::GAMES_API_BASE, name)
    }

    /// gl.js plugin bookkeeping: the version its check expects next to
    /// `name`/`version` in web/main.js.
    #[unsafe(no_mangle)]
    pub extern "C" fn pix50_web_crate_version() -> i32 {
        1
    }
}

pub struct ScriptHost {
    lua: Lua,
    /// Native: file the script is (re)loaded from each frame,
    /// "script.lua" by default, replaceable at runtime via the OS file
    /// dialog (E key). Web: (name, source) of a script fetched from
    /// the repo at startup, or None to run the embedded `script.lua`.
    #[cfg(not(target_arch = "wasm32"))]
    script_path: String,
    #[cfg(target_arch = "wasm32")]
    script: Option<(String, String)>,
    display: Rc<RefCell<DisplayState>>,
    interact: Rc<RefCell<InteractState>>,
    /// Last script error, kept so the console is only spammed when the
    /// error text changes (e.g. while editing the script).
    last_error: Option<String>,
}

impl ScriptHost {
    pub fn new() -> Self {
        let display = Rc::new(RefCell::new(DisplayState::new()));
        let interact = Rc::new(RefCell::new(InteractState::new()));
        let lua = Self::fresh_lua(&display, &interact);
        Self {
            lua,
            #[cfg(not(target_arch = "wasm32"))]
            script_path: DEFAULT_SCRIPT.to_string(),
            #[cfg(target_arch = "wasm32")]
            script: None,
            display,
            interact,
            last_error: None,
        }
    }

    /// Open an OS file dialog and, if a file is picked, switch to it.
    /// The Lua state is rebuilt so the new script starts with clean
    /// globals. Blocks until the dialog closes. Native only: web has
    /// no file picker.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn pick_script(&mut self) {
        if let Some(path) = rfd::FileDialog::new()
            .set_title("Select script")
            .add_filter("Luau script", &["lua"])
            .pick_file()
        {
            self.lua = Self::fresh_lua(&self.display, &self.interact);
            self.script_path = path.display().to_string();
            self.last_error = None;
        }
    }

    /// Switch to a script fetched from the repo (web only). The Lua
    /// state is rebuilt so the new script starts with clean globals.
    #[cfg(target_arch = "wasm32")]
    pub fn set_script(&mut self, name: &str, source: String) {
        self.lua = Self::fresh_lua(&self.display, &self.interact);
        self.script = Some((name.to_string(), source));
        self.last_error = None;
    }

    /// Input polling mutates `InteractState` outside of the script.
    pub fn interact_mut(&mut self) -> RefMut<'_, InteractState> {
        self.interact.borrow_mut()
    }

    /// Read-only access for the renderer.
    pub fn display(&self) -> Ref<'_, DisplayState> {
        self.display.borrow()
    }

    /// Load and execute the script once. On native it is re-read from
    /// disk every frame, so edits hot-reload; on web it is the script
    /// fetched at startup, or the embedded copy. A missing file is fine
    /// (the display just keeps its current state); a broken script
    /// reports once per distinct error.
    pub fn run(&mut self) {
        #[cfg(target_arch = "wasm32")]
        let (path, source) = match &self.script {
            Some((name, source)) => (name.clone(), source.clone()),
            None => (DEFAULT_SCRIPT.to_string(), EMBEDDED_SCRIPT.to_string()),
        };
        #[cfg(not(target_arch = "wasm32"))]
        let Ok(source) = fs::read_to_string(&self.script_path) else {
            return;
        };
        #[cfg(not(target_arch = "wasm32"))]
        let path = self.script_path.clone();
        match self.lua.load(&source).set_name(path).exec() {
            Ok(()) => self.last_error = None,
            Err(e) => {
                let msg = e.to_string();
                if self.last_error.as_deref() != Some(msg.as_str()) {
                    eprintln!("script error: {msg}");
                    self.last_error = Some(msg);
                }
            }
        }
    }

    /// A Lua state with the `display`/`interact` API bound.
    fn fresh_lua(
        display: &Rc<RefCell<DisplayState>>,
        interact: &Rc<RefCell<InteractState>>,
    ) -> Lua {
        let lua = Lua::new();
        Self::bind_api(&lua, display, interact);
        lua
    }

    /// Register the `display` and `interact` global tables. The state
    /// lives behind `Rc<RefCell<..>>` because Lua callbacks must be
    /// `'static`; the two RefCells are never borrowed at the same time.
    fn bind_api(
        lua: &Lua,
        display: &Rc<RefCell<DisplayState>>,
        interact: &Rc<RefCell<InteractState>>,
    ) {
        let globals = lua.globals();
        let display_table = lua.create_table();
        let interact_table = lua.create_table();

        reg(lua, &display_table, "set_cell", {
            let d = display.clone();
            move |_, (row, col, name): (i64, i64, String)| {
                let color = parse_color(&name)?;
                let (row, col) = cell_index(row, col)?;
                d.borrow_mut().grid[row][col] = color;
                Ok(())
            }
        });

        reg(lua, &display_table, "get_cell", {
            let d = display.clone();
            move |_, (row, col): (i64, i64)| {
                let (row, col) = cell_index(row, col)?;
                Ok(d.borrow().grid[row][col].name())
            }
        });

        reg(lua, &display_table, "fill", {
            let d = display.clone();
            move |_, name: String| {
                d.borrow_mut().grid = [[parse_color(&name)?; GRID]; GRID];
                Ok(())
            }
        });

        reg(lua, &display_table, "clear", {
            let d = display.clone();
            move |_, ()| {
                d.borrow_mut().grid = [[Colors::Midnight; GRID]; GRID];
                Ok(())
            }
        });

        reg(lua, &display_table, "set_text", {
            let d = display.clone();
            move |_, (text, name): (String, String)| {
                d.borrow_mut().text = (text, parse_color(&name)?);
                Ok(())
            }
        });

        reg(lua, &display_table, "get_text", {
            let d = display.clone();
            move |_, ()| {
                let (text, color) = &d.borrow().text;
                Ok((text.clone(), color.name()))
            }
        });

        reg(lua, &interact_table, "take_cell", {
            let i = interact.clone();
            move |_, (row, col): (i64, i64)| {
                let (row, col) = cell_index(row, col)?;
                Ok(i.borrow_mut().take_cell(row, col))
            }
        });

        reg(lua, &interact_table, "take_text", {
            let i = interact.clone();
            move |_, ()| Ok(i.borrow_mut().take_text())
        });

        reg(lua, &interact_table, "take_key", {
            let i = interact.clone();
            move |_, key: String| {
                // Unknown key: report nil rather than erroring, so
                // scripts can probe keys defensively.
                Ok(i.borrow_mut()
                    .take_key(&key)
                    .map(Value::Boolean)
                    .unwrap_or(Value::Nil))
            }
        });

        globals
            .set("display", display_table)
            .expect("globals writable");
        globals
            .set("interact", interact_table)
            .expect("globals writable");
    }
}

/// Register one API function on a table. Binding is static and the
/// tables are fresh, so failures here are unreachable.
fn reg<F, A, R>(lua: &Lua, table: &Table, name: &str, f: F)
where
    F: Fn(&Lua, A) -> luaur::Result<R> + MaybeSend + 'static,
    A: FromLuaMulti,
    R: IntoLuaMulti,
{
    let f = lua.create_function(f).expect("static API binds");
    table.set(name, f).expect("fresh table is writable");
}

/// Parse a color name written in a script, surfacing bad names as Lua errors.
fn parse_color(name: &str) -> luaur::Result<Colors> {
    Colors::from_name(name).ok_or_else(|| luaur::Error::runtime(format!("unknown color '{name}'")))
}

/// Validate 0-based cell indices coming from Lua, surfacing out-of-range
/// values as Lua errors.
fn cell_index(row: i64, col: i64) -> luaur::Result<(usize, usize)> {
    let in_range = |v: i64| (0..GRID as i64).contains(&v);
    if in_range(row) && in_range(col) {
        Ok((row as usize, col as usize))
    } else {
        Err(luaur::Error::runtime(format!(
            "cell ({row}, {col}) out of range 0..{}",
            GRID - 1
        )))
    }
}

#[cfg(test)]
impl ScriptHost {
    fn exec(&mut self, source: &str) -> luaur::Result<()> {
        self.lua.load(source).exec()
    }

    fn global_bool(&self, name: &str) -> bool {
        self.lua.globals().get(name).expect("bool global")
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn script_writes_display() {
        let mut host = ScriptHost::new();
        host.exec(
            r#"
            display.fill("Terracotta")
            display.set_cell(2, 3, "Peach")
            display.set_text("hi", "Orange")
            "#,
        )
        .unwrap();

        let d = host.display();
        assert!(matches!(d.grid[0][0], Colors::Terracotta));
        assert!(matches!(d.grid[2][3], Colors::Peach));
        assert!(matches!(d.grid[0][1], Colors::Terracotta));
        assert_eq!(d.text.0, "hi");
        assert_eq!(d.text.1.name(), "Orange");
    }

    #[test]
    fn take_reads_and_resets() {
        let mut host = ScriptHost::new();
        {
            let mut i = host.interact_mut();
            i.w = true;
            i.grid[1][1] = true;
            i.text = true;
        }

        host.exec(
            r#"
            first_w = interact.take_key("w")
            second_w = interact.take_key("w")
            unknown = interact.take_key("x")
            cell = interact.take_cell(1, 1)
            cell_again = interact.take_cell(1, 1)
            text = interact.take_text()
            "#,
        )
        .unwrap();

        assert!(host.global_bool("first_w"));
        assert!(!host.global_bool("second_w"));
        assert!(host.global_bool("cell"));
        assert!(!host.global_bool("cell_again"));
        assert!(host.global_bool("text"));
        assert_eq!(
            host.lua.globals().get::<Value>("unknown").unwrap(),
            Value::Nil
        );
    }

    #[test]
    fn bad_arguments_surface_as_lua_errors() {
        let mut host = ScriptHost::new();
        assert!(host.exec("display.set_cell(0, 0, \"Purple\")").is_err());
        assert!(host.exec("display.set_cell(9, 0, \"Red\")").is_err());
        // Bad args must not corrupt state: the grid stays Midnight.
        assert!(matches!(host.display().grid[0][0], Colors::Midnight));
    }

    /// The shipped demo script must run cleanly for many frames,
    /// including input latching.
    #[test]
    fn default_script_runs_cleanly_for_many_frames() {
        let source = fs::read_to_string(DEFAULT_SCRIPT).expect("script.lua exists");
        let mut host = ScriptHost::new();
        for frame in 0..300 {
            {
                let mut i = host.interact_mut();
                // Move and paint over the run so clicks, keys, and the
                // bar all get exercised.
                if frame % 40 == 0 {
                    i.d = true;
                }
                if frame == 150 {
                    i.grid[3][3] = true;
                    i.text = true;
                }
                if frame % 7 == 0 {
                    i.grid[2][5] = true;
                }
            }
            host.exec(&source)
                .unwrap_or_else(|e| panic!("frame {frame}: {e}"));
        }
        // The demo state must exist after all that.
        assert_ne!(
            host.lua.globals().get::<Value>("cursor").unwrap(),
            Value::Nil
        );
    }

    /// WASD must map to absolute screen directions: D = one column
    /// right, W = one row up, for the cursor.
    #[test]
    fn wasd_moves_in_absolute_screen_directions() {
        use luaur::Table;

        let source = fs::read_to_string(DEFAULT_SCRIPT).expect("script.lua exists");
        let mut host = ScriptHost::new();

        let cursor = |host: &ScriptHost| {
            let cursor = host.lua.globals().get::<Table>("cursor").unwrap();
            (cursor.get::<i64>(1).unwrap(), cursor.get::<i64>(2).unwrap())
        };

        // D = right one column.
        host.interact_mut().d = true;
        host.exec(&source).unwrap();
        assert_eq!(cursor(&host), (3, 4));

        // W = up one row, regardless of which way we just moved.
        host.interact_mut().w = true;
        host.exec(&source).unwrap();
        assert_eq!(cursor(&host), (2, 4));
    }
}
