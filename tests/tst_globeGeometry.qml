// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/interior/arcGeometry.js" as Arc
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "GlobeGeometry"

  function test_lune_counts_normals_uvs_winding() {
    var g = Globe.globeLuneGeometry(20, 20, 4, 2, 0, 30);
    compare(g.positions.length, 15);
    compare(g.normals.length, 15);
    compare(g.uvs.length, 15);
    compare(g.indexes.length, 48);
    for (var i = 0; i < g.normals.length; ++i) {
      var n = g.normals[i];
      fuzzyCompare(Math.hypot(n.x, n.y, n.z), 1, 1e-6);
      verify(g.uvs[i].x >= 0 && g.uvs[i].x <= 1);
      verify(g.uvs[i].y >= 0 && g.uvs[i].y <= 1);
    }
    // Sample an INTERIOR triangle: the first one touches a band edge and is
    // near-degenerate, so float noise could flip the assertion.
    var t0 = 3 * 2 * 3;
    var a = g.positions[g.indexes[t0]], b = g.positions[g.indexes[t0 + 1]], c = g.positions[g.indexes[t0 + 2]];
    var ab = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z);
    var ac = Qt.vector3d(c.x - a.x, c.y - a.y, c.z - a.z);
    var cross = Qt.vector3d(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x);
    var nn = g.normals[g.indexes[t0]];
    verify(cross.x * nn.x + cross.y * nn.y + cross.z * nn.z > 0);
    compare(Globe.globeLuneGeometry(0, 20, 4, 2, 0, 30).positions.length, 0);
    compare(Globe.globeLuneGeometry(20, 0, 4, 2, 0, 30).positions.length, 0);
  }

  function test_equator_matches_arc_and_band_edges() {
    var g = Globe.globeLuneGeometry(20, 20, 4, 2, 0, 30);
    var arc = Arc.cylinderArcGeometry(20, 10, 20, 4);
    var row = 1 * 5;
    for (var i = 0; i < 5; ++i) {
      fuzzyCompare(g.positions[row + i].x, arc.positions[2 * i].x, 1e-9);
      fuzzyCompare(g.positions[row + i].z, arc.positions[2 * i].z, 1e-9);
      fuzzyCompare(g.positions[row + i].y, 0, 1e-9);
    }
    // Band edges: the lune stops at -+H/2 (the caps take over from there), so
    // each edge row keeps one latitude instead of collapsing into a pole.
    // Band edge = R * sin(luneHalf); the caps own the rest of the quarter
    // turn (their share shrinks with the desktop count).
    var halfLune = Globe.globeLuneHalfSpan(30);
    var edgeY = 20 * Math.sin(halfLune);
    for (var k = 0; k < 5; ++k) {
      fuzzyCompare(g.positions[k].y, -edgeY, 1e-6);
      fuzzyCompare(g.positions[10 + k].y, edgeY, 1e-6);
    }
  }

  function test_lune_and_cap_share_band_latitude_and_radius() {
    const cases = [[3, 16 / 9], [4, 4 / 3], [6, 16 / 9], [8, 4 / 3]];
    for (let c = 0; c < cases.length; ++c) {
      const count = cases[c][0];
      const ratio = cases[c][1];
      const width = 120;
      const height = width / ratio;
      const radius = count * width / (2 * Math.PI);
      const lune = Globe.globeLuneGeometry(width, radius, 12, 8, 0, 30);
      const halfSpan = Globe.globeLuneHalfSpan(30);
      const cap = Globe.globeCapGeometry(radius, halfSpan, 12, 4);
      const luneRow = 8 * 13;
      const capRow = 0;
      const lunePoint = lune.positions[luneRow];
      const capPoint = cap.positions[capRow];
      fuzzyCompare(lunePoint.y, capPoint.y, 1e-4);
      const luneRadial = Math.hypot(lunePoint.x, lunePoint.z + radius);
      const capRadial = Math.hypot(capPoint.x, capPoint.z);
      fuzzyCompare(luneRadial, capRadial, 1e-4);
    }
  }

  function test_band_and_tessellation_helpers_are_shared() {
    // One band for every consumer: floor at -R/2, disc = the circle there.
    fuzzyCompare(Globe.globeBandY(100), -50, 1e-12);
    compare(Globe.globeBandY(0), 0);
    compare(Globe.globeBandY(NaN), 0);
    fuzzyCompare(Globe.globeBandRadius(100), Math.sqrt(100 * 100 - 50 * 50), 1e-12);
    fuzzyCompare(Globe.sphereRadiusAt(100, 0), 100, 1e-12);
    fuzzyCompare(Globe.sphereRadiusAt(100, 60), 80, 1e-12);
    compare(Globe.sphereRadiusAt(100, 101), 0);
    for (var n = 1; n <= 12; ++n) {
      var segU = Globe.globeSegU(n);
      verify(segU >= 8 && segU <= 64);
      compare(segU % 2, 0);
      compare(Globe.globeCapSegU(n), n * segU);
    }
    compare(Globe.globeSegU(0), Globe.globeSegU(1));
    compare(Globe.globeCapSegU(NaN), Globe.globeSegU(1));
  }

  function test_band_half_height_is_the_lune_rim() {
    // The interior height of the sphere is the band, not the ball radius:
    // R*sin(pi/2 - capHalf) = R*(1 - GlobeCapShare/100). The cap switches are
    // NOT an input (they only decide whether the reserved polar area paints),
    // so the helper takes radius + share.
    compare(Globe.globeBandHalfHeight.length, 2);
    const width = 120;
    const shares = [0, 35, 50, 90];
    for (let n = 2; n <= 10; ++n) {
      const radius = n * width / (2 * Math.PI);
      for (const share of shares) {
        const halfY = Globe.globeBandHalfHeight(radius, share);
        fuzzyCompare(halfY, radius * (1 - share / 100), 1e-9);
        fuzzyCompare(halfY, radius * Math.sin(Math.PI / 2 - Globe.globeCapHalfAngle(share)), 1e-9);
        // Same single source as the mesh: the lune rim sits exactly there.
        const lune = Globe.globeLuneGeometry(width, radius, 8, 6, 0, share);
        let rim = 0;
        for (let i = 0; i < lune.positions.length; ++i) {
          rim = Math.max(rim, Math.abs(lune.positions[i].y));
        }
        fuzzyCompare(rim, halfY, 1e-6);
        verify(halfY <= radius + 1e-9);
      }
    }
    // Share only shrinks the band: 0 closes the poles, 90 leaves a 10 % cap.
    fuzzyCompare(Globe.globeBandHalfHeight(100, 0), 100, 1e-12);
    fuzzyCompare(Globe.globeBandHalfHeight(100, 90), 10, 1e-9);
    verify(Globe.globeBandHalfHeight(100, 50) > Globe.globeBandHalfHeight(100, 90));
    // Garbage answers the schema default share (35) or an empty band.
    fuzzyCompare(Globe.globeBandHalfHeight(100, NaN), 65, 1e-9);
    fuzzyCompare(Globe.globeBandHalfHeight(100, "x"), 65, 1e-9);
    compare(Globe.globeBandHalfHeight(0, 35), 0);
    compare(Globe.globeBandHalfHeight(NaN, 35), 0);
    compare(Globe.globeBandHalfHeight(-10, 35), 0);
  }

  function test_lune_chord_includes_face_gap() {
    // R = N*(W+g)/2pi: the lune chord measures W + g, a whole 2pi/N slot, so
    // the N lunes tile the equator with no slit under the cap ring.
    const width = 100;
    const height = 60;
    const gap = 20;
    const count = 4;
    const radius = (count * (width + gap)) / (2 * Math.PI);
    const withGap = Globe.globeLuneGeometry(width, radius, 8, 2, gap, 30);
    const plain = Globe.globeLuneGeometry(width, radius, 8, 2, 0, 30);
    function span(g) {
      const first = g.positions[0];
      const last = g.positions[8];
      return Math.atan2(last.x, last.z + radius) - Math.atan2(first.x, first.z + radius);
    }
    fuzzyCompare(span(withGap), (2 * Math.PI) / count, 1e-6);
    fuzzyCompare(span(plain), width / radius, 1e-6);
    verify(span(withGap) > span(plain));
    // Negative or garbage gaps clamp to the glued chord.
    fuzzyCompare(span(Globe.globeLuneGeometry(width, radius, 8, 2, -50, 30)), width / radius, 1e-6);
    fuzzyCompare(span(Globe.globeLuneGeometry(width, radius, 8, 2, "x", 30)), width / radius, 1e-6);
  }

  function test_lune_is_on_sphere_and_uses_face_longitude() {
    const width = 160;
    const radius = 4 * width / (2 * Math.PI);
    const g = Globe.globeLuneGeometry(width, radius, 20, 6, 0, 30);
    let maxError = 0;
    for (let i = 0; i < g.positions.length; ++i) {
      const p = g.positions[i];
      maxError = Math.max(maxError, Math.abs(Math.hypot(p.x, p.y, p.z + radius) - radius));
    }
    verify(maxError < 1e-4);
    const first = g.positions[0];
    const last = g.positions[20];
    const firstPhi = Math.atan2(first.x, first.z + radius);
    const lastPhi = Math.atan2(last.x, last.z + radius);
    fuzzyCompare(lastPhi - firstPhi, width / radius, 1e-6);
  }
}
