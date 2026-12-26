# GMAppAttest

Is this request really from your game, on a real Apple device? GMAppAttest lets a GameMaker game prove that to **its own server**
with Apple's **App Attest** service (DeviceCheck). Use it to protect rewards, leaderboards, purchases checked on your server, and
anything else that cheaters would like to send from a script or a changed copy of the game.

**For use with Apple's App Attest service. Not made, endorsed or supported by Apple.** "Apple", "iPhone", "iPad" and "macOS" belong to
Apple Inc.; they are used here only to say what the extension works with.

- The three steps of App Attest: a key in the device's Secure Enclave, Apple's certificate for that key, and signed requests.
- A **server check** in plain Node (no packages): it checks attestations, assertions and Apple's receipts, step by step as Apple
  describes, and an example server with challenges, keys and a reward.
- Keeps the key id for you, queues requests that use the same key, and answers every call exactly once.
- On every other platform each call answers `AppAttestError.Unsupported` cleanly, so one game runs everywhere.

```gml
// 1. once per player and install
app_attest_generate_key(function(_r) { if (_r.success) app_attest_key_save(_r.key_id); });
// 2. once per key: with a one-time challenge from YOUR server; send _r.data and the key id to the server
app_attest_attest_key(app_attest_key_load(), challenge, function(_r) { /* POST key_id + _r.data */ });
// 3. every request that matters: sign the exact text you send
app_attest_generate_assertion(app_attest_key_load(), request_text, function(_r) { /* POST request_text + _r.data */ });
```

**[Guide](docs/GUIDE.md)**: how App Attest works, setup, every function, the server, problems. **[Server](server/README.md)**: the check
and the example server.

## When to use it

**A good choice for:**

- iPhone games with their own server that must refuse rewards or scores sent by a script or a changed copy of the game.
- Checking on your server without extra packages: a server example in Node comes with it.

**Better with something else:**

- Android games: use Google Play Integrity, for which YoYo has the extension GMEXT-GooglePlayIntegrity.
- Games without a server of their own: the proof must be checked there, so this extension alone protects nothing.
- Games where cheating only affects the player's own progress: leave it out and save the work.

## Platforms

| Platform | What works |
|---|---|
| iOS / iPadOS 15 or later, real devices | App Attest (DeviceCheck framework). Tested on an iPhone 13 |
| macOS 11 or later | App Attest, on Macs where the system offers it (`app_attest_is_supported()`). It worked on an Apple silicon Mac mini, in YoYo's own runner |
| iOS simulator | no App Attest (Apple's limit): calls answer `Unsupported` |
| Windows, Linux, Android, HTML5, consoles | calls answer `Unsupported`. On Android use Google Play Integrity: YoYo Games' [GMEXT-GooglePlayIntegrity](https://github.com/YoYoGames/GMEXT-GooglePlayIntegrity) |

## Test results

On 2026-12-20, GameMaker runtime 2024.14.4.268.

| Where | Checks | What ran |
|---|---|---|
| **iPhone 13, iOS 27.2.1** | **101 passed, 0 failed** | **real App Attest**, the same checks as on macOS. Signed with a developer team (development profile), no entitlement: Apple's development (sandbox) environment |
| iPhone 13, the server check on what the phone made | 6 passed, 0 failed | `server/check_log.mjs`: Apple's real attestation and its sandbox receipt, counters 1 and 2, a replay and changed data refused |
| **macOS 27.2.1 (Mac mini, Apple silicon)** | **101 passed, 0 failed** | **real App Attest**: keys, attestation by Apple's server, assertions, three requests on one key at once, cancel, 35 requests at once, errors of unknown keys and of attesting twice |
| macOS, with the example server | 103 passed, 0 failed | the demo's whole round trip: challenge, attestation accepted by `server/server.mjs`, two signed requests rewarded |
| macOS, the server check on what the Mac made | 6 passed, 0 failed | `server/check_log.mjs`: Apple's real attestation and receipt (production), counters, a replay and changed data refused |
| iOS 27.2 simulator | 102 passed, 0 failed | the native layer answers `Unsupported`; SHA-256 native = GML |
| iOS build with the entitlement option on | passed | `tools/mac/test_entitlement.sh`: the App Attest entitlement is in the Xcode project |
| Windows 10 | 91 passed, 0 failed | the `Unsupported` answers, arguments, key file, SHA-256 |
| HTML5 (Edge) | 91 passed, 0 failed | the same |
| Server check (`node server/test.mjs`) | 103 passed, 0 failed | Apple's own sample attestation step by step, about 40 changed or wrong inputs, receipts, assertions, the JWT for Apple's receipt service, the example server; and once, every one of the sample's 5906 bytes changed: each change refused |

### Never tried

- An iPad, and an iPhone build from TestFlight or the App Store (production keys on iOS). Production keys were tried on macOS only.
- An iPhone build with the entitlement option on (it is written into the Xcode project, but that build was never installed).
- A Mac game signed with your own team: the Mac test ran in YoYo's runner (YoYo's team id), so the app id was theirs, and it got
  production keys; the development environment was tried on the iPhone only.
- The example server reached from a phone: on the iPhone the server check ran afterwards on the phone's log.
- Apple's fraud-metric service (receipt refresh, `data.appattest.apple.com`): only against a pretend server, as it needs a developer
  account's DeviceCheck key.
- An Intel Mac, macOS 11-13, iOS 15-17. (tvOS and visionOS have App Attest too, but the extension is not built for them.)
- Linux and Android builds: they run the same GML as Windows and HTML5 (no native code), but were not built.

## The demo

`source/GMAppAttest_gml`: three buttons for the three steps, and a log. Set `DEMO_SERVER_URL` in `scr_aa_demo` (or the environment
variable `GMAPPATTEST_SERVER` on a desktop) to use the example server.

| ![macOS, real App Attest and the example server](docs/pictures/macos_round_trip.png) | ![Windows: not supported](docs/pictures/windows_unsupported.png) |
|---|---|

## Files

| Folder | |
|---|---|
| `source/GMAppAttest_gml/extensions/GMAppAttest` | the extension: `source/spec.gmidl` (extgen), Objective-C++ for macOS and iOS |
| `source/GMAppAttest_gml/scripts/GMAppAttest_functions` | the functions you call (GML) |
| `source/GMAppAttest_gml/scripts/scr_aa_tests` | the self-test |
| `server` | the server check, the example server, their tests |
| `tools` | build and test scripts (Mac, Windows PC, browser) |

[HANDOFF.md](HANDOFF.md) is for whoever works on the extension. Licence: [LICENSE](LICENSE),
[LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).

## Support

GMAppAttest is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.
