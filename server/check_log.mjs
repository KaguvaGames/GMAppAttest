// Checks what a real device made in the self-test with the server check: the attestation (with its receipt) and two
// assertions. The self-test writes one line "VERIFY {...}" to its log on a device where App Attest works.
//     node server/check_log.mjs <gmappattest_autotest_log.txt> --app-id TEAMID.bundle.id [--platform ios|macos]
// The app id is the signing team and bundle id of the app that ran (on macOS the signing identifier).
import fs from "node:fs";
import { verifyAttestation, verifyAssertion } from "./app_attest_check.mjs";

const args = process.argv.slice(2);
const opt = (n) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : undefined; };
const file = args[0], appId = opt("--app-id");
if (!file || !appId) { console.log("usage: node server/check_log.mjs <log> --app-id TEAMID.bundle.id [--platform ios|macos]"); process.exit(2); }
const line = fs.readFileSync(file, "utf8").split(/\r?\n/).find((l) => l.includes("VERIFY {"));
if (!line) { console.log("no VERIFY line in the log (App Attest did not work on that device?)"); process.exit(2); }
const v = JSON.parse(line.slice(line.indexOf("VERIFY ") + 7));
const platform = opt("--platform") || (v.platform === "macos" ? "macos" : "ios");
let bad = 0;
const show = (name, r, keys) => {
  if (!r.ok) bad++;
  console.log(`${r.ok ? "PASS" : "FAIL"} ${name}` + (r.ok ? "  " + keys.map((k) => `${k}=${JSON.stringify(r[k])}`).join(" ") : `  (${r.reason}, step ${r.step})`));
};
const a = verifyAttestation({ attestation: v.attestation, keyId: v.key_id, challenge: v.challenge, appId, environment: "any", platform });
show("attestation", a, ["environment", "validationCategoryName", "bundleVersion"]);
if (a.ok && a.receiptInfo) console.log(`     receipt: type ${a.receiptInfo.type}, environment ${a.receiptInfo.environment}, risk ${a.receiptInfo.riskMetric}, created ${a.receiptInfo.createdAt}`);
if (a.ok) {
  const s1 = verifyAssertion({ assertion: v.assertion, clientData: v.client_data, publicKey: a.publicKey, appId, previousCounter: 0 });
  show("assertion 1", s1, ["counter"]);
  const s2 = verifyAssertion({ assertion: v.assertion2, clientData: v.client_data2, publicKey: a.publicKey, appId, previousCounter: s1.ok ? s1.counter : 0 });
  show("assertion 2 (counter goes up)", s2, ["counter"]);
  const s3 = verifyAssertion({ assertion: v.assertion, clientData: v.client_data, publicKey: a.publicKey, appId, previousCounter: s2.ok ? s2.counter : 0 });
  if (s3.ok) bad++;
  console.log(`${s3.ok ? "FAIL" : "PASS"} assertion 1 again is refused as a replay  (${s3.reason})`);
  const s4 = verifyAssertion({ assertion: v.assertion, clientData: v.client_data2, publicKey: a.publicKey, appId, previousCounter: 0 });
  if (s4.ok) bad++;
  console.log(`${s4.ok ? "FAIL" : "PASS"} assertion 1 with other client data is refused  (${s4.reason})`);
}
const w = verifyAttestation({ attestation: v.attestation, keyId: v.key_id, challenge: v.challenge + "x", appId, environment: "any", platform });
if (w.ok) bad++;
console.log(`${w.ok ? "FAIL" : "PASS"} the attestation with another challenge is refused  (${w.reason})`);
console.log(bad ? `RESULT=FAIL (${bad})` : "RESULT=PASS");
process.exit(bad ? 1 : 0);
