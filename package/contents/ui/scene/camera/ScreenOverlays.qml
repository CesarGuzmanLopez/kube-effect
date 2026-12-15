/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../overlay"

// qmllint: screenCube is the hosting Cube and effect is the KWin effect
// context.
// qmllint disable unqualified missing-property

// Fullscreen 2D overlays of one ScreenView: the snow clock/layer and the
// diagnostic screen-edge rectangle. Extracted from ScreenView.
Item {
  id: overlays

  property var screenCube: null
  property bool drawOnThisScreen: true
  property bool expoActive: false
  property bool scaleActive: false
  property real disturbance: 0
  property double snowLastMs: 0
  // WindowWobble shared shader clock.
  property real wobbleTime: 0
  property double wobbleLastMs: 0

  // Fullscreen 2D snow layer over the View3D (SnowOverlay): draws only with
  // the flag on, on the output that paints the cube, and while the effect
  // window is visible. Ticked from the FrameAnimation below.
  SnowOverlay {
    id: snowOverlay
    anchors.fill: parent
    active: overlays.screenCube !== null && overlays.screenCube !== undefined && overlays.screenCube.snowOverlay === true && overlays.drawOnThisScreen && effect.visible === true && !overlays.scaleActive
    visible: active
    requestedCount: overlays.screenCube !== null && overlays.screenCube !== undefined ? overlays.screenCube.snowOverlayAmount : 0
    lowQuality: overlays.screenCube !== null && overlays.screenCube !== undefined ? overlays.screenCube.lowQualityResolved : false
    disturbance: overlays.disturbance
  }

  // Fullscreen snow overlay clock: one FrameAnimation (no per-frame Timer),
  // same pattern as the background spin; dt clamps to 0.1 s.
  FrameAnimation {
    running: snowOverlay.active === true && effect.visible === true && effect.activated === true && overlays.drawOnThisScreen && !overlays.expoActive && !overlays.scaleActive
    onTriggered: {
      const now = Date.now();
      if (overlays.snowLastMs <= 0) {
        overlays.snowLastMs = now;
        return;
      }
      const dt = Math.min(0.1, Math.max(0, (now - overlays.snowLastMs) / 1000));
      overlays.snowLastMs = now;
      if (dt > 0) {
        snowOverlay.tick(dt);
      }
    }
  }

  // WindowWobble clock: one FrameAnimation advances the shared shader time
  // only while active, on-screen, not in expo and allowed by LOD.
  FrameAnimation {
    running: overlays.screenCube !== null && overlays.screenCube !== undefined && overlays.screenCube.windowWobble === true && overlays.screenCube.wobbleActive === true && effect.visible === true && effect.activated === true && overlays.drawOnThisScreen && !overlays.expoActive && !overlays.scaleActive
    onTriggered: {
      const now = Date.now();
      if (overlays.wobbleLastMs <= 0) {
        overlays.wobbleLastMs = now;
        return;
      }
      const dt = Math.min(0.1, Math.max(0, (now - overlays.wobbleLastMs) / 1000));
      overlays.wobbleLastMs = now;
      if (dt > 0) {
        overlays.wobbleTime += dt;
      }
    }
  }

  // Diagnostic: 2px red perimeter at the screen edge, no fill.
  Rectangle {
    border.width: 2
    border.color: "red"
    color: "transparent"
    anchors.fill: parent
    visible: overlays.screenCube !== null && overlays.screenCube !== undefined && overlays.screenCube.diagnosticFrame === true && overlays.drawOnThisScreen
    z: 9999
  }
}
