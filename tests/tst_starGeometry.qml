// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

TestCase {
  name: "StarGeometry"

  readonly property real faceWidth: 1600
  readonly property real faceHeight: 900
  readonly property var evenCounts: [6, 8, 10]
  readonly property var depths: [40, 70, 95]

  // Rotation about +Y, the placement convention of Cube/CubeFace.
  function rotY(x, z, degrees) {
    const a = degrees * Math.PI / 180;
    return { x: x * Math.cos(a) + z * Math.sin(a), z: -x * Math.sin(a) + z * Math.cos(a) };
  }

  // Outline vertex m of the 2N-point star: even m is an outer point, odd m an
  // inner notch, all on the half-step azimuth grid.
  function outlineVertex(m, n, outer, inner) {
    const alpha = m * Math.PI / n;
    const r = m % 2 === 0 ? outer : inner;
    return { x: r * Math.sin(alpha), z: r * Math.cos(alpha) };
  }

  // World plan point of one panel geometry vertex (node at the outer point,
  // turned to the panel azimuth).
  function worldPoint(p, azimuthDeg, radius) {
    const q = rotY(p.x, p.z, azimuthDeg);
    return { x: q.x + radius * Math.sin(azimuthDeg * Math.PI / 180), z: q.z + radius * Math.cos(azimuthDeg * Math.PI / 180) };
  }

  function test_panel_is_an_inverted_v() {
    var g = Star.starPanelGeometry(1600, 900, 30);
    compare(g.positions.length, 8);
    compare(g.uvs.length, 8);
    compare(g.indexes.length, 12);
    var depth = Star.starCreaseDepth(1600, 30);
    fuzzyCompare(depth, 800 * Math.sin(30 * Math.PI / 180), 1e-6);
    // Crease (centre column) behind the plane, outer edge ON the plane.
    fuzzyCompare(g.positions[0].z, -depth, 1e-4);
    fuzzyCompare(g.positions[1].z, 0, 1e-6);
    fuzzyCompare(Math.abs(g.positions[1].x), 800 * Math.cos(30 * Math.PI / 180), 1e-4);
    // UV: crease 0.5, ends 0 and 1.
    compare(g.uvs[0].x, 0.5);
    compare(g.uvs[1].x, 0);
    compare(g.uvs[4].x, 0.5);
    compare(g.uvs[5].x, 1);
    for (var h = 0; h < 2; ++h) {
      var base = h * 4;
      var p0 = g.positions[g.indexes[base]];
      var p1 = g.positions[g.indexes[base + 1]];
      var p2 = g.positions[g.indexes[base + 2]];
      var e1 = Qt.vector3d(p1.x - p0.x, p1.y - p0.y, p1.z - p0.z);
      var e2 = Qt.vector3d(p2.x - p0.x, p2.y - p0.y, p2.z - p0.z);
      var cr = Qt.vector3d(e1.y * e2.z - e1.z * e2.y, e1.z * e2.x - e1.x * e2.z, e1.x * e2.y - e1.y * e2.x);
      var nn = g.normals[g.indexes[base]];
      verify(cr.x * nn.x + cr.y * nn.y + cr.z * nn.z > 0);
    }
    compare(Star.starPanelGeometry(0, 900, 30).positions.length, 0);
  }

  // Corner of a folded panel in the solid frame: the node sits on the ring
  // APOTHEM along its slot azimuth and the outer edge lies on the panel plane
  // (local z = 0) at +/- half its folded width.
  function panelCorner(index, slots, side) {
    var tent = Star.starTentDegrees(1600, slots, 30);
    var apothem = Star.starRingRadius(1600, slots, tent);
    var x = side * 0.5 * 1600 * Math.cos(tent * Math.PI / 180);
    var angle = 2 * Math.PI * index / slots;
    return {
      x: apothem * Math.sin(angle) + x * Math.cos(angle),
      z: apothem * Math.cos(angle) - x * Math.sin(angle)
    };
  }

  function test_ring_closes_on_the_folded_counts() {
    // The node sits on the APOTHEM of the ring N-gon, so each panel's outer
    // corners coincide with the N-gon vertices and the ring closes. Only the
    // folded layout (3-4 and odd counts, plus the 3-slot floor) uses this
    // geometry; even counts from 6 up fold one panel per star point.
    for (var n = 1; n <= 10; ++n) {
      if (!Star.starFolded(n)) {
        continue;
      }
      var slots = Math.max(3, n);
      var tent = Star.starTentDegrees(1600, n, 30);
      var apothem = Star.starRingRadius(1600, n, tent);
      fuzzyCompare(apothem, 1600 * Math.cos(tent * Math.PI / 180) / (2 * Math.tan(Math.PI / slots)), 1e-6);
      var outer = Star.starOuterRadius(1600, n, tent);
      fuzzyCompare(outer, apothem / Math.cos(Math.PI / slots), 1e-6);
      verify(Star.starInnerRadius(1600, n, tent) < apothem);
      // Panel i's +x corner IS panel i+1's -x corner: same point, same
      // radius, no wedge between panels.
      for (var i = 0; i < slots; ++i) {
        var right = panelCorner(i, slots, 1);
        var nextLeft = panelCorner((i + 1) % slots, slots, -1);
        fuzzyCompare(right.x, nextLeft.x, 1e-6);
        fuzzyCompare(right.z, nextLeft.z, 1e-6);
        fuzzyCompare(Math.hypot(right.x, right.z), outer, 1e-6);
      }
    }
  }

  function test_configured_tent_is_capped_at_twenty_degrees() {
    // STAR_TENT_DEG is the fold ceiling of the inverted-V branch; the 30 %-of
    // the-ring rule can only lower it (N=3: ~9.8 deg, N=4: ~16.7 deg).
    compare(Constants.STAR_TENT_DEG, 20);
    for (var n = 3; n <= 10; ++n) {
      verify(Star.starTentDegrees(1600, n, Constants.STAR_TENT_DEG) <= 20 + 1e-9, "n=" + n);
    }
    verify(Star.starTentDegrees(1600, 3, Constants.STAR_TENT_DEG) < 10);
    verify(Star.starTentDegrees(1600, 4, Constants.STAR_TENT_DEG) < 20);
  }

  function test_tent_shrinks_with_few_desktops() {
    // The 30 %-of-the-apothem cap holds: N=3 shrinks hardest, 6+ keeps the
    // full angle.
    verify(Star.starTentDegrees(1600, 3, 30) < Star.starTentDegrees(1600, 4, 30));
    verify(Star.starTentDegrees(1600, 4, 30) < 30);
    fuzzyCompare(Star.starTentDegrees(1600, 8, 30), 30, 1e-9);
    compare(Star.starTentDegrees(0, 4, 30), 0);
    // The crease depth is exactly 30 % of the apothem it reaches.
    var tent = Star.starTentDegrees(1600, 3, 30);
    fuzzyCompare(Star.starCreaseDepth(1600, tent), 0.3 * Star.starRingRadius(1600, 3, tent), 1e-6);
    compare(Star.starOuterRadius(0, 3, tent), 0);
  }

  // One desktop folded over a star point: the crease (outer point) runs along
  // local x = 0, z = 0 and each half is a flat W/2 x H rectangle ending on the
  // inner vertex of its side.
  function test_point_panel_is_one_desktop() {
    for (var n of evenCounts) {
      for (var depth of depths) {
        var phi = Star.starPointAngle(1600, n, depth);
        var g = Star.starPointPanelGeometry(1600, 900, phi);
        compare(g.positions.length, 8);
        compare(g.uvs.length, 8);
        compare(g.indexes.length, 12);
        var half = phi * Math.PI / 360;
        var spanX = 800 * Math.sin(half);
        var spanZ = 800 * Math.cos(half);
        // Crease column on the node origin; both halves share it.
        fuzzyCompare(g.positions[0].x, 0, 1e-4);
        fuzzyCompare(g.positions[0].z, 0, 1e-4);
        fuzzyCompare(g.positions[4].x, 0, 1e-4);
        fuzzyCompare(g.positions[4].z, 0, 1e-4);
        // Ends at the inner-vertex side: z = -spanZ, x = +/-spanX.
        for (var h = 0; h < 2; ++h) {
          var sign = h === 0 ? -1 : 1;
          var end = g.positions[1 + 4 * h];
          fuzzyCompare(end.x, sign * spanX, 0.01);
          fuzzyCompare(end.z, -spanZ, 0.01);
          // The surface width of each half is exactly W/2.
          fuzzyCompare(Math.hypot(g.positions[4 * h].x - end.x, g.positions[4 * h].z - end.z), 800, 0.01);
          // Flat half: the four corners lie on one plane and the stored
          // normal is perpendicular to both in-plane edges (and outwards).
          var t0 = g.positions[g.indexes[6 * h]];
          var t1 = g.positions[g.indexes[6 * h + 1]];
          var t2 = g.positions[g.indexes[6 * h + 2]];
          var e1 = { x: t1.x - t0.x, y: t1.y - t0.y, z: t1.z - t0.z };
          var e2 = { x: t2.x - t0.x, y: t2.y - t0.y, z: t2.z - t0.z };
          var cr = { x: e1.y * e2.z - e1.z * e2.y, y: e1.z * e2.x - e1.x * e2.z, z: e1.x * e2.y - e1.y * e2.x };
          var nn = g.normals[4 * h];
          verify(cr.x * nn.x + cr.y * nn.y + cr.z * nn.z > 0, "CCW from outside N=" + n);
          // The second triangle of the half uses the same order.
          var s0 = g.positions[g.indexes[6 * h + 3]];
          var s1 = g.positions[g.indexes[6 * h + 4]];
          var s2 = g.positions[g.indexes[6 * h + 5]];
          var f1 = { x: s1.x - s0.x, y: s1.y - s0.y, z: s1.z - s0.z };
          var f2 = { x: s2.x - s0.x, y: s2.y - s0.y, z: s2.z - s0.z };
          var cr2 = { x: f1.y * f2.z - f1.z * f2.y, y: f1.z * f2.x - f1.x * f2.z, z: f1.x * f2.y - f1.y * f2.x };
          verify(cr2.x * nn.x + cr2.y * nn.y + cr2.z * nn.z > 0, "CCW quad half N=" + n);
          fuzzyCompare(nn.x, sign * Math.cos(half), 1e-6);
          fuzzyCompare(nn.y, 0, 1e-9);
          fuzzyCompare(nn.z, Math.sin(half), 1e-6);
          // Every corner of the half shares that normal (flat).
          for (var k = 0; k < 4; ++k) {
            fuzzyCompare(g.normals[4 * h + k].x, nn.x, 1e-9);
            fuzzyCompare(g.normals[4 * h + k].z, nn.z, 1e-9);
          }
          // The half is a rectangle: opposite edges stay parallel.
          var q0 = g.positions[4 * h];
          var q1 = g.positions[4 * h + 1];
          var q2 = g.positions[4 * h + 2];
          var q3 = g.positions[4 * h + 3];
          fuzzyCompare(q1.x - q0.x, q2.x - q3.x, 0.01);
          fuzzyCompare(q1.z - q0.z, q2.z - q3.z, 0.01);
        }
        // Fold angle: the two normals open by 180 - phi, so their dot is
        // -cos(phi). The crease is the outline's point angle, not a free tent.
        var n0 = g.normals[0];
        var n1 = g.normals[4];
        fuzzyCompare(n0.x * n1.x + n0.z * n1.z, -Math.cos(phi * Math.PI / 180), 1e-6);
        // UV: crease 0.5, ends 0 and 1 (one whole desktop across the fold).
        compare(g.uvs[0].x, 0.5);
        compare(g.uvs[4].x, 0.5);
        compare(g.uvs[1].x, 0);
        compare(g.uvs[5].x, 1);
      }
    }
    compare(Star.starPointPanelGeometry(0, 900, 150).positions.length, 0);
    compare(Star.starPointPanelGeometry(1600, 0, 150).positions.length, 0);
    compare(Star.starPointPanelGeometry(1600, 900, 0).positions.length, 0);
    compare(Star.starPointPanelGeometry(1600, 900, 180).positions.length, 0);
  }

  function test_point_side_is_half_a_face_wide() {
    // The 2N-point outline is solved from the chord law: each side from an
    // outer point to the next inner point is exactly HALF a face wide at any
    // StarPointDepth, so one desktop spans the two sides of its point.
    compare(Star.STAR_POINT_RATIO_DEFAULT, 0.7);
    for (var n of evenCounts) {
      for (var depth of depths) {
        var outer = Star.starPointOuterRadius(1600, n, depth);
        var inner = Star.starPointInnerRadius(1600, n, depth);
        var half = Math.PI / n;
        var side = Math.hypot(inner * Math.sin(half), outer - inner * Math.cos(half));
        fuzzyCompare(side, 800, 1e-6);
        fuzzyCompare(inner, depth / 100 * outer, 1e-9);
        verify(outer > inner, "outer point further than the inner one N=" + n + " d=" + depth);
        verify(Star.starPointRatio(depth) > 0 && Star.starPointRatio(depth) < 1, "ratio in (0,1)");
        // Degenerate input answers 0, never NaN.
        compare(Star.starPointOuterRadius(0, n, depth), 0);
        compare(Star.starPointInnerRadius(NaN, n, depth), 0);
      }
    }
    // A missing/garbage depth answers the factory ratio, never a hole.
    compare(Star.starPointRatio(undefined), Star.STAR_POINT_RATIO_DEFAULT);
    compare(Star.starPointRatio(NaN), Star.STAR_POINT_RATIO_DEFAULT);
  }

  function test_point_angle_is_the_outline_angle() {
    // The fold is the outline's point angle: at k -> 1 the star flattens into
    // a regular 2N-gon (180 - 180/N) and a deep cut folds the desktop hard.
    for (var n of evenCounts) {
      for (var depth of depths) {
        var outer = Star.starPointOuterRadius(1600, n, depth);
        var inner = Star.starPointInnerRadius(1600, n, depth);
        var half = Math.PI / n;
        var ux = inner * Math.sin(half);
        var uz = inner * Math.cos(half) - outer;
        var vx = -ux;
        var vz = uz;
        var cosine = (ux * vx + uz * vz) / (Math.hypot(ux, uz) * Math.hypot(vx, vz));
        var expected = Math.acos(Math.min(1, Math.max(-1, cosine))) * 180 / Math.PI;
        fuzzyCompare(Star.starPointAngle(1600, n, depth), expected, 1e-9);
        verify(Star.starPointAngle(1600, n, depth) > 0, "positive angle N=" + n);
        verify(Star.starPointAngle(1600, n, depth) < 180, "angle below a flat panel N=" + n);
      }
      // k < 1 always bends the point below the flat 2N-gon limit.
      verify(Star.starPointAngle(1600, n, 95) < 180 - 180 / n, "flattens towards the 2N-gon N=" + n);
    }
    compare(Star.starPointAngle(0, 6, 70), 0);
    compare(Star.starPointAngle(NaN, 6, 70), 0);
  }

  function test_point_panels_cover_every_outline_side() {
    // With one panel per point the 2N outline sides are all carried by desktop
    // halves: no empty negative faces and no gap in the wall. Each half is
    // matched to the outline side it lies on and every side must be claimed
    // exactly once.
    for (var n of evenCounts) {
      for (var depth of depths) {
        var outer = Star.starPointOuterRadius(1600, n, depth);
        var inner = Star.starPointInnerRadius(1600, n, depth);
        var phi = Star.starPointAngle(1600, n, depth);
        var g = Star.starPointPanelGeometry(1600, 900, phi);
        var covered = [];
        for (var m = 0; m < 2 * n; ++m) {
          covered.push(0);
        }
        for (var i = 0; i < n; ++i) {
          var azimuth = 360 * i / n;
          var crease = worldPoint(g.positions[0], azimuth, outer);
          var ends = [worldPoint(g.positions[1], azimuth, outer), worldPoint(g.positions[5], azimuth, outer)];
          // Both halves share the point vertex and sit on the outline's point.
          var point = outlineVertex(2 * i, n, outer, inner);
          fuzzyCompare(crease.x, point.x, 0.05);
          fuzzyCompare(crease.z, point.z, 0.05);
          for (var e = 0; e < 2; ++e) {
            fuzzyCompare(Math.hypot(ends[e].x - crease.x, ends[e].z - crease.z), 800, 0.05);
            var side = -1;
            for (var s = 0; s < 2 * n; ++s) {
              var a = outlineVertex(s, n, outer, inner);
              var b = outlineVertex((s + 1) % (2 * n), n, outer, inner);
              var direct = Math.hypot(a.x - crease.x, a.z - crease.z) < 0.05 && Math.hypot(b.x - ends[e].x, b.z - ends[e].z) < 0.05;
              var reversed = Math.hypot(b.x - crease.x, b.z - crease.z) < 0.05 && Math.hypot(a.x - ends[e].x, a.z - ends[e].z) < 0.05;
              if (direct || reversed) {
                side = s;
              }
            }
            verify(side >= 0, "half off the outline N=" + n + " depth=" + depth + " panel=" + i);
            covered[side] += 1;
          }
        }
        for (var c = 0; c < 2 * n; ++c) {
          compare(covered[c], 1, "side " + c + " cover count N=" + n + " depth=" + depth);
        }
      }
    }
  }

  function test_point_wall_is_the_clamped_axis_distance() {
    // The axis reaches the panel segment at its closest point. A deep cut can
    // put the perpendicular foot inside the side, so the wall is not always
    // the inner vertex; it never exceeds it.
    for (var n of evenCounts) {
      for (var depth of depths) {
        var outer = Star.starPointOuterRadius(1600, n, depth);
        var inner = Star.starPointInnerRadius(1600, n, depth);
        var half = Math.PI / n;
        var ax = 0;
        var az = outer;
        var bx = inner * Math.sin(half);
        var bz = inner * Math.cos(half);
        var segX = bx - ax;
        var segZ = bz - az;
        var length2 = segX * segX + segZ * segZ;
        var t = length2 > 0 ? Math.min(1, Math.max(0, -(ax * segX + az * segZ) / length2)) : 0;
        var expected = Math.hypot(ax + t * segX, az + t * segZ);
        var wall = Star.starPointWallRadius(1600, n, depth);
        fuzzyCompare(wall, expected, 1e-9);
        verify(wall <= inner + 1e-9, "wall never outside the inner point N=" + n + " d=" + depth);
        verify(wall > 0, "wall positive N=" + n + " d=" + depth);
        verify(wall < outer, "wall inside the points N=" + n);
      }
    }
    compare(Star.starPointWallRadius(0, 6, 70), 0);
    compare(Star.starPointWallRadius(NaN, 6, 70), 0);
  }

  function test_point_depth_is_monotonic() {
    // Lower depth = inner points pull towards the axis (sharper points) and
    // the whole outline shrinks; the half-face side is untouched. The star is
    // only ever deeper inside the same angular sector, so no panel can move
    // into a neighbour (tst_starCrossing samples the triangles).
    for (var n of evenCounts) {
      var shallow = Star.starPointOuterRadius(1600, n, 40);
      var factory = Star.starPointOuterRadius(1600, n, 70);
      var sharp = Star.starPointOuterRadius(1600, n, 95);
      verify(shallow < factory, "outer grows with depth N=" + n);
      verify(factory < sharp, "outer grows with depth N=" + n);
      verify(Star.starPointInnerRadius(1600, n, 40) < Star.starPointInnerRadius(1600, n, 70), "inner grows with depth N=" + n);
      verify(Star.starPointInnerRadius(1600, n, 70) < Star.starPointInnerRadius(1600, n, 95), "inner grows with depth N=" + n);
      verify(Star.starPointAngle(1600, n, 40) < Star.starPointAngle(1600, n, 70), "fold opens with depth N=" + n);
      verify(Star.starPointAngle(1600, n, 70) < Star.starPointAngle(1600, n, 95), "fold opens with depth N=" + n);
    }
  }

  // Outer corner of a folded panel in the solid frame, with the face gap: the
  // node rides the ring apothem of the gapped ring.
  function gappedCorner(index, slots, side, gap) {
    var tent = Star.starTentDegrees(1600, slots, 30);
    var apothem = Star.starRingRadius(1600, slots, tent, gap);
    var x = side * 0.5 * 1600 * Math.cos(tent * Math.PI / 180);
    var angle = 2 * Math.PI * index / slots;
    return {
      x: apothem * Math.sin(angle) + x * Math.cos(angle),
      z: apothem * Math.cos(angle) - x * Math.sin(angle)
    };
  }

  function test_folded_gap_is_real_space_between_panels() {
    const gaps = [0, 80, 200];
    for (var n of [3, 4, 5, 7, 9]) {
      const slots = Math.max(3, n);
      const tent = Star.starTentDegrees(1600, n, 30);
      const flat = 1600 * Math.cos(tent * Math.PI / 180);
      for (const gap of gaps) {
        const apothem = Star.starRingRadius(1600, n, tent, gap);
        const outer = Star.starOuterRadius(1600, n, tent, gap);
        const crease = Star.starInnerRadius(1600, n, tent, gap);
        // Ring side = the panel chord (W on its own plane, W*cos(tent) once
        // folded) plus the gap, so neighbours leave exactly g.
        fuzzyCompare(2 * apothem * Math.tan(Math.PI / slots), flat + gap, 1e-6, "chord N=" + n + " g=" + gap);
        fuzzyCompare(outer, apothem / Math.cos(Math.PI / slots), 1e-6);
        fuzzyCompare(crease, Math.max(0, apothem - Star.starCreaseDepth(1600, tent)), 1e-6);
        for (var i = 0; i < slots; ++i) {
          const right = gappedCorner(i, slots, 1, gap);
          const nextLeft = gappedCorner((i + 1) % slots, slots, -1, gap);
          // Each panel edge sits g/2 inside the shared ring vertex.
          const joint = {
            x: outer * Math.sin(2 * Math.PI * (i + 0.5) / slots),
            z: outer * Math.cos(2 * Math.PI * (i + 0.5) / slots)
          };
          fuzzyCompare(Math.hypot(right.x - joint.x, right.z - joint.z), 0.5 * gap, 1e-5, "right edge N=" + n + " i=" + i);
          fuzzyCompare(Math.hypot(nextLeft.x - joint.x, nextLeft.z - joint.z), 0.5 * gap, 1e-5, "left edge N=" + n + " i=" + i);
          // The corner sits on the chord, g/2 inside the circumradius.
          fuzzyCompare(Math.hypot(right.x, right.z), Math.hypot(apothem, flat / 2), 1e-5);
        }
      }
    }
    // Negative and garbage gaps answer the glued ring, like the cylinder.
    fuzzyCompare(Star.starRingRadius(1600, 4, 20, -80), Star.starRingRadius(1600, 4, 20, 0), 1e-12);
    fuzzyCompare(Star.starRingRadius(1600, 4, 20, "x"), Star.starRingRadius(1600, 4, 20, 0), 1e-12);
    fuzzyCompare(Star.starOuterRadius(1600, 4, 20, -80), Star.starOuterRadius(1600, 4, 20, 0), 1e-12);
  }

  function test_point_gap_is_half_a_slit_at_each_end() {
    for (var n of evenCounts) {
      const half = Math.PI / n;
      for (var depth of depths) {
        for (const gap of [0, 80, 200]) {
          const side = 800 + 0.5 * gap;
          const outer = Star.starPointOuterRadius(1600, n, depth, gap);
          const inner = Star.starPointInnerRadius(1600, n, depth, gap);
          // Outline side = panel half (W/2) + g/2: every panel end leaves
          // exactly g/2 of its side open at the point/notch ends.
          const measured = Math.hypot(inner * Math.sin(half), outer - inner * Math.cos(half));
          fuzzyCompare(measured, side, 1e-6, "side N=" + n + " g=" + gap);
          fuzzyCompare(side - 800, 0.5 * gap, 1e-9);
          fuzzyCompare(inner, depth / 100 * outer, 1e-9);
          // The fold is the outline point angle of the gapped side.
          const expected = 2 * Math.asin(Math.min(1, inner * Math.sin(half) / side)) * 180 / Math.PI;
          fuzzyCompare(Star.starPointAngle(1600, n, depth, gap), expected, 1e-9);
          // The wall stays on the PANEL half, never on the empty end.
          const reach = 800 / side;
          const endX = inner * Math.sin(half) * reach;
          const endZ = outer + (inner * Math.cos(half) - outer) * reach;
          const segX = endX;
          const segZ = endZ - outer;
          const length2 = segX * segX + segZ * segZ;
          const t = length2 > 0 ? Math.min(1, Math.max(0, -(outer * segZ) / length2)) : 0;
          const closest = Math.hypot(t * segX, outer + t * segZ);
          const wall = Star.starPointWallRadius(1600, n, depth, gap);
          fuzzyCompare(wall, closest, 1e-9, "wall N=" + n + " g=" + gap);
          verify(wall > 0 && wall < outer);
        }
      }
    }
    // Degenerate input answers 0, never NaN.
    compare(Star.starPointOuterRadius(0, 6, 70, 80), 0);
    compare(Star.starPointWallRadius(NaN, 6, 70, 80), 0);
  }
}
