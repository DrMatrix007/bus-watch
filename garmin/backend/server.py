import argparse
import json
import re
import sqlite3
import time
import urllib.request
from contextlib import closing
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlencode, urlparse

CURLBUS = "https://curlbus.app"
CODE = re.compile(r"[2-9a-hjkmnp-z]{10}")
STOP_ID = re.compile(r"[0-9]{1,8}")
MAX_BODY_BYTES = 4096
MAX_FAVORITES = 10
MAX_CODES = 10000


def fetch_json(path):
    request = urllib.request.Request(CURLBUS + path, headers={"Accept": "application/json"})
    with urllib.request.urlopen(request, timeout=10) as response:
        return json.load(response)


def preferred_name(name):
    return name.get("EN") or name.get("HE")


def destination_name(visit):
    route = (visit.get("static_info") or {}).get("route") or {}
    name = (route.get("destination") or {}).get("name") or {}
    return preferred_name(name) or ""


def stops_payload(lat, lon):
    query = urlencode({"lat": lat, "lon": lon, "radius": 500})
    return {"stops": [
        {"id": str(item["code"]), "name": preferred_name(item["name"]), "distance_m": int(item["distance"])}
        for item in fetch_json("/nearby?" + query)[:10]
    ]}


def arrivals_payload(stop):
    data = fetch_json("/" + stop)
    if "errors" in data:
        raise ValueError("curlbus reported errors")
    now = datetime.now(timezone.utc)
    visits = sorted(data.get("visits", {}).get(stop, []), key=lambda v: datetime.fromisoformat(v["eta"]))
    return {"arrivals": [
        {
            "line": visit["line_name"],
            "dest": destination_name(visit),
            "eta_min": max(0, int((datetime.fromisoformat(visit["eta"]) - now).total_seconds() // 60)),
        }
        for visit in visits[:10]
    ]}


def valid_favorites(body):
    try:
        data = json.loads(body)
    except ValueError:
        return None
    favorites = data.get("favorites") if isinstance(data, dict) else None
    if not isinstance(favorites, list) or len(favorites) > MAX_FAVORITES:
        return None
    cleaned = []
    for item in favorites:
        if not isinstance(item, dict):
            return None
        fav_id, name = item.get("id"), item.get("name")
        if not (isinstance(fav_id, str) and STOP_ID.fullmatch(fav_id) and isinstance(name, str) and 1 <= len(name) <= 80):
            return None
        cleaned.append({"id": fav_id, "name": name})
    return cleaned


class Handler(BaseHTTPRequestHandler):

    def log_message(self, format, *args):
        return

    def do_GET(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        if url.path == "/stops":
            self.stops(query)
        elif url.path == "/arrivals":
            self.arrivals(query)
        elif url.path == "/favorites":
            self.get_favorites(query)
        else:
            self.reply(404, {"error": "not_found"})

    def do_PUT(self):
        url = urlparse(self.path)
        if url.path == "/favorites":
            self.put_favorites(parse_qs(url.query))
        else:
            self.reply(404, {"error": "not_found"})

    def stops(self, query):
        try:
            lat = float(query["lat"][0])
            lon = float(query["lon"][0])
        except (KeyError, ValueError):
            self.reply(400, {"error": "bad_request"})
            return
        try:
            payload = stops_payload(lat, lon)
        except Exception:
            self.reply(502, {"error": "upstream_unavailable"})
            return
        self.reply(200, payload)

    def arrivals(self, query):
        stop = query.get("stop", [""])[0]
        if not STOP_ID.fullmatch(stop):
            self.reply(400, {"error": "bad_request"})
            return
        try:
            payload = arrivals_payload(stop)
        except Exception:
            self.reply(502, {"error": "upstream_unavailable"})
            return
        self.reply(200, payload)

    def get_favorites(self, query):
        code = query.get("code", [""])[0]
        if not CODE.fullmatch(code):
            self.reply(400, {"error": "bad_request"})
            return
        with closing(sqlite3.connect(self.server.db_path)) as db:
            row = db.execute("SELECT body FROM favorites WHERE code = ?", (code,)).fetchone()
        if row is None:
            self.reply(404, {"error": "not_found"})
        else:
            self.reply(200, {"favorites": json.loads(row[0])})

    def put_favorites(self, query):
        code = query.get("code", [""])[0]
        length = self.headers.get("Content-Length", "")
        favorites = None
        if length.isascii() and length.isdigit() and int(length) <= MAX_BODY_BYTES:
            favorites = valid_favorites(self.rfile.read(int(length)))
        if not CODE.fullmatch(code) or favorites is None:
            self.reply(400, {"error": "bad_request"})
            return
        with closing(sqlite3.connect(self.server.db_path)) as db, db:
            known = db.execute("SELECT 1 FROM favorites WHERE code = ?", (code,)).fetchone()
            if known is None and db.execute("SELECT COUNT(*) FROM favorites").fetchone()[0] >= MAX_CODES:
                self.reply(503, {"error": "full"})
                return
            db.execute(
                "INSERT OR REPLACE INTO favorites (code, body, updated_at) VALUES (?, ?, ?)",
                (code, json.dumps(favorites), int(time.time())),
            )
        self.send_response(204)
        self.end_headers()

    def reply(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def make_server(db_path, port):
    with closing(sqlite3.connect(db_path)) as db, db:
        db.execute("CREATE TABLE IF NOT EXISTS favorites (code TEXT PRIMARY KEY, body TEXT, updated_at INTEGER)")
    httpd = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    httpd.db_path = db_path
    return httpd


def main():
    parser = argparse.ArgumentParser(description="Bus Watch backend")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--db", default="favorites.db")
    args = parser.parse_args()
    httpd = make_server(args.db, args.port)
    print("backend listening on http://127.0.0.1:%d" % httpd.server_address[1], flush=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()
