/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// True mirror of the solid under the floor (ADR-031, the KUESA technique):
// the faces' OWN placement, mesh and grab Texture (Cube.mirrorFaces), inside
// a node scaled (1, -1, 1) and pushed 2*planeY down — a geometrically exact
// mirror image at any camera angle. This replaces SSR (ExtendedSceneEnvironment):
// screen-space reflections sample screen pixels and fail with one object
// filling the screen (measured in the nested session: wrong angles, the
// band climbing over the face). The mirror costs zero extra captures (the
// Texture is shared), zero post passes and zero QtQuick3D.Helpers.
// Visibility rides the floor: the Repeater model is EMPTY while the floor
// is hidden (zero nodes, virgin parity). The mat above must cover the
// mirror footprint (FloorSize default does) or the flipped cube shows
// outside the floor edge; the semi-transparent floor tints it into a
// reflection. Blend + NoCulling: the negative scale flips winding.

import QtQuick
import QtQuick3D

Node {
  id: mirror

  // The solid whose faces get mirrored (Cube: reads mirrorFaces).
  required property Node facesSource

  property bool mirrorOn: false
  // The floor plane's Y (Cube.Floor.planeY): the mirror is the reflection
  // about THIS plane, so the copy sits at 2*planeY with Y flipped.
  property real planeY: 0
  // Image strength (Floor.strength, from FloorIOR): blended into the shared
  // grab texture's baseColor alpha; the floor above dims it further.
  property real strength: 0.5

  visible: mirrorOn
  position: Qt.vector3d(0, 2 * planeY, 0)
  scale: Qt.vector3d(1, -1, 1)
  Repeater3D {
    // Empty array while off: zero nodes (the parity contract).
    model: mirror.mirrorOn ? mirror.facesSource.mirrorFaces : []
    delegate: Model {
      required property var modelData
      source: modelData.source
      geometry: modelData.geometry
      position: modelData.position
      eulerRotation: modelData.eulerRotation
      scale: modelData.modelScale
      pickable: false
      materials: mirrorMaterial
      PrincipledMaterial {
        id: mirrorMaterial
        baseColorMap: modelData.texture
        baseColor: Qt.rgba(1, 1, 1, mirror.strength)
        lighting: PrincipledMaterial.NoLighting
        cullMode: Material.NoCulling
        alphaMode: PrincipledMaterial.Blend
      }
    }
  }
}
