//! Luau scripting bridge.
//!
//! Owns the game state and exposes it to a Luau script — `script.lua`
//! by default, or a file chosen via the OS dialog (E key) — through
//! two global tables:
//!
//! - `display` writes to the [`DisplayState`] the renderer reads.
//! - `interact` reads-and-resets ("takes") the [`InteractState`] flags
//!   the input poller latches each frame.
//!
//! The script is re-read and re-executed every frame, so edits hot-reload.
//! The Lua state itself persists across frames, so the script can keep
//! values in its own globals.

use std::cell::{Ref, RefCell, RefMut};
use std::fs;
use std::rc::Rc;

use luaur::{Lua, Value};

use crate::display::{DisplayState, GRID};
use crate::interact::InteractState;
use crate::palette::Colors;

const DEFAULT_SCRIPT: &str = "script.lua";

pub struct ScriptHost {
    lua: Lua,
    /// File the script is (re)loaded from each frame; "script.lua" by
    /// default, replaceable at runtime via the OS file dialog (E key).
    script_path: String,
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
        let lua = Lua::new();
        Self::bind_api(&lua, &display, &interact);
        Self {
            lua,
            script_path: DEFAULT_SCRIPT.to_string(),
            display,
            interact,
            last_error: None,
        }
    }

    /// Open an OS file dialog and, if a file is picked, switch to it.
    /// The Lua state is rebuilt so the new script starts with clean
    /// globals. Blocks until the dialog closes.
    pub fn pick_script(&mut self) {
        if let Some(path) = rfd::FileDialog::new()
            .set_title("Select script")
            .add_filter("Luau script", &["lua"])
            .pick_file()
        {
            let path = path.display().to_string();
            let lua = Lua::new();
            Self::bind_api(&lua, &self.display, &self.interact);
            self.lua = lua;
            self.script_path = path;
            self.last_error = None;
        }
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

        let d = display.clone();
        display_table
            .set(
                "set_cell",
                lua.create_function(move |_, (row, col, name): (i64, i64, String)| {
                    let color = parse_color(&name)?;
                    let mut d = d.borrow_mut();
                    let (row, col) = cell_index(row, col)?;
                    d.grid[row][col] = color;
                    Ok(())
                })
                .expect("set_cell binds statically"),
            )
            .expect("fresh table is writable");

        let d = display.clone();
        display_table
            .set(
                "get_cell",
                lua.create_function(move |_, (row, col): (i64, i64)| {
                    let d = d.borrow();
                    let (row, col) = cell_index(row, col)?;
                    Ok(d.grid[row][col].name())
                })
                .expect("get_cell binds statically"),
            )
            .expect("fresh table is writable");

        let d = display.clone();
        display_table
            .set(
                "fill",
                lua.create_function(move |_, name: String| {
                    let color = parse_color(&name)?;
                    let mut d = d.borrow_mut();
                    d.grid = [[color; GRID]; GRID];
                    Ok(())
                })
                .expect("fill binds statically"),
            )
            .expect("fresh table is writable");

        let d = display.clone();
        display_table
            .set(
                "clear",
                lua.create_function(move |_, ()| {
                    let mut d = d.borrow_mut();
                    d.grid = [[Colors::Midnight; GRID]; GRID];
                    Ok(())
                })
                .expect("clear binds statically"),
            )
            .expect("fresh table is writable");

        let d = display.clone();
        display_table
            .set(
                "set_text",
                lua.create_function(move |_, (text, name): (String, String)| {
                    let color = parse_color(&name)?;
                    let mut d = d.borrow_mut();
                    d.text = (text, color);
                    Ok(())
                })
                .expect("set_text binds statically"),
            )
            .expect("fresh table is writable");

        let d = display.clone();
        display_table
            .set(
                "get_text",
                lua.create_function(move |_, ()| {
                    let d = d.borrow();
                    let (text, color) = &d.text;
                    Ok((text.clone(), color.name()))
                })
                .expect("get_text binds statically"),
            )
            .expect("fresh table is writable");

        let i = interact.clone();
        interact_table
            .set(
                "take_cell",
                lua.create_function(move |_, (row, col): (i64, i64)| {
                    let (row, col) = cell_index(row, col)?;
                    let mut i = i.borrow_mut();
                    Ok(i.take_cell(row, col))
                })
                .expect("take_cell binds statically"),
            )
            .expect("fresh table is writable");

        let i = interact.clone();
        interact_table
            .set(
                "take_text",
                lua.create_function(move |_, ()| {
                    let mut i = i.borrow_mut();
                    Ok(i.take_text())
                })
                .expect("take_text binds statically"),
            )
            .expect("fresh table is writable");

        let i = interact.clone();
        interact_table
            .set(
                "take_key",
                lua.create_function(move |_, key: String| {
                    let mut i = i.borrow_mut();
                    // Unknown key: report nil rather than erroring, so
                    // scripts can probe keys defensively.
                    Ok(i.take_key(&key).map(Value::Boolean).unwrap_or(Value::Nil))
                })
                .expect("take_key binds statically"),
            )
            .expect("fresh table is writable");

        globals.set("display", display_table).expect("globals writable");
        globals.set("interact", interact_table).expect("globals writable");
    }

    /// Input polling mutates `InteractState` outside of the script.
    pub fn interact_mut(&mut self) -> RefMut<'_, InteractState> {
        self.interact.borrow_mut()
    }

    /// Read-only access for the renderer.
    pub fn display(&self) -> Ref<'_, DisplayState> {
        self.display.borrow()
    }

    /// Load and execute `script.lua` once. A missing file is fine (the
    /// display just keeps its current state); a broken script reports
    /// once per distinct error.
    pub fn run(&mut self) {
        let Ok(source) = fs::read_to_string(&self.script_path) else {
            return;
        };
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
}

/// Parse a color name written in a script, surfacing bad names as Lua errors.
fn parse_color(name: &str) -> Result<Colors, luaur::Error> {
    Colors::from_name(name)
        .ok_or_else(|| luaur::Error::runtime(format!("unknown color '{name}'")))
}

/// Validate 0-based cell indices coming from Lua, surfacing out-of-range
/// values as Lua errors.
fn cell_index(row: i64, col: i64) -> Result<(usize, usize), luaur::Error> {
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
    fn exec(&mut self, source: &str) -> Result<(), luaur::Error> {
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
        assert!(host
            .exec("display.set_cell(0, 0, \"Purple\")")
            .is_err());
        assert!(host.exec("display.set_cell(9, 0, \"Red\")").is_err());
        // Bad args must not corrupt state: the grid stays Midnight.
        assert!(matches!(host.display().grid[0][0], Colors::Midnight));
    }
}
