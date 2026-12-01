/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// One slow self-rotation (ADR-030 amended): the spin every interior source
// rides - preset, image and file model share this node because the
// animation must live on a node WITHOUT a rotation binding (a binding on
// the same node wins and the spin never shows - measured). The content
// drops into this node's children; the caller only decides `spinning`.

import QtQuick
import QtQuick3D

Node {
  id: spin

  property bool spinning: false

  default property alias content: spin.children

  NumberAnimation on eulerRotation.y {
    from: 0
    to: 360
    duration: 12000
    loops: Animation.Infinite
    running: spin.spinning
  }
}
