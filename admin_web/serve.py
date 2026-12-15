from functools import partial
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import webbrowser
root = Path(__file__).resolve().parent / 'build' / 'web'
if not (root / 'main.dart.js').is_file():
    raise SystemExit('Build the web app first.')
class Handler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Frame-Options', 'DENY')
        super().end_headers()
with ThreadingHTTPServer(('127.0.0.1', 8741), partial(Handler, directory=str(root))) as server:
    webbrowser.open('http://127.0.0.1:8741/')
    server.serve_forever()
