/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Torus mesh holder: the only interior file importing QtQuick3D.Helpers. It
// loads behind a Loader; without the module the caller falls back to the
// #Cube built-in.

// The ring is centered on its origin in the 100-unit space (radius 40 + tube
// 10 spans 100) and lies on XZ; the caller stands it up with a 90 deg X
// rotation. Zero-size Item root: a Loader loads Item-based components only.

import QtQuick
import QtQuick3D.Helpers

Item {
  id: torusHolder

  visible: false
  width: 0
  height: 0

  property real radius: 40
  property real tubeRadius: 10

  property TorusGeometry mesh: TorusGeometry {
    radius: torusHolder.radius
    tubeRadius: torusHolder.tubeRadius
    rings: 48
    segments: 24
  }
}
