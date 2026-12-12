/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Christmas low-quality materials: flat festive colors for the mesh tree,
// gifts, snowman and santa. Single responsibility: the low-quality palette.
// One fade drives every alpha (the leader stays opaque, the mirror blends).

import QtQuick3D

Node {
  id: mats

  // --- inputs (bound by ChristmasScene.qml) -------------------------------
  property real fade: 1

  // --- outputs -------------------------------------------------------------
  readonly property Material tree: treeMaterial
  readonly property Material trunk: trunkMaterial
  readonly property Material gift: giftMaterial
  readonly property Material snow: snowMaterial
  readonly property Material star: starMaterial
  readonly property Material santa: santaMaterial
  readonly property Material belt: beltMaterial

  PrincipledMaterial {
    id: treeMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#2f7d3a"
    roughness: 0.8
  }
  PrincipledMaterial {
    id: trunkMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#6b4a2f"
    roughness: 0.9
  }
  PrincipledMaterial {
    id: giftMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#b8323a"
    roughness: 0.6
  }
  PrincipledMaterial {
    id: snowMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#f2f5f8"
    roughness: 0.9
  }
  PrincipledMaterial {
    id: starMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#ffd447"
    roughness: 0.4
  }
  PrincipledMaterial {
    id: santaMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#c62828"
    roughness: 0.7
  }
  PrincipledMaterial {
    id: beltMaterial
    alphaMode: mats.fade < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Opaque
    opacity: mats.fade
    baseColor: "#2b2f33"
    roughness: 0.6
  }
}
