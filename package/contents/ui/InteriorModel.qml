/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// User-file interior model: the ONLY import of
// QtQuick3D.AssetUtils in the package. Interior.qml reaches this holder
// through a Loader source URL (isolation): without the module just
// that Loader fails, the cube and every other interior source keep painting.
// The file loads AS-IS — no external conversion, no downloads; glb/gltf
// uncompressed and obj only (the runtime loader reads nothing else).
// Animated .glb: the holder also reads the file bytes (XMLHttpRequest,
// gated by QML_XHR_ALLOW_FILE_READ=1 in the session environment) and plays
// the chosen clip through gltfAnimation.js, writing joint transforms per
// frame. Without the gate, or on .gltf/.obj/static .glb, the model stays
// static exactly as before.
// Zero-size Item root (a Loader only loads Item-based components); the
// pivot Node hangs into the 3D scene through Object3D.parent, which is
// allowed to differ from the QObject parent (documented).

import QtQuick
import QtQuick3D
import QtQuick3D.AssetUtils

import "gltfAnimation.js" as Gltf
import "interiorGeometry.js" as InteriorGeometry
import "atlantisFlora.js" as FloraLeaf

Item {
  id: holder

  visible: false
  width: 0
  height: 0

  // Scene node this model decorates (the Interior block).
  property Node sceneParent: null
  // Filtered local file (Constants.modelSource output).
  property url modelFile: ""
  // Target post-fit height in px: 60 % of the inner height times ModelScale.
  property real fitHeight: 0
  // Available width/depth in px (2*halfX from Interior, the imageFitSize maxW
  // convention): the contain-fit caps the model on these axes too, so a long
  // model never pokes through the inner walls. 0 leaves the axis unconstrained.
  property real fitWidth: 0
  property real fitDepth: 0
  // View-frame pose (identity while the object belongs to the solid).
  property quaternion poseRotation: Qt.quaternion(1, 0, 0, 0)
  // Self-rotation (spin rides every source, not just the factory
  // shapes): owns an inner node so it never fights poseRotation.
  property bool spinActive: false
  // Mirror phase: the copy reads the original's live angle (SpinNode.copyAngle).
  property real spinCopyAngle: -1
  // Playback gate: false keeps the authored STATIC pose and skips the byte
  // read, the parse and the playback Timer entirely (the floor mirror's
  // copies share the original's swim transforms, they never re-animate).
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
  // Mirror fade: a mirror copy (mirrorCopy) MULTIPLIES every loaded
  // material's authored opacity by mirrorStrength, so the reflection fades
  // with the floor (FloorMirror feeds the live strength). The original keeps
  // mirrorCopy false and its materials untouched.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  // Authored opacity of every material the fade has touched (per load): the
  // fade multiplies THIS value and turning the copy off restores it. Pairs
  // {mat, opacity}: materials are QObjects, so no string-keyed map.
  property var fadedMaterials: []
  // Live spin angle (Interior.spinAngle reads the active source's angle).
  readonly property real spinAngle: spinNode.eulerRotation.y

  // 0-based glTF clip index (Constants.modelClip output). An index past the
  // file's clip count keeps the static pose.
  property int clip: 0
  onClipChanged: holder.rebuild()
  // Clip requested BY NAME (the aquarium asks for "Swim"): wins over the
  // index while non-empty; a name the file does not carry falls back to 0.
  property string clipName: ""
  onClipNameChanged: holder.rebuild()
  // The loaded file's clip names (empty until the bytes parse): diagnostics
  // and name-based callers read the real table, never a guessed order.
  readonly property var clipNames: holder.parsed === null ? [] : Gltf.clipNames(holder.parsed)
  // Resolved swimming clip index (-1 = none / static), for diagnostics.
  property int clipResolved: -1
  property bool clipWarned: false
  // Live playback diagnostics: channel count, clock and joint motion delta.
  readonly property int pairCount: holder.pairs.length
  readonly property real clockNow: holder.clock
  property real jointDelta: 0
  property var prevJoint: null
  // Organic per-leaf sway (flora grass): the loaded blade nodes are collected
  // ONCE per load; each meces about its own base with a distinct phase.
  property real swaySeed: 0
  property real swayAmp: 0
  property real swayFreq: 0.5
  property var swayLeaves: []
  property var leafTarget: []
  property var leafNow: []
  property var leafParams: []
  readonly property int leafCount: holder.swayLeaves.length

  // Collect the blade nodes (children of the top-level roots) once per load.
  function collectLeaves() {
    const leaves = [];
    for (const root of loader.children) {
      if (!root || root.children === undefined) {
        continue;
      }
      for (const ch of root.children) {
        if (ch instanceof Node) {
          leaves.push(ch);
        }
      }
    }
    holder.swayLeaves = leaves;
    holder.leafTarget = [];
    holder.leafNow = [];
    holder.leafParams = FloraLeaf.leafSwayParams(holder.swaySeed, leaves.length);
  }

  // 15 Hz targets: each leaf its own phase/freq/amp (seeded, deterministic).
  function setSwayTarget(t) {
    const n = holder.swayLeaves.length;
    if (n === 0 || holder.swayAmp <= 0) {
      return;
    }
    for (let i = 0; i < n; i++) {
      const p = holder.leafParams[i];
      const a = holder.swayAmp * (0.7 + 0.6 * p.amp) * Math.sin(2 * Math.PI * holder.swayFreq * p.freq * t + p.phase);
      holder.leafTarget[i] = {
        x: p.axis === 0 ? a : a * 0.6,
        z: p.axis === 1 ? a : a * 0.6
      };
    }
  }

  // 30 Hz smoothing toward the targets (continuous mece, no fan rotation).
  function smoothSway() {
    const n = holder.swayLeaves.length;
    for (let i = 0; i < n; i++) {
      const tgt = holder.leafTarget[i];
      if (tgt === undefined) {
        continue;
      }
      const now = holder.leafNow[i] === undefined ? {
        x: 0,
        z: 0
      } : holder.leafNow[i];
      now.x += (tgt.x - now.x) * 0.35;
      now.z += (tgt.z - now.z) * 0.35;
      holder.leafNow[i] = now;
      const nd = holder.swayLeaves[i];
      nd.eulerRotation = Qt.vector3d(now.x * 180 / Math.PI, nd.eulerRotation.y, now.z * 180 / Math.PI);
    }
  }
  // Pose validation: animated bounds vs rest bounds (>1.4 = exploded pose).
  property vector3d restSize: Qt.vector3d(0, 0, 0)
  readonly property real poseRatio: restSize.y > 0 && boundsValid ? Math.max(boundsSize.x / restSize.x, boundsSize.y / restSize.y, boundsSize.z / restSize.z) : 1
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
  property real duration: 0
  property real clock: 0
  // Rest TRS of every node some clip has animated (per file load): a clip
  // switch restores the nodes the NEW clip does not cover, so "static pose"
  // means the authored pose, never a frozen last frame.
  property var restPoses: Object.create(null)
  // ONE live reader: a stale response never touches the current file.
  property var activeRequest: null
  // Gate warn once per file PER HOLDER INSTANCE (reset on file change).
  // KWin recreates the view on every activation, so a blocked read warns
  // again on each activation, not once per session.
  property bool gateWarned: false

  // RuntimeLoader bounds exist only after the first render: an invalid
  // size keeps the node invisible (no half-scaled model flashing).
  // QQuick3DBounds3 exposes minimum/maximum; size and center derive from them.
  readonly property vector3d boundsSize: Qt.vector3d(loader.bounds.maximum.x - loader.bounds.minimum.x, loader.bounds.maximum.y - loader.bounds.minimum.y, loader.bounds.maximum.z - loader.bounds.minimum.z)
  readonly property vector3d boundsCenter: Qt.vector3d((loader.bounds.maximum.x + loader.bounds.minimum.x) * 0.5, (loader.bounds.maximum.y + loader.bounds.minimum.y) * 0.5, (loader.bounds.maximum.z + loader.bounds.minimum.z) * 0.5)
  readonly property bool boundsValid: loader.status === RuntimeLoader.Success && boundsSize.y > 0 && holder.fitHeight > 0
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
  // view on every activation): a broken or Draco-compressed .glb is
  // visible in the journal without extra digging.
  property bool warned: false
  onModelFileChanged: {
    holder.warned = false;
    holder.gateWarned = false;
    readWatchdog.stop();
    fadeTimer.stop();
    holder.discardRequest();
    holder.stopPlayback();
    holder.parsed = null;
    holder.restPoses = Object.create(null);
    // Restore before dropping: a reload that retains a material must not
    // keep the faded value as its authored opacity.
    holder.restoreFade();
  }
  Component.onDestruction: {
    readWatchdog.stop();
    fadeTimer.stop();
    holder.discardRequest();
  }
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
          console.warn("kube-effect: interior model failed (" + loader.errorString + "); the interior stays empty");
        }
      }
      if (loader.status === RuntimeLoader.Success) {
        holder.restSize = holder.boundsSize;
        holder.startRead();
        holder.scheduleFade();
        holder.applyMaterialFactors();
        holder.applyTint();
        holder.collectLeaves();
      }
    }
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

  // Read the model bytes ASYNC. file:// reads need QML_XHR_ALLOW_FILE_READ=1
  // in the PROCESS environment (KWin does not set it and QML cannot). A
  // blocked send() returns early WITHOUT a network reply: the request never
  // leaves OPENED (no DONE, no error event), so readWatchdog catches the
  // silence and warns once. A read that does run finishes in milliseconds
  // and stops the watchdog.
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
    Gltf.noteRead();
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

  // (Re)build the active clip from the CACHED parse. Channels map onto the
  // loaded nodes by objectName (RuntimeLoader keeps the glTF node names);
  // unmapped channels drop. No pairs (static model, out-of-range clip,
  // unsupported channels) = the Timer stays off and stopPlayback has already
  // restored the authored rest pose.
  function rebuild() {
    holder.stopPlayback();
    if (!holder.playback || holder.parsed === null || Gltf.clipCount(holder.parsed) === 0) {
      return;
    }
    // Name-first with a safe chain; index 0 is NEVER a blind fallback (it
    // can be Attack/Death). No swimming clip -> static pose + one warn.
    const named = holder.clipName.length > 0 ? Gltf.resolveSwimClip(holder.parsed, holder.clipName, ["Swimming_Fast", "Swimming_Impulse"]) : holder.clip;
    if (holder.clipName.length > 0 && named < 0) {
      if (!holder.clipWarned) {
        holder.clipWarned = true;
        console.warn("kube-effect: " + holder.modelFile + " carries no Swimming clip; the model stays static");
      }
      return;
    }
    holder.clipResolved = named;
    const clipData = Gltf.buildClip(holder.parsed, named < 0 ? 0 : named);
    if (clipData === null) {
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
    holder.rootReport = Gltf.rootTranslationReport(holder.parsed, named, rootNames);
    const pairs = [];
    holder.channelMap = [];
    holder.ambiguousChannels = 0;
    for (const channel of clipData.channels) {
      // Root translation is IGNORED outright: the Boids owns the position.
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
      return;
    }
    // Snapshot the rest TRS BEFORE the first frame writes it (stopPlayback
    // already restored everything a previous clip touched).
    for (const pair of pairs) {
      if (holder.restPoses[pair.channel.name] === undefined) {
        holder.restPoses[pair.channel.name] = {
          node: pair.node,
          position: pair.node.position,
          rotation: pair.node.rotation,
          scale: pair.node.scale
        };
      }
    }
    holder.pairs = pairs;
    holder.duration = clipData.duration;
    holder.applyFrame(0);
  }

  function stopPlayback() {
    // Clear the playback state FIRST: the animTimer binding stops on the
    // empty pairs, so no tick can write a joint mid-restoration.
    holder.pairs = [];
    holder.duration = 0;
    holder.clock = 0;
    const rest = holder.restPoses;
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

  // RuntimeLoader leaves baseColor white and hands a BLANK texture when the
  // glb carries no image: re-apply the authored baseColorFactor (linear ->
  // sRGB) + roughness/metalness, but ONLY on texture-less materials (textured
  // files like the clownfish keep their maps untouched).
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
    if (holder.tintColor === "#ffffff") {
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

  // Mirror fade: walk the loaded subtree and scale every Model material's
  // AUTHORED opacity by the mirror strength. Only a mirror copy fades; the
  // original (mirrorCopy false) is never touched. opacity < 1 makes the
  // renderer treat the material as semi-transparent regardless of its
  // authored alphaMode (Qt: Opaque/Mask still blend when opacity < 1), so
  // cutouts and other authored alpha semantics survive the fade. Answers
  // true once at least one material is faded (the subtree exists).
  function applyMirrorFade() {
    if (!holder.mirrorCopy) {
      return false;
    }
    return holder.fadeMaterials(loader, holder.mirrorStrength) > 0;
  }

  // Apply the fade now if the subtree is ready; otherwise retry on a short
  // timer. RuntimeLoader populates its Model/material subtree asynchronously
  // AFTER status Success, so a single walk at Success (or one Qt.callLater
  // tick) finds nothing. scheduleFade runs on load/reload and on every live
  // strength change. A holder that STOPS being a mirror copy restores the
  // authored opacity of every material it faded and stops the retry timer.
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
      }
    }
  }

  // Walk children AND resources (the indexNodes pattern; either can be
  // undefined on non-Node QObjects), returning how many materials were faded.
  // Each material's AUTHORED opacity is recorded once (the first fade) and
  // every pass multiplies THAT value, so repeated strength changes never
  // compound. RuntimeLoader creates its OWN materials per instance: the
  // original holder is a SEPARATE RuntimeLoader with its own material
  // objects, so writing opacity here never touches the original (two holders
  // loading the same file fade independently).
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
              lighting: mat.lighting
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
  // joints ARE these nodes).
  function applyFrame(t) {
    for (const pair of holder.pairs) {
      const v = Gltf.sampleChannel(pair.channel, t, pair.out);
      if (v === null) {
        continue;
      }
      if (pair.channel.path === "rotation") {
        pair.node.rotation = Qt.quaternion(v[3], v[0], v[1], v[2]);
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
    // Joint motion metric: first animated node's transform delta per tick.
    if (holder.pairs.length > 0) {
      const nd = holder.pairs[0].node;
      const cur = Qt.vector3d(nd.position.x + nd.rotation.x, nd.position.y + nd.rotation.y, nd.position.z + nd.rotation.z);
      if (holder.prevJoint !== null) {
        const d = cur.minus(holder.prevJoint);
        holder.jointDelta = Math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z);
      }
      holder.prevJoint = cur;
    }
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
