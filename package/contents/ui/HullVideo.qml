/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Video hull layer (Background == Video). The ONLY QtMultimedia import of
// the effect (optional qt6-multimedia), isolated here so HullBackground's
// Loader degrades to the colour fallback without it (ADR-022): a top-level
// import elsewhere would kill the whole effect. This file only decodes and
// exposes the VideoOutput; ScreenView/HullBackground own the layout (flat
// layer vs 360 dome) and BackgroundImageFit.
import QtQuick
import QtMultimedia

import "constants.js" as Constants

Item {
  id: root

  // Local clip only (videoSource rejects remote URLs): no network fetch.
  property url source
  // BackgroundImageFit (Cover/Contain/Stretch); flat layer only.
  property int fit: Constants.BackgroundImageFit.Cover
  // Dome mode (Equirect + rotate): the output STRETCHES so the whole 2:1
  // frame reaches the texture — Cover crops sky/ground, Contain letterboxes
  // black bars into the poles.
  property bool dome: false
  // effect.visible: pause (not stop) keeps the position; hidden = no decode.
  property bool playing: false

  // ScreenView uses this item as Texture.sourceItem for the 360 SkyBox.
  readonly property Item videoOutput: output
  // hasVideo once loaded; until then the colour fallback shows (the Image
  // probe pattern).
  readonly property bool frameAvailable: player.hasVideo
  readonly property int mediaStatus: player.mediaStatus
  readonly property string errorString: player.errorString
  function applyPlayback() {
    if (root.playing && root.source.toString().length > 0) {
      player.play();
    } else {
      player.pause();
    }
  }

  onPlayingChanged: root.applyPlayback()
  onSourceChanged: root.applyPlayback()
  Component.onCompleted: root.applyPlayback()

  MediaPlayer {
    id: player
    source: root.source
    // Infinite loop: a short clip must not freeze on its last frame.
    loops: MediaPlayer.Infinite
    autoPlay: false
    videoOutput: output
    // No muted property on MediaPlayer: silence via its AudioOutput.
    audioOutput: AudioOutput {
      muted: true
    }
  }

  VideoOutput {
    id: output
    anchors.fill: parent
    // Dome: Stretch. Flat: the same three fits as the flat image.
    fillMode: {
      if (root.dome) {
        return VideoOutput.Stretch;
      }
      switch (root.fit) {
      case Constants.BackgroundImageFit.Contain:
        return VideoOutput.PreserveAspectFit;
      case Constants.BackgroundImageFit.Stretch:
        return VideoOutput.Stretch;
      default:
        return VideoOutput.PreserveAspectCrop;
      }
    }
  }
}
