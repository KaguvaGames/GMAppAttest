// A small server for a game that uses GMAppAttest. Node 18 or newer, no packages. An example: one process, keys in a
// JSON file. Read README.md first.
//   TEAM_ID=ABCDE12345 BUNDLE_ID=com.yourcompany.yourgame APP_ATTEST_ENV=development node server/server.mjs
import http from "node:http";
import fs from "node:fs";
import crypto from "node:crypto";
import { pathToFileURL } from "node:url";
import { verifyAttestation, verifyAssertion } from "./app_attest_check.mjs";

const CHALLENGE_SECONDS = 300;

export function makeServer({ teamId, bundleId, environment = "production", platform = "ios", file = "app_attest_keys.json",
                             now = () => new Date(), log = console.log, newChallenge = () => crypto.randomBytes(32).toString("base64"),
                             checks = { verifyAttestation, verifyAssertion } }) {
  if (!teamId || !bundleId) throw new Error("TEAM_ID and BUNDLE_ID are needed");
  const appId = `${teamId}.${bundleId}`;
  // keys: keyId -> { publicKeyPem, counter, environment, receipt, created }
  let db = { keys: {} };
  try { db = JSON.parse(fs.readFileSync(file, "utf8")); } catch { }
  const save = () => { if (!file) return; fs.writeFileSync(file + ".new", JSON.stringify(db)); fs.renameSync(file + ".new", file); };
  const challenges = new Map();                  // challenge -> expiry (ms); each one works once
  const take = (c) => {
    const t = typeof c === "string" && challenges.get(c);
    challenges.delete(c);
    return !!t && t >= now().getTime();
  };
  const read = (req) => new Promise((ok, no) => {
    let s = "", n = 0;
    req.on("data", (c) => { n += c.length; if (n > 100000) { no(new Error("too long")); req.destroy(); } else s += c; });
    req.on("end", () => { try { ok(JSON.parse(s)); } catch { no(new Error("not JSON")); } });
    req.on("error", no);
  });

  // What your game asks for. Here: a daily reward, given only to a real copy of the game.
  function action(name, body, key) {
    if (name === "daily_reward") return { coins: 100 };
    return null;
  }

  const routes = {
    // 1. The game asks for a challenge before every attestation and every assertion.
    "/challenge": () => {
      for (const [c, t] of challenges) if (t < now().getTime()) challenges.delete(c);
      if (challenges.size > 100000) return [503, { error: "busy" }];
      const c = newChallenge();
      challenges.set(c, now().getTime() + CHALLENGE_SECONDS * 1000);
      return [200, { challenge: c }];
    },
    // 2. Once per key: { key_id, attestation, challenge }. The game passed the challenge as client_data.
    "/attest": (b) => {
      if (!take(b.challenge)) return [400, { error: "unknown or old challenge" }];
      if (typeof b.key_id === "string" && db.keys[b.key_id]) return [409, { error: "this key is known already" }];
      const r = checks.verifyAttestation({ attestation: b.attestation, keyId: b.key_id, challenge: b.challenge, appId, environment, platform, now: now() });
      if (!r.ok) { log(`attest refused: ${r.reason}`); return [403, { error: "attestation refused" }]; }
      db.keys[r.keyId] = { publicKeyPem: r.publicKeyPem, counter: 0, environment: r.environment, receipt: r.receipt, created: now().toISOString() };
      save();
      return [200, { ok: true }];
    },
    // 3. Every protected request: { key_id, client_data, assertion }. client_data is the JSON text the game signed:
    //    { "challenge": "...", "action": "daily_reward", ... }.
    "/assert": (b) => {
      const k = typeof b.key_id === "string" && db.keys[b.key_id];
      if (!k) return [404, { error: "unknown key: attest first" }];
      let cd;
      try { cd = JSON.parse(b.client_data); } catch { return [400, { error: "client_data is not JSON" }]; }
      const r = checks.verifyAssertion({ assertion: b.assertion, clientData: b.client_data, publicKey: k.publicKeyPem, appId, previousCounter: k.counter });
      if (!r.ok) { log(`assert refused: ${r.reason}`); return [403, { error: "assertion refused" }]; }
      if (!take(cd.challenge)) return [400, { error: "unknown or old challenge" }];   // after the signature: nobody can burn others' challenges
      k.counter = r.counter;
      save();
      const answer = action(cd.action, cd, k);
      return answer ? [200, { ok: true, ...answer }] : [400, { error: "unknown action" }];
    },
  };

  return http.createServer(async (req, res) => {
    const send = (code, o) => { res.writeHead(code, { "Content-Type": "application/json", "Cache-Control": "no-store" }); res.end(JSON.stringify(o)); };
    const route = routes[new URL(req.url, "http://x").pathname];
    if (!route || req.method !== "POST") return send(404, { error: "not found" });
    try { const [code, o] = route(await read(req)); send(code, o); }
    catch (e) { send(400, { error: e.message }); }
  });
}

if (import.meta.url === pathToFileURL(process.argv[1] || "").href) {
  const port = Number(process.env.PORT || 8080);
  makeServer({ teamId: process.env.TEAM_ID, bundleId: process.env.BUNDLE_ID, environment: process.env.APP_ATTEST_ENV || "production",
               platform: process.env.APP_ATTEST_PLATFORM || "ios" })
    .listen(port, process.env.HOST || undefined, () => console.log(`GMAppAttest example server on port ${port}`));
}
