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

Item {
  id: holder

  visible: false
  width: 0
  height: 0

  // Scene node this model decorates (the Interior block).
  property Node sceneParent: null
  // Qt owns the loaded subtree: the RuntimeLoader is a QObject child of this
  // holder, so destroying the holder destroys the pivot and its loader (the
  // Object3D.parent link is only a scene-graph reference). No explicit
  // teardown is needed.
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
  // Motion amplitude (0..1): slerp every sampled rotation toward the bone's
  // REST rotation. 1 = authored clip, 0.5 = half amplitude, 0 = rest pose.
  // Softens a clip without swapping the asset (the pose is still that clip).
  property real motionGain: 1
  onMotionGainChanged: if (holder.pairs.length > 0)
    holder.applyFrame(holder.clock)
  // Opt-in clip trace (harness): clip build line + one frame line per second.
  // Never enabled by the effect itself, so the journal stays quiet.
  property bool debugClip: false
  property real traceClock: 0
  property var lastSample: null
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
  // Start the clip at this fraction of its duration (0..1): a school of the
  // same species must not flap in lockstep.
  property real phaseOffset: 0
  // Rest TRS of every node some clip has animated (per file load): a clip
  // switch restores the nodes the NEW clip does not cover, so "static pose"
  // means the authored pose, never a frozen last frame. null until the first
  // live read: restMap() allocates the null-prototype map.
  property var restPoses: null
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
  }
  // RuntimeLoader can reach Success BEFORE the Connections below is wired
  // (small cached files): without this fallback the bytes are never read and
  // the model stays in its rest pose. runReady() is idempotent enough: a
  // duplicate startRead aborts the previous request and the cache answers.
  function runReady() {
    holder.restSize = holder.boundsSize;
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
          console.warn("kube-effect: interior model failed (" + loader.errorString + "); the interior stays empty");
        }
      }
      if (loader.status === RuntimeLoader.Success) {
        holder.runReady();
      }
    }
  }

  // Lazy rest map. Object.create in the property initializer is a JS CALL in
  // a binding: KWin re-evaluates it while tearing the scene down, when the
  // engine globals are already gone (TypeError: Cannot call method 'create'
  // of undefined). A function call is safe, it runs only from live paths.
  function restMap() {
    if (holder.restPoses === null) {
      // Object.create gives the null-prototype map (a glTF node named
      // "constructor"/"toString" must not collide with Object.prototype).
      // KWin tears the scene down with the engine globals already gone, and
      // this function can still run from a dying binding: typeof never throws,
      // and a plain literal is enough for a holder that is going away.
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

  // Read the model bytes ASYNC. file:// reads need QML_XHR_ALLOW_FILE_READ=1
  // in the PROCESS environment (KWin does not set it and QML cannot). A
  // blocked send() returns early WITHOUT a network reply: the request never
  // leaves OPENED (no DONE, no error event), so readWatchdog catches the
  // silence and warns once. A read that does run finishes in milliseconds
  // and stops the watchdog.
  function startRead() {
    if (holder.debugClip) {
      console.log("kube-effect: read start file=" + String(holder.modelFile).split("/").pop() + " playback=" + holder.playback + " status=" + loader.status);
    }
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
    if (holder.debugClip) {
      console.log("kube-effect: read done file=" + String(holder.modelFile).split("/").pop() + " bytes=" + (buffer && typeof buffer.byteLength === "number" ? buffer.byteLength : -1));
    }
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
  // unsupported channels) = the Timer stays off. Every early return after
  // the pair reset restores the authored rest pose, so an invalid clip can
  // never freeze the last animated frame.
  function rebuild() {
    // Remember what the previous clip was writing: on a CLIP SWITCH the pose
    // must not snap to rest (that reads as a hitch every few seconds). Only
    // the nodes the new clip drops get their rest pose back.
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
      // Defer the warn one event-loop turn: a holder reused across files can
      // see the NEW clip name while still holding the PREVIOUS file's parse
      // (binding order is not defined), and warning there blames the wrong
      // file. Re-check the settled state before complaining.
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
      holder.restoreDropped([]);
      return;
    }
    // Snapshot the rest TRS BEFORE the first frame writes it; bones the
    // previous clip already animated keep their recorded rest entry, and
    // restoreDropped below drops the ones the new clip does not cover.
    const rest = holder.restMap();
    for (const pair of pairs) {
      if (rest[pair.channel.name] === undefined) {
        rest[pair.channel.name] = {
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
    if (holder.debugClip) {
      const file = String(holder.modelFile).split("/").pop();
      const targets = [];
      for (const p of pairs) {
        targets.push(p.channel.name + ":" + p.channel.path);
      }
      const resolvedName = named >= 0 && holder.clipNames[named] !== undefined ? holder.clipNames[named] : "";
      console.log("kube-effect: clip file=" + file + " requested='" + holder.clipName + "' resolved=" + named + " resolvedName='" + resolvedName + "' duration=" + holder.duration.toFixed(3) + " channels=" + clipData.channels.length + " pairs=" + pairs.length + " ambiguous=" + holder.ambiguousChannels + " allNames=" + holder.clipNames.join("|") + " targets=" + targets.join(","));
    }
  }

  // Rest pose for the bones the PREVIOUS clip animated and the new one does
  // not (a dropped bone must not keep the old clip's transform). Nodes still
  // animated are left alone, so switching clips never snaps the whole fish.
  function restoreDropped(newPairs) {
    const keep = Object.create(null);
    for (const p of newPairs) {
      keep[p.channel.name] = true;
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
    const watched = holder.pairs.length > 0 ? holder.pairs[0].channel.name : "";
    if (holder.debugClip && holder.pairs.length > 0) {
      const r = holder.pairs[0].node.rotation;
      console.log("kube-effect: rest before switch from='" + holder.clipName + "' node=" + watched + " q=(" + r.x.toFixed(5) + "," + r.y.toFixed(5) + "," + r.z.toFixed(5) + "," + r.scalar.toFixed(5) + ")");
    }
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
    if (holder.debugClip && watched.length > 0 && rest[watched] !== undefined) {
      const r = rest[watched].rotation;
      console.log("kube-effect: rest restored node=" + watched + " q=(" + r.x.toFixed(5) + "," + r.y.toFixed(5) + "," + r.z.toFixed(5) + "," + r.scalar.toFixed(5) + ")");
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
    // A QML color is an object: comparing it with the "#ffffff" string never
    // matched, so every white-tinted block paid the full material walk.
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
  // joints ARE these nodes). motionGain < 1 slerps each sampled rotation
  // toward the bone's REST rotation (amplitude control, same clip).
  function applyFrame(t) {
    const gain = Math.min(1, Math.max(0, Number.isFinite(holder.motionGain) ? holder.motionGain : 1));
    const restPoses = holder.restMap();
    // The sample record is a debug trace only: copying it per frame with the
    // HUD off wasted a slice per channel per tick.
    if (holder.debugClip) {
      holder.lastSample = null;
    }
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
          const rest = restPoses[pair.channel.name];
          const rq = rest !== undefined ? rest.rotation : Qt.quaternion(1, 0, 0, 0);
          const blended = Gltf.slerp([rq.x, rq.y, rq.z, rq.scalar], [qx, qy, qz, qw], gain, []);
          qx = blended[0];
          qy = blended[1];
          qz = blended[2];
          qw = blended[3];
        }
        pair.node.rotation = Qt.quaternion(qw, qx, qy, qz);
        if (holder.debugClip && holder.lastSample === null) {
          holder.lastSample = {
            name: pair.channel.name,
            path: pair.channel.path,
            node: pair.node.objectName,
            sampled: v.slice(),
            applied: [qx, qy, qz, qw]
          };
        }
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
    if (holder.debugClip) {
      holder.traceClock += dt;
      if (holder.traceClock >= 1.0) {
        holder.traceClock = 0;
        const s = holder.lastSample;
        if (s !== null) {
          console.log("kube-effect: frame requested='" + holder.clipName + "' t=" + holder.clock.toFixed(3) + " node=" + s.node + " (" + s.name + ":" + s.path + ") sampled=[" + s.sampled.map(x => x.toFixed(5)).join(",") + "] applied=[" + s.applied.map(x => x.toFixed(5)).join(",") + "] gain=" + holder.motionGain.toFixed(2));
        }
      }
    }
    // Joint motion metric (debug trace): gated with the trace so the per-fish
    // vector allocation does not run with the HUD off.
    if (holder.debugClip && holder.pairs.length > 0) {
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
