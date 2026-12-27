# No More Stupid Pop-ups

A small jailbreak tweak for armv7 and arm64 devices running iOS 7 or later. Open the **No More Stupid Pop-ups** app from the Home Screen and switch on the apps whose `UIAlertView` dialogs should be suppressed. The app includes search for long app lists.

The tweak only affects the classic `UIAlertView` class; it does not suppress `UIAlertController` alerts. Suppressed dialogs do not receive button taps or delegate callbacks, so an app may stop working correctly when one of its alerts is hidden. Turn the switch off in the companion app to restore its alerts.

## Build

On macOS with Xcode installed:

```sh
./build.sh
```

The script builds separate armv7 and arm64 packages for iOS 7. Both packages contain universal armv7/arm64 binaries for the tweak and its companion app:

- `packages/ru.nikita.no-more-stupid-pop-ups_0.2.0_iphoneos-arm.deb`
- `packages/ru.nikita.no-more-stupid-pop-ups_0.2.0_iphoneos-arm64.deb`

Install the package matching your jailbroken device; MobileSubstrate is the only jailbreak dependency.
