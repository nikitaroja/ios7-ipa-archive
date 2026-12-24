# iOS 7 iPA Nikita's Archive

A lightweight static catalog for IPA downloads. The site has no build step, external libraries, or JavaScript, so the app list remains available in older browsers and when scripting is disabled.

## Publish with GitHub Pages

1. Add the site files to the repository's `main` branch.
2. On GitHub, open **Settings → Pages**.
3. Under **Build and deployment**, choose **Deploy from a branch**.
4. Select the `main` branch and the `/(root)` folder, then click **Save**.
5. Wait for the Pages deployment to finish. GitHub shows the published site URL in **Settings → Pages**.

## Add an app

1. Open the repository's **Releases** page and choose **Create a new release**.
2. Enter a tag (for example, `app-1.0`), attach the `.ipa` file under **Attach binaries**, and publish the release. This keeps large IPA files out of the site's source files.
3. Copy the download link for that release asset.
4. Edit `index.html` on GitHub. In the `app-list` section, remove the “No apps have been added yet.” paragraph and add an app block for each app:

```html
<div class="app">
  <h3>App name</h3>
  <p>Minimum iOS: 7.0</p>
  <p><a href="PASTE_THE_RELEASE_ASSET_LINK_HERE">Download .ipa</a></p>
</div>
```

Replace the app name, minimum iOS version, and link. Keep the link in quotes. Save the change to `main`; GitHub Pages will publish the updated catalog automatically.

The page only hosts links and files. Whether an IPA runs or can be installed depends on its compatibility, signature, and the device.
