# iOS 7 iPA Nikita's Archive

A lightweight static catalog for IPA downloads. The site has no build step, external libraries, or JavaScript, so the app list remains available in older browsers and when scripting is disabled.

## Publish with GitHub Pages

GitHub Pages is enabled for this repository and publishes from the `nikitaroja-ios7-ipa-archive-site` branch's root folder. The site is available at <https://nikitaroja.github.io/ios7-ipa-archive/>.

To update the published site, edit the files on that branch and save or push the changes there. To check or change the Pages source, open **Settings → Pages**, choose **Deploy from a branch**, and select `nikitaroja-ios7-ipa-archive-site` and `/(root)`.

## Add an app

1. Open the repository's **Releases** page and choose **Create a new release**.
2. Enter a tag (for example, `app-1.0`), attach the `.ipa` file under **Attach binaries**, and publish the release. This keeps large IPA files out of the site's source files.
3. Copy the download link for that release asset.
4. Edit `index.html` on GitHub on the `nikitaroja-ios7-ipa-archive-site` branch. In the `app-list` section, remove the “No apps have been added yet.” paragraph and add an app block for each app:

```html
<div class="app">
  <h3>App name</h3>
  <p>Minimum iOS: 7.0</p>
  <p><a href="PASTE_THE_RELEASE_ASSET_LINK_HERE">Download .ipa</a></p>
</div>
```

Replace the app name, minimum iOS version, and link. Keep the link in quotes. Save the change to the Pages branch; GitHub Pages will publish the updated catalog automatically.

The page only hosts links and files. Whether an IPA runs or can be installed depends on its compatibility, signature, and the device.
