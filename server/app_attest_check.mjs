// Checks App Attest attestations, assertions and receipts on your own server. Node 18 or newer, no packages.
// The rules: https://developer.apple.com/documentation/devicecheck/validating-apps-that-connect-to-your-server
//            https://developer.apple.com/documentation/devicecheck/assessing-fraud-risk
// Copy this file into your server. Every function returns { ok: true, ... } or { ok: false, reason }; none throws.
import crypto from "node:crypto";

// Apple App Attestation Root CA (https://www.apple.com/certificateauthority/Apple_App_Attestation_Root_CA.pem),
// SHA-256 1C:B9:82:3B:A2:8B:A6:AD:2D:33:A0:06:94:1D:E2:AE:4F:51:3E:F1:D4:E8:31:B9:F7:E0:FA:7B:62:42:C9:32
export const APP_ATTEST_ROOT_PEM = `-----BEGIN CERTIFICATE-----
MIICITCCAaegAwIBAgIQC/O+DvHN0uD7jG5yH2IXmDAKBggqhkjOPQQDAzBSMSYw
JAYDVQQDDB1BcHBsZSBBcHAgQXR0ZXN0YXRpb24gUm9vdCBDQTETMBEGA1UECgwK
QXBwbGUgSW5jLjETMBEGA1UECAwKQ2FsaWZvcm5pYTAeFw0yMDAzMTgxODMyNTNa
Fw00NTAzMTUwMDAwMDBaMFIxJjAkBgNVBAMMHUFwcGxlIEFwcCBBdHRlc3RhdGlv
biBSb290IENBMRMwEQYDVQQKDApBcHBsZSBJbmMuMRMwEQYDVQQIDApDYWxpZm9y
bmlhMHYwEAYHKoZIzj0CAQYFK4EEACIDYgAERTHhmLW07ATaFQIEVwTtT4dyctdh
NbJhFs/Ii2FdCgAHGbpphY3+d8qjuDngIN3WVhQUBHAoMeQ/cLiP1sOUtgjqK9au
Yen1mMEvRq9Sk3Jm5X8U62H+xTD3FE9TgS41o0IwQDAPBgNVHRMBAf8EBTADAQH/
MB0GA1UdDgQWBBSskRBTM72+aEH/pwyp5frq5eWKoTAOBgNVHQ8BAf8EBAMCAQYw
CgYIKoZIzj0EAwMDaAAwZQIwQgFGnByvsiVbpTKwSga0kP0e8EeDS4+sQmTvb7vn
53O5+FRXgeLhpJ06ysC5PrOyAjEAp5U4xDgEgllF7En3VcE3iexZZtKeYnpqtijV
oyFraWVIyd/dganmrduC1bmTBGwD
-----END CERTIFICATE-----`;
export const APP_ATTEST_ROOT_SHA256 = "1CB9823BA28BA6AD2D33A006941DE2AE4F513EF1D4E831B9F7E0FA7B6242C932";

// Apple Root CA - G3 (https://www.apple.com/certificateauthority/AppleRootCA-G3.cer): signs the receipts.
// SHA-256 63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79
export const APPLE_ROOT_G3_SHA256 = "63343ABFB89A6A03EBB57E9B3F5FA7BE7C4F5C756F3017B3A8C488C3653E9179";

const OID_NONCE = "1.2.840.113635.100.8.2";
const OID_MAC_ACL = "1.2.840.113635.100.8.6";
const MAC_ACL_EXPECTED = "MEAMAjExMDowCQwCb2uhAwEB/zAJDAJvYaEDAQH/MAsMBG9kZWyhAwEB/zAVDARvc2duoAYMBHJzZWMwBaYDAgEB";
const AAGUID_PRODUCTION = Buffer.concat([Buffer.from("appattest"), Buffer.alloc(7)]);
const AAGUID_DEVELOPMENT = Buffer.from("appattestdevelop");
const MAX_INPUT = 64 * 1024;        // a real attestation is about 5.5 KB, an assertion about 0.2 KB
export const VALIDATION_CATEGORIES = { 0: "invalid", 1: "os", 2: "testflight", 3: "development", 4: "app_store", 5: "enterprise_or_ad_hoc", 6: "developer_id", 10: "other" };

const sha256 = (...parts) => { const h = crypto.createHash("sha256"); for (const p of parts) h.update(p); return h.digest(); };
const fail = (reason, step) => ({ ok: false, reason, step });
const same = (a, b) => Buffer.isBuffer(a) && Buffer.isBuffer(b) && a.length === b.length && crypto.timingSafeEqual(a, b);

/** Base64 or base64url text (or a Buffer) to a Buffer; null when it isn't one. */
export function toBytes(v, max = MAX_INPUT) {
  if (Buffer.isBuffer(v) || v instanceof Uint8Array) return v.length <= max ? Buffer.from(v) : null;
  if (typeof v !== "string" || v.length === 0 || v.length > max * 4 / 3 + 4) return null;
  const s = v.trim().replace(/-/g, "+").replace(/_/g, "/");
  if (!/^[A-Za-z0-9+/]*={0,2}$/.test(s)) return null;
  const b = Buffer.from(s, "base64");
  return b.length > 0 && b.length <= max ? b : null;
}
const textOrBytes = (v) => (typeof v === "string" ? Buffer.from(v, "utf8") : Buffer.isBuffer(v) || v instanceof Uint8Array ? Buffer.from(v) : null);

// ---- CBOR (RFC 8949): the subset App Attest uses, definite lengths only ------------------------------------------
export function cborDecode(buf, start = 0) {
  let p = start, depth = 0;
  const need = (n) => { if (p + n > buf.length) throw new Error("CBOR cut short"); };
  function len(info) {
    if (info < 24) return info;
    const n = info === 24 ? 1 : info === 25 ? 2 : info === 26 ? 4 : info === 27 ? 8 : 0;
    if (!n) throw new Error("CBOR indefinite or reserved length");
    need(n);
    let v = 0;
    for (let i = 0; i < n; i++) v = v * 256 + buf[p + i];
    p += n;
    if (!Number.isSafeInteger(v)) throw new Error("CBOR number too large");
    return v;
  }
  function item() {
    if (++depth > 16) throw new Error("CBOR too deep");
    need(1);
    const b = buf[p++], major = b >> 5, info = b & 31;
    let out;
    if (major === 0) out = len(info);
    else if (major === 1) out = -1 - len(info);
    else if (major === 2 || major === 3) {
      const n = len(info); need(n);
      out = major === 2 ? buf.subarray(p, p + n) : buf.toString("utf8", p, p + n);
      p += n;
    } else if (major === 4) {
      const n = len(info); if (n > 1000) throw new Error("CBOR array too long");
      out = []; for (let i = 0; i < n; i++) out.push(item());
    } else if (major === 5) {
      const n = len(info); if (n > 1000) throw new Error("CBOR map too long");
      out = new Map();
      for (let i = 0; i < n; i++) { const k = item(); if (out.has(k)) throw new Error("CBOR key twice"); out.set(k, item()); }
    } else if (major === 7 && info >= 20 && info <= 22) out = info === 20 ? false : info === 21 ? true : null;
    else throw new Error("CBOR type not used by App Attest");
    depth--;
    return out;
  }
  const value = item();
  return { value, end: p };
}

// ---- DER / BER (X.509 certificates, the receipt's PKCS #7 container) ------------------------------------------------
// node: { tag, cls, cons, start, end, hdr, kids?, bytes } ; bytes = the contents (constructed OCTET STRINGs joined)
export function derParse(buf, start = 0, end = buf.length, depth = 0) {
  if (depth > 24) throw new Error("ASN.1 too deep");
  if (start + 2 > end) throw new Error("ASN.1 cut short");
  let p = start;
  const first = buf[p++], cls = first >> 6, cons = (first & 0x20) !== 0;
  let tag = first & 0x1f;
  if (tag === 0x1f) { tag = 0; let b; let n = 0; do { if (p >= end || ++n > 4) throw new Error("ASN.1 bad tag"); b = buf[p++]; tag = tag * 128 + (b & 0x7f); } while (b & 0x80); }
  if (p >= end) throw new Error("ASN.1 cut short");
  let lb = buf[p++], len = -1;
  if (lb < 0x80) len = lb;
  else if (lb === 0x80) { if (!cons) throw new Error("ASN.1 indefinite primitive"); }
  else { const n = lb & 0x7f; if (n > 4 || p + n > end) throw new Error("ASN.1 bad length"); len = 0; for (let i = 0; i < n; i++) len = len * 256 + buf[p++]; }
  const hdr = p - start, node = { tag, cls, cons, start, hdr };
  if (len >= 0) {
    if (p + len > end) throw new Error("ASN.1 length past the end");
    node.end = p + len;
    if (cons) { node.kids = []; let q = p; while (q < node.end) { const k = derParse(buf, q, node.end, depth + 1); node.kids.push(k); q = k.end; } }
    else node.bytes = buf.subarray(p, node.end);
  } else {                                     // BER indefinite length: children until 00 00
    node.kids = []; let q = p;
    for (;;) {
      if (q + 2 > end) throw new Error("ASN.1 missing end of contents");
      if (buf[q] === 0 && buf[q + 1] === 0) { q += 2; break; }
      const k = derParse(buf, q, end, depth + 1); node.kids.push(k); q = k.end;
      if (node.kids.length > 10000) throw new Error("ASN.1 too many items");
    }
    node.end = q;
  }
  if (cons && cls === 0 && tag === 4) node.bytes = Buffer.concat(node.kids.map((k) => k.bytes || Buffer.alloc(0)));  // BER OCTET STRING in parts
  return node;
}
function oidText(b) {
  const out = [Math.floor(b[0] / 40), b[0] % 40]; let v = 0;
  for (let i = 1; i < b.length; i++) { v = v * 128 + (b[i] & 0x7f); if (!(b[i] & 0x80)) { out.push(v); v = 0; } }
  return out.join(".");
}
const oidOf = (n) => { if (!n || n.cls !== 0 || n.tag !== 6 || n.cons) throw new Error("an OID was expected"); return oidText(n.bytes); };
const intOf = (n) => { if (!n || n.cls !== 0 || n.tag !== 2 || n.cons || n.bytes.length > 6) throw new Error("an INTEGER was expected"); let v = 0; for (const x of n.bytes) v = v * 256 + x; return v; };
const isSeq = (n) => n && n.cls === 0 && n.tag === 16 && n.kids;

/** The extensions of a DER certificate: Map oid -> extnValue bytes. */
function certExtensions(der) {
  const cert = derParse(der); const tbs = cert.kids && cert.kids[0];
  const out = new Map();
  if (!isSeq(tbs)) throw new Error("not a certificate");
  const ext = tbs.kids.find((k) => k.cls === 2 && k.tag === 3);
  if (!ext) return out;
  for (const e of ext.kids[0].kids) {
    const oid = oidOf(e.kids[0]), val = e.kids[e.kids.length - 1].bytes;
    if (out.has(oid)) throw new Error("extension twice");
    out.set(oid, val);
  }
  return out;
}
function onlyOctetString(node, found = []) {   // every OCTET STRING inside, depth first
  if (node.cls === 0 && node.tag === 4 && !node.cons) found.push(node.bytes);
  for (const k of node.kids || []) onlyOctetString(k, found);
  return found;
}

// ---- certificates ---------------------------------------------------------------------------------------------------
function x509(der) { try { return new crypto.X509Certificate(der); } catch { return null; } }
const fingerprint = (c) => c.fingerprint256.replace(/:/g, "").toUpperCase();
function inDate(c, now) { return new Date(c.validFrom) <= now && now <= new Date(c.validTo); }
function chainOk(list, root, now) {            // list: leaf first; each is signed by the next, the last by root
  const all = [...list, root];
  for (let i = 0; i < all.length; i++) {
    if (!inDate(all[i], now)) return `certificate ${i} is outside its dates (${all[i].validFrom} .. ${all[i].validTo})`;
    if (i < all.length - 1) {
      if (!all[i].checkIssued(all[i + 1]) || !all[i].verify(all[i + 1].publicKey)) return `certificate ${i} is not signed by the next one`;
      if (i > 0 && !all[i].ca) return `certificate ${i} is not a CA`;
    }
  }
  return "";
}
/** Uncompressed P-256 point (65 bytes) of a certificate or key. */
function rawPoint(keyObject) {
  const j = keyObject.export({ format: "jwk" });
  if (j.kty !== "EC" || j.crv !== "P-256") return null;
  return Buffer.concat([Buffer.from([4]), Buffer.from(j.x, "base64url"), Buffer.from(j.y, "base64url")]);
}
/** A P-256 public key from what you stored: PEM text, a KeyObject, or the 65-byte point (Buffer or base64). */
export function publicKeyFrom(v) {
  try {
    if (v instanceof crypto.KeyObject) return v;
    if (typeof v === "string" && v.includes("BEGIN")) return crypto.createPublicKey(v);
    const b = toBytes(v, 200);
    if (!b || b.length !== 65 || b[0] !== 4) return null;
    return crypto.createPublicKey({ key: { kty: "EC", crv: "P-256", x: b.subarray(1, 33).toString("base64url"), y: b.subarray(33).toString("base64url") }, format: "jwk" });
  } catch { return null; }
}

// ---- authenticator data -------------------------------------------------------------------------------------------
function parseAuthData(ad, attested) {
  if (ad.length < 37) throw new Error("authenticator data too short");
  const r = { rpIdHash: ad.subarray(0, 32), flags: ad[32], counter: ad.readUInt32BE(33) };
  let p = 37;
  if (attested) {
    if (!(r.flags & 0x40)) throw new Error("no attested credential data");
    if (ad.length < p + 18) throw new Error("authenticator data too short");
    r.aaguid = ad.subarray(p, p + 16); p += 16;
    const n = ad.readUInt16BE(p); p += 2;
    if (n !== 32 || ad.length < p + n) throw new Error("bad credential id");
    r.credentialId = ad.subarray(p, p + n); p += n;
    const k = cborDecode(ad, p); r.coseKey = k.value; p = k.end;
  }
  if (p < ad.length) {                          // extensions (2026+): apple_validation_category_01, apple_bundle_version_01
    const e = cborDecode(ad, p);
    if (!(e.value instanceof Map)) throw new Error("extensions are not a map");
    if (e.end !== ad.length) throw new Error("bytes after the extensions");
    r.extensions = e.value;
  }
  if (r.extensions) {
    const cat = r.extensions.get("apple_validation_category_01") ?? r.extensions.get("validationCategory");
    if (Buffer.isBuffer(cat) && cat.length === 4) r.validationCategory = cat.readUInt32LE(0);
    else if (Number.isInteger(cat)) r.validationCategory = cat;
    const ver = r.extensions.get("apple_bundle_version_01") ?? r.extensions.get("bundleVersion");
    if (typeof ver === "string") r.bundleVersion = ver;
  }
  return r;
}
function categoryProblem(cat, opts) {
  if (cat === undefined) return opts.requireExtensions ? "no apple_validation_category_01 (older OS?)" : "";
  if (opts.allowedValidationCategories) return opts.allowedValidationCategories.includes(cat) ? "" : `validation category ${cat} is not allowed`;
  return cat === 0 || cat === 7 || cat === 8 || cat === 9 ? `validation category ${cat} is never valid for an app` : "";
}
function appIdOf(o) {
  if (typeof o.appId === "string" && o.appId.includes(".")) return o.appId;
  if (typeof o.teamId === "string" && typeof o.bundleId === "string" && o.teamId && o.bundleId) return `${o.teamId}.${o.bundleId}`;
  return "";
}

/**
 * Checks the attestation object that app_attest_attest_key gave the game (Apple's steps 1-9, plus the receipt).
 *   attestation   base64 (or Buffer) from the game
 *   keyId         base64 key id from app_attest_generate_key
 *   challenge     the one-time challenge your server gave the game (text or Buffer); the game passed it as client_data,
 *                 so clientDataHash = SHA-256(challenge). Or give clientDataHash (base64/Buffer) yourself.
 *   appId         "TEAMID.bundle.id" (or teamId + bundleId). On macOS the bundle id part is the signing identifier.
 *   environment   "production" (default), "development" or "any"
 *   platform      "ios" (default; also iPadOS, tvOS, visionOS) or "macos" (adds Apple's aclBlob check)
 *   now           Date for the certificate dates (default: now). Apple's sample needs 2026-04-21.
 *   checkReceipt  true (default): the receipt's signature, chain to Apple Root CA - G3, app id and key must also fit
 *   allowedValidationCategories  e.g. [4] for App Store only; default: all but 0, 7, 8, 9
 *   requireExtensions            true: refuse attestations without the validation category (older OS versions)
 * Returns { ok, publicKeyPem, publicKey (65-byte point, base64), keyId, counter: 0, environment, validationCategory,
 *           bundleVersion, receipt (base64, keep it), receiptInfo } or { ok: false, reason, step }.
 */
export function verifyAttestation(o = {}) {
  try {
    const now = o.now instanceof Date ? o.now : new Date();
    const att = toBytes(o.attestation); if (!att) return fail("the attestation is not base64 or is too long", 0);
    const keyId = toBytes(o.keyId, 64); if (!keyId || keyId.length !== 32) return fail("the key id is not 32 bytes of base64", 0);
    const appId = appIdOf(o); if (!appId) return fail("appId (TEAMID.bundle.id) or teamId + bundleId is needed", 0);
    const env = o.environment || "production";
    if (!["production", "development", "any"].includes(env)) return fail("environment must be production, development or any", 0);
    let clientDataHash;
    if (o.clientDataHash !== undefined) { clientDataHash = Buffer.isBuffer(o.clientDataHash) ? o.clientDataHash : toBytes(o.clientDataHash, 1024); if (!clientDataHash || !clientDataHash.length || clientDataHash.length > 1024) return fail("clientDataHash must be 1 to 1024 bytes", 0); }
    else { const c = textOrBytes(o.challenge); if (!c || c.length === 0) return fail("the challenge is missing", 0); clientDataHash = sha256(c); }

    let top;
    try { const d = cborDecode(att); if (d.end !== att.length) return fail("bytes after the attestation object", 0); top = d.value; }
    catch (e) { return fail("the attestation is not CBOR: " + e.message, 0); }
    if (!(top instanceof Map) || top.get("fmt") !== "apple-appattest") return fail("fmt is not apple-appattest", 0);
    const stmt = top.get("attStmt"), authData = top.get("authData");
    if (!(stmt instanceof Map) || !Buffer.isBuffer(authData)) return fail("attStmt or authData is missing", 0);
    const x5c = stmt.get("x5c"), receipt = stmt.get("receipt");
    if (!Array.isArray(x5c) || x5c.length !== 2 || !x5c.every(Buffer.isBuffer)) return fail("x5c must hold the leaf and the intermediate certificate", 1);

    // 1. the chain up to Apple's App Attest root
    const leaf = x509(x5c[0]), mid = x509(x5c[1]), root = x509(o.rootPem || APP_ATTEST_ROOT_PEM);
    if (!leaf || !mid || !root) return fail("a certificate can't be read", 1);
    if (!o.rootPem && fingerprint(root) !== APP_ATTEST_ROOT_SHA256) return fail("the built-in root certificate was changed", 1);
    const chain = chainOk([leaf, mid], root, now); if (chain) return fail(chain, 1);
    // 2-4. nonce = SHA-256(authData || clientDataHash) is in the leaf's extension 1.2.840.113635.100.8.2
    const nonce = sha256(authData, clientDataHash);
    const exts = certExtensions(x5c[0]);
    const nonceExt = exts.get(OID_NONCE); if (!nonceExt) return fail("the leaf has no nonce extension", 4);
    const octets = onlyOctetString(derParse(nonceExt));
    if (octets.length !== 1 || !same(octets[0], nonce)) return fail("the nonce doesn't match: another challenge, or changed data", 4);
    if (o.platform === "macos") {
      const acl = exts.get(OID_MAC_ACL); const a = acl && onlyOctetString(derParse(acl));
      if (!a || a.length !== 1 || a[0].toString("base64") !== MAC_ACL_EXPECTED) return fail("macOS key access policy is not the one for SIP + full security", 4);
    }
    // 5. SHA-256 of the leaf's public key is the key id
    const point = rawPoint(leaf.publicKey); if (!point) return fail("the leaf key is not P-256", 5);
    if (!same(sha256(point), keyId)) return fail("the certificate's key is not the key id the game sent", 5);
    // 6-9. authenticator data
    let ad; try { ad = parseAuthData(authData, true); } catch (e) { return fail("authenticator data: " + e.message, 6); }
    if (!same(ad.rpIdHash, sha256(Buffer.from(appId)))) return fail("the app id doesn't match (team id, bundle id)", 6);
    if (ad.counter !== 0) return fail("the counter is not 0", 7);
    const isProd = same(ad.aaguid, AAGUID_PRODUCTION), isDev = same(ad.aaguid, AAGUID_DEVELOPMENT);
    if (!isProd && !isDev) return fail("unknown aaguid", 8);
    const gotEnv = isProd ? "production" : "development";
    if (env !== "any" && env !== gotEnv) return fail(`the key is from the ${gotEnv} environment`, 8);
    if (!same(ad.credentialId, keyId)) return fail("credentialId is not the key id", 9);
    const cose = ad.coseKey;
    if (!(cose instanceof Map) || cose.get(1) !== 2 || cose.get(-1) !== 1 || !same(Buffer.concat([Buffer.from([4]), cose.get(-2) || Buffer.alloc(0), cose.get(-3) || Buffer.alloc(0)]), point))
      return fail("the key in the authenticator data is not the certificate's key", 9);
    const cat = categoryProblem(ad.validationCategory, o); if (cat) return fail(cat, 10);
    if (o.bundleVersion !== undefined && ad.bundleVersion !== o.bundleVersion) return fail(`bundle version is ${ad.bundleVersion}, not ${o.bundleVersion}`, 11);

    const result = {
      ok: true, keyId: keyId.toString("base64"), counter: 0, environment: gotEnv,
      publicKeyPem: leaf.publicKey.export({ type: "spki", format: "pem" }), publicKey: point.toString("base64"),
      validationCategory: ad.validationCategory, validationCategoryName: VALIDATION_CATEGORIES[ad.validationCategory],
      bundleVersion: ad.bundleVersion, receipt: Buffer.isBuffer(receipt) ? receipt.toString("base64") : "", receiptInfo: null,
    };
    if (o.checkReceipt !== false) {
      if (!Buffer.isBuffer(receipt)) return fail("the attestation has no receipt", 12);
      const r = verifyReceipt({ receipt, appId, attestedCertificate: x5c[0], now, maxAgeSeconds: 0, rootG3Pem: o.rootG3Pem });
      if (!r.ok) return fail("receipt: " + r.reason, 12);
      if (r.type !== "ATTEST") return fail("the receipt is not an ATTEST receipt", 12);
      result.receiptInfo = r;
    }
    return result;
  } catch (e) { return fail("can't read the attestation: " + e.message, 0); }
}

/**
 * Checks an assertion from app_attest_generate_assertion.
 *   assertion        base64 (or Buffer) from the game
 *   clientData       exactly the text (or bytes) the game passed as client_data; check its contents (challenge!) yourself
 *   publicKey        what verifyAttestation gave you (publicKeyPem or publicKey)
 *   appId            "TEAMID.bundle.id" (or teamId + bundleId)
 *   previousCounter  the counter you stored for this key (0 after the attestation)
 * Returns { ok, counter (store it), validationCategory, bundleVersion } or { ok: false, reason, step }.
 */
export function verifyAssertion(o = {}) {
  try {
    const as = toBytes(o.assertion, 4096); if (!as) return fail("the assertion is not base64 or is too long", 0);
    const cd = textOrBytes(o.clientData); if (!cd || cd.length === 0 || cd.length > MAX_INPUT) return fail("clientData is missing or too long", 0);
    const key = publicKeyFrom(o.publicKey); if (!key) return fail("publicKey is not a P-256 key", 0);
    const appId = appIdOf(o); if (!appId) return fail("appId (TEAMID.bundle.id) or teamId + bundleId is needed", 0);
    const prev = Number.isSafeInteger(o.previousCounter) && o.previousCounter >= 0 ? o.previousCounter : -1;
    if (prev < 0) return fail("previousCounter must be the stored counter (0 after the attestation)", 0);
    let m;
    try { const d = cborDecode(as); if (d.end !== as.length) return fail("bytes after the assertion", 0); m = d.value; }
    catch (e) { return fail("the assertion is not CBOR: " + e.message, 0); }
    const sig = m instanceof Map && m.get("signature"), ad = m instanceof Map && m.get("authenticatorData");
    if (!Buffer.isBuffer(sig) || !Buffer.isBuffer(ad)) return fail("signature or authenticatorData is missing", 0);
    // 1-3. nonce = SHA-256(authenticatorData || SHA-256(clientData)), signed with the attested key (ECDSA P-256, SHA-256)
    const nonce = sha256(ad, sha256(cd));
    let good = false;
    try { good = crypto.verify("sha256", nonce, { key, dsaEncoding: "der" }, sig); } catch { good = false; }
    if (!good) return fail("wrong signature: another key, or changed data", 3);
    let a; try { a = parseAuthData(ad, false); } catch (e) { return fail("authenticator data: " + e.message, 4); }
    if (!same(a.rpIdHash, sha256(Buffer.from(appId)))) return fail("the app id doesn't match", 4);
    if (a.counter <= prev) return fail(`the counter ${a.counter} is not above ${prev}: a replay?`, 5);
    const cat = categoryProblem(a.validationCategory, o); if (cat) return fail(cat, 7);
    if (o.bundleVersion !== undefined && a.bundleVersion !== undefined && a.bundleVersion !== o.bundleVersion) return fail(`bundle version is ${a.bundleVersion}`, 8);
    return { ok: true, counter: a.counter, validationCategory: a.validationCategory, validationCategoryName: VALIDATION_CATEGORIES[a.validationCategory], bundleVersion: a.bundleVersion };
  } catch (e) { return fail("can't read the assertion: " + e.message, 0); }
}

/**
 * Checks an App Attest receipt (the one inside the attestation, or a new one from refreshReceipt):
 * signature, chain to Apple Root CA - G3, app id, attested key, age. Returns its fields.
 *   receipt              base64 or Buffer
 *   appId                "TEAMID.bundle.id"
 *   attestedCertificate  the leaf certificate (DER Buffer or base64) you stored, or omit
 *   maxAgeSeconds        refuse a receipt created longer ago (Apple: 300 for new receipts); 0 = don't check
 *   now                  Date (default now)
 * Returns { ok, type: "ATTEST"|"RECEIPT", appId, environment, riskMetric (number or null), createdAt, notBefore,
 *           expiresAt, token, clientHash } or { ok: false, reason }.
 */
export function verifyReceipt(o = {}) {
  try {
    const now = o.now instanceof Date ? o.now : new Date();
    const buf = toBytes(o.receipt); if (!buf) return fail("the receipt is not base64 or is too long");
    // ContentInfo { OID signedData, [0] SignedData { version 1, SET { sha256 }, SEQ { OID data, [0] OCTET STRING },
    //               [0] certificates, SET { SignerInfo } } } - every tag is checked, the parser accepts BER
    const U = 0, C = 2, SEQ = 16, SET = 17, INT = 2, OCT = 4;
    const kid = (n, i, cls, tag) => {
      const k = n && n.kids && n.kids[i];
      if (!k || k.cls !== cls || k.tag !== tag || ((tag === SEQ || tag === SET || cls === C) && !k.kids)) throw new Error("unexpected ASN.1 layout");
      return k;
    };
    const ci = derParse(buf);
    if (ci.cls !== U || ci.tag !== SEQ || !ci.kids || ci.kids.length !== 2 || ci.end !== buf.length) return fail("not a PKCS #7 container");
    if (oidOf(ci.kids[0]) !== "1.2.840.113549.1.7.2") return fail("not a PKCS #7 signed-data container");
    const sd = kid(kid(ci, 1, C, 0), 0, U, SEQ);
    if (sd.kids.length !== 5) return fail("signed data: unexpected layout (CRLs?)");
    const sha256Alg = (n) => ["300d06096086480165030402010500", "300b0609608648016503040201"].includes(buf.subarray(n.start, n.end).toString("hex"));
    const digests = kid(sd, 1, U, SET);
    if (intOf(kid(sd, 0, U, INT)) !== 1 || digests.kids.length !== 1 || !sha256Alg(digests.kids[0])) return fail("the receipt's digest is not SHA-256");
    const encap = kid(sd, 2, U, SEQ);
    if (encap.kids.length !== 2 || oidOf(encap.kids[0]) !== "1.2.840.113549.1.7.1") return fail("the content is not data");
    const octets = kid(kid(encap, 1, C, 0), 0, U, OCT);
    if (octets.kids && octets.kids.some((k) => k.cls !== U || k.tag !== OCT || k.cons)) return fail("broken content");
    const content = octets.bytes;
    const certsNode = kid(sd, 3, C, 0), signers = kid(sd, 4, U, SET);
    if (signers.kids.length !== 1) return fail("one signer is expected");
    if (certsNode.kids.some((k) => k.cls !== U || k.tag !== SEQ)) return fail("broken certificate list");
    const certs = certsNode.kids.map((k) => x509(buf.subarray(k.start, k.end)));
    if (certs.some((c) => !c)) return fail("a certificate can't be read");
    const g3 = o.rootG3Pem ? x509(o.rootG3Pem) : certs.find((c) => fingerprint(c) === APPLE_ROOT_G3_SHA256);
    if (!g3 || (o.rootG3Pem && !o.allowOtherRoot && fingerprint(g3) !== APPLE_ROOT_G3_SHA256)) return fail("Apple Root CA - G3 is not in the receipt");
    // SignerInfo { version 1, issuerAndSerialNumber, sha256, [0] signed attributes?, ecdsa-with-SHA256, OCTET STRING signature }
    const si = kid(signers, 0, U, SEQ);
    const n = si.kids.length, hasAttrs = n === 6;
    if (n !== 5 && n !== 6) return fail("signer: unexpected layout");
    const sid = kid(si, 1, U, SEQ), sidIssuer = kid(sid, 0, U, SEQ);
    if (intOf(kid(si, 0, U, INT)) !== 1 || sid.kids.length !== 2) return fail("the signer is not named by issuer and serial number");
    const serial = kid(sid, 1, U, INT).bytes.toString("hex").replace(/^(00)+(?=.)/, "").toUpperCase();
    if (!sha256Alg(kid(si, 2, U, SEQ))) return fail("the receipt's digest is not SHA-256");
    if (buf.subarray(si.kids[n - 2].start, si.kids[n - 2].end).toString("hex") !== "300a06082a8648ce3d040302" || kid(si, n - 2, U, SEQ).kids.length !== 1)
      return fail("the receipt's signature is not ecdsa-with-SHA256");
    const sigNode = kid(si, n - 1, U, OCT);
    if (sigNode.cons) return fail("broken signature");
    const leaf = certs.find((c) => !c.ca && c.serialNumber.replace(/^(00)+(?=.)/, "").toUpperCase() === serial);
    const mid = leaf && certs.find((c) => c.ca && c !== g3 && leaf.checkIssued(c));
    if (!leaf || !mid) return fail("the signing certificate or its CA is missing");
    const tbs = derParse(leaf.raw).kids[0], issuer = tbs.kids[tbs.kids[0].cls === 2 ? 3 : 2];
    if (!same(leaf.raw.subarray(issuer.start, issuer.end), buf.subarray(sidIssuer.start, sidIssuer.end))) return fail("the signer's issuer is not the signing certificate's");
    const chain = chainOk([leaf, mid], g3, now); if (chain) return fail(chain);
    if (!/Application Attestation Fraud Receipt Signing/.test(leaf.subject)) return fail("the receipt is not signed by Apple's receipt signing certificate");
    let signedBytes = content;
    if (hasAttrs) {                              // the signature covers the attributes; their messageDigest covers the content
      const signedAttrs = kid(si, 3, C, 0);
      const md = signedAttrs.kids.find((a) => oidOf(a.kids[0]) === "1.2.840.113549.1.9.4");
      if (!md || !same(kid(kid(md, 1, U, SET), 0, U, OCT).bytes, sha256(content))) return fail("the receipt's message digest doesn't match");
      if (buf[signedAttrs.start + 1] === 0x80) return fail("signed attributes must have a definite length");
      signedBytes = Buffer.concat([Buffer.from([0x31]), buf.subarray(signedAttrs.start + 1, signedAttrs.end)]);
    }
    if (!crypto.verify("sha256", signedBytes, { key: leaf.publicKey, dsaEncoding: "der" }, sigNode.bytes)) return fail("wrong receipt signature");
    // payload: SET OF SEQUENCE { INTEGER type, INTEGER version, OCTET STRING value }
    const f = new Map(), payload = derParse(content);
    if (payload.cls !== U || payload.tag !== SET || !payload.kids || payload.end !== content.length) return fail("broken receipt payload");
    for (let i = 0; i < payload.kids.length; i++) {
      const e = kid(payload, i, U, SEQ), t = intOf(kid(e, 0, U, INT));
      if (f.has(t)) return fail(`receipt field ${t} twice`);
      f.set(t, kid(e, 2, U, OCT).bytes);
    }
    const txt = (n) => (f.has(n) ? f.get(n).toString("utf8") : "");
    const r = {
      ok: true, type: txt(6), appId: txt(2), environment: txt(7) || "production", token: txt(5),
      clientHash: f.has(4) ? f.get(4).toString("base64") : "", riskMetric: f.has(17) ? Number(txt(17)) : null,
      createdAt: txt(12), notBefore: txt(19), expiresAt: txt(21),
    };
    if (o.appId && r.appId !== o.appId) return fail(`the receipt is for ${r.appId}`);
    if (o.attestedCertificate !== undefined) {
      const want = toBytes(o.attestedCertificate); if (!want || !f.has(3) || !same(f.get(3), want)) return fail("the receipt is for another key");
    }
    if (o.maxAgeSeconds > 0) {
      const t = Date.parse(r.createdAt); if (!(t > 0) || (now - t) / 1000 > o.maxAgeSeconds || t - now > 300000) return fail("the receipt is too old");
    }
    return r;
  } catch (e) { return fail("can't read the receipt: " + e.message); }
}

/**
 * The token Apple's attestationData endpoint wants (ES256, like APNs). keyId and privateKeyPem come from a key with
 * DeviceCheck turned on in your Apple Developer account. Never put the private key in the game.
 */
export function makeDeviceCheckJwt({ keyId, teamId, privateKeyPem, now = Date.now() }) {
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
  const head = b64({ alg: "ES256", kid: keyId }), body = b64({ iss: teamId, iat: Math.floor(now / 1000) });
  const sig = crypto.sign("sha256", Buffer.from(`${head}.${body}`), { key: privateKeyPem, dsaEncoding: "ieee-p1363" });
  return `${head}.${body}.${sig.toString("base64url")}`;
}

/**
 * Sends a receipt to Apple and gets a new one with the risk metric (how many keys this device attested in 30 days).
 * Returns { ok, receipt (base64, store it in place of the old one), status } or { ok: false, status, reason }.
 * Status 304: too early (wait until notBefore). Never tried against Apple by GMAppAttest's author: needs a real key.
 */
export async function refreshReceipt({ receipt, jwt, environment = "production", baseUrl }) {
  const url = (baseUrl || (environment === "development" ? "https://data-development.appattest.apple.com" : "https://data.appattest.apple.com")) + "/v1/attestationData";
  const b = toBytes(receipt); if (!b) return { ok: false, status: 0, reason: "the receipt is not base64" };
  try {
    const res = await fetch(url, { method: "POST", headers: { Authorization: jwt, "Content-Type": "application/octet-stream" }, body: b.toString("base64") });
    const text = await res.text();
    if (res.status !== 200) return { ok: false, status: res.status, reason: text.slice(0, 200) || res.statusText };
    return toBytes(text.trim()) ? { ok: true, status: 200, receipt: text.trim() } : { ok: false, status: 200, reason: "the answer is not base64" };
  } catch (e) { return { ok: false, status: 0, reason: e.message }; }
}
