/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick

import "constants.js" as Constants

// qmllint: effect/configuration.* is the KWin effect context and delegates
// read hull.* across components (unbound by KWin design).
// qmllint disable unqualified

// The 2D hull behind the View3D: solid colour, gradient, flat
// image, the video loader with its diagnosis timer, the dim veil, and the
// 64-px probe that decides when the 3D SkyBox may take over. One scene per
// screen: drawOnThisScreen keeps the other outputs from decoding their own
// copies (probes, MediaPlayer) for views that never paint.
// Static config (colours, gradient, fit, rotate, dim) is read from
// effect.configuration directly; resolved/dynamic inputs arrive as properties.
Item {
  id: hull

  // effect.visible controls painting AND decoding: nothing loads before the
  // first activation (the panorama/clip is several MB).
  required property bool active
  required property int backgroundMode
  required property string backgroundImageSource
  required property string backgroundVideoSource
  // Image + equirect + rotate: the only case rendered as a 3D SkyBox.
  required property bool skyBoxBackground
  // Image mode that does not wrap the scene (flat full-screen layer).
  required property bool showFlatImage
  required property bool equirectMapping
  // Drag or rotation animation in progress.
  required property bool cubeMoving
  required property bool drawOnThisScreen
  // Camera yaw for FollowCube gradients; ScreenView computes it
  // only while the gradient hull is the active background.
  property real gradientYaw: 0

  // --- exposed to the 3D side (environment, dome) and the HUD -------------
  readonly property bool skyBoxImageReady: hull.skyBoxBackground && skyBoxProbe.status === Image.Ready
  readonly property bool videoWanted: hull.backgroundVideo && hull.backgroundVideoSet
  readonly property bool videoReady: videoLoader.status === Loader.Ready
  // Single source for the loaded item: Loader.Ready survives a transient
  // null item for one frame, so every reader null-checks videoItem.
  readonly property var videoItem: hull.videoReady && videoLoader.item !== null && videoLoader.item !== undefined ? videoLoader.item : null
  readonly property bool videoPainted: hull.videoItem !== null && hull.videoItem.frameAvailable === true
  readonly property bool videoDomePainted: hull.videoSkyBox && hull.videoPainted
  // Texture.sourceItem takes a QQuickItem; VideoOutput is one, so the dome
  // samples the very same video output (QtQuick3D refuses it as a light
  // probe, hence the sphere — see VideoDome.qml).
  readonly property Item videoProbeItem: hull.videoItem !== null ? hull.videoItem.videoOutput : null

  // --- internal state ------------------------------------------------------
  readonly property bool backgroundVideo: hull.backgroundMode === Constants.Background.Video
  readonly property bool backgroundVideoSet: hull.backgroundVideoSource.length > 0
  // Equirect + rotate = 360: the clip reuses the image mapping keys.
  readonly property bool videoSkyBox: hull.videoWanted && hull.equirectMapping && effect.configuration.BackgroundImageRotate !== false
  // Decoding starts on the first activation; the item stays loaded (paused)
  // once shown, so re-activating resumes the clip instead of rebuilding it.
  property bool videoEverShown: false
  property bool videoWarningShown: false

  onActiveChanged: {
    if (hull.active) {
      hull.videoEverShown = true;
    }
  }
  Component.onCompleted: {
    // A view created while the effect is already visible must not wait for
    // a change that never comes.
    if (hull.active) {
      hull.videoEverShown = true;
    }
  }
  // A new clip or mode rebuilds the decoder and re-arms warning + diagnosis;
  // a view holding a live HullVideo is not re-created (same
  // source list), so the diagnosis timer is rearmed here too.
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
    source: hull.skyBoxBackground && hull.active && hull.drawOnThisScreen ? hull.backgroundImageSource : ""
    sourceSize.width: 64
    asynchronous: true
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

  // Flat image: the source is cleared when the layer is hidden, the effect
  // is off or this output does not draw — Image decodes even while invisible,
  // and a 360 panorama is already decoded by the SkyBox texture (no double
  // memory).
  Rectangle {
    id: flatImageHull
    anchors.fill: parent
    visible: hull.active && hull.drawOnThisScreen && hull.showFlatImage
    color: effect.configuration.BackgroundColor
    Image {
      anchors.fill: parent
      source: hull.showFlatImage && hull.active && hull.drawOnThisScreen ? hull.backgroundImageSource : ""
      fillMode: {
        switch (Constants.imageFit(effect.configuration.BackgroundImageFit)) {
        case Constants.BackgroundImageFit.Contain:
          return Image.PreserveAspectFit;
        case Constants.BackgroundImageFit.Stretch:
          return Image.Stretch;
        default:
          return Image.PreserveAspectCrop;
        }
      }
      asynchronous: true
    }
  }

  // Video (Background == Video): the Loader isolates the QtMultimedia import
  // — a missing module only ends this Loader in Error (one warning, colour
  // fallback). The item doubles as the dome's Texture.sourceItem, so it is a
  // direct child, never inside a hidden container; it stays alive once shown
  // and pauses with the effect.
  Loader {
    id: videoLoader
    anchors.fill: parent
    active: hull.videoActive && hull.drawOnThisScreen
    visible: hull.active && hull.videoActive
    source: "HullVideo.qml"
    onStatusChanged: {
      if (status === Loader.Error && !hull.videoWarningShown) {
        hull.videoWarningShown = true;
        console.warn("kube-effect: background video unavailable (is qt6-multimedia installed?); using the background colour");
      }
    }
    onLoaded: {
      // Live bindings: the KCM can change the clip or the fit while the
      // effect is loaded, and the effect must pause it. While the clip wraps
      // the scene the output shows the full frame (Stretch), not the flat fit.
      item.source = Qt.binding(() => hull.backgroundVideoSource); // qmllint disable missing-property
      item.fit = Qt.binding(() => Constants.imageFit(effect.configuration.BackgroundImageFit)); // qmllint disable missing-property
      item.dome = Qt.binding(() => hull.videoSkyBox); // qmllint disable missing-property
      item.playing = Qt.binding(() => hull.active); // qmllint disable missing-property
      videoDiagnosis.restart();
    }
  }

  // Loader.Ready only proves the QML built: 3 s after the item appears, if
  // there is still no frame, report the media status and error text
  // (mediaStatus: 0 NoMedia, 1 Loading, 2 Loaded, 3 Stalled, 4 Buffering,
  // 5 Buffered, 6 EndOfMedia, 7 InvalidMedia).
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
      if (item.frameAvailable) { // qmllint disable missing-property
        return;
      }
      hull.videoWarningShown = true;
      console.warn("kube-effect: background video without a frame after 3 s (mediaStatus=" + item.mediaStatus + ", error=" + item.errorString + "); source=" + hull.backgroundVideoSource + "; painting the fallback colour"); // qmllint disable missing-property
    }
  }

  // Black veil over the hull (not over the faces) while the cube moves; the
  // short Behavior keeps a paused drag from strobing. Once a SkyBox paints,
  // the veil stays off (that background dims through probeExposure — no
  // frame is dimmed twice).
  Rectangle {
    id: hullDim
    anchors.fill: parent
    color: "black"
    visible: opacity > 0
    opacity: hull.cubeMoving && !hull.skyBoxPainted ? Constants.dimOpacity(effect.configuration.DimWhileRotating === true, effect.configuration.DimWhileRotatingAmount) : 0
    Behavior on opacity {
      NumberAnimation {
        duration: 120
        easing.type: Easing.OutQuad
      }
    }
  }
}
