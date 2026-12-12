# Bus Watch (Garmin Connect IQ)

Watch app showing nearby bus stops and live arrivals, with favorite stops. Developed against a closed test loop: Connect IQ simulator, the fixture HTTP server, and scenario runs through the watch-debugger MCP.

## Layout

- `manifest.xml`, `monkey.jungle`, `fixture.jungle`, `live.jungle`: build entry points.
- `source/`: app code shared by every build (stops and arrivals views, delegates, `Fetch`, `Favorites`, `Rows`).
- `source-debug/`: `StateLog` (STATE contract emitter and JSON serializer) and `(:test)` unit tests.
- `source-fixture/Config.mc`: points the app at `http://127.0.0.1:8765` with a fixed position and a 5 s arrivals refresh.
- `source-live/Config.mc`: placeholder live backend with the device position and a 30 s arrivals refresh.
- `fixtures/server.py`: stdlib fixture server. `fixtures/test_server.py`: pytest suite.
- `backend/server.py`: Garmin backend (stops, arrivals, favorites sync).
- `scenarios/*.yaml`: scenario definitions. `goldens/`: reference screenshots.

## Build

Requires the Connect IQ SDK and a developer key (`<developer_key.der>` below).

```
monkeyc -d epix2pro51mm -f monkey.jungle -o bin/BusWatch.prg -y <developer_key.der>
monkeyc -d epix2pro51mm -f fixture.jungle -o bin/BusWatch-fixture.prg -y <developer_key.der>
monkeyc -d epix2pro51mm -f live.jungle -o bin/BusWatch-live.prg -y <developer_key.der>
```

`monkey.jungle` is the default fixture build with debug output. Unit tests run with:

```
monkeyc -d epix2pro51mm -f monkey.jungle --unit-test -o bin/BusWatch-test.prg -y <developer_key.der>
monkeydo bin/BusWatch-test.prg epix2pro51mm -t
```

## Fixture server

```
"C:/Users/ofrih/AppData/Local/Python/pythoncore-3.11-64/python.exe" fixtures/server.py --port 8765
```

Endpoints: `GET /stops`, `GET /arrivals?stop=<id>`, `GET /favorites`. Per-stop arrivals come from `arrivals_<id>.json`, falling back to `arrivals.json`. `GET /favorites` serves `favorites.json` from the current scenario folder under `fixtures/data/` and returns 404 when the file is missing, so `normal` 404s. Control: `POST /__scenario/<name>`, `POST /__reset`, `GET /__status` (current scenario and the last 50 requests). Scenarios are the directories under `fixtures/data/`; behaviour comes from each directory's optional `meta.json` (`status`, `delay_s`, `generate_bytes`).

Run the fixture tests with `python -m pytest fixtures/test_server.py`.

## Usage

- Stops view: favorites first (yellow dot), then nearby stops. UP/DOWN or swipe scroll, START or tap opens a stop, MENU (hold UP) refreshes nearby stops. Favorites stay selectable while nearby stops load or fail.
- Arrivals view: UP/DOWN scroll, START refreshes, MENU toggles the stop as a favorite (saved to `Application.Storage` key `favorites`). Arrivals refresh on a timer; a failed refresh keeps the previous rows and shows the error in red.

## Sync

- The stops view header shows `Sync K7M2P-9X4QR` (uppercase, dash after 5 characters) only when status is `ok`. Loading, empty and error messages take that header line instead.
- Pairing: the watch generates the code on first launch and stores it in `Application.Storage` key `syncCode`. The fixture build uses the fixed code `k7m2p9x4qr`. Type the code into the Flutter app's "Pair watch" dialog.
- The Flutter app is the source of truth. It pushes the whole favorites list on pairing, on every star toggle, and on app launch.
- The watch pulls the list on launch and on MENU in the stops view. A successful pull replaces the watch list, so Flutter always wins.

### Known gaps

- The sync code is only visible in the stops view when status is `ok`.
- The random code path is covered only by a unit test, since the fixture build uses the fixed code.
- A pull racing a quick favorite toggle is accepted: the pulled list may overwrite the toggle.

## Backend

- `GET /stops?lat=&lon=`: nearby stops, up to 10.
- `GET /arrivals?stop=<id>`: up to 10 arrivals.
- `PUT /favorites?code=<code>`: body `{"favorites": [{"id", "name"}]}`. Max 10 items, numeric `id` up to 8 digits, `name` 1 to 80 chars, body max 4096 bytes. Replies 204.
- `GET /favorites?code=<code>`: 200 with the list, 404 if none stored.
- Codes are 10 characters from `23456789abcdefghjkmnpqrstuvwxyz`. The store holds at most 10000 codes; a new code past that returns 503.
- Run: `python garmin/backend/server.py --port 8080 --db garmin/backend/favorites.db`
- Tests: `pytest garmin/backend`
- Local device use: `adb reverse tcp:8080 tcp:8080`
- The live build's BASE_URL is `http://127.0.0.1:8080` until hosting is decided.

## Fixtures

`normal` (6 stops; stop 21345 has 8 arrivals, 21350 has none), `empty`, `error` (HTTP 500), `slow` (5 s delay), `oversized` (response too large), `hebrew`, `synced` (has `favorites.json`), `synced_empty` (`favorites.json` with an empty list). Scenarios can switch fixture mid-run with `fixture: <name>`.

## Scenarios

Run every scenario and the unit tests with `py -3.11 C:\Users\ofrih\.claude\mcp-servers\watch-mcp\cli.py verify . --unit-tests` or the watch-debugger MCP `verify` tool. It starts the simulator and fixture server itself. Every scenario starts with `reset_app_data:` because favorites persist. `reset_app_data` wipes simulator Storage for all apps (it deletes APP.DAT/APP.IDX under `%TEMP%\com.garmin.connectiq\GARMIN\APPS\DATA`) and may break if a future SDK moves that directory.

- `error_state`: stops request fails with 500.
- `empty_stops`: no nearby stops and no favorites.
- `late_response`: backing out of arrivals before a slow response lands emits no further arrivals state, even past the refresh interval.
- `loading_state`: loading then ok for both views under the `slow` fixture.
- `arrivals_favorites`: scrolling, manual and timed refresh, favorite toggle, error over kept rows, favorite listed first, empty arrivals and favorites persisting across a relaunch.
- `oversized`: oversized response ends in ok or error without a crash.
- `hebrew_names`: Hebrew stop and arrival names load. The simulator default font draws Hebrew as missing-glyph diamonds and the STATE log shows it as `?`.
- `sync_pull`: relaunches the app under `normal`, then `synced`, then `synced_empty`. The watch favorites list is replaced by the pulled list on 200 and kept unchanged on 404 (`normal`).

## STATE contract

The debug build prints one line per state change. Every scroll, favorite toggle and completed fetch publishes one line.

```
STATE {"view":"stops","mem_used":...,"mem_peak":...,"status":"ok","count":6,"favorites":1,"selected":0,"error_code":null,"rows":[{"id":"21345","name":"Savidor Central Station","fav":true}]}
STATE {"view":"arrivals","mem_used":...,"mem_peak":...,"stop":"21345","status":"ok","count":8,"first":0,"fetches":1,"favorite":true,"error_code":null,"rows":[{"line":"5","dest":"Holon","eta":3}]}
```

- `view`: `stops` or `arrivals`.
- `status`: `loading`, `ok`, `empty` or `error`. For stops it is the nearby request status.
- `count`: merged stop rows (favorites plus nearby), or arrivals loaded.
- `favorites`: number of saved favorite stops (stops view only).
- `selected`: selected row index (stops view only).
- `sync_code`: watch sync code (stops view only), e.g. `k7m2p9x4qr` in the fixture build.
- `stop`, `first`, `fetches`, `favorite`: arrivals view only: stop id, index of the first visible row, completed requests (success or error), whether the stop is a favorite.
- `error_code`: HTTP code, `-1` for a malformed body, or `no_position` when `status` is `error`, otherwise `null`. After an error the arrivals `rows` and `count` keep the previous data.
- `rows`: up to 5 visible rows: `{"id","name","fav"}` for stops, `{"line","dest","eta"}` for arrivals.