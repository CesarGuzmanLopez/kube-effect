/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/common/geometry/floorGeometry.js" as FloorGeo
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

// Floor plate contract: the plane always sits BELOW the bottom cap plane (a
// coplanar plate z-fights with it) and the plate footprint carries the shape
// FloorMirror reflects (a disc of the closing radius, or the point star's 2N
// polygon), so the reflection never outgrows the mat. The shape -> footprint
// mapping lives in floorGeometry.shapeFootprint and is asserted here against
// the REAL cap meshes, never re-derived in QML.
TestCase {
  name: "FloorGeometry"

  readonly property real faceWidth: 1600
  readonly property real halfHeight: 450
  readonly property var sizes: [100, 150, 300, 600]
  readonly property var distances: [0, 1, 120, 500]

  // Radius of the 6-face drum, also the 6-desktop globe.
  function drumRadius(width) {
    return 6 * width / (2 * Math.PI);
  }

  function maxRadius(geometry) {
    let radius = 0;
    for (const p of geometry.positions) {
      radius = Math.max(radius, Math.hypot(p.x, p.z));
    }
    return radius;
  }

  // Every shipped solid: the shapeFootprint inputs Cube binds, the radius that
  // mapping must answer, the half height and the real cap mesh the mirror
  // reflects (null = the sheet has none).
  function shapes() {
    const foldedTent = Star.starTentDegrees(faceWidth, 5, 20);
    const foldOuter = Star.starOuterRadius(faceWidth, 5, foldedTent);
    const foldCrease = Star.starInnerRadius(faceWidth, 5, foldedTent);
    const foldCorner = Star.starPanelCornerRadius(faceWidth, 5, foldedTent);
    const foldCornerAngle = Star.starPanelCornerAngle(faceWidth, 5, foldedTent);
    const apothem = 0.5 * faceWidth / Math.tan(Math.PI / 6);
    const drum = drumRadius(faceWidth);
    const pointOuter = Star.starPointOuterRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH);
    const pointInner = Star.starPointInnerRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH);
    const globeCapHalf = Globe.globeCapHalfAngle(Constants.DEFAULT_GLOBE_CAP_SHARE);
    const out = [];
    // Polygon: the plate disc carries the cap CORNER radius (the N-gon
    // circumradius), so the real lid can never overhang it.
    out.push({
      name: "polygon",
      footprint: { wallRadius: apothem, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: false, sheet: false },
      expected: Math.hypot(apothem, faceWidth / 2),
      wallHalfHeight: halfHeight,
      cap: Cap.capPolygonGeometry(apothem, faceWidth, 6, halfHeight),
      star: null
    });
    // 1-2 desktop sheet: no caps and no wall; half a face, still a disc.
    out.push({
      name: "sheet",
      footprint: { wallRadius: 0, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: false, sheet: true },
      expected: faceWidth / 2,
      wallHalfHeight: halfHeight,
      cap: null,
      star: null
    });
    // Drum: its lid, rim on the wall columns, on the arc radius.
    out.push({
      name: "cylinder",
      footprint: { wallRadius: drum, faceWidth: faceWidth, cylinderActive: true, globeActive: false, starFolded: false, sheet: false },
      expected: drum,
      wallHalfHeight: halfHeight,
      cap: Cap.capDrumGeometry(drum, faceWidth, 6, Constants.CYLINDER_SEGMENTS, halfHeight),
      star: null
    });
    // Globe: disc on the ball, whose equator is the cap ring radius; the real
    // spherical cap sits inside that disc.
    out.push({
      name: "globe",
      footprint: { wallRadius: drum, faceWidth: faceWidth, cylinderActive: false, globeActive: true, starFolded: false, sheet: false },
      expected: drum,
      wallHalfHeight: drum,
      cap: Globe.globeCapGeometry(drum, globeCapHalf, faceWidth, 6, Globe.globeSegU(6), 4, true),
      star: null
    });
    // Folded star: the gear lid spans the fold ring outer radius.
    out.push({
      name: "star folded",
      footprint: { wallRadius: drum, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: true, starFoldOuter: foldOuter, sheet: false },
      expected: foldOuter,
      wallHalfHeight: halfHeight,
      cap: Cap.capGearGeometry(foldCrease, foldOuter, foldCorner, foldCornerAngle, 5, halfHeight),
      star: null
    });
    // Point star: the plate IS the 2N lid polygon, not a disc.
    out.push({
      name: "star point",
      footprint: { wallRadius: pointOuter, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: false, sheet: false, starPoints: 6, starOuter: pointOuter, starInner: pointInner },
      expected: pointOuter,
      wallHalfHeight: halfHeight,
      cap: Cap.capStarGeometry(pointOuter, pointInner, 6, halfHeight),
      star: { points: 6, outer: pointOuter, inner: pointInner }
    });
    return out;
  }

  function footprintOf(shape) {
    return FloorGeo.shapeFootprint(shape.footprint);
  }

  function profileFor(shape, size, distance) {
    const footprint = footprintOf(shape);
    return FloorGeo.floorProfile({
      wallRadius: footprint.radius,
      sizePercent: size,
      distance: distance,
      wallHalfHeight: shape.wallHalfHeight,
      starPoints: footprint.star !== null ? footprint.star.points : 0,
      starOuter: footprint.star !== null ? footprint.star.outer : 0,
      starInner: footprint.star !== null ? footprint.star.inner : 0
    });
  }

  function test_shape_mapping_answers_the_closing_surface() {
    for (const shape of shapes()) {
      fuzzyCompare(footprintOf(shape).radius, shape.expected, 1e-9, shape.name);
    }
  }

  function test_plane_always_sits_below_the_bottom_cap() {
    for (const shape of shapes()) {
      for (const distance of distances) {
        const profile = profileFor(shape, 150, distance);
        verify(profile.planeY < -shape.wallHalfHeight, shape.name + " plane at/above the cap, d=" + distance);
        // The gap never collapses onto the cap (FloorDistance can be 0).
        verify(-profile.planeY - shape.wallHalfHeight >= FloorGeo.FLOOR_MIN_GAP, shape.name + " plate too close, d=" + distance);
      }
    }
  }

  function test_plate_radius_is_the_closing_surface_for_every_shape() {
    for (const shape of shapes()) {
      const profile = profileFor(shape, 100, 120);
      fuzzyCompare(profile.baseRadius, shape.expected, 1e-9);
      fuzzyCompare(profile.radius, shape.expected, 1e-9);
    }
  }

  function test_no_cap_overhangs_the_minimum_plate() {
    for (const shape of shapes()) {
      if (shape.cap === null) {
        continue;
      }
      const profile = profileFor(shape, 100, 120);
      // Qt.vector3d is float32: a relative rounding of ~1e-5 on the vertex.
      verify(maxRadius(shape.cap) <= profile.radius * (1 + 1e-5), shape.name + " cap overhangs the plate");
    }
  }

  function test_size_scales_the_disc_from_one_radius() {
    for (const shape of shapes()) {
      for (const size of sizes) {
        const profile = profileFor(shape, size, 120);
        fuzzyCompare(profile.radius, profile.baseRadius * size / 100, 1e-9);
      }
    }
  }

  function test_star_plate_follows_the_lid_outline() {
    // The point star's plate carries the SAME 2N polygon as its lid, so the
    // top and the floor follow the walls; every disc shape keeps star = null.
    for (const shape of shapes()) {
      const footprint = footprintOf(shape);
      const profile = profileFor(shape, 100, 120);
      if (shape.star === null) {
        compare(footprint.star, null, shape.name + " must stay a disc");
        compare(profile.star, null, shape.name + " must stay a disc");
        continue;
      }
      verify(profile.star !== null, shape.name + " must be a star");
      compare(profile.star.points, shape.star.points);
      compare(profile.star.radii.length, 2 * shape.star.points);
      const vertices = shape.cap.positions.length - 1;
      compare(vertices, 2 * shape.star.points);
      let index = 1;
      for (let m = 0; m < 2 * shape.star.points; ++m) {
        const p = shape.cap.positions[index++];
        fuzzyCompare(Math.hypot(p.x, p.z), profile.star.radii[m], 0.05);
      }
    }
  }

  function test_globe_without_its_mesh_falls_back_to_the_flat_plate() {
    const apothem = 0.5 * faceWidth / Math.tan(Math.PI / 6);
    const footprint = FloorGeo.shapeFootprint({
      wallRadius: apothem,
      faceWidth: faceWidth,
      cylinderActive: false,
      globeActive: false,
      starFolded: false,
      sheet: false
    });
    // Flat solid: the polygon cap-corner plate, never the ball disc.
    fuzzyCompare(footprint.radius, Math.hypot(apothem, faceWidth / 2), 1e-9);
    compare(footprint.star, null);
    const profile = FloorGeo.floorProfile({
      wallRadius: footprint.radius,
      sizePercent: 100,
      distance: 120,
      wallHalfHeight: halfHeight
    });
    verify(profile.planeY < -halfHeight, "flat plane under the lid");
    // The flat lid over the same apothem stays inside the plate.
    const lid = Cap.capPolygonGeometry(apothem, faceWidth, 6, halfHeight);
    verify(maxRadius(lid) <= profile.radius * (1 + 1e-5), "flat lid overhangs the fallback plate");
  }

  function test_degenerate_inputs_stay_finite() {
    const profile = FloorGeo.floorProfile(null);
    compare(profile.planeY, -FloorGeo.FLOOR_MIN_GAP);
    compare(profile.radius, 0);
    const footprint = FloorGeo.shapeFootprint(null);
    compare(footprint.radius, 0);
    compare(footprint.star, null);
    // A zero/NaN distance still leaves the minimum gap.
    compare(FloorGeo.floorGap(0), FloorGeo.FLOOR_MIN_GAP);
    compare(FloorGeo.floorGap(NaN), FloorGeo.FLOOR_MIN_GAP);
    compare(FloorGeo.floorGap(1000), 500);
    compare(FloorGeo.floorPlaneY(0, 0), -FloorGeo.FLOOR_MIN_GAP);
  }
}
