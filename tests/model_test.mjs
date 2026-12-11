import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const rootDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
const modelSource = fs
  .readFileSync(path.join(rootDir, "Model.js"), "utf8")
  .replace(/^\.pragma\s+library\s*\n/, "")

const sandbox = {}
vm.createContext(sandbox)
vm.runInContext(
  modelSource +
    "\nthis.__exports = { clampText, escapeMarkup, isSafeId, detectCountryFlag, stripLeadingFlag, formatBytes, formatRate, formatCompactRate, formatUptime, normalizeProtocol, parseStatus, parseProfiles, parsePingResults, parseRoutes, parseLeakReport, filterProfiles, pushSample, buildDemoFixture };",
  sandbox
)
const M = sandbox.__exports

// 1. Markup & injection neutralization regression checks
{
  const malicious = '<img src="https://tracker.invalid/x"> <b>Node & \'evil\'</b>\x00\x07'
  const escaped = M.escapeMarkup(malicious)
  assert.ok(!escaped.includes("<img"), "must neutralize <img tags")
  assert.ok(!escaped.includes("<b"), "must neutralize <b tags")
  assert.ok(escaped.includes("&lt;img"), "must escape <")
  assert.ok(escaped.includes("&amp;"), "must escape &")
  assert.ok(escaped.includes("&quot;"), "must escape quotes")
  assert.ok(escaped.includes("&#39;"), "must escape single quotes")
  assert.ok(!escaped.includes("\x00"), "must strip control bytes")
}

// 2. Safe identifier validation
{
  assert.equal(M.isSafeId("de-frankfurt_01"), true)
  assert.equal(M.isSafeId("../etc/passwd"), false)
  assert.equal(M.isSafeId("foo/bar"), false)
  assert.equal(M.isSafeId("$(whoami)"), false)
  assert.equal(M.isSafeId(""), false)
  assert.equal(M.isSafeId("a".repeat(200)), false)
}

// 3. Country flag detection (keywords, ISO tokens, and zero false positives)
{
  assert.equal(M.detectCountryFlag("Frankfurt Reality"), "🇩🇪")
  assert.equal(M.detectCountryFlag("🇳🇱 Amsterdam HY2"), "🇳🇱")
  assert.equal(M.detectCountryFlag("us-east-01"), "🇺🇸")
  assert.equal(M.detectCountryFlag("Finland PQ"), "🇫🇮")
  assert.equal(M.detectCountryFlag("Default Node Free Auto"), "🌐")
}

// 4. Formatting helpers
{
  assert.equal(M.formatBytes(0), "0 B")
  assert.equal(M.formatBytes(1536), "1.5 KB")
  assert.equal(M.formatBytes(5 * 1024 * 1024), "5.0 MB")
  assert.equal(M.formatRate(2048), "2.0 KB/s")
  assert.equal(M.formatCompactRate(4.5 * 1024 * 1024), "4.5M")
  assert.equal(M.formatUptime(75), "01:15")
  assert.equal(M.formatUptime(4472), "01:14:32")
}

// 5. Status & Profile JSON parsing (including backward compatibility + bounds)
{
  const st = M.parseStatus(
    JSON.stringify({
      connected: true,
      mode: "tunnel",
      node: "Frankfurt Vision",
      protocol: "vless",
      server: "203.0.113.14:443",
      shield: true,
      uptime_secs: 90,
      exit_ip: "198.51.100.42",
      iface: "vx0",
      rx_bytes_sec: 512000,
      tx_bytes_sec: 64000,
      rx_bytes: 123456,
      tx_bytes: 65432,
      daemon_online: true
    })
  )
  assert.equal(st.valid, true)
  assert.equal(st.connected, true)
  assert.equal(st.mode, "tunnel")
  assert.equal(st.flag, "🇩🇪")
  assert.equal(st.protocol, "VLESS")
  assert.equal(st.exitIp, "198.51.100.42")
  assert.equal(st.rxBytesSec, 512000)
  assert.equal(st.txBytesSec, 64000)
  assert.equal(st.rxBytes, 123456)

  // Real runtime iface wins over stale saved mode preference when connected
  const stProxy = M.parseStatus(
    JSON.stringify({
      connected: true,
      mode: "tunnel",
      iface: "127.0.0.1:1080",
      node: "Leopard"
    })
  )
  assert.equal(stProxy.valid, true)
  assert.equal(stProxy.mode, "proxy")

  // Malformed JSON never throws
  assert.equal(M.parseStatus("not-json").valid, false)

  // Oversized / unsafe profile IDs rejected
  const profiles = M.parseProfiles(
    JSON.stringify([
      { id: "ok-node", name: "Tokyo TUIC", kind: "tuic", server: "203.0.113.48:443" },
      { id: "../bad", name: "Evil", kind: "vless", server: "1.2.3.4:443" }
    ]),
    { "ok-node": 142 },
    "ok-node",
    "Tokyo TUIC"
  )
  assert.equal(profiles.length, 1)
  assert.equal(profiles[0].flag, "🇯🇵")
  assert.equal(profiles[0].kind, "TUIC")
  assert.equal(profiles[0].rttMs, 142)
  assert.equal(profiles[0].active, true)
}

// 6. Strict leak report schema & boolean type validation
{
  const rep = M.parseLeakReport(
    '{"is_secure":true,"real_ip":"198.51.100.42","exit_ip":"198.51.100.42","checks":[{"name":"DNS","passed":true,"details":"DoH"}]}'
  )
  assert.equal(rep.isSecure, true)
  assert.equal(rep.checks.length, 1)

  // Reject missing/non-boolean flags, empty checks, inconsistent state, or wrapped garbage
  assert.equal(M.parseLeakReport('{"is_secure":"true","checks":[{"name":"DNS","passed":true}]}'), null)
  assert.equal(M.parseLeakReport('{"is_secure":true,"checks":[]}'), null)
  assert.equal(M.parseLeakReport('{"is_secure":true,"checks":[{"name":"DNS","passed":"yes"}]}'), null)
  assert.equal(M.parseLeakReport('{"is_secure":true,"checks":[{"name":"DNS","passed":false}]}'), null)
  assert.equal(M.parseLeakReport('error prefix {"is_secure":true,"checks":[{"name":"DNS","passed":true}]}'), null)
}

// 7. i18n catalog key parity across all shipped languages + manifest validation
{
  const i18nDir = path.join(rootDir, "i18n")
  const files = fs.readdirSync(i18nDir).filter((f) => f.endsWith(".json")).sort()
  assert.ok(files.includes("en.json"), "en.json must exist")
  assert.ok(files.length >= 10, `expected at least 10 catalogs, found ${files.length}`)

  const en = JSON.parse(fs.readFileSync(path.join(i18nDir, "en.json"), "utf8"))
  const enKeys = Object.keys(en).sort()

  for (const file of files) {
    const catalog = JSON.parse(fs.readFileSync(path.join(i18nDir, file), "utf8"))
    const keys = Object.keys(catalog).sort()
    assert.deepEqual(keys, enKeys, `i18n key mismatch in ${file}`)
    for (const k of enKeys) {
      if (typeof en[k] === "object") {
        assert.equal(typeof catalog[k], "object", `${file}:${k} must be plural object`)
        assert.ok(typeof catalog[k].other === "string" && catalog[k].other.length > 0, `${file}:${k}.other required`)
      } else {
        assert.equal(typeof catalog[k], "string", `${file}:${k} must be string`)
        assert.ok(catalog[k].length > 0, `${file}:${k} must be non-empty`)
      }
    }
  }

  const manifest = JSON.parse(fs.readFileSync(path.join(rootDir, "manifest.json"), "utf8"))
  assert.equal(manifest.schemaVersion, 1)
  assert.equal(manifest.id, "vispobish.vortex")
  assert.ok(Array.isArray(manifest.kinds) && manifest.kinds.includes("bar-widget"))
  assert.ok(fs.existsSync(path.join(rootDir, manifest.entryPoints.barWidget)))
}

// 8. Check every QML file for PlainText safety (no bare untrusted Text {} without textFormat: Text.PlainText)
{
  const qmlFiles = fs.readdirSync(rootDir).filter((f) => f.endsWith(".qml"))
  for (const f of qmlFiles) {
    const src = fs.readFileSync(path.join(rootDir, f), "utf8")
    const matches = [...src.matchAll(/\bText\s*\{([^}]*)\}/gs)]
    for (const m of matches) {
      assert.ok(
        m[1].includes("textFormat: Text.PlainText"),
        `${f} contains a bare Text{} without textFormat: Text.PlainText`
      )
    }
  }
}

console.log("✔ All Vortex Omarchy plugin unit, security, PlainText, and 10-language i18n checks passed!")
