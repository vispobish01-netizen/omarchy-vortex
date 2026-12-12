<div align="center">

# Vortex for Omarchy

**First-party-grade Omarchy Shell Bar Widget & Keyboard Control Center for [Vortex](https://github.com/vispobish01-netizen/vortex)**
**VLESS REALITY · Hysteria 2 · TUIC v5 · Trojan · VMess · Shadowsocks (`sing-box` + `Xray-core`)**

[![CI](https://github.com/vispobish01-netizen/omarchy-vortex/actions/workflows/ci.yml/badge.svg)](https://github.com/vispobish01-netizen/omarchy-vortex/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/vispobish01-netizen/omarchy-vortex?color=22d3ee)](https://github.com/vispobish01-netizen/omarchy-vortex/releases)
[![Omarchy Plugin](https://img.shields.io/badge/Omarchy-Plugin%20Schema%20v1-a78bfa.svg)](https://plugins.omarchy.org/)
[![Languages](https://img.shields.io/badge/i18n-10%20Languages%20%2B%20RTL-34d399.svg)](i18n/)
[![License: MIT](https://img.shields.io/badge/license-MIT-38bdf8.svg)](LICENSE)

<br />

<img src="assets/bar-connected.png" alt="Vortex in the Omarchy Top Bar" />
<br /><sub>Live country flag, real-time RTT, custom vector Vortex emblem, and Shield-armed dot in the Omarchy bar</sub>

<br /><br />

<img src="assets/panel-nodes.png" alt="Vortex Omarchy KeyboardPanel — Live Sparkline & Nodes" width="430" />

</div>

---

## ⚡ Install

### 1. Add the plugin to Omarchy

```bash
omarchy plugin add https://github.com/vispobish01-netizen/omarchy-vortex --enable
```

Optional — place it explicitly on the right section of the bar:

```bash
omarchy bar put vispobish.vortex --section right
```

### 2. Install or update Vortex (**minimum CLI version: `v0.4.2+`**)

This plugin requires **[Vortex](https://github.com/vispobish01-netizen/vortex) `v0.4.2` or newer** (for private `stdin` clipboard import via `vortex add -`, live throughput telemetry, and automatic `TUN ⇄ PROXY` mode switching).

Don't have Vortex `v0.4.2+` yet? **Click the Vortex icon in your bar** and hit **`⚡ Install Vortex`** right from the onboarding card to open the official [Vortex Releases & Installation Guide](https://github.com/vispobish01-netizen/vortex/releases).

---

## ✨ Highlights

- **Authentic Omarchy Craft**: Built natively on `Ui.Panel`, `BarIconButton`, `KeyboardPanel`, `PanelHero`, `ToggleSwitch`, and `Style.duration()` — automatically follows your live Omarchy dark/light theme, Hyprland corner radius, animation toggle, and right-to-left layout mirroring.
- **Custom Vector Bar Emblem (`VortexIcon.qml`)**: Optically tuned for both 14px bar slots and 36px hero headers, with subtle pulse while connecting and a crisp Shield-armed corner dot.
- **Live Anti-Aliased Throughput Sparkline (`Sparkline.qml`)**: Smooth dual-series Download/Upload Bezier graph with peak scale, live Exit IP copy button, and zero idle timers when the panel is closed.
- **One-Click Control Center**:
  - **Quick Strip**: `TUN ⇄ PROXY` mode, atomic `nftables` **Shield** kill-switch, **Fastest** auto-probe connect, and parallel **Ping** across all nodes.
  - **Nodes Tab (`1`)**: Live search filter (`/`), country flags, protocol badges (`VLESS`, `HY2`, `TUIC`, `TROJAN`, `VMESS`, `SS`), and color-coded RTT pills.
  - **Routing Tab (`2`)**: 7 one-click split-tunneling presets (`Bypass LAN`, `Block Ads`, `Direct Domestic`, `Global Proxy`, `TLS Fragment`, `IPv6 Stack`, `FakeDNS`).
  - **Security Tab (`3`)**: Inline **Leak Audit** (`Public IP`, `DNS`, `IPv6`, `WebRTC`) + core version strip (`sing-box` + `Xray-core`) + instant status refresh.
  - **Clipboard Import**: Copy any `vless://`, `hy2://`, `tuic://`, `trojan://`, `vmess://`, `ss://`, Clash YAML, or subscription URL and click **`Paste Link`** straight from the bar!
- **10 Live Languages + RTL**: Instant live switching without restarting the shell (`en`, `fa` Persian RTL, `ar` Arabic RTL, `da`, `de`, `es`, `fr`, `ru`, `zh-CN`, `ja`).
- **Hardened Plugin Security**:
  - Every `Text` element uses `PlainText` (`textFormat: Text.PlainText`) — verified by an automated static audit in CI.
  - Dynamic tooltips and notifications pass through `Model.escapeMarkup()` to neutralize rich-text/tracker injection.
  - Strict `argv` arrays in `Quickshell.Io.Process` — zero shell string interpolation on untrusted input.

---

## 📸 Gallery

<table>
  <tr>
    <td width="33%" align="center">
      <img src="assets/panel-routing.png" alt="Split Tunneling Presets" />
      <br /><sub><strong>Routing &amp; Split Tunneling</strong></sub>
    </td>
    <td width="33%" align="center">
      <img src="assets/panel-security.png" alt="Inline Security Leak Audit" />
      <br /><sub><strong>Inline Leak Audit &amp; Cores</strong></sub>
    </td>
    <td width="33%" align="center">
      <img src="assets/panel-onboarding.png" alt="One-Click Onboarding" />
      <br /><sub><strong>Zero-Friction Onboarding</strong></sub>
    </td>
  </tr>
</table>

---

## ⌨️ Controls, Shortcuts & Hyprland IPC

### Bar Mouse Actions
| Action | Behavior |
| :--- | :--- |
| **Left click** | Open / close the Vortex panel |
| **Right click** | Instant toggle Connect / Disconnect |
| **Middle click** | Instant toggle `nftables` Kill-Switch Shield |

### Inside the Panel
| Key | Action |
| :--- | :--- |
| `↑` / `↓` or `j` / `k` | Move cursor through nodes |
| `Enter` / `Space` | Connect selected node (or toggle active tunnel) |
| `/` | Filter nodes by name, protocol, or server |
| `1` / `2` / `3` | Switch tabs (`Nodes` / `Routing` / `Security`) |
| `t` / `b` | Toggle connect / Connect to fastest node |
| `m` / `k` | Toggle `TUN ⇄ PROXY` / Toggle Kill-Switch Shield |
| `p` / `v` / `g` / `r` | Ping all / Paste link from clipboard / Open `vortex-gui` / Refresh |
| `Tab` / `Esc` | Switch to adjacent Omarchy panel / Close |

### Hyprland Keybindings (`~/.config/hypr/bindings.conf`)
```conf
bind = $mainMod, V, exec, omarchy-shell vispobish.vortex toggle
bind = $mainMod SHIFT, V, exec, omarchy-shell vispobish.vortex toggleVortex
bind = $mainMod ALT, V, exec, omarchy-shell vispobish.vortex toggleShield
```

Available IPC methods (`omarchy-shell vispobish.vortex <method>`):
`open` · `close` · `toggle` · `connect` · `disconnect` · `toggleVortex` · `best` · `toggleShield` · `toggleMode` · `refresh` · `status`

---

## ⚙️ Settings

Configure directly inside Omarchy Bar Widget Settings or `~/.config/omarchy/shell.json`:

| Setting | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `showBarLabel` | boolean | `true` | Show live status text next to the bar icon when connected |
| `barLabelMode` | string | `"flag_rtt"` | Bar text format: `flag_rtt`, `rtt`, `speed`, or `node` |
| `showSparkline` | boolean | `true` | Render the live dual-series throughput Bezier sparkline |
| `refreshIntervalSec` | integer | `10` | Idle status refresh interval in seconds (`5–300`) |
| `notifyStateChanges` | boolean | `false` | Send Omarchy desktop notifications on panel actions |

---

## 📦 Dependencies & Removal

- **Required:** [Vortex](https://github.com/vispobish01-netizen/vortex) (`vortex` CLI + `vortexd` daemon), Omarchy Shell (Quickshell)
- **Optional:** `vortex-gui` (for the **Vortex App** button), `wl-clipboard` (for **Paste Link** and **Copy exit IP**)

Remove anytime with:

```bash
omarchy plugin remove vispobish.vortex
```

---

## 🧪 Local Validation & Tests

```bash
omarchy plugin validate ~/.config/omarchy/plugins/vispobish.vortex
node ~/.config/omarchy/plugins/vispobish.vortex/tests/model_test.mjs
```
