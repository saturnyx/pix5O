"use strict";

// The app is mounted at <site>/pix5O/ (project pages always include
// the repo name, on saturnyx.github.io and custom domains alike);
// any path after that names a game script:
//   /pix5O/        -> ""      (embedded script.lua, no fetch)
//   /pix5O/snake   -> "snake" (games/snake.lua from the repo)
var APP_PATH = "/pix5O";

function page_script_name() {
    var path = window.location.pathname;
    if (path === APP_PATH || !path.startsWith(APP_PATH + "/")) {
        return "";
    }
    var last = path
        .slice(APP_PATH.length + 1)
        .split("/")
        .filter(Boolean)
        .pop();
    if (last === undefined || /\.(html?|js|wasm)$/i.test(last)) {
        return "";
    }
    try {
        return decodeURIComponent(last);
    } catch (e) {
        return last;
    }
}

// Plugin for gl.js: expose the parsed script name to Rust through the
// `env` import pix50_page_script_name(ptr, max_len) -> length.
// wasm_memory is the instantiated module's memory, set up by gl.js.
// name/version keep gl.js's plugin check quiet; the matching Rust
// export is pix50_web_crate_version().
miniquad_add_plugin({
    name: "pix50_web",
    version: 1,
    register_plugin: function (importObject) {
        importObject.env.pix50_page_script_name = function (ptr, max_len) {
            var bytes = new TextEncoder().encode(page_script_name());
            if (bytes.length === 0 || bytes.length > max_len) {
                return 0;
            }
            new Uint8Array(wasm_memory.buffer).set(bytes, ptr);
            return bytes.length;
        };
    },
});

// Entry point: load the wasm built from this crate by build-web.sh.
load("pix5O.wasm");
