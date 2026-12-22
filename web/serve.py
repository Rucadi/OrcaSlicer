"""Serve the compiled browser app locally. All slicing happens in the tab."""
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(dist), **kwargs)

    def end_headers(self):
        # SharedArrayBuffer for Emscripten pthreads.
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()

    def send_head(self):
        if self.path == "/":
            self.send_response(302)
            self.send_header("Location", "/slicer/")
            self.end_headers()
            return None
        return super().send_head()


if __name__ == "__main__":
    dist = Path(__file__).resolve().parent / "dist"
    if not (dist / "slicer/index.html").is_file():
        sys.exit("Run the web build first.")
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8873
    with ThreadingHTTPServer(("127.0.0.1", port), Handler) as server:
        print(f"http://127.0.0.1:{port}/slicer/", flush=True)
        server.serve_forever()
