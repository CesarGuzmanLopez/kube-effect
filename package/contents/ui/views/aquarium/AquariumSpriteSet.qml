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

  // Billboard pose of one sprite quad, in the quad's own space: the sprite
  // inherits the fish node rotation, so the camera normal is pulled back
  // through its inverse (a unit quaternion, so the conjugate is the inverse).
  // mirrored flips the normal for the (1,-1,1) reflection. Returns the YXZ
  // euler the quad needs.
  function spriteEuler(parentRotation, mirrored) {
    const n = sprites.volume.interiorCameraRotation.times(Qt.vector3d(0, 0, 1));
    const v = mirrored ? Qt.vector3d(n.x, -n.y, n.z) : n;
    const q = parentRotation !== null && parentRotation !== undefined ? parentRotation : Qt.quaternion(1, 0, 0, 0);
    const local = Qt.quaternion(q.scalar, -q.x, -q.y, -q.z).times(v);
    const yaw = Math.atan2(local.x, local.z) * 180 / Math.PI;
    const pitch = -Math.asin(Math.max(-1, Math.min(1, local.y))) * 180 / Math.PI;
    return Qt.vector3d(pitch, yaw, 0);
  }
  // One material set for both schools: opacity is the shared mirrorStrength
  // (1 leader, floor fade for the reflection). Mask keeps the sprite a
  // depth-written cutout at full opacity; a fading sprite must blend, because
  // Qt sorts any Mask material below opacity 1 as translucent.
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
    alphaMode: sprites.mirrorStrength < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: sprites.mirrorStrength
    baseColorMap: fishSpriteTex0
  }
  PrincipledMaterial {
    id: fishSpriteMat1
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: sprites.mirrorStrength < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: sprites.mirrorStrength
    baseColorMap: fishSpriteTex1
  }
  PrincipledMaterial {
    id: fishSpriteMat2
    lighting: PrincipledMaterial.NoLighting
    cullMode: Material.NoCulling
    alphaMode: sprites.mirrorStrength < 1 ? PrincipledMaterial.Blend : PrincipledMaterial.Mask
    alphaCutoff: 0.1
    opacity: sprites.mirrorStrength
    baseColorMap: fishSpriteTex2
  }
}
