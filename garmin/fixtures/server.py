import argparse
import json
import os
import re
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

DATA_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
STOP_ID = re.compile(r"[A-Za-z0-9_-]*")


def scenarios():
    return sorted(name for name in os.listdir(DATA_DIR) if os.path.isdir(os.path.join(DATA_DIR, name)))


def read_json(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def load_meta(scenario):
    path = os.path.join(DATA_DIR, scenario, "meta.json")
    return read_json(path) if os.path.exists(path) else {}


def generated_stops(size):
    stops = []
    while True:
        index = len(stops)
        stops.append({"id": str(10000 + index), "name": "Generated stop %d with a long name" % index, "distance_m": index})
        if len(json.dumps({"stops": stops})) >= size:
            return {"stops": stops}


def stops_payload(scenario, meta):
    if "generate_bytes" in meta:
        return generated_stops(meta["generate_bytes"])
    path = os.path.join(DATA_DIR, scenario, "stops.json")
    return read_json(path) if os.path.exists(path) else None


def arrivals_payload(scenario, stop):
    if not STOP_ID.fullmatch(stop):
        return None
    for name in ("arrivals_%s.json" % stop, "arrivals.json"):
        path = os.path.join(DATA_DIR, scenario, name)
        if os.path.exists(path):
            return read_json(path)
    return None


def favorites_payload(scenario):
    path = os.path.join(DATA_DIR, scenario, "favorites.json")
    return read_json(path) if os.path.exists(path) else None


class Handler(BaseHTTPRequestHandler):

    def log_message(self, format, *args):
        return

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/__status":
            self.reply(200, {"scenario": self.server.scenario, "requests": self.server.log[-50:]})
        elif url.path in ("/stops", "/arrivals", "/favorites"):
            self.serve(url)
        else:
            self.reply(404, {"error": "not_found"})

    def do_POST(self):
        url = urlparse(self.path)
        if url.path == "/__reset":
            self.server.scenario = "normal"
            self.reply(200, {"scenario": "normal"})
        elif url.path.startswith("/__scenario/"):
            name = url.path[len("/__scenario/"):]
            if name not in scenarios():
                self.reply(404, {"error": "unknown_scenario"})
                return
            self.server.scenario = name
            self.reply(200, {"scenario": name})
        else:
            self.reply(404, {"error": "not_found"})

    def serve(self, url):
        scenario = self.server.scenario
        meta = load_meta(scenario)
        if "delay_s" in meta:
            time.sleep(meta["delay_s"])
        if "status" in meta:
            self.reply(meta["status"], {"error": "fixture_error"})
            return
        query = parse_qs(url.query)
        if url.path == "/stops":
            payload = stops_payload(scenario, meta)
        elif url.path == "/favorites":
            payload = favorites_payload(scenario)
        else:
            payload = arrivals_payload(scenario, query.get("stop", [""])[0])
        if payload is None:
            self.reply(404, {"error": "no_fixture"})
        else:
            self.reply(200, payload)

    def reply(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        self.server.log.append({"method": self.command, "path": self.path, "scenario": self.server.scenario, "status": status})
        print("%s %s -> %d (%s)" % (self.command, self.path, status, self.server.scenario), flush=True)


def make_server(port):
    httpd = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    httpd.scenario = "normal"
    httpd.log = []
    return httpd


def main():
    parser = argparse.ArgumentParser(description="Bus Watch fixture server")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    httpd = make_server(args.port)
    print("fixture server listening on http://127.0.0.1:%d" % httpd.server_address[1], flush=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()
