(function () {
  var repository = "nikitaroja/ios7-ipa-archive";
  var releasesUrl = "https://api.github.com/repos/" + repository + "/releases?per_page=100";
  var list = document.getElementById("app-list");
  var status = document.getElementById("catalog-status");
  var releases = [];
  var page = 1;

  function setStatus(message) {
    status.innerHTML = "";
    status.appendChild(document.createTextNode(message + " "));
    var link = document.createElement("a");
    link.href = "https://github.com/" + repository + "/releases";
    link.appendChild(document.createTextNode("Browse releases on GitHub."));
    status.appendChild(link);
  }

  function metadataForAsset(body, assetName) {
    var lines = (body || "").split(/\r?\n/);
    var pattern = /^\s*#(.+?)\s+minios-([^\s]+)\s+ver-([^\s]+)\s+name-(.*?)\s*$/i;
    var match;
    var i;

    for (i = 0; i < lines.length; i += 1) {
      match = pattern.exec(lines[i]);
      if (match && match[1] === assetName && match[4].replace(/^\s+|\s+$/g, "")) {
        return {
          name: match[4].replace(/^\s+|\s+$/g, ""),
          minimumIOS: match[2],
          version: match[3]
        };
      }
    }
    return {
      name: assetName.replace(/\.ipa$/i, ""),
      minimumIOS: "Not specified",
      version: "Not specified"
    };
  }

  function addText(parent, tag, text) {
    var element = document.createElement(tag);
    element.appendChild(document.createTextNode(text));
    parent.appendChild(element);
    return element;
  }

  function render() {
    var count = 0;
    var i;
    var j;
    var release;
    var asset;
    var card;
    var metadata;
    var details;
    var filename;
    var link;
    var download;

    for (i = 0; i < releases.length; i += 1) {
      release = releases[i];
      if (!release.assets) {
        continue;
      }
      for (j = 0; j < release.assets.length; j += 1) {
        asset = release.assets[j];
        if (!asset.name || !/\.ipa$/i.test(asset.name) ||
            !/^https:\/\/github\.com\/nikitaroja\/ios7-ipa-archive\/releases\/download\//i.test(asset.browser_download_url || "")) {
          continue;
        }

        if (count === 0) {
          list.removeChild(status);
        }
        card = document.createElement("div");
        card.className = "app";
        metadata = metadataForAsset(release.body, asset.name);
        addText(card, "h3", metadata.name);
        filename = addText(card, "p", asset.name);
        filename.className = "app-filename";
        details = addText(card, "p", "");
        details.className = "app-meta";
        addText(details, "span", "Minimum iOS " + metadata.minimumIOS);
        addText(details, "span", "Version " + metadata.version);
        link = document.createElement("a");
        link.className = "download-link";
        link.href = asset.browser_download_url;
        link.appendChild(document.createTextNode("Download .ipa"));
        download = addText(card, "p", "");
        download.className = "app-download";
        download.appendChild(link);
        list.appendChild(card);
        count += 1;
      }
    }

    if (count === 0) {
      setStatus("No IPA files found yet.");
    }
  }

  function loadPage() {
    var currentRequest = new XMLHttpRequest();
    currentRequest.onreadystatechange = function () {
      var batch;
      var i;
      if (currentRequest.readyState !== 4) {
        return;
      }
      if (currentRequest.status !== 200) {
        setStatus("The archive could not be loaded right now.");
        return;
      }
      try {
        batch = JSON.parse(currentRequest.responseText);
      } catch (error) {
        setStatus("The archive response could not be read.");
        return;
      }
      if (!(batch instanceof Array)) {
        setStatus("The archive response could not be read.");
        return;
      }
      for (i = 0; i < batch.length; i += 1) {
        releases.push(batch[i]);
      }
      if (batch.length === 100) {
        page += 1;
        loadPage();
      } else {
        render();
      }
    };
    currentRequest.open("GET", releasesUrl + "&page=" + page, true);
    currentRequest.send(null);
  }

  if (!list || !status || typeof XMLHttpRequest === "undefined" || !window.JSON) {
    return;
  }
  loadPage();
}());
