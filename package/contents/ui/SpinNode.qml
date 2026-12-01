/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// One slow self-rotation: the spin every interior source rides (preset,
// image and file model share this node). An animated eulerRotation needs
// a node without a rotation binding - a binding on the same node wins and
// the spin never shows. The content drops into this node's children; the
// caller decides `spinning`. A mirror copy sets copyAngle to the original's
// live angle instead of animating: one clock, exact phase, no drift.

import QtQuick
import QtQuick3D

Node {
  id: spin

  property bool spinning: false
  // Mirror phase: a non-negative angle copies the original's live spin
  // instead of animating. The original keeps -1: its animation owns the
  // angle and freezes where it stops.
  property real copyAngle: -1

  default property alias content: spin.children

  NumberAnimation on eulerRotation.y {
    from: 0
    to: 360
    duration: 12000
    loops: Animation.Infinite
    running: spin.spinning && spin.copyAngle < 0
  }
  // Imperative copy, not a binding: a binding would reset the original's
  // angle to 0 when spin turns off. Assignment only runs for the mirror
  // (copyAngle >= 0); the original's animation is untouched.
  onCopyAngleChanged: {
    if (spin.copyAngle >= 0) {
      spin.eulerRotation.y = spin.copyAngle;
    }
  }
}
