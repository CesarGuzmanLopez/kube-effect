/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Aquarium sprite fallback: camera-facing quads with three shared materials
// and the billboard math for both the direct and the mirrored school. The
// asset paths stay relative to views/aquarium/.

import QtQuick
import QtQuick3D

import "../../scene/cube"

// qmllint: volume is the solid port at runtime.
// qmllint disable missing-property

Node {
  id: sprites

  required property VolumePort volume
  property real mirrorStrength: 1

  // Fallback fish: camera-facing quad with the sprite; three colour variants
  // share three materials (one set for both schools).
  readonly property var fishSpriteEuler: {
    const n = sprites.volume.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // Under the mirror's (1,-1,1) a leader billboard faces the wrong way: the
  // quad normal is the parent flip times the local +Z, so the pitch becomes
  // asin(n.y) (the leader uses -asin(n.y)); yaw is unchanged.
  readonly property var mirrorSpriteEuler: {
    const n = sprites.volume.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const yaw = Math.atan2(n.x, n.z) * 180 / Math.PI;
    const pitch = Math.asin(Math.max(-1, Math.min(1, n.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // One material set for both schools: opacity is the shared mirrorStrength
  // (1 leader, floor fade for the reflection); Mask keeps the sprite a
  // depth-written cutout.
  readonly property var fishSpriteMaterials: [fishSpriteMat0, fishSpriteMat1, fishSpriteMat2]
  function materialAt(index) {
    return sprites.fishSpriteMaterials[Math.abs(Math.floor(Number(index) || 0)) % 3];
  }
  Texture {
    id: fishSpriteTex0
    source: Qt.resolvedUrl("../../../backgrounds/fish-1.png")
    minFilter: Texture.Linear
    magFilter: Texture.Linear
    mipFilter: Texture.Linear
    generateMipmaps: true
  }
  Texture {
    id: fishSpriteTex1
    source: Qt.resolvedUrl("../../../backgrounds/fish-2.png")
    minFilter: Texture.Linear
    magFilter: Texture.Linear
    mipFilter: Texture.Linear
    generateMipmaps: true
  }
  Texture {
    id: fishSpriteTex2
    source: Qt.resolvedUrl("../../../backgrounds/fish-3.png")
    minFilter: Texture.Linear
    magFilter: Texture.Linear
    mipFilter: Texture.Linear
    generateMipmaps: true
  }
  PrincipledMaterial {
    id: fishSpriteMat0
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: sprites.mirrorStrength
    baseColorMap: fishSpriteTex0
  }
  PrincipledMaterial {
    id: fishSpriteMat1
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: sprites.mirrorStrength
    baseColorMap: fishSpriteTex1
  }
  PrincipledMaterial {
    id: fishSpriteMat2
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: sprites.mirrorStrength
    baseColorMap: fishSpriteTex2
  }
}
