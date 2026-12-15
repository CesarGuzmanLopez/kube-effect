/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/constants/presets.js" as Presets

// User preset overlay: one JSON file per name under `folder`, holding the
// eight core overlay keys plus optional extended keys (see parseUserPreset in
// presets.js). Parsed once and shared
// by every output; a missing or broken file - or the file-read gate - falls
// back to the factory Preset with ONE kube-effect warning. Reads happen on
// name change and on each activation, so an edited file needs no restart.
QtObject {
  id: loader

  // KCM PresetName (empty = no user preset).
  property string presetName: ""
  // Absolute presets folder (the effect computes it from XDG_DATA_HOME).
  property string folder: ""
  // Effective user overlay, or null when no user file applies.
  property var values: null

  // Set once the bindings settled: the initial presetName assignment must not
  // race the folder binding into a half-initialized read.
  property bool started: false
  // Dedupe key of the last failure: one warning per name and reason.
  property string warnedFor: ""

  function filePath() {
    const name = Presets.userPresetName(loader.presetName);
    if (name.length === 0 || loader.folder.length === 0) {
      return "";
    }
    return loader.folder + "/" + name + ".json";
  }

  function reload() {
    loader.values = null;
    const file = loader.filePath();
    if (file.length === 0) {
      loader.warnedFor = "";
      return;
    }
    const request = new XMLHttpRequest(); // qmllint disable unqualified
    try {
      request.open("GET", Qt.resolvedUrl(file), false);
      request.send();
    } catch (error) {
      // file:// reads throw until QML_XHR_ALLOW_FILE_READ=1 is in the session
      // environment; a missing file answers status 0 with an empty body.
      loader.warn("not readable (" + String(error) + "; QML_XHR_ALLOW_FILE_READ=1 in the session environment?)");
      return;
    }
    const text = request.responseText;
    if (typeof text !== "string" || text.length === 0) {
      loader.warn("not found or empty");
      return;
    }
    const parsed = Presets.parseUserPreset(text);
    if (!parsed.ok) {
      loader.warn(parsed.error);
      return;
    }
    loader.warnedFor = "";
    loader.values = parsed.values;
  }

  function warn(reason) {
    const key = loader.presetName + "|" + reason;
    if (loader.warnedFor === key) {
      return;
    }
    loader.warnedFor = key;
    console.warn("kube-effect: user preset " + loader.presetName + " ignored: " + reason + "; using the factory preset");
  }

  Component.onCompleted: {
    loader.started = true;
    loader.reload();
  }
  onPresetNameChanged: {
    if (loader.started) {
      loader.reload();
    }
  }
}
