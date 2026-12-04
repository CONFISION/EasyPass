# EasyPass

**中文版**: [README_zh.md](README_zh.md)

A **local-first password manager for Windows and Android** with a companion
Chrome/Edge extension: an encrypted vault on your own machine, one-click
auto-fill in the browser. Long-term goal: a self-hostable Bitwarden alternative.

![release](https://img.shields.io/badge/release-3.2.0-blue)
![platform](https://img.shields.io/badge/platform-Windows%20%7C%20Android-0078D6)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](https://www.gnu.org/licenses/gpl-3.0)

## What you get

- **Four entry types** — login, secure note, identity and SSH key (with public-key
  fingerprints), each with custom fields (text / hidden / checkbox).
- **Folders and search** — icons, rename, and a guarded delete that never deletes
  entries; search with `type:` / `folder:` / `url:` prefixes.
- **Live TOTP codes** — rotating 6-digit codes with one-click copy; the secret is
  decrypted only inside the local core process.
- **Generator and health report** — adjustable password generator; the report finds
  weak, reused and ageing passwords.
- **Import and export** — restorable encrypted backups; Bitwarden / Vaultwarden
  import (JSON + CSV) and a Bitwarden-compatible export.
- **Browser auto-fill** — Chrome / Edge (MV3); only **login** entries are offered,
  and only on pages that show a visible password field.
- **Desktop integration** — tray, close-to-tray that **locks the vault**, two exit
  levels (UI only / UI and core), start at logon, auto-lock (1 / 3 / 5 / 15 / 30 / 60
  minutes).
- **Trash** — deleting moves an entry to the trash (soft delete): restore, delete for
  good, or empty the trash; a delete also offers a one-click Undo.
- **Agent access (MCP, opt-in)** — the core can expose a loopback-only MCP endpoint so a
  paired AI agent can read metadata of entries marked *open*, create/update entries, and
  move entries to the trash (never delete permanently), and push field values to the
  **system clipboard** (plaintext never enters the model context; there is no reveal
  tool). Off by default; ask-every-time approval or trusted pass-through; every call is
  audited.
- **Android app** — the same vault on your phone in a phone-shaped UI (bottom-navigation
  layout, long-press / ⋮ entry actions). Runs as a **single process**: no core service,
  no loopback socket, no INTERNET permission. The database lives in the app's
  `noBackupFilesDir` and is excluded from cloud backup.
- **Biometric unlock** — on Android, enable *Settings → Biometric unlock* once; the app
  then opens straight into a system fingerprint / face prompt, with the master password
  as the secondary option. The vault key is kept in the system keystore-backed secure
  storage and only read after a successful BiometricPrompt.
- **Local by design** — no account, no server, no telemetry; the master password is
  never stored (PBKDF2-HMAC-SHA256 + AES-256-CBC, see [SECURITY.md](SECURITY.md)).

## Architecture

The vault has exactly one owner: a standalone, always-on, windowless core service.
The Flutter app is a pure client — it never opens the database and never holds the key.

```text
browser extension ──┐
                    ├──▶ easypass_core  (owns easypass.db + the session key)
Flutter UI ─────────┘     loopback TCP · protocol 5 · encrypted frames
```

Closing the window locks the vault; the tray offers `Exit UI Only` and
`Exit UI and Stop Service`; on Windows a second launch just raises the existing
window. Details: [docs/technical-spec.md](docs/technical-spec.md).

**Android** takes a different shape: there is no separate core process. The UI process
owns the vault directly (`LocalVaultApi` → the same repository / crypto code), and the
app locks on `paused`. MCP, the browser extension and autofill are Windows-only.

## Install

**Windows** — download `EasyPass-<version>-windows-x64-setup.exe` from the
[releases page](https://github.com/CONFISION/EasyPass/releases) (the current one is
`EasyPass-3.2.0-windows-x64-setup.exe`) and run it. The installer is built as
`EasypassSetup.exe` and renamed on upload so versions stay distinguishable: per-user
install, no administrator rights, optional start at logon. It is **not code-signed**,
so SmartScreen may warn about an unknown publisher.

From **v3.2.0** the release page carries **both** a Windows installer and an
`EasyPass-<version>-android-arm64.apk` (signed with the release certificate, arm64 only).
The v3.1.0 release was Windows-only.

> **Windows + Android.** The Linux desktop port is not part of this branch — it lives
> in the `linux` branch of this repository.

The Windows vault lives next to `easypass.exe` (`%LOCALAPPDATA%\Programs\EasyPass\`).
The Android vault lives in the app's private `noBackupFilesDir` (never in cloud backup).

**Android** — no store listing yet. Download `EasyPass-<version>-android-arm64.apk`
from the [releases page](https://github.com/CONFISION/EasyPass/releases) and install it
(`adb install -r`, or just open it on the phone). **arm64 only** — 32-bit
`armeabi-v7a` devices are not built.

Building it yourself needs `android/key.properties`; copy the committed template
[`android/key.properties.example`](android/key.properties.example) and fill it in.
Without it the release build fails fast instead of silently falling back to a debug
signature.

## Build from source

```bash
flutter build windows    # → build\windows\x64\runner\Release\easypass.exe
```

That one command also builds the x86 browser bridge and the core service. Stop a
running EasyPass first: the build replaces files the UI and the core have open.

Android (needs Android Studio's JBR 21 and a clean `GRADLE_USER_HOME` — build
environment details in [AGENTS.md](AGENTS.md); the wrapper is `tool/build_android.ps1`):

```powershell
.\tool\build_android.ps1                 # debug APK
.\tool\build_android.ps1 -Release        # release APK (needs android/key.properties)
```

## Browser extension

Not published to any store yet: open `chrome://extensions` (or `edge://extensions`),
enable **Developer mode**, then **Load unpacked** →
[`browser_extension/`](browser_extension). It talks to the core service, and the
bridge starts the core when it is not running — no open window required. The Windows
installer registers the native-messaging host for you.

## Where to look next

| I want to… | Read |
| --- | --- |
| understand how it runs: runtime topology, build/packaging, security boundary | [docs/technical-spec.md](docs/technical-spec.md) |
| add a protocol action, change the handshake, write a probe | [docs/protocol-api.md](docs/protocol-api.md) |
| change the schema, entry fields or import/export formats | [docs/data-model.md](docs/data-model.md) |
| read the threat model and the known limitations | [SECURITY.md](SECURITY.md) |
| set up a dev environment, run the gates, open a PR | [CONTRIBUTING.md](CONTRIBUTING.md) |
| look up repo conventions, pitfalls and debugging recipes | [AGENTS.md](AGENTS.md) |
| see what changed in each version | [CHANGELOG.md](CHANGELOG.md) |

## License

GPL-3.0 — see [LICENSE](LICENSE). Privacy: [PRIVACY.md](PRIVACY.md).
