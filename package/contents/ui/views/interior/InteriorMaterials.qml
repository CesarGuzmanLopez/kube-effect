/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior materials: preset tint and image card, both carrying the mirror
// fade.

import QtQuick
import QtQuick3D

Node {
  id: materials

  // --- inputs (resolved; bound by Interior.qml) -------------------------
  property color baseColor: "#ffffff"
  property bool mirrorCopy: false
  property real mirrorOpacity: 1
  property Texture colorMap: null

  // --- outputs -------------------------------------------------------------
  readonly property Material preset: presetMaterial
  readonly property Material image: imageMaterial

  PrincipledMaterial {
    id: presetMaterial
    baseColor: materials.baseColor
    roughness: 0.5
    cullMode: Material.NoCulling
    // Mirror/transition fade: the copy blends at the floor strength, the
    // original blends only while the Glide transition fades it.
    alphaMode: materials.mirrorCopy || materials.mirrorOpacity < 0.99 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: materials.mirrorOpacity
  }

  PrincipledMaterial {
    id: imageMaterial
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
    baseColorMap: materials.colorMap
    // Blend always; the copy's alpha rides the floor strength.
    opacity: materials.mirrorOpacity
  }
}
