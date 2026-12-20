# GMAppAttest guide

GMAppAttest is for use with Apple's App Attest service. It is not made, endorsed or supported by Apple.

## What App Attest does, and what it doesn't

A game can't prove anything about itself to itself: a cheater controls the device. App Attest lets **your server** check two things
about a request:

1. it was signed by a key that lives in the Secure Enclave of a real Apple device, and
2. Apple certified that key for **your** app (your team id and bundle id), unchanged, signed by you.

It doesn't say who the player is, it doesn't stop a player who plays the real game in a clever way, and it doesn't work without
your own server: **the check on the device counts for nothing; only the server's check counts.** Apple's own pages:
[Establishing your app's integrity](https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity) and
[Validating apps that connect to your server](https://developer.apple.com/documentation/devicecheck/validating-apps-that-connect-to-your-server).

On Android the same job is done by Google Play Integrity: use YoYo Games' GMEXT-GooglePlayIntegrity. GMAppAttest does not cover
Android; there every call answers `Unsupported`, and `app_attest_get_info().reason` says to use Play Integrity.

## The three steps

```
game                                   your server                             Apple
1. app_attest_generate_key  ─────────────────────────────────────────────────  (on the device only)
   keep the key id (app_attest_key_save)
2. ask for a challenge  ───────────────► POST /challenge: a random one-time text
   app_attest_attest_key(key, challenge) ────────────────────────────────────► certifies the key
   send key id + attestation  ─────────► POST /attest: verifyAttestation, keep the public key and counter 0
   app_attest_key_save(key, true)
3. for each request that matters:
   ask for a challenge  ───────────────► POST /challenge
   text = {"challenge": ..., "action": "daily_reward", ...}
   app_attest_generate_assertion(key, text)
   send text + assertion  ─────────────► POST /assert: verifyAssertion, counter must grow, challenge used once
```

- **Step 1** happens once per install (and per player, if several players share a device: keep one key per account with the
  `name` argument of `app_attest_key_save`).
- **Step 2** happens once per key. An attestation needs Apple's server; Apple limits how many a game may ask for, so **never attest
  at every start**. Do it when the player first needs a protected feature, and remember the result (`app_attest_key_save(key,
  true)`). If the attestation fails with `ServerUnavailable`, try again later **with the same key**. Any other error: make a new key.
- **Step 3** is local and fast: the device signs `SHA-256(text)`. Put a fresh challenge from the server into the text, so an old
  signed request can't be sent again; the server also checks that the counter grows.

## Setup

1. Add the extension (and `ExtensionCore`) to your game. It has native code for macOS and iOS only; every other export works too.
2. iOS: the **App Attest capability** of your App ID (developer.apple.com) is only needed if you turn on the option below.
3. Extension options (double-click the extension):

| Option | Default | |
|---|---|---|
| Write the App Attest environment entitlement | off | Adds `com.apple.developer.devicecheck.appattest-environment` to the iOS build. Needs the App Attest capability on your App ID and a provisioning profile made after you turned it on |
| Environment | development | `development`: Apple's sandbox servers; `production`: the real ones |

Without the entitlement, builds you install yourself use the **development** environment (Apple's sandbox). **TestFlight, App Store
and Enterprise builds always use production, whatever the entitlement says.** Your server must accept the environment your build
uses (`APP_ATTEST_ENV`): keys of one environment are not valid in the other.

macOS: the app id is your team id plus the app's **signing identifier** (usually the bundle id). Only signed apps work; a Developer
ID app distributed outside the store gets production keys. YoYo's runner (Run from the IDE) is signed by YoYo Games, so keys made
while you test from the IDE belong to YoYo's app id (`C9E7J7HL3D.com.yoyogames.macyoyorunner`), not yours.

## Functions

Every asynchronous function returns an `AppAttestError` at once, **and** calls its callback exactly once, a frame later or more,
also when it refused the request. The callback gets one struct:

| Field | |
|---|---|
| `success` | true when it worked |
| `error` | an `AppAttestError` |
| `message` | what went wrong, in words ("" on success) |
| `operation` | `"generate_key"`, `"attest_key"` or `"generate_assertion"` |
| `key_id` | the key (new from `app_attest_generate_key`, or the one you gave) |
| `data` | base64: the attestation or the assertion ("" for generate_key) |
| `client_data_hash` | base64 of what the device signed: SHA-256 of your client data |
| `platform_code`, `platform_domain` | Apple's own error (`com.apple.devicecheck.error` and its number), 0 and "" otherwise |

The callback must be a function or a method, otherwise the call throws (a programming error, not a runtime one).

### Keys and checks

| Function | |
|---|---|
| `app_attest_is_supported()` | true where App Attest works: a real iPhone / iPad, or a Mac that offers it |
| `app_attest_get_info()` | `{ supported, platform, os_version, simulator, reason, extension_version }`; `reason` says why not ("" when supported) |
| `app_attest_generate_key(callback)` | a new key; `result.key_id` is its id. **Keep it**: the system can't list keys. A reinstall loses all keys |
| `app_attest_attest_key(key_id, client_data, callback)` | Apple certifies the key. `client_data`: the challenge text from your server. `result.data`: the attestation (a few KB of base64) |
| `app_attest_generate_assertion(key_id, client_data, callback)` | signs `client_data` (the exact text you send). `result.data`: the assertion (about 190 characters) |
| `app_attest_attest_key_hash(key_id, hash_base64, callback)` | as attest, with a hash you made yourself (base64 of 1 to 1024 bytes) |
| `app_attest_generate_assertion_hash(key_id, hash_base64, callback)` | as assertion, with your own hash |
| `app_attest_sha256_base64(text)` | SHA-256 of the UTF-8 bytes of `text`, base64. What the two functions above sign when you give text. Pure GML, every platform |

`client_data` is text up to 1 MB. The extension signs SHA-256 of its UTF-8 bytes, so your server hashes exactly the same text.

### Requests

| Function | |
|---|---|
| `app_attest_cancel_all()` | answers every open request now (next frame) with `Cancelled`; later answers of the system are dropped |
| `app_attest_get_open_requests()` | how many requests wait for the system (at most 32; more answer `Busy`) |
| `app_attest_get_last_error_code()`, `app_attest_get_last_error()` | the last refusal (`Ok` and "" after a call that started) |
| `app_attest_error_name(code)` | `"InvalidKey"` and so on |
| `app_attest_get_version()` | `"1.0.0"` |

Requests that use **the same key take turns**: the system refuses a second request on a key while one runs, so the extension
starts the next one when the previous one has answered. Different keys and new keys run at the same time.

### Keeping the key id

| Function | |
|---|---|
| `app_attest_key_save(key_id, attested = false, name = "default")` | keeps the key id in `gmappattest_keys.json` in the save area. Key ids are not secret |
| `app_attest_key_load(name = "default")` | the kept key id, or "" |
| `app_attest_key_is_attested(name = "default")` | whether you marked it as accepted by your server |
| `app_attest_key_forget(name = "default")` | forgets it (after `InvalidKey`, or when the player logs out). The key itself stays in the Secure Enclave until the app is removed: Apple has no call to delete it |

### AppAttestError

| Value | | What to do |
|---|---|---|
| `Ok` (0) | | |
| `Unsupported` (-1) | not here: another platform, the simulator, an old system, a Mac without it | play on; let the server decide how much to trust unattested players |
| `InvalidArgument` (-2) | wrong key id, client data or hash | a bug in the game |
| `InvalidKey` (-3) | the key is unknown here (reinstall, another device, a made-up id) | forget it, make a new key, attest again |
| `InvalidInput` (-4) | the system refused the data. Also: attesting a key that was attested already | for an attestation: make a new key |
| `ServerUnavailable` (-5) | Apple's server can't be reached | try again later, **with the same key** |
| `SystemFailure` (-6) | an unknown failure of the system | try again later |
| `Busy` (-7) | 32 requests are open | wait for answers |
| `Cancelled` (-8) | `app_attest_cancel_all()` came first | |
| `Unknown` (-99) | anything else | |

## The server

`server/app_attest_check.mjs` is the part to copy into your server (Node 18+, no packages). `server/server.mjs` is a small example
built on it. See [server/README.md](../server/README.md).

What the server must do, and the example does:

- Give out random challenges and accept each one **once**, for a few minutes.
- On `/attest`: `verifyAttestation` with your app id and environment. Keep the key id, the public key, the counter (0) and the
  receipt. Refuse a key id that is already known.
- On `/assert`: find the key, `verifyAssertion` with the stored public key and counter, check that the text holds a challenge you
  gave out, then store the new counter.
- Decide what an `Unsupported` player may do. App Attest can only add trust; it can't be required on Windows or Android.

Apple also offers a **fraud metric**: the receipt of each attestation can be traded with Apple for a new one that counts how many
keys this device made for your app in the last month. `refreshReceipt` and `makeDeviceCheckJwt` in the check file do that, with
a DeviceCheck key from your developer account. See
[Assessing fraud risk](https://developer.apple.com/documentation/devicecheck/assessing-fraud-risk).

## Problems

- **Always `Unsupported` on an iPhone:** iOS 15 or later is needed by this extension, and a real device (not the simulator).
- **`InvalidKey` at every start:** the key id kept belongs to an older install. Forget it and make a new key.
- **The server refuses with "the key is from the development environment":** a build you installed yourself without the
  entitlement uses the sandbox. Set `APP_ATTEST_ENV=development` on a test server, or turn on the entitlement with `production`.
- **The server refuses with "the app id doesn't match":** the team id or bundle id differs. On macOS, check the signing identifier
  with `codesign -dv YourGame.app`.
- **`ServerUnavailable` again and again:** Apple limits attestations per app. Attest once per key, not at every start; spread
  first attestations out when a big group of new players arrives.

## Notes on Apple's sample data

`server/test.mjs` checks Apple's own sample from its
[Attestation Object Validation Guide](https://developer.apple.com/documentation/devicecheck/attestation-object-validation-guide).
Two details of that guide differ from its text:

- The sample's nonce is made from the **raw** challenge bytes, not from SHA-256 of the challenge as the text says. The test passes
  the challenge as `clientDataHash`.
- The "expected public key" hash printed in the guide is SHA-256 of the key id, that is, the key hashed twice.
- Its leaf certificate is valid only from 2026-04-20 to 2026-04-23: the test checks it with the time 2026-04-21.
