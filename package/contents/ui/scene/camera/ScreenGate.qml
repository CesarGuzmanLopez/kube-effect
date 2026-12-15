/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: effect is the KWin effect context; render readiness inputs come
// from ScreenView/ScreenBackground.
// qmllint disable unqualified

// Paint-readiness and open-settle gates extracted from ScreenView: the open
// move waits for two painted frames (or two sky frames with a panorama) and a
// timeout, and the interior waits for the open move to settle.
Item {
  id: gate
  width: 0
  height: 0

  property bool drawOnThisScreen: true
  property bool skyBoxBackground: false
  property bool skyBoxImageReady: false

  // Frames painted (the animation driver runs only while the effect window
  // renders) and frames painted with the sky: KWin builds the SceneView
  // hidden, so the open move waits for paint.
  property int framesSeen: 0
  property int skyFrames: 0
  property bool openArmedByTimeout: false
  property bool openSettled: false
  // The SkyBox warms a frame or two after the probe decodes; two painted sky
  // frames are enough to animate over.
  readonly property bool skySettled: !gate.skyBoxBackground || gate.skyFrames >= 2
  readonly property bool openArmed: (gate.framesSeen >= 2 && gate.skySettled) || gate.openArmedByTimeout

  FrameAnimation {
    running: effect.visible === true && effect.activated === true && gate.drawOnThisScreen && !gate.openArmed
    onTriggered: {
      if (gate.framesSeen < 2) {
        gate.framesSeen++;
      }
      if (gate.skyBoxBackground && gate.skyBoxImageReady) {
        gate.skyFrames++;
      }
    }
  }
  // A compositor that paints nothing, or a panorama that never decodes, must
  // still open: arm the move anyway after 800 ms.
  Timer {
    interval: 800
    running: effect.visible === true && effect.activated === true && gate.drawOnThisScreen && !gate.openArmed
    onTriggered: {
      gate.framesSeen = 2;
      gate.openArmedByTimeout = true;
    }
  }
  // The heaviest interior builds (tank, flora) wait for the camera to finish
  // travelling, so the open move never competes with them.
  Timer {
    interval: effect.animationDuration
    // `activated`, not `visible` (which lingers through the closing fade): a
    // cube closed mid-move never starts the tank.
    running: effect.activated === true && gate.drawOnThisScreen && gate.openArmed
    onTriggered: gate.openSettled = true
  }
}
