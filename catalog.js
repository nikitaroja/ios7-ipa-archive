(function () {
  var repository = "nikitaroja/ios7-ipa-archive";
  var releasesUrl = "https://api.github.com/repos/" + repository + "/releases?per_page=100";
  var list = document.getElementById("app-list");
  var status = document.getElementById("catalog-status");
  var search = document.getElementById("catalog-search");
  var clearSearch = document.getElementById("clear-search");
  var summary = document.getElementById("search-summary");
  var releases = [];
  var page = 1;
  var groups = [];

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

  function compareNames(left, right) {
    var leftLower = left.toLowerCase();
    var rightLower = right.toLowerCase();
    if (leftLower < rightLower) {
      return -1;
    }
    if (leftLower > rightLower) {
      return 1;
    }
    if (left < right) {
      return -1;
    }
    if (left > right) {
      return 1;
    }
    return 0;
  }

  function findGroup(name) {
    var key = name.toLowerCase();
    var i;
    for (i = 0; i < groups.length; i += 1) {
      if (groups[i].key === key) {
        return groups[i];
      }
    }
    return null;
  }

  function matches(entry, query) {
    return entry.groupName.toLowerCase().indexOf(query) !== -1 ||
      entry.fileName.toLowerCase().indexOf(query) !== -1 ||
      entry.minimumIOS.toLowerCase().indexOf(query) !== -1 ||
      entry.version.toLowerCase().indexOf(query) !== -1;
  }

  function filterCatalog() {
    var query = search.value.replace(/^\s+|\s+$/g, "").toLowerCase();
    var visibleFiles = 0;
    var visibleGroups = 0;
    var i;
    var j;
    var group;
    var entry;
    var showEntry;

    for (i = 0; i < groups.length; i += 1) {
      group = groups[i];
      var groupVisible = 0;
      for (j = 0; j < group.entries.length; j += 1) {
        entry = group.entries[j];
        showEntry = !query || matches(entry, query);
        entry.element.style.display = showEntry ? "" : "none";
        if (showEntry) {
          groupVisible += 1;
          visibleFiles += 1;
        }
      }
      group.element.style.display = groupVisible ? "" : "none";
      if (groupVisible) {
        visibleGroups += 1;
      }
    }

    if (visibleFiles === 0) {
      summary.innerHTML = query ? "No apps or IPA files match your search." : "No IPA files found.";
    } else {
      summary.innerHTML = "Showing " + visibleFiles + (visibleFiles === 1 ? " IPA file" : " IPA files") +
        " in " + visibleGroups + (visibleGroups === 1 ? " app." : " apps.");
    }
  }

  function addEvent(element, eventName, handler) {
    if (element.addEventListener) {
      element.addEventListener(eventName, handler, false);
    } else if (element.attachEvent) {
      element.attachEvent("on" + eventName, handler);
    }
  }

  function render() {
    var count = 0;
    var i;
    var j;
    var release;
    var asset;
    var metadata;
    var group;
    var entry;
    var card;
    var heading;
    var listElement;
    var fileName;
    var details;
    var download;
    var link;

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

        metadata = metadataForAsset(release.body, asset.name);
        group = findGroup(metadata.name);
        if (!group) {
          group = {
            key: metadata.name.toLowerCase(),
            name: metadata.name,
            entries: [],
            element: null
          };
          groups.push(group);
        }
        entry = {
          groupName: metadata.name,
          fileName: asset.name,
          minimumIOS: metadata.minimumIOS,
          version: metadata.version,
          url: asset.browser_download_url,
          element: null
        };
        group.entries.push(entry);
        count += 1;
      }
    }

    if (count === 0) {
      setStatus("No IPA files found yet.");
      summary.innerHTML = "Search is available when IPA files are added.";
      return;
    }

    list.removeChild(status);
    groups.sort(function (left, right) {
      return compareNames(left.name, right.name);
    });

    for (i = 0; i < groups.length; i += 1) {
      group = groups[i];
      group.entries.sort(function (left, right) {
        return compareNames(left.fileName, right.fileName);
      });

      card = document.createElement("div");
      card.className = "app-group";
      heading = addText(card, "h3", group.name);
      heading.className = "app-group-title";
      listElement = document.createElement("ul");
      listElement.className = "ipa-list";

      for (j = 0; j < group.entries.length; j += 1) {
        entry = group.entries[j];
        entry.element = document.createElement("li");
        entry.element.className = "ipa-entry";
        fileName = addText(entry.element, "span", entry.fileName);
        fileName.className = "ipa-filename";
        details = addText(entry.element, "span", "iOS " + entry.minimumIOS + " / Version " + entry.version);
        details.className = "ipa-details";
        link = document.createElement("a");
        link.className = "download-link";
        link.href = entry.url;
        link.appendChild(document.createTextNode("Download"));
        download = document.createElement("span");
        download.className = "ipa-download";
        download.appendChild(link);
        entry.element.appendChild(download);
        listElement.appendChild(entry.element);
      }

      card.appendChild(listElement);
      group.element = card;
      list.appendChild(card);
    }

    search.disabled = false;
    clearSearch.disabled = false;
    addEvent(search, "input", filterCatalog);
    addEvent(search, "keyup", filterCatalog);
    addEvent(search, "change", filterCatalog);
    addEvent(clearSearch, "click", function () {
      search.value = "";
      filterCatalog();
      search.focus();
    });
    filterCatalog();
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

  if (!list || !status || !search || !clearSearch || !summary ||
      typeof XMLHttpRequest === "undefined" || !window.JSON) {
    return;
  }
  loadPage();
}());
