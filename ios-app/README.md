# IPA Archive for iOS

An experimental jailbreak app for browsing this repository's Releases, searching apps, queuing IPA files, and installing the queue. The interface is localized in English and Russian; it follows the device language.

## Device requirements

- Jailbroken iOS 5 or later.
- An `armv7`, `armv7s`, or `arm64` device. This first build does not include the older `armv6` architecture.
- The official AppSync Unified and `appinst` packages. The `.deb` declares these as dependencies; it does not bundle modified copies.
- Network access to GitHub Releases.

The package installs a small root-owned LaunchDaemon that listens only on the device's loopback interface. The app and helper share a random token created at package installation; the helper passes received IPA files to `/usr/bin/appinst`. The queue asks for confirmation before downloading and installing.

Only install software you are authorized to use and redistribute. AppSync bypasses iOS signature checks; it does not establish that an IPA is safe.

## Use

Open **Archive** and tap an IPA to add it to the queue. Switch to **Queue** to review or remove queued files, then tap **Install Queue** and confirm. The app downloads and installs queued files one at a time. The interface and Home Screen name follow the device language; select English or Russian in the device's language settings.

## Build

Build on macOS with Xcode command-line tools and Theos configured:

```sh
cd ios-app
make package
```

The generated Debian package is placed in `packages/`. Install the `.deb` using a compatible jailbreak package manager, then respring or restart if the package manager asks. The app reads the same published Release metadata format as the website, one line per asset:

```text
#example.ipa minios-7.1 ver-1.0 name-Example
```

## Prototype status

This source is an initial prototype, not a tested release. It has not been built with an iOS 5 SDK or tested on a jailbroken device. The modern Xcode SDK alone does not verify old-device compatibility. Test the package on a spare compatible device before distributing it.

The current development machine has Xcode 16.2 but no Theos installation or legacy iOS SDK. A temporary armv7 link with its iOS 18 SDK raised the minimum supported OS to iOS 7, so it cannot validate the requested iOS 5 minimum; no `.deb` has been produced from this checkout.
