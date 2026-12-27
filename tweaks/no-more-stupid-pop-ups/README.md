# No More Stupid Pop-ups

A small jailbreak tweak for iOS 7 or later. Choose apps in **Settings > No More Stupid Pop-ups** to suppress their `UIAlertView` dialogs.

The tweak only affects the classic `UIAlertView` class; it does not suppress `UIAlertController` alerts. Suppressed dialogs do not receive button taps or delegate callbacks, so an app may stop working correctly when one of its alerts is hidden. Disable the app in Settings to restore its alerts.

## Build

On macOS with Xcode installed:

```sh
./build.sh
```

The script builds an armv7 package for iOS 7 and writes `packages/ru.nikita.no-more-stupid-pop-ups_0.1.0_iphoneos-arm.deb`. Install it on a jailbroken device with MobileSubstrate and PreferenceLoader.
