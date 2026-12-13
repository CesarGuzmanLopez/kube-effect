/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/common/geometry/floorGeometry.js" as FloorGeo
import "../package/contents/ui/domain/aquarium/atlantisSubstrate.js" as Sub
import "../package/contents/ui/domain/interior/starGeometry.js" as Star
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe
import "../package/contents/ui/domain/interior/capGeometry.js" as CapGeo

// Tank floor contract (aquarium sand + Christmas snow ground): the footprint
// comes from floorGeometry.tankFootprint, the SAME mapping the floor plate
// reads. BOTH star layouts carry their 2N outline (the point star's lid and
// the folded star's gear), the drum and the globe stay discs (the globe on
// its equatorial band, never the ball radius), and the static relief never
// leaves the footprint.
TestCase {
  name: "SeabedFootprint"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  readonly property real halfHeight: 450

  function drumRadius(width) {
    return 6 * width / (2 * Math.PI);
  }

  function shapes() {
    const slots = 5;
    const tent = Star.starTentDegrees(faceWidth, slots, 20);
    const foldOuter = Star.starOuterRadius(faceWidth, slots, tent);
    const foldCrease = Star.starInnerRadius(faceWidth, slots, tent);
    const apothem = 0.5 * faceWidth / Math.tan(Math.PI / 6);
    const drum = drumRadius(faceWidth);
    const pointOuter = Star.starPointOuterRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH);
    const pointInner = Star.starPointInnerRadius(faceWidth, 6, Constants.DEFAULT_STAR_POINT_DEPTH);
    const band = Globe.globeBandRadius(drum);
    const out = [];
    out.push({
      name: "polygon",
      inputs: { wallRadius: apothem, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: false, sheet: false },
      radius: Math.hypot(apothem, faceWidth / 2),
      star: null,
      plateStar: null
    });
    out.push({
      name: "drum",
      inputs: { wallRadius: drum, faceWidth: faceWidth, cylinderActive: true, globeActive: false, starFolded: false, sheet: false },
      radius: drum,
      star: null,
      plateStar: null
    });
    out.push({
      name: "globe",
      inputs: { wallRadius: drum, globeFloorRadius: band, faceWidth: faceWidth, cylinderActive: false, globeActive: true, starFolded: false, sheet: false },
      // The band disc is inset (GLOBE_TANK_INSET): a flat rim on the ideal
      // sphere pokes out through the tessellated lune band.
      radius: band * FloorGeo.GLOBE_TANK_INSET,
      star: null,
      plateStar: null
    });
    out.push({
      name: "star folded",
      inputs: { wallRadius: drum, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: true, starFoldOuter: foldOuter, starFoldInner: foldCrease, starPoints: slots, sheet: false },
      radius: foldOuter,
      star: { points: slots, outer: foldOuter, inner: foldCrease, phase: 1 },
      // The floor plate keeps its disc on the folded star (the gear plate
      // is the mat's own footprint, not the tank floor).
      plateStar: null
    });
    out.push({
      name: "star point",
      inputs: { wallRadius: pointOuter, faceWidth: faceWidth, cylinderActive: false, globeActive: false, starFolded: false, sheet: false, starPoints: 6, starOuter: pointOuter, starInner: pointInner },
      radius: pointOuter,
      star: { points: 6, outer: pointOuter, inner: pointInner, phase: 0 },
      plateStar: { points: 6, outer: pointOuter, inner: pointInner, phase: 0 }
    });
    return out;
  }

  function test_tank_footprint_is_the_plate_footprint() {
    for (const shape of shapes()) {
      const tank = FloorGeo.tankFootprint(shape.inputs);
      const plate = FloorGeo.shapeFootprint(shape.inputs);
      fuzzyCompare(tank.radius, shape.radius, 1e-9, shape.name);
      if (shape.name === "globe") {
        // The tank floor is the band disc; the plate disc below the ball is
        // the ball radius, so they differ BY DESIGN.
        fuzzyCompare(plate.radius, drumRadius(faceWidth), 1e-9, "globe plate");
      } else {
        fuzzyCompare(tank.radius, plate.radius, 1e-9, shape.name + " tank/plate radius");
      }
      if (shape.star === null) {
        compare(tank.star, null, shape.name + " must stay a disc");
      } else {
        verify(tank.star !== null, shape.name + " must carry the star outline");
        compare(tank.star.points, shape.star.points, shape.name + " points");
        fuzzyCompare(tank.star.outer, shape.star.outer, 1e-9, shape.name + " outer");
        fuzzyCompare(tank.star.inner, shape.star.inner, 1e-9, shape.name + " inner");
        compare(tank.star.phase, shape.star.phase, shape.name + " phase");
      }
      if (shape.plateStar === null) {
        compare(plate.star, null, shape.name + " plate stays a disc");
      } else {
        verify(plate.star !== null, shape.name + " plate carries the outline");
        compare(plate.star.points, shape.plateStar.points);
        fuzzyCompare(plate.star.outer, shape.plateStar.outer, 1e-9);
        fuzzyCompare(plate.star.inner, shape.plateStar.inner, 1e-9);
      }
    }
  }

  function test_star_substrate_has_2n_boundary_vertices() {
    for (const phase of [0, 1]) {
      const star = { points: 6, outer: 900, inner: 630, phase: phase };
      const radii = FloorGeo.starFootprintRadii(star.points, star.outer, star.inner, star.phase);
      compare(radii.length, 12, "2N radii phase " + phase);
      const outline = Sub.starOutline(star);
      compare(outline.length, 12);
      for (let m = 0; m < outline.length; ++m) {
        const expected = (m + phase) % 2 === 0 ? star.outer : star.inner;
        const angle = m * Math.PI / star.points;
        fuzzyCompare(outline[m].radius, expected, 1e-9);
        fuzzyCompare(outline[m].radius, radii[m], 1e-9);
        fuzzyCompare(Math.hypot(outline[m].x, outline[m].z), expected, 1e-9);
        fuzzyCompare(outline[m].x, expected * Math.sin(angle), 1e-9);
        fuzzyCompare(outline[m].z, expected * Math.cos(angle), 1e-9);
        // The radial boundary through each vertex answers its own radius.
        fuzzyCompare(Sub.starBoundaryRadius(Math.sin(angle), Math.cos(angle), radii), expected, 1e-6);
      }
    }
  }

  function test_star_substrate_boundary_is_the_footprint_polygon() {
    for (const layout of [{ name: "point", phase: 0 }, { name: "folded gear", phase: 1 }]) {
      const star = { points: 6, outer: 900, inner: 630, phase: layout.phase };
      const radii = FloorGeo.starFootprintRadii(star.points, star.outer, star.inner, star.phase);
      const rows = 8;
      const g = Sub.substrateGeometry(star.outer, rows, halfHeight, 7, 6, 0, false, star);
      // Centre + rings of EXACTLY 2N vertices: the boundary is the polygon.
      compare(g.positions.length, 1 + rows * radii.length, layout.name);
      compare(g.normals.length, g.positions.length);
      compare(g.uvs.length, g.positions.length);
      compare(g.indexes.length % 3, 0);
      for (const index of g.indexes) {
        verify(index >= 0 && index < g.positions.length);
      }
      // Boundary ring: 2N vertices at the footprint radii, alternating.
      const boundaryStart = 1 + (rows - 1) * radii.length;
      for (let m = 0; m < radii.length; ++m) {
        const p = g.positions[boundaryStart + m];
        const expected = radii[m];
        // Qt.vector3d is float32: allow its ~1e-4 px rounding.
        fuzzyCompare(Math.hypot(p.x, p.z), expected, 0.01, layout.name + " boundary vertex " + m);
        const angle = m * 2 * Math.PI / radii.length;
        fuzzyCompare(p.x, expected * Math.sin(angle), 0.02);
        fuzzyCompare(p.z, expected * Math.cos(angle), 0.02);
      }
      // No vertex and no triangle leaves the footprint.
      let reached = 0;
      for (const p of g.positions) {
        const bound = Sub.starBoundaryRadius(p.x, p.z, radii);
        const rho = Math.hypot(p.x, p.z);
        verify(rho <= bound + 0.02, layout.name + " relief leaves the star footprint");
        reached = Math.max(reached, rho);
        verify(Number.isFinite(p.y) && p.y <= 20);
      }
      fuzzyCompare(reached, star.outer, 0.02, layout.name + " reaches the outer points");
      for (let t = 0; t < g.indexes.length; t += 3) {
        let cx = 0;
        let cz = 0;
        for (let k = 0; k < 3; ++k) {
          const p = g.positions[g.indexes[t + k]];
          cx += p.x / 3;
          cz += p.z / 3;
        }
        verify(Math.hypot(cx, cz) <= Sub.starBoundaryRadius(cx, cz, radii) + 0.02, layout.name + " triangle centroid outside");
      }
      for (const uv of g.uvs) {
        verify(uv.x >= -1e-9 && uv.x <= 1 + 1e-9 && uv.y >= -1e-9 && uv.y <= 1 + 1e-9);
      }
    }
  }

  function test_star_footprint_matches_the_cap_outline() {
    const N = 6;
    const outer = 900;
    const inner = 630;
    // Point star lid: an OUTER point on +Z (phase 0).
    const capStar = CapGeo.capStarGeometry(outer, inner, N, 450);
    const pointOutline = Sub.starOutline({ points: N, outer: outer, inner: inner, phase: 0 });
    compare(pointOutline.length, 2 * N);
    for (let i = 0; i < pointOutline.length; ++i) {
      const p = capStar.positions[i + 1];
      fuzzyCompare(p.x, pointOutline[i].x, 0.01, "cap star x " + i);
      fuzzyCompare(p.z, pointOutline[i].z, 0.01, "cap star z " + i);
    }
    // Folded star gear: the crease (inner radius) on the panel azimuth.
    // Glued ring: the panel corner IS the ring vertex, so the lid is the 2N
    // gear the tank polygon follows (with a gap the lid adds the corner).
    const capGear = CapGeo.capGearGeometry(inner, outer, outer, Math.PI / N, N, 450);
    const gearOutline = Sub.starOutline({ points: N, outer: outer, inner: inner, phase: 1 });
    compare(gearOutline.length, 2 * N);
    for (let i = 0; i < gearOutline.length; ++i) {
      const p = capGear.positions[i + 1];
      fuzzyCompare(p.x, gearOutline[i].x, 0.01, "cap gear x " + i);
      fuzzyCompare(p.z, gearOutline[i].z, 0.01, "cap gear z " + i);
    }
  }

  function test_disc_and_polygon_keep_their_clip() {
    const disc = Sub.substrateGeometry(200, 6, 100, 1, 4, 0, true, null);
    for (const p of disc.positions) {
      verify(Math.hypot(p.x, p.z) <= 200 + 0.01, "disc sand leaves the drum");
    }
    const sides = 6;
    const apothem = 200 * Math.cos(Math.PI / sides);
    const poly = Sub.substrateGeometry(200, 6, 100, 1, sides, 0, false, null);
    for (const p of poly.positions) {
      for (let k = 0; k < sides; ++k) {
        const az = k * 360 / sides * Math.PI / 180;
        verify(p.x * Math.sin(az) + p.z * Math.cos(az) <= apothem + 0.01, "polygon sand leaves the N-gon");
      }
    }
  }

  // The globe tank floor is a FLAT disc inside a chord-mesh ball, so its rim
  // must stay strictly under the glass at every ball size and cap share: the
  // sphere circle at the floor (globeBandRadius) is the hard limit and the
  // footprint keeps a margin under it.
  function test_globe_floor_disc_stays_inside_the_glass() {
    const shares = [0, 35, 90];
    const balls = [300, 450, 800, 1600, 2500];
    for (const ball of balls) {
      const circle = Globe.globeBandRadius(ball);
      const planeY = Globe.globeBandY(ball);
      const tank = FloorGeo.tankFootprint({
        wallRadius: ball,
        globeFloorRadius: circle,
        faceWidth: faceWidth,
        cylinderActive: false,
        globeActive: true,
        starFolded: false,
        sheet: false
      });
      const tag = "globe ball " + ball;
      compare(tank.star, null, tag + " stays a disc");
      verify(tank.radius < circle, tag + " footprint inset below its floor circle");
      fuzzyCompare(tank.radius, circle * FloorGeo.GLOBE_TANK_INSET, 1e-9, tag + " inset radius");
      verify(tank.radius > 0.95 * circle, tag + " still fills the band");
      // The mesh the sand/snow drawings build on that footprint.
      const g = Sub.substrateGeometry(tank.radius, 16, circle, 11, 4, 0, true, null);
      for (const share of shares) {
        // The cap share only decides which sphere patch closes the glass ABOVE
        // the floor; the floor circle, and so this disc, is the same.
        verify(Globe.globeBandHalfHeight(ball, share) > 0, tag + " band height share " + share);
        for (let a = 0; a < 72; ++a) {
          const angle = a * Math.PI / 36;
          const x = Math.sin(angle) * tank.radius;
          const z = Math.cos(angle) * tank.radius;
          verify(Math.hypot(x, planeY, z) < ball, tag + " rim crosses the ball, share " + share);
        }
        for (const p of g.positions) {
          const rho = Math.hypot(p.x, p.z);
          // Qt.vector3d is float32: allow its ~1e-4 px rounding.
          verify(rho <= tank.radius + 0.01, tag + " sand leaves the footprint, share " + share);
          verify(Math.hypot(p.x, planeY + p.y, p.z) < ball, tag + " sand crosses the ball, share " + share);
        }
      }
      // The relief still reaches the inset rim instead of hiding inside it.
      let reached = 0;
      for (const p of g.positions) {
        reached = Math.max(reached, Math.hypot(p.x, p.z));
      }
      fuzzyCompare(reached, tank.radius, 0.01, tag + " sand reaches the rim");
    }
  }

  function test_degenerate_footprint_inputs() {
    const tank = FloorGeo.tankFootprint(null);
    compare(tank.radius, 0);
    compare(tank.star, null);
    compare(Sub.starOutline(null).length, 0);
    compare(Sub.starBoundaryRadius(1, 1, []), 0);
    // A folded star without a valid gear falls back to the plate footprint.
    const fallback = FloorGeo.tankFootprint({
      starFolded: true,
      starPoints: 5,
      starFoldOuter: 700,
      starFoldInner: 0
    });
    compare(fallback.star, null);
    fuzzyCompare(fallback.radius, 700, 1e-9);
    compare(FloorGeo.starFootprintRadii(6, 900, 900, 0).length, 0);
    compare(FloorGeo.starFootprintRadii(2, 900, 630, 0).length, 0);
  }
}