# GMAppAttest: notes for whoever works on it

## Layout

- `source/GMAppAttest_gml/extensions/GMAppAttest/source/spec.gmidl`: the native functions (all `__app_attest_native_*`, private).
  The public API is GML: `scripts/GMAppAttest_functions`. On platforms without native code the GML never calls the extension
  (`__app_attest_native()` is false) and answers `Unsupported` through `call_later`.
- `src/native/aa_core.mm` (+ `aa_core.h`): the shared Objective-C++ core over `DCAppAttestService`. macOS entry points in
  `src/native/GMAppAttest_native.cpp` (dylib); iOS in `src/ios/GMAppAttest_ios.mm` (objc mode, xcframework), which includes the
  same core through `src/ios/aa_core_ios.mm`.
- Answers go back through extgen `func` callbacks (`GMFunction.call`, thread-safe, delivered a frame later). `aa::shutdown()` bumps
  a generation counter so answers of cancelled requests are dropped; GML answers them as `Cancelled` itself.
- `extensions/GMAppAttest/GMAppAttest.yy` is written by `tools/make_ext_yy.py` (functions, files, options, the iOS entitlement
  injection). Run it after extgen.

## Build and test

| What | Command |
|---|---|
| extgen (after changing spec.gmidl) | `bash tools/extgen_on_mac.sh` (runs extgen on the Mac, copies back, patches, writes the .yy) |
| native code | on the Mac: `bash tools/mac/build_native.sh all` (dylib + `iOSSourceFromMac/GMAppAttest.zip`), then copy both back |
| macOS self-test | on the Mac: `bash tools/mac/run_mac.sh`; with `GMAPPATTEST_SERVER=http://127.0.0.1:PORT` also the server round trip |
| iOS simulator | on the Mac: `bash tools/mac/ios_build.sh sim && ~/tools/simlock.sh bash tools/mac/run_simulator.sh` |
| entitlement option | on the Mac: `bash tools/mac/test_entitlement.sh` |
| Windows | `bash tools/windows/on_windowspc.sh` (through `pcq.sh`) |
| HTML5 | `bash tools/web/run_web_pc.sh` (Igor HTML5 on the Windows PC, headless Edge) |
| server | `node server/test.mjs`; a device's log: `node server/check_log.mjs <log> --app-id TEAM.bundle` |

The round trip on 2026-12-20: the example server ran on the laptop (`HOST=127.0.0.1 PORT=18777`), reached from the Mac through
`ssh -R 18777:127.0.0.1:18777` (the Mac has no Node).

## Things learned

- **App Attest works on macOS in YoYo's runner** (Developer ID, team C9E7J7HL3D): production keys, real attestations. So the macOS
  self-test runs the [device] checks. The app id is YoYo's there, not the game's.
- **The system refuses a second request on a key while one runs** (DCError 0, unknown system failure). The GML layer queues
  requests per key (`busy_keys`, `waiting`); a request refused at once by the native side frees its key right away.
- Attesting a key twice gives `invalidInput` (2), not `invalidKey`; an unknown key gives `invalidKey` (3).
- GML traps met here (all fixed):
  - Inside a struct literal, `self` is that new struct: `method({ t: self }, ...)` in a constructor binds the wrong thing. Use a
    local (`var _me = self;`).
  - `[$428a2f98, ...]` reads as the `[$` accessor: write hex as `0x...` inside arrays.
  - `f()[$ "key"]` and `(a ?? {})[$ "k"]` don't compile: assign to a variable first.
  - A method variable named `sign` clashes with the built-in `sign()`.
  - HTML5: `buffer_write(buffer_text)` writes other bytes than UTF-8 for characters outside the BMP (emoji). The GML SHA-256
    encodes UTF-8 from the code points itself for non-ASCII text.
  - `is_callable(5)` can be true (a script index), so the "callback is not a function" test uses a struct.
- macOS bash 3.2 with `set -u`: an empty array `"${A[@]}"` is an error; use `${A[@]+"${A[@]}"}`.

## The iPhone run (2026-12-20)

With the person's standing OK for test apps: the Mac mini's phone tools built `com.kaguva.gmappattest` (`~/tools/ios_app.sh
GMAppAttest GMAppAttest`, from a copy in `~/iosdev/src/GMAppAttest`), signed it with the development profile (`~/tools/IosSign.app`)
and ran it with `~/tools/ios_phone.sh GMAppAttest GMAppAttest gmappattest_autotest_log.txt -`, which uninstalls it afterwards.
101/0; `check_log.mjs --app-id <team id>.com.kaguva.gmappattest` passed on the phone's attestation (development environment,
sandbox receipt). `screen_save` on the phone saved only a slice of the screen; the demo itself draws correctly (simulator picture).

## Open

- iPad; TestFlight / App Store builds (production on iOS); an iPhone build with the entitlement option on.
- A game signed with its own team on macOS.
- Apple's real fraud-metric endpoint (needs a DeviceCheck key).
