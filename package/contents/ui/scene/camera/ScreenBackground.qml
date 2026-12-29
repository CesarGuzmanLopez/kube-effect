/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/constants/core.js" as Constants
import "../background"
import "../debug"

// qmllint: screenCube/cameraController are runtime QML owners passed by
// ScreenView; effect is the KWin effect context.
// qmllint disable unqualified missing-property

// 2D hull background, its sky-spin clock and the debug HUD. Config-derived
// values arrive as properties.
Item {
  id: background

  property var screenCube: null
  property var cameraController: null
  property bool drawOnThisScreen: true
  property bool cubeMoving: false
  property real gradientYaw: 0
  property vector3d debugEuler: Qt.vector3d(0, 0, 0)
  property real skyBoxExposure: 1
  property real faceOpacity: 1
  property string sceneScreenName: ""
  property var azimuthRange: [null, null]

  // Config-derived inputs passed by ScreenView (never read here).
  property int backgroundMode: Constants.Background.Image
  property string backgroundImageSource: ""
  property string backgroundProbeSource: ""
  property string backgroundVideoSource: ""
  property bool equirectMapping: true
  property bool backgroundImageRotate: true

  readonly property bool backgroundImageSet: background.backgroundImageSource.length > 0
  // Only 3D SkyBox case: Image + equirect + rotate (the key defaults to true).
  readonly property bool skyBoxBackground: background.backgroundMode === Constants.Background.Image && background.equirectMapping && background.backgroundImageRotate && background.backgroundImageSet
  readonly property bool showFlatImage: background.backgroundMode === Constants.Background.Image && !background.skyBoxBackground

  // --- animated background (BackgroundSpin, turns per 10 s; 0 = static) ---
  // One phase in turns (0..1) shared by the 360 probe (Texture.positionU),
  // the flat image horizontal wrap and the video dome rotation.
  property real skyPhase: 0
  property double skyLastMs: 0
  // Only the 360 probe, the flat image and the video dome read skyPhase;
  // colour and gradient backgrounds keep the loop off (no wasted frames).
  readonly property bool spinAnimatesBackground: background.skyBoxBackground || background.showFlatImage || background.backgroundMode === Constants.Background.Video

  readonly property alias skyBoxImageReady: hull.skyBoxImageReady
  readonly property alias videoDomePainted: hull.videoDomePainted
  readonly property alias videoProbeItem: hull.videoProbeItem

  FrameAnimation {
    running: effect.visible === true && effect.activated === true && background.drawOnThisScreen && background.screenCube !== null && background.screenCube !== undefined && background.screenCube.backgroundSpin > 0 && background.spinAnimatesBackground
    onTriggered: {
      const now = Date.now();
      if (background.skyLastMs <= 0) {
        background.skyLastMs = now;
        return;
      }
      const dt = Math.min(0.1, Math.max(0, (now - background.skyLastMs) / 1000));
      background.skyLastMs = now;
      if (dt <= 0) {
        return;
      }
      background.skyPhase = (background.skyPhase + background.screenCube.backgroundSpin * dt / 10) % 1;
    }
  }

  HullBackground {
    id: hull
    anchors.fill: parent
    active: effect.sceneShown === true
    backgroundMode: background.backgroundMode
    backgroundImageSource: background.backgroundImageSource
    backgroundProbeSource: background.backgroundProbeSource
    backgroundVideoSource: background.backgroundVideoSource
    skyBoxBackground: background.skyBoxBackground
    showFlatImage: background.showFlatImage
    equirectMapping: background.equirectMapping
    backgroundImageRotate: background.backgroundImageRotate
    backgroundPhase: background.skyPhase
    cubeMoving: background.cubeMoving
    drawOnThisScreen: background.drawOnThisScreen
    gradientYaw: background.gradientYaw
  }

  DebugHud {
    solid: background.screenCube
    debugOverlay: background.screenCube !== null && background.screenCube !== undefined ? background.screenCube.debugOverlay : false
    cameraRadius: background.cameraController !== null && background.cameraController !== undefined ? background.cameraController.radius : 0
    debugEuler: background.debugEuler
    backgroundMode: background.backgroundMode
    equirectMapping: background.equirectMapping
    skyBoxImageReady: hull.skyBoxImageReady
    videoWanted: hull.videoWanted
    videoReady: hull.videoReady
    videoPainted: hull.videoPainted
    videoItem: hull.videoItem
    cubeMoving: background.cubeMoving
    skyBoxExposure: background.skyBoxExposure
    sceneScreenName: background.sceneScreenName
    cursorScreenName: effect.cursorScreenName
    drawOnThisScreen: background.drawOnThisScreen
    faceOpacity: background.faceOpacity
    azimuthRange: background.azimuthRange
    aquariumText: background.screenCube !== null && background.screenCube !== undefined ? background.screenCube.debugAquariumText : ""
    modelText: background.screenCube !== null && background.screenCube !== undefined ? background.screenCube.debugModelText : ""
  }
}
