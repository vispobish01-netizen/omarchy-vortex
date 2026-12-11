.pragma library

// Pure, bounded domain & security helpers for the Vortex Omarchy shell plugin.
// Kept strictly free of Qt/Quickshell globals so Node.js unit tests can verify
// every parser, markup sanitizer, and formatter in CI.

var MAX_PROFILES = 500
var MAX_STR = 160
var MAX_HISTORY = 32

function clampText(value, maxLen) {
  var s = String(value === undefined || value === null ? "" : value)
  s = s.replace(/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/g, "").trim()
  var lim = maxLen || MAX_STR
  return s.length > lim ? s.slice(0, lim - 1) + "…" : s
}

// Neutralize HTML/Pango/Qt rich-text markup before handing any dynamic string
// to an Omarchy-owned tooltip or desktop notification sink.
function escapeMarkup(value) {
  var s = clampText(value, 512)
  return s
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;")
}

function isSafeId(id) {
  var s = String(id || "")
  if (s.length === 0 || s.length > 128) return false
  if (s.indexOf("..") !== -1 || s.indexOf("/") !== -1 || s.indexOf("\\") !== -1) return false
  return /^[A-Za-z0-9._:@ -]+$/.test(s)
}

function detectCountryFlag(name) {
  var trimmed = clampText(name, 128)
  if (trimmed.length >= 4) {
    var c0 = trimmed.charCodeAt(0)
    var c1 = trimmed.charCodeAt(1)
    var c2 = trimmed.charCodeAt(2)
    var c3 = trimmed.charCodeAt(3)
    if (c0 === 0xD83C && c1 >= 0xDDE6 && c1 <= 0xDDFF && c2 === 0xD83C && c3 >= 0xDDE6 && c3 <= 0xDDFF) {
      return trimmed.slice(0, 4)
    }
  }

  var lower = trimmed.toLowerCase()
  var keywords = [
    [["germany", "frankfurt", "berlin", "munich"], "🇩🇪"],
    [["united states", "america", "new york", "los angeles", "ashburn", "dallas", "chicago", "seattle", "miami", "silicon"], "🇺🇸"],
    [["netherlands", "amsterdam"], "🇳🇱"],
    [["finland", "helsinki"], "🇫🇮"],
    [["france", "paris"], "🇫🇷"],
    [["united kingdom", "london", "england"], "🇬🇧"],
    [["turkey", "istanbul"], "🇹🇷"],
    [["singapore"], "🇸🇬"],
    [["japan", "tokyo", "osaka"], "🇯🇵"],
    [["canada", "toronto", "montreal"], "🇨🇦"],
    [["sweden", "stockholm"], "🇸🇪"],
    [["switzerland", "zurich"], "🇨🇭"],
    [["ireland", "dublin"], "🇮🇪"],
    [["poland", "warsaw"], "🇵🇱"],
    [["spain", "madrid"], "🇪🇸"],
    [["italy", "milan", "rome"], "🇮🇹"],
    [["austria", "vienna"], "🇦🇹"],
    [["norway", "oslo"], "🇳🇴"],
    [["denmark", "copenhagen"], "🇩🇰"],
    [["iran", "tehran"], "🇮🇷"],
    [["dubai", "emirates"], "🇦🇪"],
    [["hong kong"], "🇭🇰"],
    [["taiwan", "taipei"], "🇹🇼"],
    [["korea", "seoul"], "🇰🇷"],
    [["australia", "sydney"], "🇦🇺"],
    [["brazil", "sao paulo"], "🇧🇷"],
    [["russia", "moscow"], "🇷🇺"],
    [["ukraine", "kyiv"], "🇺🇦"]
  ]

  for (var i = 0; i < keywords.length; i++) {
    var words = keywords[i][0]
    for (var j = 0; j < words.length; j++) {
      if (lower.indexOf(words[j]) !== -1) return keywords[i][1]
    }
  }

  var rawTokens = lower.split(/[^a-z0-9]+/)
  var tokenSet = {}
  for (var k = 0; k < rawTokens.length; k++) {
    var tok = rawTokens[k]
    if (!tok) continue
    tokenSet[tok] = true
    var alpha = tok.replace(/[0-9]+$/, "")
    if (alpha && alpha !== tok) tokenSet[alpha] = true
  }

  var codes = {
    de: "🇩🇪", us: "🇺🇸", usa: "🇺🇸", nl: "🇳🇱", fi: "🇫🇮", fr: "🇫🇷",
    gb: "🇬🇧", uk: "🇬🇧", tr: "🇹🇷", sg: "🇸🇬", jp: "🇯🇵", ca: "🇨🇦",
    se: "🇸🇪", ch: "🇨🇭", ie: "🇮🇪", pl: "🇵🇱", es: "🇪🇸", it: "🇮🇹",
    at: "🇦🇹", no: "🇳🇴", dk: "🇩🇰", ir: "🇮🇷", uae: "🇦🇪", ae: "🇦🇪",
    hk: "🇭🇰", tw: "🇹🇼", kr: "🇰🇷", au: "🇦🇺", br: "🇧🇷", ru: "🇷🇺", ua: "🇺🇦"
  }
  for (var code in codes) {
    if (tokenSet[code]) return codes[code]
  }
  return "🌐"
}

function stripLeadingFlag(name) {
  var s = clampText(name, 128)
  if (s.length >= 4 && s.charCodeAt(0) === 0xD83C && s.charCodeAt(2) === 0xD83C) {
    return s.slice(4).trim()
  }
  return s
}

function formatBytes(bytes) {
  var n = Math.max(0, Number(bytes) || 0)
  if (n < 1024) return Math.round(n) + " B"
  if (n < 1048576) return (n / 1024).toFixed(1) + " KB"
  if (n < 1073741824) return (n / 1048576).toFixed(1) + " MB"
  return (n / 1073741824).toFixed(2) + " GB"
}

function formatRate(bps) {
  var n = Math.max(0, Number(bps) || 0)
  if (n < 1024) return Math.round(n) + " B/s"
  if (n < 1048576) return (n / 1024).toFixed(1) + " KB/s"
  if (n < 1073741824) return (n / 1048576).toFixed(1) + " MB/s"
  return (n / 1073741824).toFixed(2) + " GB/s"
}

function formatCompactRate(bps) {
  var n = Math.max(0, Number(bps) || 0)
  if (n < 1024) return Math.round(n) + "B"
  if (n < 1048576) return Math.round(n / 1024) + "K"
  if (n < 1073741824) return (n / 1048576).toFixed(1) + "M"
  return (n / 1073741824).toFixed(1) + "G"
}

function formatUptime(secs) {
  var s = Math.max(0, Math.floor(Number(secs) || 0))
  var h = Math.floor(s / 3600)
  var m = Math.floor((s % 3600) / 60)
  var sec = s % 60
  function pad2(v) { return v < 10 ? "0" + v : String(v) }
  if (h > 0) return pad2(h) + ":" + pad2(m) + ":" + pad2(sec)
  return pad2(m) + ":" + pad2(sec)
}

function normalizeProtocol(kind) {
  var k = clampText(kind, 24).toLowerCase()
  if (k === "hysteria2" || k === "hy2") return "HY2"
  if (k === "shadowsocks" || k === "ss") return "SS"
  if (k === "tuic") return "TUIC"
  if (k === "vless") return "VLESS"
  if (k === "vmess") return "VMESS"
  if (k === "trojan") return "TROJAN"
  if (k === "anytls") return "ANYTLS"
  if (k === "rawjson" || k === "raw_json" || k === "json") return "JSON"
  return k ? k.toUpperCase() : "NODE"
}

function parseStatus(jsonText) {
  var fallback = {
    valid: false,
    connected: false,
    daemonOnline: false,
    activeId: "",
    node: "",
    flag: "🌐",
    protocol: "",
    server: "",
    mode: "tunnel",
    shield: false,
    uptimeSecs: 0,
    exitIp: "",
    iface: "",
    backend: "",
    singboxVersion: "",
    xrayVersion: "",
    selectionMode: "Manual",
    rxBytesSec: -1,
    txBytesSec: -1,
    rxBytes: 0,
    txBytes: 0
  }
  if (!jsonText || jsonText.length > 262144) return fallback
  try {
    var obj = JSON.parse(jsonText)
    if (!obj || typeof obj !== "object") return fallback
    var node = clampText(obj.node || "", 96)
    var connected = Boolean(obj.connected)
    var iface = clampText(obj.iface || "", 32)
    var mode = String(obj.mode || "tunnel").toLowerCase() === "proxy" ? "proxy" : "tunnel"
    if (connected && iface !== "") {
      mode = iface.indexOf(":") !== -1 ? "proxy" : "tunnel"
    }
    return {
      valid: true,
      connected: connected,
      daemonOnline: obj.daemon_online === undefined ? true : Boolean(obj.daemon_online),
      activeId: isSafeId(obj.active_id) ? String(obj.active_id) : "",
      node: node,
      flag: node ? detectCountryFlag(node) : "🌐",
      protocol: obj.protocol ? normalizeProtocol(obj.protocol) : "",
      server: clampText(obj.server || "", 128),
      mode: mode,
      shield: Boolean(obj.shield),
      uptimeSecs: Math.max(0, Number(obj.uptime_secs) || 0),
      exitIp: clampText(obj.exit_ip || "", 64),
      iface: iface,
      backend: clampText(obj.backend || "", 32),
      singboxVersion: clampText(obj.singbox_version || "", 32),
      xrayVersion: clampText(obj.xray_version || "", 32),
      selectionMode: clampText(obj.selection_mode || "Manual", 32),
      rxBytesSec: obj.rx_bytes_sec !== undefined ? Math.max(0, Number(obj.rx_bytes_sec) || 0) : -1,
      txBytesSec: obj.tx_bytes_sec !== undefined ? Math.max(0, Number(obj.tx_bytes_sec) || 0) : -1,
      rxBytes: Math.max(0, Number(obj.rx_bytes) || 0),
      txBytes: Math.max(0, Number(obj.tx_bytes) || 0)
    }
  } catch (e) {
    return fallback
  }
}

function parseProfiles(jsonText, rttMap, activeId, activeName) {
  if (!jsonText || jsonText.length > 2097152) return []
  try {
    var arr = JSON.parse(jsonText)
    if (!Array.isArray(arr)) return []
    var out = []
    var lim = Math.min(arr.length, MAX_PROFILES)
    var map = rttMap || {}
    for (var i = 0; i < lim; i++) {
      var p = arr[i]
      if (!p || typeof p !== "object") continue
      var id = String(p.id || "")
      if (!isSafeId(id)) continue
      var name = clampText(p.name || id, 96)
      var kind = normalizeProtocol(p.kind || "")
      var transport = clampText(p.transport || "", 24).toUpperCase()
      var security = clampText(p.security || "", 24).toUpperCase()
      var server = clampText(p.server || "", 96)
      var engine = clampText(p.engine || "auto", 24)
      var rtt = map[id] !== undefined ? Number(map[id]) : -1
      var isActive = (activeId && id === activeId) || (!activeId && activeName && name === activeName)
      out.push({
        id: id,
        name: stripLeadingFlag(name),
        rawName: name,
        flag: detectCountryFlag(name),
        kind: kind,
        transport: transport || "TCP",
        security: security || "TLS",
        server: server,
        engine: engine,
        rttMs: isFinite(rtt) ? rtt : -1,
        active: Boolean(isActive)
      })
    }
    return out
  } catch (e) {
    return []
  }
}

function parsePingResults(jsonText) {
  var map = {}
  if (!jsonText || jsonText.length > 1048576) return map
  try {
    var arr = JSON.parse(jsonText)
    if (!Array.isArray(arr)) return map
    var lim = Math.min(arr.length, MAX_PROFILES)
    for (var i = 0; i < lim; i++) {
      var row = arr[i]
      if (!row || typeof row !== "object") continue
      var id = String(row.id || "")
      if (!isSafeId(id)) continue
      var delay = row.real_delay_ms !== null && row.real_delay_ms !== undefined
        ? Number(row.real_delay_ms)
        : (row.rtt_ms !== null && row.rtt_ms !== undefined ? Number(row.rtt_ms) : -2)
      map[id] = (isFinite(delay) && delay > 0) ? Math.round(delay) : -2
    }
    return map
  } catch (e) {
    return map
  }
}

function parseRoutes(jsonText) {
  var empty = {
    presets: {
      bypass_lan: true,
      block_ads: false,
      direct_domestic: false,
      proxy_all: false,
      tls_fragment: false,
      ipv6: false,
      fake_dns: false
    },
    ruleCount: 0
  }
  if (!jsonText || jsonText.length > 524288) return empty
  try {
    var obj = JSON.parse(jsonText)
    if (!obj || typeof obj !== "object") return empty
    var pr = obj.presets || {}
    return {
      presets: {
        bypass_lan: Boolean(pr.bypass_lan),
        block_ads: Boolean(pr.block_ads),
        direct_domestic: Boolean(pr.direct_domestic),
        proxy_all: Boolean(pr.proxy_all),
        tls_fragment: Boolean(pr.tls_fragment),
        ipv6: Boolean(pr.ipv6),
        fake_dns: Boolean(pr.fake_dns)
      },
      ruleCount: Array.isArray(obj.rules) ? obj.rules.length : 0
    }
  } catch (e) {
    return empty
  }
}

function parseLeakReport(jsonText) {
  if (typeof jsonText !== "string" || jsonText.length === 0 || jsonText.length > 262144) return null
  var trimmed = jsonText.trim()
  if (trimmed.length === 0 || trimmed[0] !== "{" || trimmed[trimmed.length - 1] !== "}") return null
  try {
    var obj = JSON.parse(trimmed)
    if (!obj || typeof obj !== "object" || Array.isArray(obj)) return null
    if (typeof obj.is_secure !== "boolean") return null
    if (!Array.isArray(obj.checks) || obj.checks.length === 0 || obj.checks.length > 16) return null
    if (obj.real_ip !== undefined && typeof obj.real_ip !== "string") return null
    if (obj.exit_ip !== undefined && typeof obj.exit_ip !== "string") return null

    var checks = []
    var allPassed = true
    for (var i = 0; i < obj.checks.length; i++) {
      var c = obj.checks[i]
      if (!c || typeof c !== "object" || Array.isArray(c)) return null
      if (typeof c.name !== "string" || c.name.trim().length === 0) return null
      if (typeof c.passed !== "boolean") return null
      if (c.details !== undefined && typeof c.details !== "string") return null
      if (!c.passed) allPassed = false
      checks.push({
        name: clampText(c.name, 48),
        passed: c.passed,
        details: clampText(c.details || "", 120)
      })
    }
    if (obj.is_secure === true && !allPassed) return null
    return {
      isSecure: obj.is_secure,
      realIp: clampText(obj.real_ip || "", 64),
      exitIp: clampText(obj.exit_ip || "", 64),
      checks: checks
    }
  } catch (e) {
    return null
  }
}

function filterProfiles(profiles, query) {
  var list = Array.isArray(profiles) ? profiles : []
  var q = String(query || "").trim().toLowerCase()
  if (q === "") return list
  var out = []
  for (var i = 0; i < list.length; i++) {
    var p = list[i]
    var hay = (p.name + " " + p.kind + " " + p.transport + " " + p.security + " " + p.server).toLowerCase()
    if (hay.indexOf(q) !== -1) out.push(p)
  }
  return out
}

function pushSample(history, value) {
  var arr = Array.isArray(history) ? history.slice() : []
  arr.push(Math.max(0, Number(value) || 0))
  if (arr.length > MAX_HISTORY) arr = arr.slice(arr.length - MAX_HISTORY)
  return arr
}

function buildDemoFixture(mode) {
  var connected = (mode === "connected" || mode === "shield")
  var shielded = (mode === "shield" || mode === "connected")
  var installed = (mode !== "uninstalled")
  return {
    installed: installed,
    connected: connected,
    daemonOnline: installed,
    activeId: connected ? "de-frankfurt" : "",
    node: connected ? "Frankfurt Reality Vision" : "",
    flag: connected ? "🇩🇪" : "🌐",
    protocol: connected ? "VLESS" : "",
    server: connected ? "203.0.113.14:443" : "",
    mode: "tunnel",
    shield: shielded,
    uptimeSecs: connected ? 4472 : 0,
    exitIp: connected ? "198.51.100.42" : "",
    iface: connected ? "vx0" : "",
    backend: connected ? "sing-box+xray" : "",
    singboxVersion: "v1.14.7",
    xrayVersion: "v26.9.30",
    selectionMode: "AutoBest",
    rxBps: connected ? 4823449 : 0,
    txBps: connected ? 679936 : 0,
    rxTotal: connected ? 892441120 : 0,
    txTotal: connected ? 148163584 : 0,
    currentRttMs: connected ? 35 : -1,
    rxHistory: connected ? [180000, 420000, 910000, 1450000, 2280000, 3900000, 3100000, 4800000, 6100000, 5200000, 4400000, 5600000, 7200000, 6300000, 4823449] : [],
    txHistory: connected ? [42000, 98000, 150000, 290000, 360000, 490000, 410000, 590000, 720000, 610000, 530000, 640000, 810000, 720000, 679936] : [],
    profiles: installed ? [
      { id: "de-frankfurt", name: "Frankfurt Reality Vision", rawName: "🇩🇪 Frankfurt Reality Vision", flag: "🇩🇪", kind: "VLESS", transport: "REALITY", security: "TLS 1.3", server: "203.0.113.14:443", engine: "xray", rttMs: 35, active: connected },
      { id: "nl-amsterdam", name: "Amsterdam Hysteria2", rawName: "🇳🇱 Amsterdam Hysteria2", flag: "🇳🇱", kind: "HY2", transport: "QUIC", security: "TLS 1.3", server: "203.0.113.21:443", engine: "sing-box", rttMs: 42, active: false },
      { id: "fi-helsinki", name: "Helsinki XHTTP PQ", rawName: "🇫🇮 Helsinki XHTTP PQ", flag: "🇫🇮", kind: "VLESS", transport: "XHTTP", security: "REALITY", server: "203.0.113.33:443", engine: "xray", rttMs: 51, active: false },
      { id: "us-newyork", name: "New York Trojan gRPC", rawName: "🇺🇸 New York Trojan gRPC", flag: "🇺🇸", kind: "TROJAN", transport: "GRPC", security: "TLS 1.3", server: "203.0.113.52:443", engine: "sing-box", rttMs: 112, active: false },
      { id: "jp-tokyo", name: "Tokyo TUIC v5", rawName: "🇯🇵 Tokyo TUIC v5", flag: "🇯🇵", kind: "TUIC", transport: "QUIC", security: "TLS 1.3", server: "203.0.113.48:8443", engine: "sing-box", rttMs: 168, active: false }
    ] : [],
    presets: {
      bypass_lan: true,
      block_ads: true,
      direct_domestic: false,
      proxy_all: true,
      tls_fragment: false,
      ipv6: false,
      fake_dns: false
    },
    ruleCount: 3,
    leakReport: {
      isSecure: true,
      realIp: "198.51.100.42",
      exitIp: "198.51.100.42",
      checks: [
        { name: "Public IP Masking", passed: true, details: "Egress masked via 198.51.100.42" },
        { name: "DNS Leak Guard", passed: true, details: "Encrypted split-horizon DoH" },
        { name: "IPv6 Stack Safety", passed: true, details: "Zero unrouted IPv6 leaks" },
        { name: "WebRTC / STUN", passed: true, details: "No local IP exposure" }
      ]
    }
  }
}
