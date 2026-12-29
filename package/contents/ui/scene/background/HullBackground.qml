/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/constants/core.js" as Constants

// qmllint: effect/configuration.* is the KWin effect context and delegates
// read hull.* across components (unbound by KWin design).
// qmllint disable unqualified

// The 2D hull behind the View3D: colour, gradient, flat image, the video
// loader with its diagnosis timer, the dim veil, and the 64-px probe that
// gates the 3D SkyBox. drawOnThisScreen keeps non-painting views from decoding.
//
// Static config (colours, gradient, fit, dim) is read from
// effect.configuration directly; every resolved/dynamic input (mode, sources,
// rotate, screen gate) arrives as a property.
Item {
  id: hull

  // sceneShown (activated or closing grace) controls painting and decoding:
  // nothing loads before the first activation (the panorama/clip is several
  // MB); between openings the persistent view stays loaded but hidden.
  required property bool active
  required property int backgroundMode
  required property string backgroundImageSource
  required property string backgroundProbeSource
  required property string backgroundVideoSource
  // Image + equirect + rotate: the only case rendered as a 3D SkyBox.
  required property bool skyBoxBackground
  // Image mode that does not wrap the scene (flat full-screen layer).
  required property bool showFlatImage
  required property bool equirectMapping
  // BackgroundImageRotate (Bool, factory on): resolved once in ScreenView.
  required property bool backgroundImageRotate
  // BackgroundSpin phase (turns 0..1): flat image scrolls horizontally with
  // wrap; the 3D probe and the video dome read the same phase elsewhere.
  required property real backgroundPhase
  // Drag or rotation animation in progress.
  required property bool cubeMoving
  required property bool drawOnThisScreen
  // Camera yaw for FollowCube gradients; ScreenView computes it
  // only while the gradient hull is the active background.
  property real gradientYaw: 0

  // Flat-image fit shared by both wrap copies (the existing KCM key).
  readonly property int flatFitMode: {
    switch (Constants.imageFit(effect.configuration.BackgroundImageFit)) {
    case Constants.BackgroundImageFit.Contain:
      return Image.PreserveAspectFit;
    case Constants.BackgroundImageFit.Stretch:
      return Image.Stretch;
    default:
      return Image.PreserveAspectCrop;
    }
  }

  // --- exposed to the 3D side (environment, dome) and the HUD -------------
  readonly property bool skyBoxImageReady: hull.skyBoxBackground && skyBoxProbe.status === Image.Ready
  readonly property bool videoWanted: hull.backgroundVideo && hull.backgroundVideoSet
  readonly property bool videoReady: videoLoader.status === Loader.Ready
  // Single source for the loaded item: Loader.Ready can still hand a
  // transient null item, so every reader null-checks videoItem.
  readonly property var videoItem: hull.videoReady && videoLoader.item !== null && videoLoader.item !== undefined ? videoLoader.item : null
  readonly property bool videoPainted: hull.videoItem !== null && hull.videoItem.hasVideo === true
  readonly property bool videoDomePainted: hull.videoSkyBox && hull.videoPainted
  // Texture.sourceItem takes a QQuickItem; VideoOutput is one, so the dome
  // samples the same output (QtQuick3D refuses it as a light probe).
  readonly property Item videoProbeItem: hull.videoItem !== null ? hull.videoItem.videoOutput : null

  // --- internal state ------------------------------------------------------
  readonly property bool backgroundVideo: hull.backgroundMode === Constants.Background.Video
  readonly property bool backgroundVideoSet: hull.backgroundVideoSource.length > 0
  // Equirect + rotate = 360: the clip reuses the image mapping keys.
  readonly property bool videoSkyBox: hull.videoWanted && hull.equirectMapping && hull.backgroundImageRotate
  // In 360 mode the same VideoOutput feeds the 3D dome through
  // Texture.sourceItem: keep the item in the scene graph and the 2D copy
  // transparent, so nothing double-paints behind the View3D. False paints the
  // flat layer again.
  readonly property bool hideVideo2DInSkybox: true
  // Decoding starts on the first activation; the item stays loaded (paused)
  // once shown, so re-activating resumes the clip instead of rebuilding it.
  property bool videoEverShown: false
  property bool videoWarningShown: false
  // One journal line per failed background image (the default HDRI may not
  // decode through QtQuick's Image, which exposes no load error otherwise).
  property bool backgroundImageWarningShown: false
  function reportBackgroundImageError() {
    if (hull.backgroundImageWarningShown) {
      return;
    }
    hull.backgroundImageWarningShown = true;
    console.warn("kube-effect: background image failed to load: " + hull.backgroundImageSource + "; using the background colour");
  }
  onBackgroundImageSourceChanged: hull.backgroundImageWarningShown = false

  onActiveChanged: {
    if (hull.active) {
      hull.videoEverShown = true;
    }
  }
  Component.onCompleted: {
    // Covers a view created while the effect is already visible.
    if (hull.active) {
      hull.videoEverShown = true;
    }
  }
  // A new clip or mode rebuilds the decoder and re-arms warning and
  // diagnosis; a view holding a live HullVideo survives, so the diagnosis
  // timer is re-armed here too.
  function resetVideoState() {
    hull.videoWarningShown = false;
    hull.videoEverShown = hull.active;
    if (videoLoader.status === Loader.Ready) {
      videoDiagnosis.restart();
    }
  }
  onBackgroundVideoSourceChanged: resetVideoState()
  onBackgroundModeChanged: resetVideoState()

  readonly property bool videoActive: hull.videoWanted && hull.videoEverShown
  // Image + SkyBox paints nothing in 2D; the solid colour holds the screen
  // until the probe is Ready (never a see-through or black hull).
  readonly property bool imageFallbackColor: hull.backgroundMode === Constants.Background.Image && !hull.skyBoxImageReady
  // A SkyBox (image or video) belongs to the 3D environment and dims through
  // probeExposure, so the 2D veil stays off once it is on screen.
  readonly property bool skyBoxPainted: hull.skyBoxImageReady || hull.videoDomePainted
  readonly property bool colorHullVisible: hull.backgroundMode === Constants.Background.Color || hull.imageFallbackColor || hull.backgroundVideo

  // QtQuick3D's Texture exposes no load status, so this tiny probe decodes
  // the file first (64 px wide, loaded only on the screen that draws).
  Image {
    id: skyBoxProbe
    visible: false
    source: hull.skyBoxBackground && hull.active && hull.drawOnThisScreen ? hull.backgroundProbeSource : ""
    sourceSize.width: 64
    asynchronous: true
    onStatusChanged: {
      if (status === Image.Error) {
        hull.reportBackgroundImageError();
      }
    }
  }

  Rectangle {
    id: colorBackground
    anchors.fill: parent
    visible: hull.active && hull.drawOnThisScreen && hull.colorHullVisible
    color: effect.configuration.BackgroundColor
  }

  // Two-colour gradient without shaders (HullGradient.qml; Radial goes
  // through the optional QtQuick.Shapes Loader).
  HullGradient {
    id: gradientBackground
    anchors.fill: parent
    visible: hull.active && hull.drawOnThisScreen && hull.backgroundMode === Constants.Background.Gradient
    gradientType: effect.configuration.BackgroundGradientType
    gradientStop: effect.configuration.BackgroundGradientStop
    firstColor: effect.configuration.BackgroundColor
    secondColor: effect.configuration.BackgroundColor2
    gradientRotation: effect.configuration.BackgroundGradientRotation
    yaw: hull.gradientYaw
  }

  // Flat image; the source is cleared when hidden or not drawing, since Image
  // decodes even while invisible. BackgroundSpin scrolls two copies with
  // horizontal wrap (clip keeps the overhang out of the screen).
  Rectangle {
    id: flatImageHull
    anchors.fill: parent
    visible: hull.active && hull.drawOnThisScreen && hull.showFlatImage
    color: effect.configuration.BackgroundColor
    clip: true
    readonly property real wrapOffset: {
      const phase = Number(hull.backgroundPhase);
      if (!Number.isFinite(phase)) {
        return 0;
      }
      return (((phase % 1) + 1) % 1) * flatImageHull.width;
    }
    Image {
      x: flatImageHull.wrapOffset
      width: flatImageHull.width
      height: flatImageHull.height
      source: hull.showFlatImage && hull.active && hull.drawOnThisScreen ? hull.backgroundImageSource : ""
      fillMode: hull.flatFitMode
      asynchronous: true
      onStatusChanged: {
        if (status === Image.Error) {
          hull.reportBackgroundImageError();
        }
      }
    }
    Image {
      x: flatImageHull.wrapOffset - flatImageHull.width
      width: flatImageHull.width
      height: flatImageHull.height
      source: hull.showFlatImage && hull.active && hull.drawOnThisScreen ? hull.backgroundImageSource : ""
      fillMode: hull.flatFitMode
      asynchronous: true
      onStatusChanged: {
        if (status === Image.Error) {
          hull.reportBackgroundImageError();
        }
      }
    }
  }

  // The Loader isolates the QtMultimedia import: a missing module ends only
  // this Loader in Error (colour fallback). The item doubles as the dome's
  // Texture.sourceItem, so it stays a direct child and lives on, paused.
  Loader {
    id: videoLoader
    anchors.fill: parent
    active: hull.videoActive && hull.drawOnThisScreen
    visible: hull.active && hull.videoActive && hull.drawOnThisScreen
    opacity: hull.hideVideo2DInSkybox && hull.videoSkyBox ? 0 : 1
    source: "HullVideo.qml"
    onStatusChanged: {
      if (status === Loader.Error && !hull.videoWarningShown) {
        hull.videoWarningShown = true;
        console.warn("kube-effect: background video unavailable (is qt6-multimedia installed?); using the background colour");
      }
    }
    onLoaded: {
      // Live bindings: the KCM can change clip or fit while the effect is
      // loaded; a wrapping clip shows the full frame (Stretch), not the flat fit.
      item.source = Qt.binding(() => hull.backgroundVideoSource); // qmllint disable missing-property
      item.fit = Qt.binding(() => Constants.imageFit(effect.configuration.BackgroundImageFit)); // qmllint disable missing-property
      item.dome = Qt.binding(() => hull.videoSkyBox); // qmllint disable missing-property
      item.playing = Qt.binding(() => hull.active && hull.drawOnThisScreen); // qmllint disable missing-property
      videoDiagnosis.restart();
    }
  }

  // Loader.Ready only proves the QML built: if no frame 3 s after the item
  // appears, report mediaStatus (0 NoMedia, 1 Loading, 2 Loaded, 3 Stalled,
  // 4 Buffering, 5 Buffered, 6 EndOfMedia, 7 InvalidMedia) and the error text.
  Timer {
    id: videoDiagnosis
    interval: 3000
    onTriggered: {
      // Diagnosing a paused (closed) clip is a false positive.
      if (hull.videoWarningShown || !hull.videoActive || !hull.active) {
        return;
      }
      const item = videoLoader.item;
      if (item === null || item === undefined) {
        return;
      }
      if (item.hasVideo) { // qmllint disable missing-property
        return;
      }
      hull.videoWarningShown = true;
      console.warn("kube-effect: background video without a frame after 3 s (mediaStatus=" + item.mediaStatus + ", error=" + item.errorString + "); source=" + hull.backgroundVideoSource + "; painting the fallback colour"); // qmllint disable missing-property
    }
  }

  // Black veil over the hull (not the faces) while the cube moves; the short
  // Behavior keeps a paused drag from strobing. A painted SkyBox dims through
  // probeExposure instead, so no frame dims twice.
  Rectangle {
    id: hullDim
    anchors.fill: parent
    color: "black"
    visible: opacity > 0
    opacity: hull.cubeMoving && !hull.skyBoxPainted ? Constants.dimOpacity(Constants.flag(effect.configuration.DimWhileRotating, false), effect.configuration.DimWhileRotatingAmount) : 0
    Behavior on opacity {
      NumberAnimation {
        duration: 120
        easing.type: Easing.OutQuad
      }
    }
  }
}
