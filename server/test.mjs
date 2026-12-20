// Tests the checker with Apple's published sample attestation and with a pretend device key.   node server/test.mjs
// Apple's sample: https://developer.apple.com/documentation/devicecheck/attestation-object-validation-guide
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";
import { verifyAttestation, verifyAssertion, verifyReceipt, cborDecode, derParse, toBytes, publicKeyFrom, makeDeviceCheckJwt, refreshReceipt } from "./app_attest_check.mjs";
import { makeServer } from "./server.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const S = JSON.parse(fs.readFileSync(path.join(here, "test_data", "apple_sample.json"), "utf8"));
const WHEN = new Date(S.checkTime);
let passed = 0, failed = 0;
const check = (ok, what, extra = "") => { ok ? passed++ : (failed++, console.log("FAIL " + what + (extra ? " -> " + extra : ""))); };
const sha = (...b) => { const h = crypto.createHash("sha256"); b.forEach((x) => h.update(x)); return h.digest(); };
const b64 = (b) => Buffer.from(b).toString("base64");

// Apple's sample appends the challenge itself where the text says SHA-256(challenge): see README "Apple's sample".
const base = { attestation: S.attestation, keyId: S.keyId, clientDataHash: Buffer.from(S.challenge), teamId: S.teamId, bundleId: S.bundleId, now: WHEN };
const att = (more) => verifyAttestation({ ...base, ...more });

// ---- 1. Apple's sample, step by step ------------------------------------------------------------------------------
const good = att({});
check(good.ok, "Apple's sample attestation", good.reason);
check(good.environment === "production" && good.counter === 0 && good.keyId === S.keyId, "environment, counter, key id");
check(good.validationCategory === 1 && good.bundleVersion === "1", "validation category and bundle version", `${good.validationCategory} ${good.bundleVersion}`);
check(good.receiptInfo && good.receiptInfo.type === "ATTEST" && good.receiptInfo.appId === "1234567890.com.example.myapp" && good.receiptInfo.environment === "production", "receipt fields");
check(good.receiptInfo && good.receiptInfo.createdAt === "2026-04-21T18:13:12.153Z" && good.receiptInfo.riskMetric === null, "receipt dates", JSON.stringify(good.receiptInfo));
const obj = cborDecode(toBytes(S.attestation)).value, authData = obj.get("authData"), x5c = obj.get("attStmt").get("x5c");
check(b64(x5c[0]) === S.expected.leafCertificate && b64(x5c[1]) === S.expected.intermediateCertificate, "the certificates are Apple's expected ones");
check(b64(Buffer.concat([authData, Buffer.from(S.challenge)])) === S.expected.authDataPlusClientDataHash, "authData + client data as Apple shows");
check(b64(sha(authData, Buffer.from(S.challenge))) === S.expected.nonce, "nonce as Apple shows");
check(b64(sha(toBytes(good.publicKey))) === S.keyId, "SHA-256 of the public key point is the key id (Apple's step 5)");
// Apple's guide prints "expected public key SHA256" = SHA-256 of the key id bytes, i.e. the key hashed twice (a slip in the guide)
check(b64(sha(sha(toBytes(good.publicKey)))) === S.expected.publicKeySha256, "Apple's printed key hash is the key hashed twice");
check(b64(sha(Buffer.from(`${S.teamId}.${S.bundleId}`))) === S.expected.appIdSha256 && b64(authData.subarray(0, 32)) === S.expected.appIdSha256, "app id hash as Apple shows");
check(publicKeyFrom(good.publicKeyPem) && publicKeyFrom(good.publicKey), "the stored key reads back (PEM and point)");
check(att({ clientDataHash: undefined, challenge: S.challenge }).step === 4, "SHA-256(challenge) doesn't fit Apple's sample (it used the challenge itself)");
check(att({ appId: `${S.teamId}.${S.bundleId}`, teamId: undefined, bundleId: undefined }).ok, "appId instead of teamId + bundleId");
check(att({ environment: "any" }).ok, "environment any");
check(att({ allowedValidationCategories: [1, 4] }).ok, "allowed categories include 1");
check(att({ bundleVersion: "1" }).ok, "expected bundle version");

// ---- 2. what must be refused ----------------------------------------------------------------------------------------
const refused = (r, what, step) => check(!r.ok && (step === undefined || r.step === step), what, JSON.stringify(r));
refused(att({ now: new Date() }), "today: Apple's sample leaf certificate expired on 2026-04-23", 1);
refused(att({ now: new Date("2026-04-19T00:00:00Z") }), "before the leaf certificate's dates", 1);
refused(att({ clientDataHash: Buffer.from("another_challenge") }), "another challenge", 4);
refused(att({ teamId: "1234567891" }), "another team", 6);
refused(att({ bundleId: "com.example.otherapp" }), "another bundle id", 6);
refused(att({ keyId: b64(crypto.randomBytes(32)) }), "another key id", 5);
refused(att({ keyId: "abc" }), "a short key id", 0);
refused(att({ environment: "development" }), "development wanted, production key", 8);
refused(att({ allowedValidationCategories: [4] }), "App Store only", 10);
refused(att({ requireExtensions: true, allowedValidationCategories: [3] }), "development builds only", 10);
refused(att({ bundleVersion: "2.0" }), "another bundle version", 11);
refused(att({ platform: "macos" }), "the iOS sample is not a macOS key (aclBlob)", 4);
refused(att({ teamId: undefined, appId: undefined }), "no app id", 0);
refused(att({ environment: "staging" }), "unknown environment", 0);
for (const [what, v] of [["empty", ""], ["not base64", "%%%"], ["a number", 42], ["undefined", undefined], ["huge", "A".repeat(200000)], ["junk", b64(crypto.randomBytes(3000))]])
  refused(att({ attestation: v }), `attestation: ${what}`);
refused(att({ challenge: "", clientDataHash: undefined }), "no challenge", 0);
// changed bytes: every part of the object
const raw = toBytes(S.attestation);
let flips = 0, flipOk = 0;
for (let i = 0; i < raw.length; i += 7) { const b = Buffer.from(raw); b[i] ^= 0x01; flips++; if (!att({ attestation: b }).ok) flipOk++; else console.log("  accepted with byte " + i + " changed"); }
check(flipOk === flips, `every changed attestation byte refused (${flipOk}/${flips}, every 7th byte)`);
check(att({ attestation: raw.subarray(0, raw.length - 1) }).ok === false, "one byte short");
check(att({ attestation: Buffer.concat([raw, Buffer.from([0])]) }).ok === false, "one byte more");
// a rebuilt object with parts swapped or missing
const enc = (v) => cborEncode(v);
const rebuilt = (fn) => { const m = cborDecode(raw).value; const st = new Map(m.get("attStmt")); fn(m, st); m.set("attStmt", st); return enc(m); };
check(att({ attestation: rebuilt(() => {}) }).ok, "the CBOR encoder of the tests rebuilds the same object");
refused(att({ attestation: rebuilt((m, st) => st.set("x5c", [x5c[1], x5c[0]])) }), "certificates in the wrong order", 1);
refused(att({ attestation: rebuilt((m, st) => st.set("x5c", [x5c[0]])) }), "no intermediate certificate", 1);
refused(att({ attestation: rebuilt((m, st) => st.delete("receipt")) }), "no receipt", 12);
check(att({ attestation: rebuilt((m, st) => st.delete("receipt")), checkReceipt: false }).ok, "no receipt, receipt check off");
refused(att({ attestation: rebuilt((m) => m.set("fmt", "packed")) }), "another format", 0);
refused(att({ attestation: rebuilt((m) => m.set("authData", Buffer.concat([authData.subarray(0, 32), Buffer.from([0x40, 0, 0, 0, 1]), authData.subarray(37)]))) }), "counter 1", 4);
const devAuth = Buffer.from(authData); Buffer.from("appattestdevelop").copy(devAuth, 37);
refused(att({ attestation: rebuilt((m) => m.set("authData", devAuth)) }), "aaguid changed to development (nonce no longer fits)", 4);
refused(att({ rootPem: x509pem(x5c[1]) }), "another root", 1);
// receipt alone
const rcpt = obj.get("attStmt").get("receipt");
check(verifyReceipt({ receipt: rcpt, appId: "1234567890.com.example.myapp", attestedCertificate: x5c[0], now: WHEN }).ok, "receipt alone");
check(verifyReceipt({ receipt: rcpt, now: new Date("2026-04-21T18:15:00Z"), maxAgeSeconds: 300 }).ok, "receipt 2 minutes old");
refused(verifyReceipt({ receipt: rcpt, now: new Date("2026-04-21T18:20:00Z"), maxAgeSeconds: 300 }), "receipt 7 minutes old");
refused(verifyReceipt({ receipt: rcpt, appId: "1234567890.com.example.other", now: WHEN }), "receipt for another app");
refused(verifyReceipt({ receipt: rcpt, attestedCertificate: x5c[1], now: WHEN }), "receipt for another key");
refused(verifyReceipt({ receipt: rcpt, now: new Date("2027-03-01T00:00:00Z") }), "receipt after its signing certificate expired");
const rb = Buffer.from(rcpt); rb[200] ^= 1;
refused(verifyReceipt({ receipt: rb, now: WHEN }), "receipt with a changed byte");
refused(verifyReceipt({ receipt: "", now: WHEN }), "empty receipt");

// ---- 3. assertions with a pretend device key -------------------------------------------------------------------------
const APP = "ABCDE12345.com.kaguva.gmappattest";
const dev = crypto.generateKeyPairSync("ec", { namedCurve: "P-256" });
const pem = dev.publicKey.export({ type: "spki", format: "pem" });
function assertion(clientData, counter, { app = APP, key = dev.privateKey, ext = null, flags = 0 } = {}) {
  let ad = Buffer.concat([sha(Buffer.from(app)), Buffer.from([flags]), Buffer.alloc(4)]);
  ad.writeUInt32BE(counter, 33);
  if (ext) ad = Buffer.concat([ad, cborEncode(ext)]);
  const sig = crypto.sign("sha256", sha(ad, sha(Buffer.from(clientData))), { key, dsaEncoding: "der" });
  return b64(cborEncode(new Map([["signature", sig], ["authenticatorData", ad]])));
}
const cd = JSON.stringify({ challenge: "c1", action: "daily_reward" });
const as = (a, more = {}) => verifyAssertion({ assertion: a, clientData: cd, publicKey: pem, appId: APP, previousCounter: 0, ...more });
check(as(assertion(cd, 1)).ok && as(assertion(cd, 1)).counter === 1, "good assertion");
check(as(assertion(cd, 7), { previousCounter: 6 }).counter === 7, "counter 7 after 6");
check(as(assertion(cd, 1), { publicKey: dev.publicKey }).ok, "key as KeyObject");
const point = (() => { const j = dev.publicKey.export({ format: "jwk" }); return b64(Buffer.concat([Buffer.from([4]), Buffer.from(j.x, "base64url"), Buffer.from(j.y, "base64url")])); })();
check(as(assertion(cd, 1), { publicKey: point }).ok, "key as 65-byte point");
const withExt = as(assertion(cd, 2, { ext: new Map([["apple_validation_category_01", Buffer.from([3, 0, 0, 0])], ["apple_bundle_version_01", "1.0"]]) }));
check(withExt.ok && withExt.validationCategory === 3 && withExt.bundleVersion === "1.0", "assertion with extensions", JSON.stringify(withExt));
refused(as(assertion(cd, 2, { ext: new Map([["apple_validation_category_01", Buffer.from([3, 0, 0, 0])]]) }), { allowedValidationCategories: [4] }), "assertion: App Store only", 7);
refused(as(assertion(cd, 1), { previousCounter: 1 }), "replay: same counter", 5);
refused(as(assertion(cd, 1), { previousCounter: 5 }), "older counter", 5);
refused(as(assertion(cd, 0)), "counter 0", 5);
refused(as(assertion(cd, 1), { clientData: cd.replace("c1", "c2") }), "changed client data", 3);
refused(as(assertion(cd, 1, { app: "ABCDE12345.com.kaguva.other" })), "another app", 4);
refused(as(assertion(cd, 1, { key: crypto.generateKeyPairSync("ec", { namedCurve: "P-256" }).privateKey })), "another device's key", 3);
refused(as(assertion(cd, 1), { publicKey: good.publicKeyPem }), "Apple sample's key", 3);
refused(as(assertion(cd, 1), { publicKey: "nonsense" }), "bad stored key", 0);
refused(as(assertion(cd, 1), { previousCounter: undefined }), "no previous counter", 0);
refused(as(assertion(cd, 1), { clientData: "" }), "no client data", 0);
for (const [what, v] of [["empty", ""], ["junk", b64(crypto.randomBytes(100))], ["huge", "A".repeat(20000)], ["the attestation", S.attestation]]) refused(as(v), `assertion: ${what}`);
const asBytes = toBytes(assertion(cd, 1));
let aflip = 0;
for (let i = 0; i < asBytes.length; i++) { const b = Buffer.from(asBytes); b[i] ^= 0x10; if (!as(b).ok) aflip++; }
check(aflip === asBytes.length, `every changed assertion byte refused (${aflip}/${asBytes.length})`);
const rsa = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
refused(as(assertion(cd, 1), { publicKey: rsa.publicKey }), "an RSA key", 3);

// ---- 4. the token for Apple's fraud metric, and the request (to a pretend Apple on this computer) --------------------
const apiKey = crypto.generateKeyPairSync("ec", { namedCurve: "P-256" });
const jwt = makeDeviceCheckJwt({ keyId: "KEY1234567", teamId: "ABCDE12345", privateKeyPem: apiKey.privateKey.export({ type: "pkcs8", format: "pem" }), now: 1766000000000 });
const [h, p, s] = jwt.split(".");
check(JSON.parse(Buffer.from(h, "base64url")).kid === "KEY1234567" && JSON.parse(Buffer.from(p, "base64url")).iss === "ABCDE12345" && JSON.parse(Buffer.from(p, "base64url")).iat === 1766000000, "JWT fields");
check(crypto.verify("sha256", Buffer.from(`${h}.${p}`), { key: apiKey.publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(s, "base64url")), "JWT signature");
{
  const http = await import("node:http");
  let seen = null;
  const fake = http.createServer((req, res) => { let b = ""; req.on("data", (c) => (b += c)); req.on("end", () => { seen = { auth: req.headers.authorization, url: req.url, body: b }; res.writeHead(b ? 200 : 400); res.end(b ? b64(rcpt) : ""); }); });
  await new Promise((ok) => fake.listen(0, "127.0.0.1", ok));
  const r = await refreshReceipt({ receipt: rcpt, jwt, baseUrl: `http://127.0.0.1:${fake.address().port}` });
  check(r.ok && r.receipt === b64(rcpt) && seen.auth === jwt && seen.url === "/v1/attestationData" && seen.body === b64(rcpt), "receipt request", JSON.stringify(r).slice(0, 200));
  const r2 = await refreshReceipt({ receipt: "", jwt, baseUrl: `http://127.0.0.1:${fake.address().port}` });
  check(!r2.ok, "receipt request without a receipt");
  fake.close();
}

// ---- 5. the example server ------------------------------------------------------------------------------------------
{
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "gmappattest-"));
  const file = path.join(dir, "keys.json");
  let clock = WHEN.getTime(), nextChallenge = S.challenge;
  const sampleChecks = {   // the real checks; only the sample's "challenge itself" quirk is bridged
    verifyAttestation: (o) => verifyAttestation({ ...o, clientDataHash: Buffer.from(o.challenge), challenge: undefined }),
    verifyAssertion,
  };
  const srv = makeServer({ teamId: S.teamId, bundleId: S.bundleId, file, now: () => new Date(clock), log: () => {}, newChallenge: () => nextChallenge, checks: sampleChecks });
  await new Promise((ok) => srv.listen(0, "127.0.0.1", ok));
  const url = `http://127.0.0.1:${srv.address().port}`;
  const post = async (p, body) => { const r = await fetch(url + p, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) }); return { code: r.status, ...(await r.json()) }; };
  const c = await post("/challenge", {});
  check(c.code === 200 && c.challenge === S.challenge, "server: challenge");
  check((await post("/attest", { key_id: S.keyId, attestation: S.attestation, challenge: "never-given" })).code === 400, "server: unknown challenge");
  check((await post("/attest", { key_id: S.keyId, attestation: S.attestation.replace("o2Nm", "o2Nn"), challenge: c.challenge })).code === 403, "server: broken attestation");
  check((await post("/attest", { key_id: S.keyId, attestation: S.attestation, challenge: c.challenge })).code === 400, "server: a challenge works once, also after a refusal");
  await post("/challenge", {});
  const a = await post("/attest", { key_id: S.keyId, attestation: S.attestation, challenge: S.challenge });
  check(a.code === 200 && a.ok, "server: attestation accepted", JSON.stringify(a));
  const saved = JSON.parse(fs.readFileSync(file, "utf8"));
  check(saved.keys[S.keyId] && saved.keys[S.keyId].counter === 0 && saved.keys[S.keyId].receipt.length > 1000, "server: key saved with its receipt");
  await post("/challenge", {});
  check((await post("/attest", { key_id: S.keyId, attestation: S.attestation, challenge: S.challenge })).code === 409, "server: the same key twice");
  nextChallenge = "c-old"; await post("/challenge", {});
  clock += 301000;
  check((await post("/attest", { key_id: "x", attestation: S.attestation, challenge: "c-old" })).code === 400, "server: challenge older than 5 minutes");
  // assertions: put the pretend device key in, as /attest would have
  saved.keys["devkey"] = { publicKeyPem: pem, counter: 0, environment: "production", receipt: "", created: "" };
  fs.writeFileSync(file, JSON.stringify(saved));
  const srv2 = makeServer({ teamId: "ABCDE12345", bundleId: "com.kaguva.gmappattest", file, now: () => new Date(clock), log: () => {}, newChallenge: () => nextChallenge });
  await new Promise((ok) => srv2.listen(0, "127.0.0.1", ok));
  const url2 = `http://127.0.0.1:${srv2.address().port}`;
  const post2 = async (p, body) => { const r = await fetch(url2 + p, { method: "POST", body: JSON.stringify(body) }); return { code: r.status, ...(await r.json()) }; };
  nextChallenge = "ch-1"; await post2("/challenge", {});
  const cd1 = JSON.stringify({ challenge: "ch-1", action: "daily_reward" });
  const r1 = await post2("/assert", { key_id: "devkey", client_data: cd1, assertion: assertion(cd1, 1) });
  check(r1.code === 200 && r1.coins === 100, "server: assertion accepted, reward given", JSON.stringify(r1));
  check((await post2("/assert", { key_id: "devkey", client_data: cd1, assertion: assertion(cd1, 2) })).code === 400, "server: same challenge again (counter higher)");
  nextChallenge = "ch-2"; await post2("/challenge", {});
  const cd2 = JSON.stringify({ challenge: "ch-2", action: "daily_reward" });
  check((await post2("/assert", { key_id: "devkey", client_data: cd2, assertion: assertion(cd2, 1) })).code === 403, "server: counter not above the stored one");
  check((await post2("/assert", { key_id: "nokey", client_data: cd2, assertion: assertion(cd2, 2) })).code === 404, "server: unknown key");
  check((await post2("/assert", { key_id: "devkey", client_data: "not json", assertion: assertion("not json", 2) })).code === 400, "server: client data not JSON");
  check((await post2("/assert", { key_id: "devkey", client_data: cd2, assertion: assertion(cd2, 2) })).code === 200, "server: next assertion");
  nextChallenge = "ch-3"; await post2("/challenge", {});
  const cd3 = JSON.stringify({ challenge: "ch-3", action: "buy_everything" });
  check((await post2("/assert", { key_id: "devkey", client_data: cd3, assertion: assertion(cd3, 3) })).code === 400, "server: unknown action");
  check((await fetch(url2 + "/assert", { method: "POST", body: "{" })).status === 400, "server: broken JSON");
  check((await fetch(url2 + "/assert", { method: "POST", body: "x".repeat(200000) }).catch(() => ({ status: 400 }))).status === 400, "server: too long");
  check((await fetch(url2 + "/challenge")).status === 404, "server: GET");
  check(JSON.parse(fs.readFileSync(file, "utf8")).keys.devkey.counter === 3, "server: counter saved");
  srv.close(); srv2.close();
  fs.rmSync(dir, { recursive: true, force: true });
}

console.log(`passed ${passed}, failed ${failed}`);
console.log(`RESULT=${failed === 0 ? "PASS" : "FAIL"}`);
process.exitCode = failed === 0 ? 0 : 1;

// ---- helpers --------------------------------------------------------------------------------------------------------
function cborEncode(v) {
  const head = (major, n) => {
    if (n < 24) return Buffer.from([(major << 5) | n]);
    if (n < 256) return Buffer.from([(major << 5) | 24, n]);
    if (n < 65536) { const b = Buffer.alloc(3); b[0] = (major << 5) | 25; b.writeUInt16BE(n, 1); return b; }
    const b = Buffer.alloc(5); b[0] = (major << 5) | 26; b.writeUInt32BE(n, 1); return b;
  };
  if (Buffer.isBuffer(v)) return Buffer.concat([head(2, v.length), v]);
  if (typeof v === "string") { const b = Buffer.from(v); return Buffer.concat([head(3, b.length), b]); }
  if (typeof v === "number") return v >= 0 ? head(0, v) : head(1, -1 - v);
  if (Array.isArray(v)) return Buffer.concat([head(4, v.length), ...v.map(cborEncode)]);
  if (v instanceof Map) return Buffer.concat([head(5, v.size), ...[...v].flatMap(([k, x]) => [cborEncode(k), cborEncode(x)])]);
  throw new Error("cborEncode: " + typeof v);
}
function x509pem(der) { return `-----BEGIN CERTIFICATE-----\n${b64(der).match(/.{1,64}/g).join("\n")}\n-----END CERTIFICATE-----`; }
void derParse;
