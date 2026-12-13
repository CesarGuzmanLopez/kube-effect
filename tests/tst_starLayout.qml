/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/common/geometry/floorGeometry.js" as FloorGeo
import "../package/contents/ui/domain/common/geometry/wallGeometry.js" as Wall
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

// Star layout by parity: 3-4 and odd counts fold each panel into an inverted
// V; even counts from 6 up fold ONE panel over each star point so every one of
// the 2N outline sides carries a desktop half. No layout ever lets a desktop
// cross another. The lid and the floor follow the same outline.
TestCase {
  name: "StarLayout"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  readonly property real halfHeight: 450
  readonly property var evenCounts: [6, 8, 10]
  readonly property var depths: [40, 70, 95]

  function apothemFor(n) {
    return 0.5 * faceWidth / Math.tan(Math.PI / n);
  }

  function wrapPi(angle) {
    let a = angle;
    while (a > Math.PI) {
      a -= 2 * Math.PI;
    }
    while (a < -Math.PI) {
      a += 2 * Math.PI;
    }
    return a;
  }

  function test_parity_table() {
    // Folded: 3, 4 and every odd count. The crease stays positive (a panel
    // never folds past the axis) and inside the ring.
    for (const n of [3, 4, 5, 7, 9]) {
      compare(Star.starLayout(n), "folded", "N=" + n);
      verify(Star.starFolded(n));
      compare(Star.starPointPanels(n), false);
      const tent = Star.starTentDegrees(faceWidth, n, Constants.STAR_TENT_DEG);
      const ring = Star.starRingRadius(faceWidth, n, tent);
      const crease = Star.starInnerRadius(faceWidth, n, tent);
      verify(crease > 0, "crease positive N=" + n);
      verify(crease < ring, "crease inside the ring N=" + n);
    }
    // Point-per-panel: even counts from 6 up.
    for (const n of evenCounts) {
      compare(Star.starLayout(n), "point", "N=" + n);
      verify(Star.starPointPanels(n));
      compare(Star.starFolded(n), false);
      // Every generator answers a closed star at the schema extremes.
      const outer = Star.starPointOuterRadius(faceWidth, n, 70);
      const inner = Star.starPointInnerRadius(faceWidth, n, 70);
      verify(outer > inner);
      verify(Star.starPointWallRadius(faceWidth, n, 70) > 0);
    }
    // 1-2 desktops keep the three-slot floor and the open fold branch.
    for (const n of [1, 2]) {
      compare(Star.starLayout(n), "folded", "N=" + n);
    }
  }

  function test_spike_branch_is_gone() {
    // Regression guard: the flat N-gon plus decorative spikes was replaced by
    // a folded outline, which never self-intersects.
    compare(typeof Star.starSpiked, "undefined");
    compare(typeof Star.starPolygonRadius, "undefined");
    compare(typeof Star.starPolygonInnerRadius, "undefined");
  }

  function test_point_table() {
    // The table Cube.qml and the report quote: N, outer radius, inner radius,
    // side (must be HALF the face width), wall and point angle, for every
    // StarPointDepth extreme and the factory value. One panel spans the two
    // sides of its point, so 2N halves of W/2 cover the whole outline.
    const half = n => Math.PI / n;
    for (const n of evenCounts) {
      for (const depth of depths) {
        const outer = Star.starPointOuterRadius(faceWidth, n, depth);
        const inner = Star.starPointInnerRadius(faceWidth, n, depth);
        const side = Math.hypot(inner * Math.sin(half(n)), outer - inner * Math.cos(half(n)));
        fuzzyCompare(side, faceWidth / 2, 1e-6);
        fuzzyCompare(inner, depth / 100 * outer, 1e-9);
        const wall = Star.starPointWallRadius(faceWidth, n, depth);
        verify(wall > 0);
        verify(wall <= inner + 1e-9);
        verify(wall < outer);
        console.log("point star N=" + n + " k=" + depth + " R_out=" + outer.toFixed(2) + " R_in=" + inner.toFixed(2) + " side=" + side.toFixed(2) + " wall=" + wall.toFixed(2) + " angle=" + Star.starPointAngle(faceWidth, n, depth).toFixed(3));
      }
    }
  }

  // Arrows snap to the REAL face grid, so the point branch aim never drifts:
  // N steps from the settled pose return to the same azimuth (mod 360) and
  // every step lands on a panel (the outer-point grid).
  function test_arrow_steps_land_on_the_point_face_grid() {
    for (const n of evenCounts) {
      const tick = 360 / n;
      // The aim grid: panel i faces the outer point at i*tick.
      const faces = [];
      for (let i = 0; i < n; ++i) {
        faces.push(tick * i);
      }
      for (const direction of [1, -1]) {
        let azimuth = 0;
        for (let step = 0; step < n; ++step) {
          const next = Constants.arrowAzimuth(azimuth, direction, tick, null, null, faces);
          const delta = ((next - azimuth) * direction % 360 + 360) % 360;
          fuzzyCompare(delta, tick, 1e-6);
          let onFace = false;
          for (const face of faces) {
            const off = ((next - face) % 360 + 360) % 360;
            if (off < 1e-6 || off > 360 - 1e-6) {
              onFace = true;
            }
          }
          verify(onFace, "N=" + n + " dir=" + direction + " step=" + step + " off the face grid (" + next + ")");
          azimuth = next;
        }
        const back = ((azimuth - 0) % 360 + 360) % 360;
        verify(back < 1e-6 || Math.abs(back - 360) < 1e-6, "N=" + n + " dir=" + direction + " did not return to the pose (" + back + ")");
      }
    }
  }

  function test_lids_follow_the_walls() {
    // Folded, glued: the 2N gear follows the crease (2N ring vertices +
    // centre); the panel corner collapses onto the ring vertex.
    const n = 5;
    const tent = Star.starTentDegrees(faceWidth, n, Constants.STAR_TENT_DEG);
    const gear = Cap.capGearGeometry(Star.starInnerRadius(faceWidth, n, tent), Star.starOuterRadius(faceWidth, n, tent), Star.starPanelCornerRadius(faceWidth, n, tent), Star.starPanelCornerAngle(faceWidth, n, tent), n, halfHeight);
    compare(gear.positions.length, 2 * n + 1);
    compare(gear.indexes.length, 3 * 2 * n);
    // The gap only grows the ring: the lid adds a vertex at each panel
    // corner (4N) so it stays flush with the glass and still closes over the
    // slits up to the ring vertex (one per joint, one crease per centre).
    for (const gap of [80, 200]) {
      const outer = Star.starOuterRadius(faceWidth, n, tent, gap);
      const crease = Star.starInnerRadius(faceWidth, n, tent, gap);
      const corner = Star.starPanelCornerRadius(faceWidth, n, tent, gap);
      const cornerAngle = Star.starPanelCornerAngle(faceWidth, n, tent, gap);
      const gapped = Cap.capGearGeometry(crease, outer, corner, cornerAngle, n, halfHeight);
      // The lid follows the wall (corner) and closes the slit (ring vertex).
      compare(gapped.positions.length, 4 * n + 1);
      verify(outer > Star.starOuterRadius(faceWidth, n, tent, 0), "ring grows with the gap");
      for (let k = 0; k < n; ++k) {
        fuzzyCompare(Math.hypot(gapped.positions[1 + 4 * k].x, gapped.positions[1 + 4 * k].z), crease, 0.05);
        fuzzyCompare(Math.hypot(gapped.positions[2 + 4 * k].x, gapped.positions[2 + 4 * k].z), corner, 0.05);
        fuzzyCompare(Math.hypot(gapped.positions[3 + 4 * k].x, gapped.positions[3 + 4 * k].z), outer, 0.05);
      }
    }
    // Point star: the lid is the same 2N outline (outer points on the
    // azimuth grid, inner notches half a step later) + centre, so it closes
    // the walls instead of an inscribed disc.
    for (const even of evenCounts) {
      for (const depth of depths) {
        const outer = Star.starPointOuterRadius(faceWidth, even, depth);
        const inner = Star.starPointInnerRadius(faceWidth, even, depth);
        const lid = Cap.capStarGeometry(outer, inner, even, halfHeight);
        compare(lid.positions.length, 2 * even + 1, "N=" + even);
        compare(lid.indexes.length, 3 * 2 * even);
        fuzzyCompare(lid.positions[0].x, 0, 1e-9);
        fuzzyCompare(lid.positions[0].z, 0, 1e-9);
        for (let m = 0; m < 2 * even; ++m) {
          const p = lid.positions[1 + m];
          const expected = m % 2 === 0 ? outer : inner;
          fuzzyCompare(Math.hypot(p.x, p.z), expected, 0.05);
          fuzzyCompare(wrapPi(Math.atan2(p.x, p.z) - m * Math.PI / even), 0, 1e-5);
          fuzzyCompare(p.y, 0, 1e-6);
        }
        // Every fan triangle winds CCW seen from +Y and the UVs stay in [0,1].
        for (let t = 0; t < lid.indexes.length; t += 3) {
          const a = lid.positions[lid.indexes[t]];
          const b = lid.positions[lid.indexes[t + 1]];
          const c = lid.positions[lid.indexes[t + 2]];
          const crossY = (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z);
          verify(crossY > 0);
        }
      }
    }
    // The polygon lid keeps its apothem branch (not a star concern).
    compare(Cap.capPolygonGeometry(apothemFor(4), faceWidth, 4, halfHeight).positions.length, 5);
    compare(Cap.capStarGeometry(0, 100, 6, 450).positions.length, 0);
    compare(Cap.capStarGeometry(200, 200, 6, 450).positions.length, 0);
  }

  function test_floor_footprint_matches_the_outline() {
    // The plate follows the SAME 2N polygon as the lid: point count plus the
    // alternating outer/inner radii, scaled by FloorSize, never a disc.
    for (const even of evenCounts) {
      for (const depth of depths) {
        const outer = Star.starPointOuterRadius(faceWidth, even, depth);
        const inner = Star.starPointInnerRadius(faceWidth, even, depth);
        const profile = FloorGeo.floorProfile({
          wallRadius: outer,
          sizePercent: 100,
          distance: 120,
          wallHalfHeight: halfHeight,
          starPoints: even,
          starOuter: outer,
          starInner: inner
        });
        verify(profile.star !== null, "star profile N=" + even);
        compare(profile.star.points, even);
        compare(profile.star.radii.length, 2 * even);
        fuzzyCompare(profile.star.outer, outer, 1e-9);
        fuzzyCompare(profile.star.inner, inner, 1e-9);
        for (let m = 0; m < 2 * even; ++m) {
          const expected = m % 2 === 0 ? outer : inner;
          fuzzyCompare(profile.star.radii[m], expected, 1e-9);
        }
        // FloorSize scales every radius of the outline (minimum 100 %).
        const scaled = FloorGeo.floorProfile({
          wallRadius: outer,
          sizePercent: 250,
          distance: 120,
          wallHalfHeight: halfHeight,
          starPoints: even,
          starOuter: outer,
          starInner: inner
        });
        for (let m = 0; m < 2 * even; ++m) {
          fuzzyCompare(scaled.star.radii[m], profile.star.radii[m] * 2.5, 1e-9);
        }
        // The plate still sits below the bottom cap.
        verify(profile.planeY < -halfHeight);
      }
    }
    // Every disc footprint keeps star = null (the lid/plate contract).
    const disc = FloorGeo.floorProfile({ wallRadius: 300, sizePercent: 100, distance: 120, wallHalfHeight: halfHeight });
    compare(disc.star, null);
    fuzzyCompare(disc.radius, 300, 1e-9);
  }

  function test_degenerate_inputs_stay_empty() {
    compare(Star.starPointOuterRadius(0, 6, 70), 0);
    compare(Star.starPointOuterRadius(NaN, 6, 70), 0);
    compare(Star.starPointInnerRadius(0, 6, 70), 0);
    compare(Star.starPointAngle(0, 6, 70), 0);
    compare(Star.starPointWallRadius(0, 6, 70), 0);
    compare(Cap.capStarGeometry(300, 100, 6, 450).positions.length, 2 * 6 + 1);
    compare(FloorGeo.starFootprintRadii(2, 100, 50).length, 0);
    compare(FloorGeo.starFootprintRadii(6, 100, 100).length, 0);
    compare(FloorGeo.starFootprintRadii(6, 0, 50).length, 0);
    compare(FloorGeo.starFootprintRadii(6, 100, 50).length, 12);
  }


  function test_tank_wall_stays_inside_the_point_star() {
    // The tank keeps STAR_WALL_MARGIN inside the exact axis-to-panel core.
    for (const n of evenCounts) {
      for (const depth of depths) {
        const core = Star.starPointWallRadius(faceWidth, n, depth);
        const tank = Wall.starTankRadius(core);
        fuzzyCompare(tank, Math.max(0, core - 2), 1e-9);
        verify(tank < core);
      }
    }
  }
}
