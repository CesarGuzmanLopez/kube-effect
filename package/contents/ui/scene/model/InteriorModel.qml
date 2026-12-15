/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// User-file model holder: the ONLY QtQuick3D.AssetUtils import, behind
// Interior.qml's Loader (a missing module degrades just this holder). Root
// is a zero-size Item; the pivot joins the scene via Object3D.parent.

import QtQuick
import QtQuick3D
import QtQuick3D.AssetUtils

import "../../domain/interior/interiorGeometry.js" as InteriorGeometry
import "../debug"

Item {
  id: holder

  visible: false
  width: 0
  height: 0

  // Scene node this model decorates (the Interior block).
  // === Inputs: scene, file, fit, pose, spin, tint, mirror ===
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
      reader.discardRequest();
      anim.stopPlayback();
      return;
    }
    if (loader.status === RuntimeLoader.Success) {
      reader.startRead();
    }
  }
  // Submarine group tint (flora): MULTIPLIES the loaded materials' baseColor
  // (authored factor included); white leaves the colours untouched.
  property color tintColor: "#ffffff"
  onTintColorChanged: materials.applyTint()
  // Mirror fade: a mirror copy MULTIPLIES every material's authored
  // opacity by mirrorStrength (FloorMirror feeds the live strength); the
  // original's materials stay untouched.
  property bool mirrorCopy: false
  property real mirrorStrength: 1
  // Live spin angle (Interior.spinAngle reads the active source's angle).
  readonly property real spinAngle: spinNode.eulerRotation.y

  // 0-based glTF clip index (Constants.modelClip output). An index past the
  // file's clip count keeps the static pose.
  // --- Clip selection: name wins over index ---
  property int clip: 0
  onClipChanged: anim.rebuild()
  // Clip requested BY NAME (the aquarium asks for "Swim"): wins over the
  // index while non-empty; a name the file lacks keeps the static pose
  // (never a blind index 0).
  property string clipName: ""
  onClipNameChanged: anim.rebuild()
  // Motion amplitude (0..1): slerps each sampled rotation toward the
  // bone's REST rotation. 1 = authored clip, 0 = rest pose; softens a clip
  // without swapping the asset.
  property real motionGain: 1
  onMotionGainChanged: if (anim.pairs.length > 0)
    anim.applyFrame(anim.clock)
  // Start the clip at this fraction of its duration (0..1): a school of the
  // same species must not flap in lockstep.
  property real phaseOffset: 0
  // --- Parse/playback state (helpers) ---
  property alias parsed: reader.parsed
  property alias pairs: anim.pairs
  property alias slerpScratch: anim.slerpScratch
  property alias duration: anim.duration
  property alias clock: anim.clock
  property alias restPoses: anim.restPoses
  property alias activeRequest: reader.activeRequest
  property alias gateWarned: reader.gateWarned
  property alias warned: reader.warned
  property alias colorEntries: materials.colorEntries
  property alias fadedMaterials: materials.fadedMaterials
  property alias clipResolved: anim.clipResolved
  property alias clipWarned: anim.clipWarned
  // Live pair count, for diagnostics.
  readonly property int pairCount: anim.pairCount
  // One-line clip/pose summary for the DebugOverlay HUD.
  readonly property string debugSummary: "clip=" + (holder.clipName.length > 0 ? holder.clipName : "-") + " idx=" + anim.clipResolved + " pairs=" + anim.pairs.length + " gain=" + holder.motionGain.toFixed(2) + " play=" + (holder.playback ? 1 : 0) + " file=" + String(holder.modelFile).split("/").pop()

  // RuntimeLoader bounds exist only after the first render: an invalid
  // size keeps the node invisible (no half-scaled model flashing).
  // QQuick3DBounds3 exposes minimum/maximum; size and center derive from them.
  // --- Bounds + contain-fit (read-only geometry) ---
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

  // Live floor strength (KCM FloorIOR): reapply the fade on the loaded
  // subtree; strength 1 restores the authored opacity exactly.
  onMirrorStrengthChanged: materials.scheduleFade()
  // A holder that turns mirror copy mid-life (binding re-evaluation) fades
  // too; turning it OFF restores the authored opacity and stops the retry.
  onMirrorCopyChanged: materials.scheduleFade()

  // --- Helpers: async read/parse, clip playback, materials ---
  InteriorModelRead {
    id: reader
    modelFile: holder.modelFile
    playback: holder.playback
    warningSink: holder.warningSink
    onParseSettled: {
      anim.rebuild();
      materials.applyMaterialFactors();
      materials.applyTint();
    }
  }

  InteriorModelPlayback {
    id: anim
    rootNode: loader
    parsed: reader.parsed
    playing: holder.playback
    clip: holder.clip
    clipName: holder.clipName
    motionGain: holder.motionGain
    phaseOffset: holder.phaseOffset
    modelFile: holder.modelFile
  }

  InteriorModelMaterials {
    id: materials
    rootNode: loader
    parsed: reader.parsed
    tintColor: holder.tintColor
    mirrorCopy: holder.mirrorCopy
    mirrorStrength: holder.mirrorStrength
  }

  onModelFileChanged: {
    reader.resetGates();
    materials.clearEntries();
    reader.stopWatchdog();
    materials.stopFade();
    reader.discardRequest();
    // Restore before dropping: a reload that retains a material must not
    // keep the faded value as its authored opacity.
    if (materials.fadedMaterials.length > 0) {
      materials.restoreFade();
    }
    // A fresh holder (nothing parsed, no pairs, no faded material) has
    // nothing to undo: skipping the reset keeps its declared bindings intact
    // and silences the "Overwriting binding" warnings at creation.
    if (reader.parsed !== null || anim.pairs.length > 0) {
      anim.stopPlayback();
      reader.clearParse();
      anim.resetRestPoses();
    }
  }
  Component.onDestruction: {
    reader.stopWatchdog();
    materials.stopFade();
    reader.discardRequest();
    materials.clearEntries();
  }
  // RuntimeLoader can reach Success before the Connections below is wired:
  // without this fallback the bytes are never read. runReady is idempotent
  // (a duplicate startRead aborts and the cache answers).
  function runReady() {
    reader.startRead();
    materials.scheduleFade();
    materials.applyMaterialFactors();
    materials.applyTint();
  }
  Component.onCompleted: if (loader.status === RuntimeLoader.Success)
    holder.runReady()
  Connections {
    target: loader
    function onStatusChanged() {
      if (loader.status === RuntimeLoader.Error) {
        reader.stopWatchdog();
        reader.discardRequest();
        anim.stopPlayback();
        reader.clearParse();
        anim.resetRestPoses();
        reader.noteLoaderFailure(loader.errorString);
      }
      if (loader.status === RuntimeLoader.Success) {
        holder.runReady();
      }
    }
  }

  // External playback tick (Interior/server clocks).
  function tick(dt) {
    anim.tick(dt);
  }

  // --- Scene nodes: pivot, spin, loader ---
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
