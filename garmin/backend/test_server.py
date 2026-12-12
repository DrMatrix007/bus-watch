import json
import socket
import sqlite3
import threading
import urllib.error
import urllib.request
from contextlib import closing
from datetime import datetime, timedelta, timezone

import pytest

import server
from server import make_server

CODE = "k7m2p9x4qr"


class Upstream:
    def __init__(self):
        self.paths = []
        self.response = None
        self.error = None

    def __call__(self, path):
        self.paths.append(path)
        if self.error:
            raise self.error
        return self.response


@pytest.fixture
def upstream(monkeypatch):
    fake = Upstream()
    monkeypatch.setattr(server, "fetch_json", fake)
    return fake


@pytest.fixture
def db_path(tmp_path):
    return str(tmp_path / "favorites.db")


def start(db_path):
    httpd = make_server(db_path, 0)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd


def stop(httpd):
    httpd.shutdown()
    httpd.server_close()


@pytest.fixture
def base(db_path):
    httpd = start(db_path)
    yield "http://127.0.0.1:%d" % httpd.server_address[1]
    stop(httpd)


def call(base, method, path, data=None):
    if isinstance(data, (dict, list)):
        data = json.dumps(data).encode()
    request = urllib.request.Request(base + path, method=method, data=data)
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as error:
        raw = error.read()
        return error.code, json.loads(raw) if raw else None


def put(base, code, body):
    return call(base, "PUT", "/favorites?code=" + code, body)[0]


def eta(minutes, seconds=0):
    return (datetime.now(timezone.utc) + timedelta(minutes=minutes, seconds=seconds)).isoformat()


def visit(line, when, dest_name=None):
    return {
        "line_name": line,
        "eta": when,
        "static_info": {"route": {"destination": {"name": dest_name or {"EN": "Dest " + line}}}},
    }


def test_stops_shaping(base, upstream):
    upstream.response = [
        {"code": 1000 + i, "name": {"EN": "Stop %d" % i, "HE": "עצירה"}, "distance": 10.9 + i}
        for i in range(12)
    ]
    upstream.response[0]["name"] = {"HE": "עברית"}
    status, body = call(base, "GET", "/stops?lat=32.08&lon=34.79")
    assert status == 200
    assert len(body["stops"]) == 10
    assert body["stops"][0] == {"id": "1000", "name": "עברית", "distance_m": 10}
    assert body["stops"][1] == {"id": "1001", "name": "Stop 1", "distance_m": 11}
    assert all(isinstance(stop["distance_m"], int) for stop in body["stops"])
    assert "lat=32.08" in upstream.paths[0]
    assert "lon=34.79" in upstream.paths[0]
    assert "radius=500" in upstream.paths[0]


@pytest.mark.parametrize("query", ["", "?lat=32.08", "?lon=34.79", "?lat=abc&lon=34.79", "?lat=32.08&lon=x"])
def test_stops_bad_coordinates(base, upstream, query):
    assert call(base, "GET", "/stops" + query)[0] == 400
    assert upstream.paths == []


def test_stops_upstream_failures(base, upstream):
    upstream.error = OSError("down")
    assert call(base, "GET", "/stops?lat=1&lon=2") == (502, {"error": "upstream_unavailable"})
    upstream.error = urllib.error.HTTPError("u", 500, "err", {}, None)
    assert call(base, "GET", "/stops?lat=1&lon=2")[0] == 502
    upstream.error = None
    upstream.response = "not a list of stops"
    assert call(base, "GET", "/stops?lat=1&lon=2")[0] == 502
    upstream.response = {"unexpected": True}
    assert call(base, "GET", "/stops?lat=1&lon=2")[0] == 502


def test_arrivals_sorted_limited_floored(base, upstream):
    visits = [visit(str(n), eta(n, 30)) for n in range(15, 0, -1)]
    visits.append(visit("past", eta(-5)))
    upstream.response = {"visits": {"21345": visits}}
    status, body = call(base, "GET", "/arrivals?stop=21345")
    assert status == 200
    assert upstream.paths == ["/21345"]
    arrivals = body["arrivals"]
    assert len(arrivals) == 10
    assert [a["line"] for a in arrivals] == ["past"] + [str(n) for n in range(1, 10)]
    assert arrivals[0]["eta_min"] == 0
    assert [a["eta_min"] for a in arrivals[1:]] == list(range(1, 10))
    assert arrivals[1]["dest"] == "Dest 1"


def test_arrivals_destination_falls_back_to_hebrew(base, upstream):
    upstream.response = {"visits": {"5": [visit("9", eta(3, 30), {"HE": "תל אביב"})]}}
    assert call(base, "GET", "/arrivals?stop=5")[1]["arrivals"][0]["dest"] == "תל אביב"


def test_arrivals_missing_destination_data_gives_empty_dest(base, upstream):
    no_static_info = {"line_name": "7", "eta": eta(1, 30)}
    no_names = visit("8", eta(2, 30), {"FR": "Tel Aviv"})
    upstream.response = {"visits": {"5": [no_static_info, no_names]}}
    status, body = call(base, "GET", "/arrivals?stop=5")
    assert status == 200
    assert [(a["line"], a["dest"]) for a in body["arrivals"]] == [("7", ""), ("8", "")]


def test_arrivals_no_visits(base, upstream):
    upstream.response = {"visits": {}}
    assert call(base, "GET", "/arrivals?stop=5") == (200, {"arrivals": []})


@pytest.mark.parametrize("query", ["?stop=abc", "?stop=", "", "?stop=123456789"])
def test_arrivals_bad_stop_does_not_call_curlbus(base, upstream, query):
    assert call(base, "GET", "/arrivals" + query)[0] == 400
    assert upstream.paths == []


def test_arrivals_upstream_failures(base, upstream):
    upstream.response = {"errors": ["no such stop"]}
    assert call(base, "GET", "/arrivals?stop=5") == (502, {"error": "upstream_unavailable"})
    upstream.response = None
    upstream.error = OSError("down")
    assert call(base, "GET", "/arrivals?stop=5")[0] == 502


def test_favorites_round_trip(base):
    first = [{"id": "123", "name": "Home"}, {"id": "456", "name": "עבודה"}]
    assert put(base, CODE, {"favorites": first}) == 204
    assert call(base, "GET", "/favorites?code=" + CODE) == (200, {"favorites": first})
    second = [{"id": "789", "name": "Gym"}]
    assert put(base, CODE, {"favorites": second}) == 204
    assert call(base, "GET", "/favorites?code=" + CODE) == (200, {"favorites": second})


def test_favorites_extra_fields_dropped(base):
    body = {"favorites": [{"id": "123", "name": "Home", "extra": 1}], "other": 2}
    assert put(base, CODE, body) == 204
    assert call(base, "GET", "/favorites?code=" + CODE)[1] == {"favorites": [{"id": "123", "name": "Home"}]}


def test_favorites_empty_list(base):
    assert put(base, CODE, {"favorites": []}) == 204
    assert call(base, "GET", "/favorites?code=" + CODE) == (200, {"favorites": []})


def test_favorites_unknown_code(base):
    assert call(base, "GET", "/favorites?code=" + CODE) == (404, {"error": "not_found"})


def test_favorites_survive_restart(db_path):
    favorites = [{"id": "123", "name": "Home"}]
    httpd = start(db_path)
    assert put("http://127.0.0.1:%d" % httpd.server_address[1], CODE, {"favorites": favorites}) == 204
    stop(httpd)
    httpd = start(db_path)
    try:
        url = "http://127.0.0.1:%d" % httpd.server_address[1]
        assert call(url, "GET", "/favorites?code=" + CODE) == (200, {"favorites": favorites})
    finally:
        stop(httpd)


def test_favorites_limits_accepted(base):
    items = [{"id": str(i), "name": "n" * 80} for i in range(10)]
    assert put(base, CODE, {"favorites": items}) == 204
    assert call(base, "GET", "/favorites?code=" + CODE) == (200, {"favorites": items})


BAD_CODES = ["K7M2P9X4QR", "k7m2-9x4qr", "k7m2p9x4q", "k7m2p9x4qrz", "k7m2p9x4q0", "k7m2p9x4q1", "k7m2p9x4qi", "k7m2p9x4ql", "k7m2p9x4qo"]


@pytest.mark.parametrize("code", BAD_CODES)
def test_bad_code_rejected_on_put_and_get(base, code):
    assert put(base, code, {"favorites": []}) == 400
    assert call(base, "GET", "/favorites?code=" + code)[0] == 400


def good(count=1):
    return [{"id": "1", "name": "A"} for _ in range(count)]


BAD_BODIES = [
    b"{not json",
    b"[]",
    b'"text"',
    json.dumps({"favorites": good(11)}).encode(),
    json.dumps({"favorites": [{"id": "abc", "name": "A"}]}).encode(),
    json.dumps({"favorites": [{"id": "1", "name": ""}]}).encode(),
    json.dumps({"favorites": [{"id": "1", "name": "n" * 81}]}).encode(),
    json.dumps({"favorites": [{"id": "1", "name": "A"}], "pad": "x" * 5000}).encode(),
]


@pytest.mark.parametrize("body", BAD_BODIES)
def test_bad_body_rejected_and_nothing_stored(base, body):
    assert put(base, CODE, body) == 400
    assert call(base, "GET", "/favorites?code=" + CODE)[0] == 404


@pytest.mark.parametrize("header", ["Content-Length: -1\r\n", "Content-Length: abc\r\n", ""])
def test_bad_content_length_rejected(base, header):
    port = int(base.rsplit(":", 1)[1])
    with socket.create_connection(("127.0.0.1", port), timeout=5) as conn:
        conn.sendall(("PUT /favorites?code=%s HTTP/1.1\r\nHost: x\r\n%s\r\n" % (CODE, header)).encode())
        assert conn.recv(1024).startswith(b"HTTP/1.0 400")
    assert call(base, "GET", "/favorites?code=" + CODE)[0] == 404


def test_code_cap_blocks_new_codes_only(base, db_path):
    with closing(sqlite3.connect(db_path)) as db, db:
        db.executemany(
            "INSERT INTO favorites (code, body, updated_at) VALUES (?, ?, ?)",
            [("seed%06d" % i, "[]", 0) for i in range(10000)],
        )
        db.execute("INSERT OR REPLACE INTO favorites (code, body, updated_at) VALUES (?, ?, ?)", (CODE, "[]", 0))
        db.execute("DELETE FROM favorites WHERE code = 'seed000000'")
    assert call(base, "PUT", "/favorites?code=" + "abcdefghjk", {"favorites": []}) == (503, {"error": "full"})
    assert put(base, CODE, {"favorites": good()}) == 204
