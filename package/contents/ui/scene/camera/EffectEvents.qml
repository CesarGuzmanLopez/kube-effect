/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: screenView/screenCube/cameraController/pointer are runtime owners
// passed by ScreenView; effect is the KWin effect context.
// qmllint disable unqualified missing-property

// Global gesture forwarding and effect activation/deactivation bookkeeping
// extracted from ScreenView.
Connections {
  id: ev

  property var screenView: null
  property var screenCube: null
  property var cameraController: null
  property var pointer: null
  // Root-object id is not visible inside Connections handlers on this Qt.
  property var self: ev
  target: effect

  // Global gestures forwarded by main.qml: only the output that paints the
  // cube reacts, and only while the effect is open; MultiScreen followers
  // wait for the leader's shared pose instead of applying the delta twice.
  function onGestureRotate(delta) {
    if (!effect.activated || !self.screenView.drawOnThisScreen || self.screenView.scaleActive) {
      return;
    }
    if (effect.multiScreen && self.screenView.followShared) {
      return;
    }
    if (self.screenCube.wallMode) {
      self.cameraController.wallController.step(delta < 0 ? -1 : 1, 0);
      return;
    }
    if (delta < 0) {
      self.cameraController.rotateToLeft();
    } else if (delta > 0) {
      self.cameraController.rotateToRight();
    }
  }

  function onGestureZoom(factor) {
    if (!effect.activated || !self.screenView.drawOnThisScreen || self.screenView.scaleActive) {
      return;
    }
    if (effect.multiScreen && self.screenView.followShared) {
      return;
    }
    self.cameraController.zoomBy(factor);
  }

  function onActivatedChanged() {
    if (!effect.activated) {
      self.cameraController.releaseKeys();
      self.cameraController.resetPan();
      self.screenView.skyLastMs = 0;
      self.screenView.snowLastMs = 0;
      self.screenView.wobbleLastMs = 0;
      // The next opening must probe frames/sky again and the interior may
      // not start until the new transition settles.
      self.screenView.framesSeen = 0;
      self.screenView.skyFrames = 0;
      self.screenView.openArmedByTimeout = false;
      self.screenView.openSettled = false;
      self.screenView.foldUnfold();
      self.screenView.resetExpo();
      self.screenView.scaleActive = false;
      const shared = self.screenView.sharedState;
      if (effect.multiScreen && shared !== null && shared !== undefined) {
        shared.hasPose = false;
        shared.scaleActive = false;
        shared.scaleSelectedIndex = 0;
        shared.wallSelectedIndex = -1;
      }
      self.pointer.clearDrag();
      self.pointer.resetHover();
      self.screenView.startTransitionClose();
    } else {
      // The open move is triggered once, by ScreenView.openArmed becoming
      // true (after the first painted sky/frame or the timeout).
      self.screenView.transitionFallback = false;
    }
  }
}
