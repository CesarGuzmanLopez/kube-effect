/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// User-file model holder: the ONLY QtQuick3D.AssetUtils import, behind
// Interior.qml's Loader (a missing module degrades just this holder). Root
// is a zero-size Item; the pivot joins the scene via Object3D.parent.

import QtQuick
import QtQuick3D
import QtQuick3D.AssetUtils

import "../../domain/interior/gltfAnimation.js" as Gltf
import "../../modelBytes.js" as ModelBytes
import "../../domain/interior/interiorGeometry.js" as InteriorGeometry
import "../debug"

Item {
  id: holder

  visible: false
  width: 0
  height: 0

  // Scene node this model decorates (the Interior block).
  property Node sceneParent: null
  // Shared failure sink: one message per activation, not per holder.
  property var warningSink: null
  // Qt owns the loaded subtree: the loader is a QObject child, so holder
  // destruction tears it down (Object3D.parent is a scene-graph link).
  // Filtered local file (Constants.modelSource output).
  property url modelFile: ""
  // Target post-fit height in px: 60 % of the inner height times ModelScale.
  property real fitHeight: 0
  // Available width/depth in px (2*halfX from Interior): the contain-fit
  // caps the model on these axes too, so a long model stays inside the
  // walls. 0 leaves the axis unconstrained.
  property real fitWidth: 0
  property real fitDepth: 0
  // View-frame pose (identity while the object belongs to the solid).
  property quaternion poseRotation: Qt.quaternion(1, 0, 0, 0)
  // Self-rotation (spin rides every source, not just the factory
  // shapes): owns an inner node so it never fights poseRotation.
  property bool spinActive: false
  // Mirror phase: the copy reads the original's live angle (SpinNode.copyAngle).
  property real spinCopyAngle: -1
  // Playback gate: false keeps the authored static pose and skips the byte
  // read, the parse and the Timer (mirror copies share the original's swim
  // transforms; they never re-animate).
  property bool playback: true
  onPlaybackChanged: {
    if (!holder.playback) {
      holder.discardRequest();
      holder.stopPlayback();
      return;
    }
    if (loader.status === RuntimeLoader.Success) {
      holder.startRead();
    }
  }
  // Submarine group tint (flora): MULTIPLIES the loaded materials' baseColor
  // (authored factor included); white leaves the colours untouched.
  property color tintColor: "#ffffff"
  onTintColorChanged: holder.applyTint()
  // Authored baseColor per material (first touch), so tint re-applies never
  // compound and the glb factor stays the source of truth.
  property var colorEntries: []
  // Mirror fade: a mirror copy MULTIPLIES every material's authored
  // opacity by mirrorStrength (FloorMirror feeds the live strength); the
  // original's materials stay untouched.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  // Authored opacity recorded per faded material: the fade multiplies
  // THIS value (never compounds). Pairs {mat, opacity}: materials are
  // QObjects, so no string-keyed map.
  property var fadedMaterials: []
  // Live spin angle (Interior.spinAngle reads the active source's angle).
  readonly property real spinAngle: spinNode.eulerRotation.y

  // 0-based glTF clip index (Constants.modelClip output). An index past the
  // file's clip count keeps the static pose.
  property int clip: 0
  onClipChanged: holder.rebuild()
  // Clip requested BY NAME (the aquarium asks for "Swim"): wins over the
  // index while non-empty; a name the file lacks keeps the static pose
  // (never a blind index 0).
  property string clipName: ""
  onClipNameChanged: holder.rebuild()
  // Motion amplitude (0..1): slerps each sampled rotation toward the
  // bone's REST rotation. 1 = authored clip, 0 = rest pose; softens a clip
  // without swapping the asset.
  property real motionGain: 1
  onMotionGainChanged: if (holder.pairs.length > 0)
    holder.applyFrame(holder.clock)
  // Opt-in clip trace (harness): clip build line + one frame line per second.
  // Never enabled by the effect itself, so the journal stays quiet.
  // The loaded file's clip names (empty until the bytes parse): diagnostics
  // and name-based callers read the real table, never a guessed order.
  readonly property var clipNames: holder.parsed === null ? [] : Gltf.clipNames(holder.parsed)
  // Resolved swimming clip index (-1 = none / static), for diagnostics.
  property int clipResolved: -1
  property bool clipWarned: false
  // Live pair count, for diagnostics.
  readonly property int pairCount: holder.pairs.length
  // One-line clip/pose summary for the DebugOverlay HUD.
  readonly property string debugSummary: "clip=" + (holder.clipName.length > 0 ? holder.clipName : "-") + " idx=" + holder.clipResolved + " pairs=" + holder.pairs.length + " gain=" + holder.motionGain.toFixed(2) + " play=" + (holder.playback ? 1 : 0) + " file=" + String(holder.modelFile).split("/").pop()
  // channel name -> resolved node name (harness prints the mapping).
  property var channelMap: []
  property int ambiguousChannels: 0
  // Root-motion report of the active clip (ignored translations + range).
  property var rootReport: ({
      channels: 0,
      range: 0
    })
  // Live floor strength (KCM FloorIOR): reapply the fade on the loaded
  // subtree; strength 1 restores the authored opacity exactly.
  onMirrorStrengthChanged: holder.scheduleFade()
  // A holder that turns mirror copy mid-life (binding re-evaluation) fades
  // too; turning it OFF restores the authored opacity and stops the retry.
  onMirrorCopyChanged: holder.scheduleFade()

  // Playback state: the parsed glb stays cached across clip changes (a clip
  // switch never re-reads the file); pairs are the active clip's channels
  // bound to their RuntimeLoader nodes; clock wraps by duration.
  property var parsed: null
  property var pairs: []
  // Reused slerp buffer: one holder scratch, refilled per sampled frame.
  property var slerpScratch: []
  property real duration: 0
  property real clock: 0
  // Start the clip at this fraction of its duration (0..1): a school of the
  // same species must not flap in lockstep.
  property real phaseOffset: 0
  // Rest TRS of every animated node (per file load): a clip switch
  // restores the nodes the new clip does not cover, so "static pose" means
  // the authored pose, never a frozen last frame. Allocated by restMap().
  property var restPoses: null
  // ONE live reader: a stale response never touches the current file.
  property var activeRequest: null
  // Gate warn once per file per holder instance (reset on file change):
  // KWin recreates the view per activation, so a blocked read warns again
  // on each activation.
  property bool gateWarned: false

  // RuntimeLoader bounds exist only after the first render: an invalid
  // size keeps the node invisible (no half-scaled model flashing).
  // QQuick3DBounds3 exposes minimum/maximum; size and center derive from them.
  readonly property vector3d boundsSize: Qt.vector3d(loader.bounds.maximum.x - loader.bounds.minimum.x, loader.bounds.maximum.y - loader.bounds.minimum.y, loader.bounds.maximum.z - loader.bounds.minimum.z)
  readonly property vector3d boundsCenter: Qt.vector3d((loader.bounds.maximum.x + loader.bounds.minimum.x) * 0.5, (loader.bounds.maximum.y + loader.bounds.minimum.y) * 0.5, (loader.bounds.maximum.z + loader.bounds.minimum.z) * 0.5)
  readonly property bool boundsValid: loader.status === RuntimeLoader.Success && boundsSize.y > 0 && holder.fitHeight > 0
  // The holder failed INSIDE (assimp missing, undecodable file): the outer
  // QML Loader reached Ready long before, so callers read THIS flag to
  // paint their stand-in (the failure handler owns the journal line).
  readonly property bool modelFailed: loader.status === RuntimeLoader.Error
  // Contain-fit on ALL three axes (interiorGeometry.js): the largest uniform
  // scale keeping the bounds inside the height budget AND the width/depth
  // limits, so a long model never overflows the inner volume.
  readonly property real fitScale: boundsValid ? InteriorGeometry.containFitScale(boundsSize.x, boundsSize.y, boundsSize.z, holder.fitWidth, holder.fitHeight, holder.fitDepth) : 0
  // Bounds need a non-degenerate render to exist: a zero scale collapses the
  // geometry and bounds stay empty forever, so the pre-fit scale is 1.
  readonly property real renderScale: boundsValid ? fitScale : 1
  // Post-fit extents (px): Interior subtracts them from the anchor inset.
  // yExtent is the SCALED height, not fitHeight: a width/depth-capped model
  // is shorter than the height budget.
  readonly property real xExtent: boundsValid ? fitScale * boundsSize.x : 0
  readonly property real yExtent: boundsValid ? fitScale * boundsSize.y : 0
  readonly property real zExtent: boundsValid ? fitScale * boundsSize.z : 0

  // Warn once per load attempt per holder instance (KWin recreates the
  // view per activation): a broken or Draco-compressed .glb reaches the
  // journal.
  property bool warned: false
  onModelFileChanged: {
    holder.warned = false;
    holder.gateWarned = false;
    holder.colorEntries = [];
    readWatchdog.stop();
    fadeTimer.stop();
    holder.discardRequest();
    // Restore before dropping: a reload that retains a material must not
    // keep the faded value as its authored opacity.
    if (holder.fadedMaterials.length > 0) {
      holder.restoreFade();
    }
    // A fresh holder (nothing parsed, no pairs, no faded material) has
    // nothing to undo: skipping the reset keeps its declared bindings intact
    // and silences the "Overwriting binding" warnings at creation.
    if (holder.parsed !== null || holder.pairs.length > 0) {
      holder.stopPlayback();
      holder.parsed = null;
      holder.restPoses = Object.create(null);
    }
  }
  Component.onDestruction: {
    readWatchdog.stop();
    fadeTimer.stop();
    holder.discardRequest();
    holder.colorEntries = [];
  }
  // RuntimeLoader can reach Success before the Connections below is wired:
  // without this fallback the bytes are never read. runReady is idempotent
  // (a duplicate startRead aborts and the cache answers).
  function runReady() {
    holder.startRead();
    holder.scheduleFade();
    holder.applyMaterialFactors();
    holder.applyTint();
  }
  Component.onCompleted: if (loader.status === RuntimeLoader.Success)
    holder.runReady()
  Connections {
    target: loader
    function onStatusChanged() {
      if (loader.status === RuntimeLoader.Error) {
        readWatchdog.stop();
        holder.discardRequest();
        holder.stopPlayback();
        holder.parsed = null;
        holder.restPoses = Object.create(null);
        if (!holder.warned) {
          holder.warned = true;
          // "Unsupported" on every .glb is the assimp case: qt6-quick3d
          // lists assimp as optional and Qt rejects all models without it.
          const reason = String(loader.errorString);
          if (holder.warningSink !== null && holder.warningSink !== undefined && typeof holder.warningSink.noteModelFailure === "function") {
            // One message per activation: the Aquarium owns the flag, so ten
            // fish failing for the same missing library warn once.
            holder.warningSink.noteModelFailure(reason);
          } else if (reason.indexOf("Unsupported") >= 0) {
            console.warn("kube-effect: interior model failed (Unsupported): Qt cannot read any .glb. Install the assimp library (optional dependency of qt6-quick3d): Arch \"sudo pacman -S assimp\", Fedora \"sudo dnf install assimp\", Debian/Ubuntu \"sudo apt install libassimp5\", openSUSE \"sudo zypper install libassimp5\". Then log in again; the interior stays empty until then.");
          } else {
            console.warn("kube-effect: interior model failed (" + reason + "); the interior stays empty");
          }
        }
      }
      if (loader.status === RuntimeLoader.Success) {
        holder.runReady();
      }
    }
  }

  // Lazy rest map: Object.create lives in a function, not a property
  // initializer: KWin re-evaluates bindings during teardown, when the
  // engine globals are gone (TypeError). Calls run only from live paths.
  function restMap() {
    if (holder.restPoses === null) {
      // Null-prototype map: a node named "constructor"/"toString" must not
      // collide with Object.prototype; the typeof guard covers teardown-time
      // calls, when a plain literal is enough.
      holder.restPoses = typeof Object !== "undefined" ? Object.create(null) : {};
    }
    return holder.restPoses;
  }

  // Drop the live reader (if any) WITHOUT letting its callback run: the
  // stale guard in finishRead compares against activeRequest.
  function discardRequest() {
    if (holder.activeRequest !== null) {
      const stale = holder.activeRequest;
      holder.activeRequest = null;
      stale.abort();
    }
  }

  // Read model bytes async. file:// needs QML_XHR_ALLOW_FILE_READ=1 in the
  // PROCESS environment (KWin does not set it, QML cannot). A blocked send()
  // never leaves OPENED (no DONE, no error), so readWatchdog catches it.
  function startRead() {
    // Static-pose holders never read bytes (mirror copies, static decor).
    if (!holder.playback) {
      return;
    }
    // Only binary .glb carries animation chunks: .gltf/.obj never animate
    // and must not trigger the animation gate warn.
    if (!String(holder.modelFile).toLowerCase().endsWith(".glb")) {
      return;
    }
    const hit = Gltf.cachedParse(holder.modelFile);
    if (hit !== null) {
      holder.parsed = hit;
      holder.rebuild();
      holder.applyMaterialFactors();
      holder.applyTint();
      return;
    }
    // Bundled models carry their animation chunks in modelBytes.js: no
    // XHR, so no env gate. The mesh still comes from the .glb.
    const embedded = ModelBytes.bytesFor(holder.modelFile);
    if (embedded !== null) {
      const parsedEmbedded = Gltf.parseGlb(embedded);
      if (parsedEmbedded !== null) {
        Gltf.storeParse(holder.modelFile, parsedEmbedded);
        holder.parsed = parsedEmbedded;
        holder.rebuild();
        holder.applyMaterialFactors();
        holder.applyTint();
        return;
      }
    }
    holder.discardRequest();
    const request = new XMLHttpRequest(); // qmllint disable unqualified
    holder.activeRequest = request;
    request.responseType = "arraybuffer";
    request.onreadystatechange = function () {
      if (request.readyState === XMLHttpRequest.DONE) { // qmllint disable unqualified
        holder.finishRead(request);
      }
    };
    try {
      request.open("GET", holder.modelFile);
      request.send();
      readWatchdog.restart();
    } catch (error) {
      holder.discardRequest();
      holder.warnGate();
    }
  }

  function finishRead(request) {
    if (holder.activeRequest !== request) {
      return; // stale reader: the file changed mid-flight
    }
    readWatchdog.stop();
    holder.activeRequest = null;
    const buffer = request.response;
    if (!buffer || typeof buffer.byteLength !== "number" || buffer.byteLength === 0) {
      holder.warnGate();
      return;
    }
    // Size cap: an oversized .glb never reaches the parser (the model
    // itself still loads static through RuntimeLoader).
    if (buffer.byteLength > Gltf.MAX_GLB_BYTES) {
      holder.warnStatic("glb larger than the 64 MiB animation cap; the model stays static");
      return;
    }
    holder.parsed = Gltf.parseGlb(buffer);
    if (holder.parsed !== null) {
      Gltf.storeParse(holder.modelFile, holder.parsed);
    }
    if (holder.parsed === null) {
      holder.warnStatic("glTF container unreadable (truncated, foreign chunks or corrupt JSON); the model stays static");
    } else if (Gltf.clipCount(holder.parsed) === 0) {
      holder.warnStatic("glTF file carries no animation clips; the model stays static");
    }
    holder.rebuild();
    // The parse landed after Success: colour the texture-less materials now.
    holder.applyMaterialFactors();
    holder.applyTint();
  }

  // The watchdog fired with the request still pending: the read is blocked
  // (or the file never answers). Drop it and warn once per file.
  function readTimedOut() {
    if (holder.activeRequest === null) {
      return;
    }
    holder.discardRequest();
    holder.warnGate();
  }

  function warnGate() {
    if (!holder.gateWarned) {
      holder.gateWarned = true;
      console.warn("kube-effect: animated glTF needs QML_XHR_ALLOW_FILE_READ=1 in the session environment (~/.config/environment.d/kube-effect.conf, then re-login); the model stays static");
    }
  }

  // Static-model warn, once per file (the warned flag, shared with the
  // loader-error warn): about the FILE, distinct from the gate warn about
  // the environment.
  function warnStatic(message) {
    if (!holder.warned) {
      holder.warned = true;
      console.warn("kube-effect: " + message);
    }
  }

  Timer {
    id: readWatchdog
    // Generous for a local read (slow disks included); a blocked read never
    // answers at all, so only truly dead reads hit this.
    interval: 5000
    repeat: false
    onTriggered: holder.readTimedOut()
  }

  // (Re)build the active clip from the CACHED parse: channels map onto
  // loaded nodes by objectName, unmapped ones drop (no pairs = Timer off).
  // Every early return restores the authored rest pose, never a frozen one.
  function rebuild() {
    // On a clip switch the pose must not snap to rest: only the nodes the
    // new clip drops get their rest pose back.
    holder.pairs = [];
    holder.duration = 0;
    holder.clock = 0;
    if (!holder.playback || holder.parsed === null || Gltf.clipCount(holder.parsed) === 0) {
      holder.restoreDropped([]);
      return;
    }
    // Name-first with a safe chain; index 0 is NEVER a blind fallback (it
    // can be Attack/Death). No swimming clip -> static pose + one warn.
    const named = holder.clipName.length > 0 ? Gltf.resolveSwimClip(holder.parsed, holder.clipName, ["Swimming_Fast", "Swimming_Impulse"]) : holder.clip;
    if (holder.clipName.length > 0 && named < 0) {
      // Defer the warn one event-loop turn: a reused holder can pair the
      // new clip name with the previous file's parse (binding order is
      // undefined); re-check the settled state before complaining.
      const wanted = holder.clipName;
      const file = String(holder.modelFile);
      Qt.callLater(function () {
        if (String(holder.modelFile) !== file || holder.clipName !== wanted) {
          return;
        }
        if (holder.parsed !== null && Gltf.resolveSwimClip(holder.parsed, wanted, ["Swimming_Fast", "Swimming_Impulse"]) >= 0) {
          return;
        }
        if (!holder.clipWarned) {
          holder.clipWarned = true;
          console.warn("kube-effect: " + holder.modelFile + " carries no Swimming clip; the model stays static");
        }
      });
      // Static pose contract: an unresolvable name restores the authored
      // pose instead of leaving the previous clip's last frame stuck.
      holder.restoreDropped([]);
      return;
    }
    holder.clipResolved = named;
    const clipData = Gltf.buildClip(holder.parsed, named < 0 ? 0 : named);
    if (clipData === null) {
      holder.restoreDropped([]);
      return;
    }
    // Null-prototype map: a glTF node named "constructor"/"toString" must
    // not pair with an inherited Object.prototype member.
    const nodes = Object.create(null);
    const nameCount = Object.create(null);
    holder.indexNodes(loader, nodes, nameCount);
    // Top-level glTF node names: their translation channels are root motion
    // (the clip would advance the fish and snap on loop) -> ignored here.
    const rootNames = [];
    for (const ch of loader.children) {
      if (ch && ch.objectName !== undefined && ch.objectName.length > 0) {
        rootNames.push(ch.objectName);
      }
    }
    holder.rootReport = Gltf.rootTranslationReport(holder.parsed, named, rootNames, clipData);
    const pairs = [];
    holder.channelMap = [];
    holder.ambiguousChannels = 0;
    for (const channel of clipData.channels) {
      // Root translation is ignored: Boids owns the position.
      if (Gltf.isRootTranslation(channel.path, channel.name, rootNames)) {
        continue;
      }
      // Name-first mapping onto the loaded node. A duplicated glTF name
      // cannot be resolved safely, so it drops (counted, never misapplied).
      const node = nodes[channel.name];
      if (nameCount[channel.name] > 1) {
        holder.ambiguousChannels++;
        continue;
      }
      if (node !== undefined) {
        holder.channelMap.push({
          node: channel.name,
          path: channel.path,
          keys: channel.times.length
        });
        pairs.push({
          channel: channel,
          node: node,
          // Reusable sample buffer: one array per channel, filled every
          // frame instead of allocating a fresh one (GC churn at 60 fps).
          out: []
        });
      }
    }
    if (pairs.length === 0) {
      holder.restoreDropped([]);
      return;
    }
    // Snapshot the rest TRS BEFORE the first frame writes it; bones the
    // previous clip already animated keep their recorded rest entry, and
    // restoreDropped below drops the ones the new clip does not cover.
    const rest = holder.restMap();
    for (const pair of pairs) {
      const restKey = pair.channel.name + "|" + pair.channel.path;
      if (rest[restKey] === undefined) {
        rest[restKey] = {
          node: pair.node,
          position: pair.node.position,
          rotation: pair.node.rotation,
          scale: pair.node.scale
        };
      }
    }
    holder.restoreDropped(pairs);
    holder.pairs = pairs;
    holder.duration = clipData.duration;
    const phase = Number.isFinite(holder.phaseOffset) ? Math.min(0.99, Math.max(0, holder.phaseOffset)) : 0;
    holder.clock = phase * holder.duration;
    holder.applyFrame(holder.clock);
  }

  // Rest pose for the bones the PREVIOUS clip animated and the new one does
  // not (a dropped bone must not keep the old clip's transform). Nodes still
  // animated are left alone, so switching clips never snaps the whole fish.
  function restoreDropped(newPairs) {
    const keep = Object.create(null);
    for (const p of newPairs) {
      keep[p.channel.name + "|" + p.channel.path] = true;
    }
    const rest = holder.restMap();
    for (const name in rest) {
      if (keep[name] === true) {
        continue;
      }
      const entry = rest[name];
      if (entry.node) {
        entry.node.position = entry.position;
        entry.node.rotation = entry.rotation;
        entry.node.scale = entry.scale;
      }
      delete rest[name];
    }
  }

  function stopPlayback() {
    // Clear the playback state FIRST: the animTimer binding stops on the
    // empty pairs, so no tick can write a joint mid-restoration.
    holder.pairs = [];
    holder.duration = 0;
    holder.clock = 0;
    const rest = holder.restMap();
    for (const name in rest) {
      const entry = rest[name];
      // A destroyed node (loader reload) leaves a dangling entry: skip it.
      if (entry.node) {
        entry.node.position = entry.position;
        entry.node.rotation = entry.rotation;
        entry.node.scale = entry.scale;
      }
    }
  }

  // Walk the loaded subtree: children AND resources (either can be
  // undefined on non-Node QObjects). Only Nodes carry joint names.
  function indexNodes(object, map, nameCount) {
    if (object === null || object === undefined) {
      return;
    }
    if (object instanceof Node && object.objectName.length > 0) {
      map[object.objectName] = object;
      if (nameCount !== undefined) {
        nameCount[object.objectName] = (nameCount[object.objectName] || 0) + 1;
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        holder.indexNodes(object.children[i], map, nameCount);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        holder.indexNodes(object.resources[j], map, nameCount);
      }
    }
  }

  // RuntimeLoader leaves baseColor white with a BLANK texture when the glb
  // carries no image: re-apply the authored baseColorFactor (linear -> sRGB)
  // + roughness/metalness, only on texture-less materials.
  function applyMaterialFactors() {
    if (holder.parsed === null) {
      return;
    }
    holder.factorMaterials(loader, holder.parsed);
  }

  function factorMaterials(object, parsed) {
    if (object === null || object === undefined) {
      return;
    }
    if (object instanceof Model && object.materials !== undefined) {
      for (let i = 0; i < object.materials.length; ++i) {
        const mat = object.materials[i];
        if (mat === null || mat === undefined || mat.baseColor === undefined) {
          continue;
        }
        const map = mat.baseColorMap;
        const blank = map === null || map === undefined || String(map.source) === "";
        if (!blank) {
          continue;
        }
        const f = Gltf.materialFactorFor(parsed, mat.objectName);
        if (f === null) {
          continue;
        }
        const c = [Gltf.linearToSrgb(f.color[0]), Gltf.linearToSrgb(f.color[1]), Gltf.linearToSrgb(f.color[2])];
        holder.setColorEntry(mat, c);
        mat.baseColor = Qt.rgba(c[0], c[1], c[2], f.color[3]);
        if (mat.roughness !== undefined) {
          mat.roughness = f.roughness;
        }
        if (mat.metalness !== undefined) {
          mat.metalness = f.metalness;
        }
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        holder.factorMaterials(object.children[i], parsed);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        holder.factorMaterials(object.resources[j], parsed);
      }
    }
  }

  // Authored colour record (first touch wins; factors overwrite it because
  // they ARE the authored colour).
  function setColorEntry(mat, c) {
    for (const e of holder.colorEntries) {
      if (e.mat === mat) {
        e.color = c;
        return;
      }
    }
    holder.colorEntries.push({
      mat: mat,
      color: c
    });
  }

  function colorEntry(mat) {
    for (const e of holder.colorEntries) {
      if (e.mat === mat) {
        return e;
      }
    }
    const c = [mat.baseColor.r, mat.baseColor.g, mat.baseColor.b];
    const e = {
      mat: mat,
      color: c
    };
    holder.colorEntries.push(e);
    return e;
  }

  // Walk the loaded subtree and MULTIPLY every Model material's baseColor by
  // the group tint (flora); the authored factor survives as a hue shift.
  function applyTint() {
    // A QML color is an object: Qt.colorEqual, not a string compare, so
    // white tints skip the full material walk.
    if (Qt.colorEqual(holder.tintColor, "#ffffff")) {
      return;
    }
    holder.tintMaterials(loader, [holder.tintColor.r, holder.tintColor.g, holder.tintColor.b]);
  }

  function tintMaterials(object, tint) {
    if (object === null || object === undefined) {
      return;
    }
    if (object instanceof Model && object.materials !== undefined) {
      for (let i = 0; i < object.materials.length; ++i) {
        const mat = object.materials[i];
        if (mat !== null && mat !== undefined && mat.baseColor !== undefined) {
          const e = holder.colorEntry(mat);
          const c = Gltf.multiplyTint(tint, e.color);
          mat.baseColor = Qt.rgba(c[0], c[1], c[2], mat.baseColor.a);
        }
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        holder.tintMaterials(object.children[i], tint);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        holder.tintMaterials(object.resources[j], tint);
      }
    }
  }

  // Scale every material's AUTHORED opacity by mirror strength (mirror
  // copies only). opacity < 1 blends regardless of alphaMode, so cutout
  // semantics survive. True once at least one material faded.
  function applyMirrorFade() {
    if (!holder.mirrorCopy) {
      return false;
    }
    return holder.fadeMaterials(loader, holder.mirrorStrength) > 0;
  }

  // Fade now if the subtree is ready, else retry on a short timer:
  // RuntimeLoader populates materials asynchronously after Success.
  // Stopping mirror-copy restores the authored opacity and stops the timer.
  function scheduleFade() {
    if (!holder.mirrorCopy) {
      fadeTimer.stop();
      holder.restoreFade();
      return;
    }
    if (holder.applyMirrorFade()) {
      return;
    }
    fadeTimer.tries = 0;
    fadeTimer.restart();
  }

  // Restore the authored opacity recorded at the first fade (never a blind
  // 1: a cutout material may author 0.5). A destroyed material (loader
  // reload) leaves a dangling entry: skip it, the stopPlayback pattern.
  function restoreFade() {
    const entries = holder.fadedMaterials;
    holder.fadedMaterials = [];
    for (const entry of entries) {
      if (entry.mat) {
        entry.mat.opacity = entry.opacity;
        if (entry.lighting !== undefined) {
          entry.mat.lighting = entry.lighting;
        }
        if (entry.cullMode !== undefined) {
          entry.mat.cullMode = entry.cullMode;
        }
      }
    }
  }

  // Fade every material (children AND resources), returning the count. The
  // authored opacity is recorded once and each pass multiplies THAT, so
  // strength never compounds. Each RuntimeLoader owns separate materials.
  function fadeMaterials(object, strength) {
    if (object === null || object === undefined) {
      return 0;
    }
    let count = 0;
    if (object instanceof Model && object.materials !== undefined) {
      for (let i = 0; i < object.materials.length; ++i) {
        const mat = object.materials[i];
        if (mat !== null && mat !== undefined && mat.opacity !== undefined) {
          let entry = holder.fadedEntry(mat);
          if (entry === null) {
            entry = {
              mat: mat,
              opacity: mat.opacity,
              lighting: mat.lighting,
              cullMode: mat.cullMode
            };
            holder.fadedMaterials.push(entry);
          }
          mat.opacity = entry.opacity * strength;
          // Unlit under the flip: lit normals point away from the scene
          // lights and the reflection would read as a black smudge (the
          // seabed mirror is NoLighting for the same reason).
          if (mat.lighting !== undefined) {
            mat.lighting = PrincipledMaterial.NoLighting;
          }
          // The negative mirror scale flips triangle winding: the copy must
          // cull the OPPOSITE face, or it shows the hollow far side (no
          // culling) or the inside-out surface (same culling).
          if (holder.mirrorCopy && entry.cullMode !== undefined) {
            if (entry.cullMode === Material.BackFaceCulling) {
              mat.cullMode = Material.FrontFaceCulling;
            } else if (entry.cullMode === Material.FrontFaceCulling) {
              mat.cullMode = Material.BackFaceCulling;
            }
          }
          count++;
        }
      }
    }
    if (object.children !== undefined) {
      for (let i = 0; i < object.children.length; ++i) {
        count += holder.fadeMaterials(object.children[i], strength);
      }
    }
    if (object.resources !== undefined) {
      for (let j = 0; j < object.resources.length; ++j) {
        count += holder.fadeMaterials(object.resources[j], strength);
      }
    }
    return count;
  }

  // The recorded entry for one material (linear scan: a loaded model carries
  // a handful of materials), or null the first time the fade sees it.
  function fadedEntry(mat) {
    for (const entry of holder.fadedMaterials) {
      if (entry.mat === mat) {
        return entry;
      }
    }
    return null;
  }

  // One frame: glTF [x,y,z,w] -> Qt.quaternion(w,x,y,z); translation/scale
  // -> vector3d. Writing the joints deforms the skinned mesh (the Skin's
  // joints ARE these nodes; motionGain slerps them toward rest).
  function applyFrame(t) {
    const gain = Math.min(1, Math.max(0, Number.isFinite(holder.motionGain) ? holder.motionGain : 1));
    const restPoses = holder.restMap();
    // The sample record is a debug trace only: no per-frame copy while
    // the HUD stays off.
    for (const pair of holder.pairs) {
      const v = Gltf.sampleChannel(pair.channel, t, pair.out);
      if (v === null) {
        continue;
      }
      if (pair.channel.path === "rotation") {
        let qx = v[0];
        let qy = v[1];
        let qz = v[2];
        let qw = v[3];
        if (gain < 1) {
          const rest = restPoses[pair.channel.name + "|" + pair.channel.path];
          const rq = rest !== undefined ? rest.rotation : Qt.quaternion(1, 0, 0, 0);
          const blended = Gltf.slerp([rq.x, rq.y, rq.z, rq.scalar], [qx, qy, qz, qw], gain, holder.slerpScratch);
          qx = blended[0];
          qy = blended[1];
          qz = blended[2];
          qw = blended[3];
        }
        pair.node.rotation = Qt.quaternion(qw, qx, qy, qz);
      } else if (pair.channel.path === "translation") {
        pair.node.position = Qt.vector3d(v[0], v[1], v[2]);
      } else if (pair.channel.path === "scale") {
        pair.node.scale = Qt.vector3d(v[0], v[1], v[2]);
      }
    }
  }

  function tick(dt) {
    if (!(holder.duration > 0)) {
      return;
    }
    holder.clock = (holder.clock + dt) % holder.duration;
    holder.applyFrame(holder.clock);
  }

  // Bounded retry for the mirror fade: stops as soon as a material is faded
  // (normally the first tick after the subtree exists), or after a cap so a
  // material-less model never spins forever.
  Timer {
    id: fadeTimer
    interval: 16
    repeat: true
    property int tries: 0
    onTriggered: {
      fadeTimer.tries++;
      if (holder.applyMirrorFade() || fadeTimer.tries >= 200) {
        fadeTimer.stop();
      }
    }
  }

  Node {
    id: pivot
    // Object3D.parent: scene parent, independent of the QObject parent.
    parent: holder.sceneParent
    visible: holder.boundsValid
    scale: Qt.vector3d(holder.renderScale, holder.renderScale, holder.renderScale)
    rotation: holder.poseRotation
    SpinNode {
      id: spinNode
      spinning: holder.spinActive && holder.boundsValid
      copyAngle: holder.spinCopyAngle
      // Centered on the pivot: boundsCenter is the model's center in the
      // loader's own axes, so the negation runs through the same scale as
      // the geometry and the center lands exactly on the spin axis.
      RuntimeLoader {
        id: loader
        source: holder.modelFile
        position: Qt.vector3d(holder.boundsValid ? -holder.boundsCenter.x : 0, holder.boundsValid ? -holder.boundsCenter.y : 0, holder.boundsValid ? -holder.boundsCenter.z : 0)
      }
    }
  }
}
