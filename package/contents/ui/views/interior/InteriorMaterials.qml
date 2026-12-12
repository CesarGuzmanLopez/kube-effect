/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Interior shared materials: preset tint plus image card. Single
// responsibility: tint color and mirror fade for both interior materials.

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
    // Mirror fade: the copy blends at the floor strength (the hull mirror
    // pattern); the original stays Opaque at opacity 1.
    alphaMode: materials.mirrorCopy ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: materials.mirrorOpacity
  }

  PrincipledMaterial {
    id: imageMaterial
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Blend
    baseColorMap: materials.colorMap
    // Mirror fade: already Blend; the copy's alpha rides the floor strength.
    opacity: materials.mirrorOpacity
  }
}
