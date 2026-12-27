#!/usr/bin/env python3
"""Serve builds/web, and docs/ at /docs, including /docs/technical. Godot's web build needs these headers for its threads and timers."""
import http.server
import os
import sys
from urllib.parse import unquote, urlparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "builds", "web")
DOCS = os.path.join(ROOT, "docs")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 7464


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".js": "text/javascript",
        ".css": "text/css",
        ".svg": "image/svg+xml",
        ".html": "text/html",
    }

    def translate_path(self, path):
        clean = unquote(urlparse(path).path)
        if clean == "/docs" or clean.startswith("/docs/"):
            rel = clean[5:].lstrip("/") or "index.html"
            full = os.path.normpath(os.path.join(DOCS, rel))
            if full == DOCS or full.startswith(DOCS + os.sep):
                if os.path.isdir(full):
                    index = os.path.join(full, "index.html")
                    if os.path.isfile(index):
                        return index
                return full
            return DOCS
        self.directory = GAME
        return super().translate_path(path)

    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


if __name__ == "__main__":
    http.server.ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
