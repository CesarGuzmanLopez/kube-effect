/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D

import "constants.js" as Constants

// qmllint: solid is Cube at runtime; the Node-typed property hides its members.
// qmllint disable missing-property unqualified

// DebugOverlay: THREE live state lines over everything while the Advanced
// key is on — the ONLY diagnostic channel (console.log never reaches this
// KWin's journal; supportInformation is empty for QML). Line 1 is the scene
// and the screen gate, line 2 the aquarium and line 3 the active model clip.
// Nothing is composed when off: ScreenView computes debugEuler only while
// the same flag is on, so the default stays free.
Text {
  id: hud

  required property Node solid
  required property real cameraRadius
  // Once-per-change quaternion decomposition: .x pitch, .y yaw.
  required property vector3d debugEuler
  required property int backgroundMode
  required property bool equirectMapping
  required property bool skyBoxImageReady
  required property bool videoWanted
  required property bool videoReady
  required property bool videoPainted
  required property var videoItem
  required property bool cubeMoving
  required property real skyBoxExposure
  required property string sceneScreenName
  required property string cursorScreenName
  required property bool drawOnThisScreen
  required property real faceOpacity
  required property var azimuthRange
  // Aquarium and model samples come from Cube (computed only with the key on).
  required property string aquariumText
  required property string modelText

  visible: effect.configuration.DebugOverlay === true && hud.drawOnThisScreen
  anchors.top: parent.top
  anchors.left: parent.left
  anchors.margins: 6
  z: 100
  color: "red"
  // Readable over light wallpapers; line 2 never wraps (runs off instead).
  style: Text.Outline
  styleColor: "black"
  font.pixelSize: 14
  font.family: "monospace"
  // Sampled at 10 Hz ONLY while the overlay is on (the Timer stops otherwise):
  // the string build + layerBoxSummary + per-face toFixed no longer run on every
  // drag frame. Content identical; hudText holds the last sample.
  property string hudText: ""
  text: effect.configuration.DebugOverlay === true ? hud.hudText : ""

  function compose() {
    if (effect.configuration.DebugOverlay !== true) {
      return "";
    }
    let line1 = "bg=" + Constants.backgroundName(hud.backgroundMode) + " eq=" + (hud.equirectMapping ? 1 : 0) + " sky=" + (hud.skyBoxImageReady ? 1 : 0) + " vid " + (hud.videoWanted ? 1 : 0) + "/" + (hud.videoReady ? 1 : 0) + "/" + (hud.videoPainted ? 1 : 0);
    if (hud.videoReady) {
      // Loader.Ready survives a transient null item (same guard as
      // videoPainted): "?" then beats dereferencing nothing.
      const videoItem = hud.videoItem;
      line1 += " ms=" + (videoItem === null || videoItem === undefined ? "?" : videoItem.mediaStatus);
    }
    line1 += " dim=" + (hud.cubeMoving ? 1 : 0) + " exp=" + hud.skyBoxExposure.toFixed(2) + " scr=" + hud.sceneScreenName + " cur=" + hud.cursorScreenName + " draw=" + (hud.drawOnThisScreen ? 1 : 0);
    // Per-face cos informative only; sheet=1/0 and the azimuth limit
    // are live state — a stuck clamp is invisible without them.
    let line2 = "yaw=" + solid.cameraYaw.toFixed(1) + " pitch=" + hud.debugEuler.x.toFixed(1) + " r=" + hud.cameraRadius.toFixed(0) + " op=" + hud.faceOpacity.toFixed(2) + " tick=" + solid.angleTick.toFixed(1) + " n=" + solid.faceCount + "/" + solid.geometryCount + " d=" + solid.faceDistance.toFixed(0) + " v=" + solid.viewRadius.toFixed(0) + " sheet=" + (solid.isSheet ? 1 : 0) + " lim=" + (hud.azimuthRange[0] === null ? "none" : hud.azimuthRange[0] + ".." + hud.azimuthRange[1]) + " layers=" + solid.layerBoxSummary();
    // Shape state: resolved form; drum R + g_eff (post-clamp,
    // mismatches expose a hand-edited kwinrc); slots=N/3 empty slots;
    // (fallback) = Cylinder without mesh; blend=1 = rotate-blend.
    line2 += " lq=" + (solid.lowQualityResolved ? 1 : 0) + " shape=" + Constants.shapeName(solid.shape) + " int=" + solid.interiorSummary;
    if (solid.cylinderActive) {
      line2 += " R=" + solid.cylinderRadius.toFixed(0) + " g_eff=" + solid.cylinderGap.toFixed(0);
      if (solid.faceCount < solid.geometryCount) {
        line2 += " slots=" + solid.faceCount + "/" + solid.geometryCount;
      }
    } else if (solid.isCylinder) {
      line2 += "(fallback)";
    }
    if (solid.isCylinder) {
      line2 += " blend=" + (hud.faceOpacity < 0.99 ? 1 : 0);
    }
    for (let i = 0; i < solid.faceCount; ++i) {
      const cos = Math.cos((solid.faceAzimuth(i) - solid.cameraYaw) * Math.PI / 180);
      line2 += " f" + i + ":" + cos.toFixed(2);
    }
    // Three lines on purpose: scene, aquarium, model.
    return line1 + " " + line2 + "\n" + (hud.aquariumText.length > 0 ? hud.aquariumText : "fish=-") + "\n" + (hud.modelText.length > 0 ? hud.modelText : "model=-");
  }

  Timer {
    id: sampler
    interval: 100
    repeat: true
    running: effect.configuration.DebugOverlay === true
    triggeredOnStart: true
    onTriggered: hud.hudText = hud.compose()
  }
}
