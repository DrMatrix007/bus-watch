import json
import threading
import urllib.error
import urllib.request

import pytest

from server import make_server


@pytest.fixture
def base():
    httpd = make_server(0)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    yield "http://127.0.0.1:%d" % httpd.server_address[1]
    httpd.shutdown()
    httpd.server_close()


def call(base, method, path):
    request = urllib.request.Request(base + path, method=method)
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            return response.status, json.loads(response.read())
    except urllib.error.HTTPError as error:
        return error.code, json.loads(error.read())


def scenario(base, name):
    assert call(base, "POST", "/__scenario/" + name)[0] == 200


def test_normal_stops(base):
    status, body = call(base, "GET", "/stops?lat=32.0839&lon=34.7982")
    assert status == 200
    assert len(body["stops"]) >= 5


def test_normal_arrivals_per_stop_and_fallback(base):
    status, body = call(base, "GET", "/arrivals?stop=21345")
    assert status == 200
    assert len(body["arrivals"]) == 8
    assert call(base, "GET", "/arrivals?stop=21350") == (200, {"arrivals": []})
    status, body = call(base, "GET", "/arrivals?stop=99999")
    assert status == 200
    assert body["arrivals"][0]["line"] == "1"


def test_empty_scenario(base):
    scenario(base, "empty")
    assert call(base, "GET", "/stops") == (200, {"stops": []})


def test_error_scenario(base):
    scenario(base, "error")
    assert call(base, "GET", "/stops")[0] == 500
    assert call(base, "GET", "/arrivals?stop=21345")[0] == 500


def test_oversized_scenario(base):
    scenario(base, "oversized")
    status, body = call(base, "GET", "/stops")
    assert status == 200
    assert len(json.dumps(body)) >= 40000


def test_slow_scenario(base):
    scenario(base, "slow")
    status, body = call(base, "GET", "/stops")
    assert status == 200
    assert len(body["stops"]) >= 5


def test_unknown_scenario_is_404(base):
    assert call(base, "POST", "/__scenario/nope")[0] == 404
    assert call(base, "POST", "/__scenario/..")[0] == 404


def test_reset_returns_to_normal(base):
    scenario(base, "error")
    assert call(base, "POST", "/__reset") == (200, {"scenario": "normal"})
    assert call(base, "GET", "/stops")[0] == 200


def test_status_reports_scenario_and_requests(base):
    scenario(base, "empty")
    call(base, "GET", "/stops")
    status, body = call(base, "GET", "/__status")
    assert status == 200
    assert body["scenario"] == "empty"
    assert body["requests"][-1]["path"] == "/stops"
    assert body["requests"][-1]["status"] == 200


def test_favorites_served_per_scenario(base):
    assert call(base, "GET", "/favorites")[0] == 404
    scenario(base, "synced")
    status, body = call(base, "GET", "/favorites")
    assert status == 200
    assert [item["id"] for item in body["favorites"]] == ["21350", "30001"]
    scenario(base, "synced_empty")
    assert call(base, "GET", "/favorites") == (200, {"favorites": []})
    scenario(base, "normal")
    assert call(base, "GET", "/favorites")[0] == 404
    scenario(base, "error")
    assert call(base, "GET", "/favorites")[0] == 500
