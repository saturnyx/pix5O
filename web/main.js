"use strict";

// Game script name encoded in the page URL: the last non-empty path
// segment, unless it looks like the page itself
// (e.g. domain.com/pix5O/snake -> "snake", domain.com/pix5O/ -> "").
function page_script_name() {
    var segments = window.location.pathname.split("/").filter(Boolean);
    var last = segments[segments.length - 1];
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
