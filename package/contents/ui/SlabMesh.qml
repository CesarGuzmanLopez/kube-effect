/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The window-slab box holder (ADR-028 amendment 2026-11-28, rebuilt from
// zero): ONE shared ProceduralMesh — a closed unit box (100 x 100 x 100, the
// "#Rectangle" pixel convention: one unit is one px) whose per-window size
// and EFFECTIVE thickness arrive through the Model scale, never through
// vertices. Rebuilt never: the numbers are constants.
//
// THREE material subsets split the one indexes list (ProceduralMeshSubset
// carries offset/count/name ONLY — boundsMin/boundsMax do not exist and an
// invented field once made this very file a permanent Loader.Error, measured
// 2026-11-28). The subset ORDER IS the Model.materials order:
//   subset 0 = FRONT  (frontCount) -> materials[0]: textured, NoLighting
//   subset 1 = BACK   (backCount)  -> materials[1]: the SAME material object
//             as the front — one capture, and the mirror ("como la misma
//             pantalla pero al reves") given by the static per-position UVs
//             and the viewpoint, never a dark panel (acceptance A4: a
//             coloured back read as a black slab, measured 2026-11-28)
//   subset 2 = SIDES  (sideCount)  -> materials[2]: the lit edge colour
//             (Fragment + the camera-anchored headlight of ScreenView)
//
// NO texture crop lives here (or anywhere): the thumbnail item is sized to
// the FRAME rect and the real WindowThumbnailItem paints its visibleGeometry
// capture so the frame's sub-rect lands EXACTLY on the item rect (verified
// in src/scripting/windowthumbnailitem.cpp:400-406 and :407-428 — the
// ADR-028 amendment). The front and back UVs therefore stay the static
// identity mapping (u along x, v along y — the "#Rectangle" convention);
// cropping the already-aligned capture again is exactly what shrank the
// content in the reverted attempt (acceptance A1/A2).
//
// Like CylinderArcMesh.qml and CapMesh.qml this is one of the ONLY files
// importing QtQuick3D.Helpers, reached through a Loader source URL compiled
// at RUNTIME (WindowLayers keeps zero knowledge of the module — the import
// stays isolated HERE): a system without Helpers fails only this Loader —
// Cube.slabMesh stays null, every layer keeps the flat built-in #Rectangle
// (the thickness degrades with ONE console.warn, the effect survives). The
// root is a zero-size holder Item because a Loader can only load
// Item-based components.
//
// Winding/normals: outward per face, CCW seen from outside (the convention
// the arc and cap gates validated); all three box materials use
// BackFaceCulling, so from any viewpoint the OUTER skin renders and the
// inner walls never do — the NoCulling variant showed the box's black
// interior through the buffer's transparent pixels (the measured bezel,
// 2026-11-28).

import QtQuick
import QtQuick3D.Helpers

import "layerGeometry.js" as LayerGeometry

Item {
  id: slabHolder

  visible: false
  width: 0
  height: 0

  // The unit box: pure generator in layerGeometry.js (the same module the
  // Python oracle mirrors), evaluated ONCE.
  readonly property var box: LayerGeometry.slabVertices(100, 100, 100)

  property ProceduralMesh mesh: ProceduralMesh {
    primitiveMode: ProceduralMesh.Triangles
    positions: slabHolder.box.positions
    normals: slabHolder.box.normals
    uv0s: slabHolder.box.uvs
    indexes: slabHolder.box.indexes
    subsets: [
      ProceduralMeshSubset {
        offset: 0
        count: slabHolder.box.frontCount
        name: "front"
      },
      ProceduralMeshSubset {
        offset: slabHolder.box.frontCount
        count: slabHolder.box.backCount
        name: "back"
      },
      ProceduralMeshSubset {
        offset: slabHolder.box.frontCount + slabHolder.box.backCount
        count: slabHolder.box.sideCount
        name: "sides"
      }
    ]
  }
}
