/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// Torus mesh holder (ADR-030 isolation, the CylinderArcMesh pattern): the
// ONLY interior file importing QtQuick3D.Helpers. Interior.qml reaches it
// through a Loader source URL: without the module just this Loader fails,
// the torus preset falls back to the #Cube built-in and the rest of the
// effect is untouched. Authored around its own origin in the 100-unit
// space (radius 40 + tube 10 spans exactly 100), lying on XZ; the caller
// stands it up with a 90 deg X rotation. Zero-size Item root (a Loader
// only loads Item-based components).

import QtQuick
import QtQuick3D.Helpers

Item {
  id: torusHolder

  visible: false
  width: 0
  height: 0

  // Bound by Interior.qml through the Loader.
  property real radius: 40
  property real tubeRadius: 10

  property TorusGeometry mesh: TorusGeometry {
    radius: torusHolder.radius
    tubeRadius: torusHolder.tubeRadius
    rings: 48
    segments: 24
  }
}
