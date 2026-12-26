# IPA Archive for iOS 7+

An experimental jailbreak app for browsing this repository's Releases, searching apps, queuing IPA files, and installing the queue. The interface is localized in English and Russian; it follows the device language.

## Device requirements

- Jailbroken iOS 7 or later.
- An `armv7` device (the initial build targets 32-bit iPads and iPhones).
- AppSync Unified and IPA Installer Console (`com.autopear.installipa`, from BigBoss). The `.deb` declares these as dependencies; it does not bundle modified copies.
- Network access to GitHub Releases.

The package installs a small root-owned LaunchDaemon that listens only on the device's loopback interface. The app and helper share a random token created at package installation; the helper passes received IPA files to `/usr/bin/ipainstaller` from IPA Installer Console. This backend is intended for iOS 7–9; newer iOS versions are not a supported target. The queue asks for confirmation before downloading and installing. AppSync Unified is still required to install unsigned or ad-hoc IPA files.

Only install software you are authorized to use and redistribute. AppSync bypasses iOS signature checks; it does not establish that an IPA is safe.

## Use

Open **Archive** and tap an IPA to add it to the queue. Switch to **Queue** to review or remove queued files, tap **Clear Queue** to remove them all, or tap **Install Queue** and confirm. Use **Language** in the bottom toolbar to switch between English and Russian without leaving the app. The interface adapts to iPhone and iPad, including landscape orientation.

## Build

Build on macOS with Xcode 16.2 or newer:

```sh
cd ios-app
./build-deb.sh
```

The Xcode `IPAArchivePackage` scheme compiles the app and installer for armv7 with the iOS 7.0 deployment target using Xcode's iOS SDK and creates `packages/ru.nikita.ipa-archive_0.0.6_iphoneos-arm.deb`. Run `./build-deb.sh` or build that scheme in Xcode. Install IPA Installer Console (`com.autopear.installipa`) from BigBoss, then install the `.deb` from [Nikita's APT repository](https://nikitaroja.github.io/nikitas-repo/) using a compatible jailbreak package manager. The app reads the same published Release metadata format as the website, one line per asset:

```text
#example.ipa minios-7.1 ver-1.0 name-Example
```

## Prototype status

This source is an initial prototype and has not been tested on a jailbroken iPad. Test it on a spare compatible device before distributing it.
