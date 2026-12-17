/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Async glTF animation read/parse controller behind InteriorModel.qml. It owns
// the single XHR, the parse-cache lookup, the read watchdog and the warning
// gates; RuntimeLoader stays in InteriorModel.qml (the only AssetUtils import).

import QtQuick

import "../../domain/interior/gltfAnimation.js" as Gltf
import "../../modelBytes.js" as ModelBytes

// qmllint: the holder is a runtime model; its members resolve dynamically.
// qmllint disable missing-property

Item {
  id: reader

  visible: false
  width: 0
  height: 0

  property url modelFile: ""
  property bool playback: true
  property var warningSink: null
  // Parsed glb cached across clip changes; pairs live in the playback helper.
  property var parsed: null
  // ONE live reader: a stale response never touches the current file.
  property var activeRequest: null
  // Gate warn once per file per holder instance (reset on file change).
  property bool gateWarned: false
  // Load/static warn, once per file (shared with the loader-error warn).
  property bool warned: false

  signal parseSettled

  function resetGates() {
    reader.warned = false;
    reader.gateWarned = false;
  }

  function stopWatchdog() {
    readWatchdog.stop();
  }

  function discardRequest() {
    if (reader.activeRequest !== null) {
      const stale = reader.activeRequest;
      reader.activeRequest = null;
      stale.abort();
    }
  }

  function clearParse() {
    reader.parsed = null;
  }

  // Read model bytes async. file:// needs QML_XHR_ALLOW_FILE_READ=1 in the
  // process environment: KWin does not set it and QML cannot. A blocked
  // send() never leaves OPENED (no DONE, no error), so readWatchdog catches it.
  function startRead() {
    // Static-pose holders never read bytes (mirror copies, static decor).
    if (!reader.playback) {
      return;
    }
    // Only binary .glb carries animation chunks: .gltf/.obj never animate
    // and must not trigger the animation gate warn.
    if (!String(reader.modelFile).toLowerCase().endsWith(".glb")) {
      return;
    }
    const hit = Gltf.cachedParse(reader.modelFile);
    if (hit !== null) {
      reader.parsed = hit;
      reader.parseSettled();
      return;
    }
    // Bundled models carry their animation chunks in modelBytes.js: no
    // XHR, so no env gate. The mesh still comes from the .glb.
    const embedded = ModelBytes.bytesFor(reader.modelFile);
    if (embedded !== null) {
      const parsedEmbedded = Gltf.parseGlb(embedded);
      if (parsedEmbedded !== null) {
        Gltf.storeParse(reader.modelFile, parsedEmbedded);
        reader.parsed = parsedEmbedded;
        reader.parseSettled();
        return;
      }
    }
    reader.discardRequest();
    const request = new XMLHttpRequest(); // qmllint disable unqualified
    reader.activeRequest = request;
    request.responseType = "arraybuffer";
    request.onreadystatechange = function () {
      if (request.readyState === XMLHttpRequest.DONE) { // qmllint disable unqualified
        reader.finishRead(request);
      }
    };
    try {
      request.open("GET", reader.modelFile);
      request.send();
      readWatchdog.restart();
    } catch (error) {
      reader.discardRequest();
      reader.warnGate();
    }
  }

  function finishRead(request) {
    if (reader.activeRequest !== request) {
      return; // stale reader: the file changed mid-flight
    }
    readWatchdog.stop();
    reader.activeRequest = null;
    const buffer = request.response;
    if (!buffer || typeof buffer.byteLength !== "number" || buffer.byteLength === 0) {
      // DONE with no bytes is a file or HTTP problem, not the env gate: a
      // blocked read never leaves OPENED (readWatchdog catches it).
      const status = request.status;
      reader.warnStatic(status > 0 ? "glTF read failed with HTTP " + status + "; the model stays static" : "glTF read returned no data (missing file or unreadable path); the model stays static");
      return;
    }
    // Size cap: an oversized .glb never reaches the parser (the model
    // itself still loads static through RuntimeLoader).
    if (buffer.byteLength > Gltf.MAX_GLB_BYTES) {
      reader.warnStatic("glb larger than the 64 MiB animation cap; the model stays static");
      return;
    }
    reader.parsed = Gltf.parseGlb(buffer);
    if (reader.parsed !== null) {
      Gltf.storeParse(reader.modelFile, reader.parsed);
    }
    if (reader.parsed === null) {
      reader.warnStatic("glTF container unreadable (truncated, foreign chunks or corrupt JSON); the model stays static");
    } else if (Gltf.clipCount(reader.parsed) === 0) {
      reader.warnStatic("glTF file carries no animation clips; the model stays static");
    }
    reader.parseSettled();
  }

  // The watchdog fired with the request still pending: the read is blocked
  // (or the file never answers). Drop it and warn once per file.
  function readTimedOut() {
    if (reader.activeRequest === null) {
      return;
    }
    reader.discardRequest();
    reader.warnGate();
  }

  function warnGate() {
    if (!reader.gateWarned) {
      reader.gateWarned = true;
      console.warn("kube-effect: animated glTF needs QML_XHR_ALLOW_FILE_READ=1 in the session environment (~/.config/environment.d/kube-effect.conf, then re-login); the model stays static");
    }
  }

  // Static-model warn about the file, once per file: the warned flag is
  // shared with the loader-error warn and distinct from the environment gate.
  function warnStatic(message) {
    if (!reader.warned) {
      reader.warned = true;
      console.warn("kube-effect: " + message);
    }
  }

  // RuntimeLoader Error: warn once, through the shared failure sink when one
  // exists so a school of holders logs one line per activation.
  function noteLoaderFailure(reason) {
    if (reader.warned) {
      return;
    }
    reader.warned = true;
    const text = String(reason);
    if (reader.warningSink !== null && reader.warningSink !== undefined && typeof reader.warningSink.noteModelFailure === "function") {
      // One message per activation: the Aquarium owns the flag, so ten
      // fish failing for the same missing library warn once.
      reader.warningSink.noteModelFailure(text);
    } else if (text.indexOf("Unsupported") >= 0) {
      // "Unsupported" on every .glb is the assimp case: qt6-quick3d
      // lists assimp as optional and Qt rejects all models without it.
      console.warn("kube-effect: interior model failed (Unsupported): Qt cannot read any .glb. Install the assimp library (optional dependency of qt6-quick3d): Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp6\". Then log in again; the interior stays empty until then.");
    } else {
      console.warn("kube-effect: interior model failed (" + text + "); the interior stays empty");
    }
  }

  Timer {
    id: readWatchdog
    // Generous for a local read (slow disks included); a blocked read never
    // answers at all, so only truly dead reads hit this.
    interval: 5000
    repeat: false
    onTriggered: reader.readTimedOut()
  }
}
