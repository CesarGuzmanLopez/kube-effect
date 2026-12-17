/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants

// qmllint: solid is Cube at runtime; the Node-typed property hides its members.
// qmllint disable missing-property unqualified

// DebugOverlay: three live lines while the key is on (scene and screen gate,
// aquarium, active model clip). console.log never reaches this KWin's journal,
// so live state is read here; console.warn still lands in it.
Text {
  id: hud

  required property Node solid
  // Resolved once (ScreenCube.debugOverlay): the HUD never reads the key.
  required property bool debugOverlay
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

  visible: hud.debugOverlay && hud.drawOnThisScreen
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
  // Sampled at 10 Hz while the overlay is on: the string build never runs on
  // drag frames.
  property string hudText: ""
  text: hud.debugOverlay ? hud.hudText : ""

  function compose() {
    if (!hud.debugOverlay) {
      return "";
    }
    let line1 = "bg=" + Constants.backgroundName(hud.backgroundMode) + " eq=" + (hud.equirectMapping ? 1 : 0) + " sky=" + (hud.skyBoxImageReady ? 1 : 0) + " vid " + (hud.videoWanted ? 1 : 0) + "/" + (hud.videoReady ? 1 : 0) + "/" + (hud.videoPainted ? 1 : 0);
    if (hud.videoReady) {
      // Loader.Ready can still hand a transient null item: print "?".
      const videoItem = hud.videoItem;
      line1 += " ms=" + (videoItem === null || videoItem === undefined ? "?" : videoItem.mediaStatus);
    }
    line1 += " dim=" + (hud.cubeMoving ? 1 : 0) + " exp=" + hud.skyBoxExposure.toFixed(2) + " scr=" + hud.sceneScreenName + " cur=" + hud.cursorScreenName + " draw=" + (hud.drawOnThisScreen ? 1 : 0);
    // Per-face cos is informative only; sheet and the azimuth limit are live
    // state.
    let line2 = "yaw=" + solid.cameraYaw.toFixed(1) + " pitch=" + hud.debugEuler.x.toFixed(1) + " r=" + hud.cameraRadius.toFixed(0) + " op=" + hud.faceOpacity.toFixed(2) + " tick=" + solid.angleTick.toFixed(1) + " n=" + solid.faceCount + "/" + solid.geometryCount + " d=" + solid.faceDistance.toFixed(0) + " v=" + solid.viewRadius.toFixed(0) + " sheet=" + (solid.isSheet ? 1 : 0) + " lim=" + (hud.azimuthRange === null || hud.azimuthRange[0] === null ? "none" : hud.azimuthRange[0] + ".." + hud.azimuthRange[1]) + " layers=" + solid.layerBoxSummary();
    // Shape state: resolved shape, lq=1 low quality; drum R + g_eff (post-clamp, mismatches
    // expose a hand-edited kwinrc); slots=faceCount/geometryCount empty slots;
    // (fallback) = Cylinder without mesh; blend=1 = rotate-blend.
    line2 += " lq=" + (solid.lowQualityResolved ? 1 : 0) + " shape=" + Constants.shapeName(solid.shape) + " int=" + solid.interiorSummary;
    if (solid.cylinderActive) {
      line2 += " R=" + solid.cylinderRadius.toFixed(0) + " g_eff=" + solid.faceGap.toFixed(0);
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
    return line1 + " " + line2 + "\n" + (hud.aquariumText.length > 0 ? hud.aquariumText : "fish=-") + "\n" + (hud.modelText.length > 0 ? hud.modelText : "model=-");
  }

  Timer {
    id: sampler
    interval: 100
    repeat: true
    running: hud.debugOverlay && hud.drawOnThisScreen && effect.visible === true && effect.activated === true
    triggeredOnStart: true
    onTriggered: hud.hudText = hud.compose()
  }
}
