/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/constants/core.js" as Constants
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../../domain/interior/starGeometry.js" as StarGeo
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
import "../../domain/common/geometry/faceLayout.js" as FaceLayout
import "../../domain/common/geometry/floorGeometry.js" as FloorGeo
import "../../domain/common/geometry/wallGeometry.js" as WallGeo

// qmllint: delegates and mesh holders are concrete components at runtime;
// KWin effects are unbound by upstream design.
// qmllint disable missing-property unqualified

// Star, tank/wall, floor footprint and face pose math of the solid. Inherits
// CubeBase's raw inputs and base ring geometry; Cube binds faceCount and the
// grid hints. The pure formulas live in domain/*.js.
CubeBase {
  id: cube

  // Star layout by parity (starGeometry.js owns the rule): 3-4 and every ODD
  // count FOLD each panel into an inverted V (crease towards the axis, outer
  // corners on the ring N-gon vertices). EVEN counts from 6 up fold ONE panel
  // per star point: the desktop spans the two sides meeting at an outer
  // vertex, so all 2N sides carry a panel and no desktop can cross a
  // neighbour (each panel owns its sector; the face gap opens g/2 at each
  // end of its side and the full lid still closes over the slit).
  readonly property int starSlots: StarGeo.starSlots(cube.faceCount)
  readonly property bool starPointPanels: isStar && StarGeo.starPointPanels(starSlots)
  readonly property bool starFolded: isStar && !starPointPanels
  // Fold branch: the angle shrinks with few desktops so the ring closes and
  // the crease leaves room for the interior. The node sits on the ring
  // APOTHEM (panel corners g/2 inside the N-gon vertices, so neighbours leave
  // the gap) and the camera frames the circumradius.
  readonly property real starTent: StarGeo.starTentDegrees(faceSize.width, starSlots, Constants.STAR_TENT_DEG)
  readonly property real starRingRadius: StarGeo.starRingRadius(faceSize.width, starSlots, starTent, faceGap)
  readonly property real starFoldOuterRadius: StarGeo.starOuterRadius(faceSize.width, starSlots, starTent, faceGap)
  readonly property real starCreaseRadius: StarGeo.starInnerRadius(faceSize.width, starSlots, starTent, faceGap)
  // Panel corner of the folded branch: the glass edge, g/2 inside the ring
  // vertex. The gear lid reads it so it stays flush with the glass.
  readonly property real starPanelCornerRadius: starFolded ? StarGeo.starPanelCornerRadius(faceSize.width, starSlots, starTent, faceGap) : 0
  readonly property real starPanelCornerAngle: starFolded ? StarGeo.starPanelCornerAngle(faceSize.width, starSlots, starTent, faceGap) : 0
  // Point branch: the 2N-vertex outline is solved from StarPointDepth so each
  // side is half a face plus half the gap (g/2 open at each end); the panel's
  // fold is the point angle and the camera frames the outer points.
  readonly property real starPointOuterRadius: starPointPanels ? StarGeo.starPointOuterRadius(faceSize.width, starSlots, starPointDepth, faceGap) : 0
  readonly property real starPointInnerRadius: starPointPanels ? StarGeo.starPointInnerRadius(faceSize.width, starSlots, starPointDepth, faceGap) : 0
  readonly property real starPointAngle: starPointPanels ? StarGeo.starPointAngle(faceSize.width, starSlots, starPointDepth, faceGap) : 0
  // Layout-resolved values every consumer reads. Core = the surface the
  // panels touch (fold crease / closest approach of a point PANEL segment,
  // which ends at the corner once the gap unglues it from the notch); the
  // tank keeps the same STAR_WALL_MARGIN off it on both branches.
  readonly property real starCoreRadius: starFolded ? starCreaseRadius : StarGeo.starPointWallRadius(faceSize.width, starSlots, starPointDepth, faceGap)
  readonly property real starWallRadius: WallGeo.starTankRadius(starCoreRadius)
  readonly property real starOuterRadius: starFolded ? starFoldOuterRadius : starPointOuterRadius
  // Panel node distance: the fold ring apothem or the point crease.
  readonly property real starPanelRadius: starFolded ? starRingRadius : starPointOuterRadius
  // Tank of every shape, single source (wallGeometry.js): the star keeps a
  // tangency margin off its core, the drum its radius, the globe the ball
  // ONLY while its lune mesh exists (globeActive). A failed sphere falls back
  // to the polygon wall (apothem, half a face), so the tank never keeps ball
  // sizing over flat faces. Caps, floor plate and mirror size from these; the
  // globe's interior HEIGHT is the band half height (globeGeometry.js), so
  // content stays under the glass instead of filling the ball.
  readonly property var wall: WallGeo.solidWall({
    globeActive: cube.globeActive,
    cylinderActive: cube.cylinderActive,
    globeRadius: cube.globeRadius,
    cylinderRadius: cube.cylinderRadius,
    faceDistance: cube.isStar ? cube.starWallRadius : cube.faceDistance,
    faceHeight: cube.faceSize.height
  })
  readonly property real wallRadius: wall.radius
  readonly property real wallHalfHeight: wall.halfHeight
  // Floor plate footprint: the shape's closing surface, shared by the plate
  // and the mirrored caps. floorGeometry.js owns the mapping. The point star
  // passes its 2N outline and the SAME polygon the lid draws, so the plate
  // follows the walls; every other shape draws a disc (the drum and the ball
  // their radius, the folded star its gear outer radius, the polygon the cap
  // radius, the sheet half a face) and a globe without its mesh returns the
  // polygon plate.
  readonly property var floorShape: FloorGeo.shapeFootprint({
    wallRadius: cube.wallRadius,
    faceWidth: cube.faceSize.width,
    starPoints: cube.starPointPanels ? cube.starSlots : 0,
    starOuter: cube.starPointOuterRadius,
    starInner: cube.starPointInnerRadius,
    cylinderActive: cube.cylinderActive,
    globeActive: cube.globeActive,
    starFolded: cube.starFolded,
    starFoldOuter: cube.starFoldOuterRadius,
    sheet: cube.isSheet
  })
  readonly property real floorFootprint: floorShape.radius
  // Star polygon handed to floorGeometry.js: point count plus the outline
  // radii. Null for every disc footprint (null = no star).
  readonly property var floorStar: floorShape.star
  // Tank floor footprint (floorGeometry.tankFootprint): the seabed, the snow
  // ground and the garlands read this SAME mapping. On the globe it is the
  // equatorial band disc the tank floor sits on (globeBandRadius inset by
  // GLOBE_TANK_INSET, so the flat rim never crosses the tessellated band), not
  // the ball radius the plate uses below it. Both star layouts carry their 2N
  // outline: the point star the lid polygon, the folded star the gear of its
  // bottom (crease radius included), never the inscribed N-gon.
  readonly property var tankShape: FloorGeo.tankFootprint({
    wallRadius: cube.wallRadius,
    globeFloorRadius: cube.globeActive ? GlobeGeo.globeBandRadius(cube.globeRadius) : cube.wallRadius,
    faceWidth: cube.faceSize.width,
    starPoints: cube.isStar ? cube.starSlots : 0,
    starOuter: cube.starPointOuterRadius,
    starInner: cube.starPointInnerRadius,
    cylinderActive: cube.cylinderActive,
    globeActive: cube.globeActive,
    starFolded: cube.starFolded,
    starFoldOuter: cube.starFoldOuterRadius,
    starFoldInner: cube.starCreaseRadius,
    sheet: cube.isSheet
  })
  // Polygon apothem + displacement (can go negative, see safeViewRadius):
  // the flat face plane uses it; the star has its own wall.
  readonly property real polygonGap: LayerGeometry.finiteOr(faceDisplacement) !== null ? LayerGeometry.finiteOr(faceDisplacement) : Constants.DEFAULT_CUBE_FACE_DISPLACEMENT
  readonly property real polygonDistance: 0.5 * faceSize.width / Math.tan(angleTick * Math.PI / 360) + polygonGap
  // Distance to the face plane: sheet = sheetGap, drum/sphere = R, point
  // star = the crease (its panel is folded off the ring), else the polygon
  // apothem. The folded star keeps the apothem (its panel radius is
  // separate). Without a mesh the flat values match the fallback faces.
  readonly property real faceDistance: isSheet ? sheetGap : cylinderActive || globeActive ? solidRadius : isStar && starPointPanels ? starPanelRadius : polygonDistance
  // viewRadius pinned positive: a displacement below -apothem turns the
  // polygon apothem negative and would put the camera inside the solid.
  readonly property real safeViewRadius: Math.max(1, viewRadius)

  // Face pose math lives in domain/common/geometry/faceLayout.js (solid ring,
  // Unfold wall, Expo grid, Fold offset and desktop label); these wrappers
  // build the config object on every call so QML keeps tracking its reads.
  function faceLayoutParams() {
    return {
      isSheet: cube.isSheet,
      isStar: cube.isStar,
      starPanelRadius: cube.starPanelRadius,
      faceDistance: cube.faceDistance,
      sheetGap: cube.sheetGap,
      angleTick: cube.angleTick,
      unfoldProgress: cube.unfoldProgress,
      expoProgress: cube.expoProgress,
      unfoldLayout: cube.unfoldLayoutData,
      expoLayout: cube.expoLayoutData,
      wallMode: cube.wallMode,
      wallLayout: cube.wallLayoutData,
      faceCount: cube.faceCount,
      faceHeight: cube.faceSize.height,
      foldActive: cube.foldTransitionActive,
      transitionProgress: cube.transitionProgress
    };
  }
  function facePosition(index) {
    const pose = FaceLayout.facePosition(cube.faceLayoutParams(), index);
    return Qt.vector3d(pose.x, pose.y, pose.z);
  }
  function faceEuler(index) {
    const euler = FaceLayout.faceEuler(cube.faceLayoutParams(), index);
    return Qt.vector3d(euler.x, euler.y, euler.z);
  }
  function desktopLabel(desktop, index) {
    return FaceLayout.desktopLabel(desktop, index);
  }

  // Single source of the AIM azimuths (camera, clicks, arrows, states):
  // sheet 0/180; every ring layout follows the tick grid (slot 1 of the 1-2
  // drum sits at 120). The star's grid IS its panel grid on both layouts: the
  // folded ring rides the apothems and the point panel is symmetric about the
  // outer vertex, so every stop lands on a real panel face.
  function faceAzimuth(index) {
    return FaceLayout.faceAzimuth(cube.isSheet, cube.angleTick, index);
  }

  function desktopAzimuth(desktop) {
    if (cube.isSheet) {
      // Two-sided sheet: face 1 at 180; one face (or none mid-sync) 0,
      // inside the ±80 clamp of the one-desktop sheet.
      const number = desktop !== null && desktop !== undefined ? desktop.x11DesktopNumber : 1;
      return cube.faceCount === 2 && number >= 2 ? 180 : 0;
    }
    // x11DesktopNumber is a role name: under Wayland it is the desktop
    // number 1..N. null mid-sync answers face 0; the camera re-aims on resync.
    const number = desktop !== null && desktop !== undefined ? desktop.x11DesktopNumber : 1;
    return cube.angleTick * (number - 1);
  }
}
