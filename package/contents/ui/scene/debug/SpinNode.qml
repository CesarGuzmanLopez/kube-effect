/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Slow self-rotation shared by every interior source. The animated
// eulerRotation needs a node without a rotation binding: a binding would win
// over the animation. The caller decides `spinning`.

// A mirror copy sets copyAngle to the original's live angle instead of
// animating, so both share one clock. Content goes into this node's children
// (default property alias).

import QtQuick
import QtQuick3D

Node {
  id: spin

  property bool spinning: false
  // Mirror phase: a non-negative angle copies the original's live spin
  // instead of animating. The original keeps -1: its animation owns the angle.
  property real copyAngle: -1

  default property alias content: spin.children

  NumberAnimation on eulerRotation.y {
    id: spinAnim
    from: 0
    to: 360
    duration: 12000
    loops: Animation.Infinite
    running: false
  }
  // Pause holds the current angle and resume continues from it, so a
  // false -> true flip of `spinning` never restarts the turn at 0.
  function syncSpin() {
    if (spin.spinning && spin.copyAngle < 0) {
      if (spinAnim.paused) {
        spinAnim.resume();
      } else if (!spinAnim.running) {
        spinAnim.start();
      }
    } else if (spinAnim.running && !spinAnim.paused) {
      spinAnim.pause();
    }
  }
  onSpinningChanged: spin.syncSpin()
  // Imperative copy, not a binding (a binding would fight the animation).
  // Runs only for the mirror (copyAngle >= 0); the original's animation keeps
  // its own angle.
  onCopyAngleChanged: {
    if (spin.copyAngle >= 0) {
      spin.eulerRotation.y = spin.copyAngle;
    }
    spin.syncSpin();
  }
  Component.onCompleted: spin.syncSpin()
}
