# iOS 7 iPA Nikita's Archive

A lightweight static catalog for IPA downloads. The site has no build step or external libraries. It reads published GitHub Releases in the browser and automatically lists `.ipa` assets; no site-code edits are needed to add a file.

## Publish with GitHub Pages

GitHub Pages is enabled for this repository and publishes from the `nikitaroja-ios7-ipa-archive-site` branch's root folder. The site is available at <https://nikitaroja.github.io/ios7-ipa-archive/>.

To update the published site, edit the files on that branch and save or push the changes there. To check or change the Pages source, open **Settings → Pages**, choose **Deploy from a branch**, and select `nikitaroja-ios7-ipa-archive-site` and `/(root)`.

## Add several IPA files at once

1. Open the repository's **Releases** page and choose **Create a new release**.
2. Enter a tag and an optional title for the batch.
3. Attach all of the `.ipa` files to the release. Keep each filename simple and make a note of it exactly as shown.
4. In the release description, add one metadata line for each IPA:

```text
#example.ipa minios-7.1 ver-1.0 name-Example
#another-app.ipa minios-8.0 ver-2.3 name-Another App
```

Replace each filename with the exact attached asset name, and fill in its minimum iOS version, app version, and display name. The name may contain spaces and must be the last field on its line. Publish the release; the website will automatically show the IPA under its app name. If multiple lines use the same `name-` value (case-insensitive), their IPA files are grouped together in one app section. Group names and IPA filenames are sorted alphabetically. Use the search box to filter by app name, IPA filename, minimum iOS version, or app version. No site files need to be edited.

When updating or adding assets to a release, keep one matching metadata line for every IPA in its description. Lines for files that are not attached are ignored. Assets without a matching line still appear using the filename, with version details marked “Not specified.”

Large IPA files stay in Releases instead of the site source. If the catalog cannot load in an older browser, use its direct link to browse files on GitHub Releases.

The catalog uses a small ES5 JavaScript file and the GitHub Releases API. If an older browser cannot load the catalog or JavaScript is disabled, the page includes a direct link to browse and download files from GitHub Releases.

The page only hosts links and files. Whether an IPA runs or can be installed depends on its compatibility, signature, and the device.

## iOS installer app

The experimental jailbreak app source is in [`ios-app/`](ios-app/README.md). It is separate from the Pages website and uses AppSync Unified and IPA Installer Console.

## Jailbreak tweak

The source and build instructions for **No More Stupid Pop-ups** are in [`tweaks/no-more-stupid-pop-ups/`](tweaks/no-more-stupid-pop-ups/README.md). Version 0.2.0, which includes a standalone app for choosing affected apps, is available in armv7 and arm64 variants from [Nikita's APT repository](https://nikitaroja.github.io/nikitas-repo/).
