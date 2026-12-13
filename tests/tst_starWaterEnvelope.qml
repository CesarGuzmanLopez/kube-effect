// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/floorGeometry.js" as FloorGeo
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as WallGeo
import "../package/contents/ui/domain/aquarium/atlantisBubbles.js" as Bubbles
import "../package/contents/ui/domain/aquarium/atlantisSubstrate.js" as Sub
import "../package/contents/ui/domain/aquarium/atlantisVolume.js" as Volume
import "../package/contents/ui/domain/aquarium/atlantisWater.js" as Water
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

// Point star (EVEN N>=6): the tank scalar radius is the solid's inradius, but
// the water sheet, the bubbles and the school must stay inside the solid at
// EVERY azimuth, notches included (the seabed already draws the exact 2N
// outline; a regular N-gon at the same apothem pokes past the notches by up
// to 206 px, more with a deeper cut).
TestCase {
  name: "StarWaterEnvelope"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  readonly property var counts: [6, 8, 10]
  readonly property var depths: [40, 70, 95]
  // 0.5 deg: an integer multiple of every notch azimuth (pi/N) here.
  readonly property int azimuthSteps: 720

  // Cube-equivalent point-star solid for one count/depth: the wall radius
  // Cube publishes, plus the outline it hands to the seabed.
  function solidFor(count, depth) {
    return {
      starPointPanels: true,
      starFolded: false,
      globeActive: false,
      cylinderActive: false,
      geometryCount: count,
      wallRadius: WallGeo.starTankRadius(Star.starPointWallRadius(faceWidth, count, depth)),
      wallHalfHeight: faceHeight / 2,
      starOuter: Star.starPointOuterRadius(faceWidth, count, depth),
      starInner: Star.starPointInnerRadius(faceWidth, count, depth),
      faceAzimuth: function () {
        return 0;
      }
    };
  }

  function outline(solid) {
    return FloorGeo.starFootprintRadii(solid.geometryCount, solid.starOuter, solid.starInner, 0);
  }

  function label(count, depth) {
    return "N=" + count + " depth=" + depth;
  }

  function insideStar(x, z, radii) {
    return Math.hypot(x, z) <= Sub.starBoundaryRadius(x, z, radii) + 1e-3;
  }

  // Boundary radius of a walls object along one azimuth (azimuth0 is 0 for
  // every point-star solid here).
  function wallBoundaryRadius(theta, walls) {
    return walls.cylinder === true ? walls.radius : Water.silhouetteRadius(theta, walls.sides, walls.apothem, 0, false);
  }

  // The sheet is a polar grid clipped to silhouetteRadius(): its boundary is
  // that radius at every azimuth, and the built mesh lands on the same ring.
  function test_water_sheet_boundary_never_leaves_the_star() {
    for (const count of counts) {
      for (const depth of depths) {
        const solid = solidFor(count, depth);
        const radii = outline(solid);
        const tag = label(count, depth);
        compare(radii.length, 2 * count);
        // Production wiring: AtlantisWater binds its walls to this helper.
        // Losing the point-star disc here rebuilds the old N-gon envelope, so
        // this test fails at the notch azimuths.
        const walls = Water.sheetWalls(solid, 0);
        const disc = walls.cylinder === true;
        const sides = disc ? count : walls.sides;
        const apothem = disc ? walls.radius : walls.apothem;
        const radius = disc ? walls.radius : 0;
        for (let j = 0; j < azimuthSteps; ++j) {
          const theta = j * 2 * Math.PI / azimuthSteps;
          const edge = Water.silhouetteRadius(theta, sides, apothem, radius, disc);
          verify(insideStar(edge * Math.sin(theta), edge * Math.cos(theta), radii), tag + " sheet azimuth " + j * 360 / azimuthSteps);
        }
        verify(disc, tag + " water walls are the inscribed disc");
        const mesh = Water.waterGridGeometry(sides, apothem, radius, disc, 8, 48);
        verify(mesh.positions.length > 0, tag + " mesh built");
        const segments = disc ? 48 : 2 * Math.max(3, sides);
        const start = mesh.positions.length - segments;
        for (let j = 0; j < segments; ++j) {
          const p = mesh.positions[start + j];
          verify(insideStar(p.x, p.z, radii), tag + " mesh vertex " + j);
        }
      }
    }
  }

  function test_bubble_and_fish_walls_never_leave_the_star() {
    for (const count of counts) {
      for (const depth of depths) {
        const solid = solidFor(count, depth);
        const radii = outline(solid);
        const tag = label(count, depth);
        const bubbles = Bubbles.footprintWalls(solid, 0);
        const volume = Volume.volumeWalls(solid, 60, 4);
        // Every azimuth of the wall the bubbles and the school use, notches
        // included: on the old N-gon walls this leaves the star here.
        for (let j = 0; j < azimuthSteps; ++j) {
          const theta = j * 2 * Math.PI / azimuthSteps;
          const sx = Math.sin(theta);
          const sz = Math.cos(theta);
          const bubbleRadius = wallBoundaryRadius(theta, bubbles);
          const schoolRadius = wallBoundaryRadius(theta, volume);
          verify(insideStar(bubbleRadius * sx, bubbleRadius * sz, radii), tag + " bubble azimuth " + j * 360 / azimuthSteps);
          verify(insideStar(schoolRadius * sx, schoolRadius * sz, radii), tag + " school azimuth " + j * 360 / azimuthSteps);
        }
        compare(bubbles.cylinder, true, tag + " bubbles");
        compare(volume.cylinder, true, tag + " school");
        // Both discs sit inside the notch circle, the closest wall point.
        verify(bubbles.radius < solid.starInner, tag + " bubble radius");
        verify(volume.radius < solid.starInner, tag + " school radius");
      }
    }
  }

  // The disc is the point layout's fix only: Polygon and the folded star keep
  // their N-gon half-planes (which already sit inside the solid).
  function test_folded_star_and_polygon_keep_the_ngon() {
    compare(WallGeo.footprintDisc({}), false);
    compare(WallGeo.footprintDisc({ cylinderActive: true }), true);
    compare(WallGeo.footprintDisc({ globeActive: true }), true);
    compare(WallGeo.footprintDisc({ starPointPanels: true }), true);
    const folded = {
      starPointPanels: false,
      starFolded: true,
      globeActive: false,
      cylinderActive: false,
      wallRadius: 700,
      wallHalfHeight: faceHeight / 2,
      geometryCount: 5,
      faceAzimuth: function () {
        return 0;
      }
    };
    compare(Bubbles.footprintWalls(folded, 0).sides, 5);
    compare(Volume.volumeWalls(folded, 60, 4).sides, 5);
    compare(Water.sheetWalls(folded, 0).sides, 5);
  }
}
