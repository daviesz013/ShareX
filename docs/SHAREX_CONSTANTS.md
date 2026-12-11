# ShareX constants and identifiers (single place to look when changing them)

## Network protocol (ShareX own protocol, NOT compatible with LocalSend)

| What | LocalSend | ShareX | Defined in |
|---|---|---|---|
| HTTP API prefix | `/api/localsend/v2` | `/api/sharex/v2` (and `/v1/info`) | Rust: `packages/core/src/http/client/url.rs`, `packages/core/src/http/server/mod.rs`; Dart: `packages/sharex_isolates/lib/api_route_builder.dart` (`_basePath`) |
| Default HTTP + multicast port | 53317 | **28531** | Rust: `packages/core/src/multicast/mod.rs` (`DEFAULT_PORT`), `cli/src/storage/config.rs` (`DEFAULT_PORT`); Dart: `packages/sharex_isolates/lib/constants.dart` (`defaultPort`) |
| IPv4 multicast group | 224.0.0.167 | **224.0.0.178** | Rust: `packages/core/src/multicast/mod.rs` (`DEFAULT_MULTICAST_GROUP`); Dart: `constants.dart` (`defaultMulticastGroup`) |
| IPv6 multicast group | ff12::fd3a:e420 | **ff12::5368:5801** | `packages/core/src/multicast/mod.rs` (`DEFAULT_MULTICAST_GROUP_V6`) |
| Scoped IPv6 host suffix | `.scoped.localsend.internal` | `.scoped.sharex.internal` | `packages/core/src/http/client/scoped_host.rs` |

The port (28531) was chosen outside the Linux ephemeral range (32768-60999). The literal `28531` also appears in
unit tests and CLI help text; change them together (`grep -rn 28531`). Firewall docs (README) mention it too.
Certificate fingerprints (SHA-256 of the self-signed cert) are unchanged by the rename.

## Platform identifiers (provisional, no domain chosen yet)

Replace everywhere with: `grep -rIl "org.sharex" . ; grep -rIl "sharexApp" .`

| Platform | Value |
|---|---|
| Linux / Android / Windows app id, channels | `org.sharex.sharex_app` |
| iOS / macOS bundle id | `org.sharex.sharexApp` |
| iOS app group | `group.org.sharex.sharexApp` |
| Dart package / binary | `sharex_app`, `sharex_isolates`; Rust crates `sharex`, `sharex-cli`, `rust_lib_sharex_app` |
| In-app purchase ids | `sharex_android_donate_*`, `sharex_ios_donate_*` (`app/lib/model/state/purchase_state.dart`; stores not set up) |

Android Kotlin sources live in `app/android/app/src/main/kotlin/org/sharex/sharex_app/`; changing the id means moving that folder.

## Placeholders for ShareX-owned infrastructure (none exist yet)

| Placeholder | Used for |
|---|---|
| `https://sharex.example` | homepage, privacy page (about page, settings, rpm/inno metadata, `app/pubspec.yaml`) |
| `https://github.com/OWNER/sharex` | repository links (about page, `.github`, CONTRIBUTING, README) |
| `security@sharex.example` | security contact in CONTRIBUTING.md |
| `wss://signal.sharex.example/v1/ws` | default WebRTC signaling server (`app/lib/provider/network/webrtc/signaling_provider.dart`); deploy `server/` and set it |
| `stun:stun.sharex.example:3478` | default STUN server (same file) |

Upstream links that were intentionally kept: GitHub issue/PR links in code comments, the `permission_handler_windows_noop`
git dependency in `app/pubspec.yaml`, credits in README/NOTICE/about page.
