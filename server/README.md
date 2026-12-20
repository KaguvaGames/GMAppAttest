# GMAppAttest server check

Node 18 or newer, no packages. For use with Apple's App Attest service; not made or endorsed by Apple.

| File | |
|---|---|
| `app_attest_check.mjs` | **copy this into your server.** Checks attestations, assertions and receipts. No function throws: each returns `{ ok: true, ... }` or `{ ok: false, reason, step }` |
| `server.mjs` | an example server on top of it: challenges, keys in a JSON file, a "daily reward" |
| `check_log.mjs` | checks what a real device made in the extension's self-test (its `VERIFY` log line) |
| `test.mjs` | the tests: `node server/test.mjs` |
| `test_data/apple_sample.json` | Apple's sample attestation from its validation guide |

## The example server

```
TEAM_ID=ABCDE12345 BUNDLE_ID=com.yourcompany.yourgame APP_ATTEST_ENV=development node server/server.mjs
```

| Variable | |
|---|---|
| `TEAM_ID`, `BUNDLE_ID` | your app id. On macOS, `BUNDLE_ID` is the app's signing identifier |
| `APP_ATTEST_ENV` | `production` (default) or `development`: builds you install yourself without the entitlement use development |
| `APP_ATTEST_PLATFORM` | `ios` (default) or `macos` |
| `PORT`, `HOST` | default 8080, all addresses |

Routes, all `POST` with JSON:

| Route | Body | Answer |
|---|---|---|
| `/challenge` | `{}` | `{ challenge }`: works once, for 5 minutes |
| `/attest` | `{ key_id, attestation, challenge }` | `{ ok }`; the key is kept with counter 0 |
| `/assert` | `{ key_id, client_data, assertion }`, where `client_data` is the signed JSON text `{"challenge":..., "action":...}` | `{ ok, coins }` for `daily_reward` |

It is an example: one process, a JSON file, no accounts and no rate limits. A real server keeps keys in its database, ties them to
the player's account, and limits requests per player.

## The check

```js
import { verifyAttestation, verifyAssertion } from "./app_attest_check.mjs";

const a = verifyAttestation({ attestation, keyId, challenge, appId: "ABCDE12345.com.yourcompany.yourgame",
                              environment: "production", platform: "ios" });
if (a.ok) store(keyId, { publicKeyPem: a.publicKeyPem, counter: 0, receipt: a.receipt });

const s = verifyAssertion({ assertion, clientData: text, publicKey: stored.publicKeyPem, appId, previousCounter: stored.counter });
if (s.ok) { stored.counter = s.counter; /* and check the challenge inside text yourself */ }
```

`verifyAttestation` follows Apple's nine steps: the certificate chain to Apple's App Attestation Root CA (built in), the nonce, the
key, the app id, the counter, the environment and the key id. It also checks that the key in the certificate is the key in the
authenticator data, macOS's extra certificate field, and the receipt inside the attestation (signed by Apple, chain to Apple Root
CA - G3, same app and key). It reads the newer fields of the authenticator data too (`validationCategory`, `bundleVersion`), and
can refuse categories: `allowedValidationCategories`.

`verifyReceipt`, `makeDeviceCheckJwt` and `refreshReceipt` are for Apple's fraud metric: trade the receipt for a new one that says
how many keys this device made for your app recently. That needs a DeviceCheck key from your developer account, and was tested
only against a pretend Apple server.

## Checking a real device

On a device where App Attest works, the extension's self-test writes one line `VERIFY {...}` with its key, attestation and
assertions. Check it with your app id:

```
node server/check_log.mjs gmappattest_autotest_log.txt --app-id TEAMID.bundle.id
```

On 2026-12-20 this passed for a Mac mini (macOS 27.2.1) in YoYo's runner (`C9E7J7HL3D.com.yoyogames.macyoyorunner`): Apple's real
attestation and receipt in the production environment, two assertions with counters 1 and 2, a replay and changed text refused.
