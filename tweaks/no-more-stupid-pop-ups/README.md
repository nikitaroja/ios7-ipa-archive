# No More Stupid Pop-ups

A small jailbreak tweak for armv7 and arm64 devices running iOS 7 or later. Choose apps in **Settings > No More Stupid Pop-ups** to suppress their `UIAlertView` dialogs.

The tweak only affects the classic `UIAlertView` class; it does not suppress `UIAlertController` alerts. Suppressed dialogs do not receive button taps or delegate callbacks, so an app may stop working correctly when one of its alerts is hidden. Disable the app in Settings to restore its alerts.

## Build

On macOS with Xcode installed:

```sh
./build.sh
```

The script builds separate armv7 and arm64 packages for iOS 7. The arm64 package contains a universal armv7/arm64 preference bundle so it can load in either Settings process mode:

- `packages/ru.nikita.no-more-stupid-pop-ups_0.1.2_iphoneos-arm.deb`
- `packages/ru.nikita.no-more-stupid-pop-ups_0.1.2_iphoneos-arm64.deb`

Install the package matching your jailbroken device; MobileSubstrate and PreferenceLoader are declared dependencies.
