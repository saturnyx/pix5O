#!/usr/bin/env python3
"""Static server for the web build with an index.html fallback.

`python3 -m http.server` 404s on URLs like /snake, but the page URL is
how a game script is chosen on web; so any request that misses a real
file and names no file at all is answered with index.html, and
main.js reads the script name from the URL the browser shows.

It also proxies /proxy/<name> to the repo's game scripts: Codeberg
sends no CORS header on its raw endpoints, so the browser cannot fetch
them itself, but a server-side request has no such restriction.

Usage: python3 web/serve.py DIST [PORT]
"""
import http.server
import re
import sys
import urllib.request
from pathlib import Path

dist = Path(sys.argv[1] if len(sys.argv) > 1 else "dist").resolve()
port = int(sys.argv[2]) if len(sys.argv) > 2 else 8000

GAMES_RAW = "https://codeberg.org/saturnyx/pix5O/raw/branch/master/games"


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(dist), **kwargs)

    def do_GET(self):
        proxy = re.fullmatch(r"/proxy/([A-Za-z0-9_-]+)", self.path.split("?")[0])
        if proxy:
            self.send_proxy(proxy.group(1))
            return
        super().do_GET()

    def send_proxy(self, name):
        url = f"{GAMES_RAW}/{name}.lua"
        try:
            with urllib.request.urlopen(url, timeout=15) as upstream:
                data = upstream.read()
        except Exception as e:
            self.send_error(502, f"upstream {url} failed: {e}")
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def send_head(self):
        target = Path(self.translate_path(self.path))
        last = self.path.rstrip("/").rsplit("/", 1)[-1]
        # Page routes ("/", "/snake") get the app; missing assets
        # (anything naming a file, like /gl.js) still 404 properly.
        if not target.exists() and "." not in last:
            self.path = "/index.html"
        return super().send_head()


if __name__ == "__main__":
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"serving {dist} on http://localhost:{port}")
    server.serve_forever()
