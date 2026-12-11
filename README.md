# ShareX

ShareX is a free, open-source app that allows you to securely share files and messages with nearby devices over your local network without needing an internet connection.

> [!NOTE]
> ShareX is a fork of [LocalSend](https://github.com/localsend/localsend) by Tien Do Nam, licensed under the
> [Apache License 2.0](LICENSE). See [NOTICE](NOTICE) for attribution and a summary of the changes.
> ShareX uses its **own protocol** (`/api/sharex/v2`, own port and multicast group, see
> [docs/SHAREX_CONSTANTS.md](docs/SHAREX_CONSTANTS.md)) and is **not** compatible with the original LocalSend app.

[English (Default)](README.md) • [中文](/support/readme/README_ZH.md) (inherited from upstream, not yet adapted)

- [About](#about)
- [Download](#download)
- [How It Works](#how-it-works)
- [Dependency Hierarchy](#dependency-hierarchy)
- [Getting Started](#getting-started)
- [Command Line Interface](#command-line-interface)
- [Contributing](#contributing)
  - [Translation](#translation)
  - [Bug Fixes and Improvements](#bug-fixes-and-improvements)
- [Troubleshooting](#troubleshooting)
- [Building](#building)
  - [Android](#android)
  - [iOS](#ios)
  - [macOS](#macos)
  - [Windows](#windows)
  - [Linux](#linux)

## About

ShareX is a cross-platform app that enables secure communication between devices using a REST API and HTTPS encryption. Unlike other messaging apps that rely on external servers, ShareX doesn't require an internet connection or third-party servers, making it a fast and reliable solution for local communication.

## Download

ShareX has no published packages yet. Build it from source, see [Building](#building).

## How It Works

ShareX uses a secure communication protocol that allows devices to communicate with each other using a REST API. All data is sent securely over HTTPS, and the TLS/SSL certificate is generated on the fly on each device, ensuring maximum security.

ShareX is based on the LocalSend protocol v2.2 but uses its own API prefix, port and multicast group, so it does not interoperate with LocalSend. Upstream protocol documentation: <https://github.com/localsend/protocol>.

## Dependency Hierarchy

![Dependency hierarchy](support/docs/dependency-hierarchy.svg)

## Getting Started

To compile ShareX from the source code, follow these steps:

1. Install Flutter [directly](https://flutter.dev) or using [fvm](https://fvm.app) (see [version required](.fvmrc))
2. Install [Rust](https://www.rust-lang.org/tools/install)
3. Clone the `ShareX` repository
4. Run `cd app` to enter the app directory
5. Run `flutter pub get` to download dependencies
6. Run `flutter run` to start the app

> [!NOTE]
> ShareX currently requires an older Flutter version (specified in [.fvmrc](.fvmrc))
> and thus build issues may be caused by a mismatch between the required and the (system-wide) installed Flutter version.  
> To make development more consistent, ShareX uses [fvm](https://fvm.app) to manage the project Flutter version.
> After installing `fvm`, run `fvm flutter` instead of `flutter`.

## Command Line Interface

The ShareX CLI is a terminal client built on ShareX Protocol v2.

Linux CLI archives on the [releases page](https://github.com/OWNER/sharex/releases) are available for x86-64 and ARM64. Use the `-musl.tar.gz` archives for Alpine Linux (static musl binaries); the other Linux CLI archives use glibc.

On macOS and Linux, install the CLI with [Homebrew](https://brew.sh):

```shell
brew update
brew install sharex-cli
```

To upgrade an existing installation:

```shell
brew update
brew upgrade sharex-cli
```

Run `sharex-cli --help` to see every available option and hotkey.

Use the `send` command with one or more files, directories, or a mixture of both:

```shell
sharex-cli send report.pdf photo.jpg ./project-backup
```

The command opens the discovered-device list; select the destination interactively
and press Enter to start the transfer.

To select the destination without an interactive device list, pass its exact alias
or IP address:

```shell
sharex-cli send --to "Cute Tomato" report.pdf
sharex-cli send --to 192.168.27.26 report.pdf
```

An alias must uniquely identify a discovered device. An IP address is probed directly
over HTTPS on ShareX's default port (`28531`).

To send a text message instead of files, use `--text` together with `--to`.
Pass `-` to read the text from stdin:

```shell
sharex-cli send --to "Cute Tomato" --text "https://example.com"
echo "Hello" | sharex-cli send --to "Cute Tomato" --text -
```

A single trailing line break is dropped from stdin. Text longer than 64 KB is sent as
a `.txt` file instead. Stdin must be UTF-8 and at most 16 MB; send other data as a file.

Directories are collected recursively. Their selected root names and nested paths
are preserved on the receiver. Empty directories are not sent because ShareX
transfers file entries rather than directory entries.

## Contributing

We welcome contributions from anyone interested in helping improve ShareX. If you'd like to contribute, there are a few ways to get involved:

### Translation

You can help translate ShareX into other languages. We use the translations files directly (no hosted translation platform for ShareX yet).

Alternatively, you can also contribute by forking this repository and adding translations manually.

The translations are located in the [app/assets/i18n](app/assets/i18n) directory. Edit the `_missing_translations_<locale>.json` or `strings_<locale>.i18n.json` file to add or update translations.


**_Take note:_ Fields decorated with `@` are not meant to be translated; they are not used in the app in any way, being merely informative text about the file or to give context to the translator.**

### Bug Fixes and Improvements

- **Bug Fixes:** If you find a bug, please create a pull request with a clear description of the issue and how to fix it.
- **Improvements:** Have an idea for how to improve ShareX? Please create an issue first to discuss why the improvement is needed.

For more information, see the [contributing guide](CONTRIBUTING.md).

## Troubleshooting

| Issue              | Platform (Sending) | Platform (Receiving) | Solution                                                                                                                                |
|--------------------|--------------------|----------------------|-----------------------------------------------------------------------------------------------------------------------------------------|
| Device not visible | Any                | Any                  | Make sure to disable AP-Isolation on your router. If it is enabled, connections between devices are forbidden.                          |
| Device not visible | Any                | Windows              | Make sure to configure your network as a "private" network. Windows might be more restrictive when the network is configured as public. |
| Device not visible | macOS, iOS         | Any                  | You can try to toggle the "Local Network" permission under "Privacy" in the OS settings.                                                |
| Device not visible | Any                | Any                  | If a VPN is active, allow local/LAN traffic or temporarily disable the VPN. Some VPNs block local network connections by default.       |
| Device not visible | Any                | Any                  | Use manual sending to enter the receiver's IP address directly. If that works, add the device to favorites so it is probed directly.    |
| Speed too slow     | Any                | Any                  | Use 5 Ghz; Disable encryption on both devices                                                                                           |
| Speed too slow     | Any                | Android              | Known issue. https://github.com/flutter-cavalry/saf_stream/issues/4                                                                     |

## Building

These commands are intended for maintainers only. Make sure to run them from the `app` directory.

### Android

Traditional APK

```bash
flutter build apk
```

AppBundle for Google Play

```bash
flutter build appbundle
```

### iOS

```bash
flutter build ipa
```

### macOS

```bash
flutter build macos
```

### Windows

**Traditional**

```bash
flutter build windows
```

**Local MSIX App**

```bash
flutter pub run msix:create
```

**Store ready**

```bash
flutter pub run msix:create --store
```

### Linux

**Traditional**

```bash
flutter build linux
```

**AppImage**

```bash
appimage-builder --recipe AppImageBuilder.yml
```

**Snap**

Not maintained for ShareX yet (upstream instructions: <https://github.com/localsend/snap/blob/main/README.md>).

## Contributors

Upstream contributors: <https://github.com/localsend/localsend/graphs/contributors>
