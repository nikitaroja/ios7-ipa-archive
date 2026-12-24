# iOS 7 iPA Nikita's Archive

A lightweight static catalog for IPA downloads. The site has no build step or external libraries. It reads published GitHub Releases in the browser and automatically lists `.ipa` assets; no site-code edits are needed to add a file.

## Publish with GitHub Pages

GitHub Pages is enabled for this repository and publishes from the `nikitaroja-ios7-ipa-archive-site` branch's root folder. The site is available at <https://nikitaroja.github.io/ios7-ipa-archive/>.

To update the published site, edit the files on that branch and save or push the changes there. To check or change the Pages source, open **Settings → Pages**, choose **Deploy from a branch**, and select `nikitaroja-ios7-ipa-archive-site` and `/(root)`.

## Add an app or IPA

1. Open the repository's **Releases** page and choose **Create a new release**.
2. Enter a tag and a release title (use the app name as the title).
3. Attach the `.ipa` file under **Attach binaries**. Its filename should end in `.ipa`.
4. Add a line such as `Minimum iOS: 7.0` to the release description, then publish the release.

That's it: the catalog reads published releases and lists their `.ipa` assets automatically. The displayed app name comes from the release title; when the title is blank, it uses the asset filename. If no minimum iOS version is given, the page says “Not specified.” Use one release per app when apps have different minimum iOS versions. Large IPA files stay in Releases instead of the site source.

The catalog uses a small ES5 JavaScript file and the GitHub Releases API. If an older browser cannot load the catalog or JavaScript is disabled, the page includes a direct link to browse and download files from GitHub Releases.

The page only hosts links and files. Whether an IPA runs or can be installed depends on its compatibility, signature, and the device.
