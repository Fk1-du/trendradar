# coding=utf-8
"""本地 webhook 接收器：验证推送链路是否真的把消息发出去了。

监听 127.0.0.1:8799，把每次 POST 的 body 追加写进 catch/ 目录，
文件名带时间戳，方便看真实推送内容长什么样。
"""
import json
import sys
from datetime import datetime
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

OUT = Path(__file__).with_name("catch")
OUT.mkdir(exist_ok=True)


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):  # noqa: N802
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length)
        ts = datetime.now().strftime("%Y%m%d-%H%M%S")
        path = OUT / f"push-{ts}.json"
        path.write_bytes(body)
        try:
            parsed = json.loads(body.decode("utf-8"))
            title = parsed.get("title", "")
            content_len = len(parsed.get("content", ""))
        except Exception:
            title, content_len = "<非 JSON>", len(body)
        print(f"[catch] {ts} 收到 {len(body)} 字节 | title={title!r} content={content_len} 字符")
        sys.stdout.flush()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(b'{"code":200,"ok":true}')

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8799
    print(f"[catch] listening on http://127.0.0.1:{port}")
    sys.stdout.flush()
    HTTPServer(("127.0.0.1", port), Handler).serve_forever()
