// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "GlobeCaps"

  readonly property real quarter: Math.PI / 2
  readonly property real degree: Math.PI / 180
  // Factory values, read from the schema-side single source.
  readonly property int defaultShare: Constants.DEFAULT_GLOBE_CAP_SHARE
  readonly property int shareMax: Constants.GLOBE_CAP_SHARE_MAX

  function test_cap_ring_from_band_edge_to_pole() {
    var c = Globe.globeCapGeometry(20, 0.25, 8, 3);
    compare(c.positions.length, 9 * 4);
    compare(c.indexes.length, 8 * 3 * 6);
    // First ring sits on the band edge, last ring on the pole.
    fuzzyCompare(c.positions[0].y, 20 * Math.sin(0.25), 1e-6);
    fuzzyCompare(c.positions[c.positions.length - 1].y, 20, 1e-9);
    for (var i = 0; i < c.normals.length; ++i) {
      var n = c.normals[i];
      fuzzyCompare(Math.hypot(n.x, n.y, n.z), 1, 1e-6);
      fuzzyCompare(Math.hypot(c.positions[i].x, c.positions[i].y, c.positions[i].z), 20, 1e-4);
      verify(c.uvs[i].x >= 0 && c.uvs[i].x <= 1);
      verify(c.uvs[i].y >= 0 && c.uvs[i].y <= 1);
    }
    var t0 = 3;
    var a = c.positions[c.indexes[t0]];
    var b = c.positions[c.indexes[t0 + 1]];
    var d = c.positions[c.indexes[t0 + 2]];
    var e1 = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z);
    var e2 = Qt.vector3d(d.x - a.x, d.y - a.y, d.z - a.z);
    var cr = Qt.vector3d(e1.y * e2.z - e1.z * e2.y, e1.z * e2.x - e1.x * e2.z, e1.x * e2.y - e1.y * e2.x);
    var nn = c.normals[c.indexes[t0]];
    verify(cr.x * nn.x + cr.y * nn.y + cr.z * nn.z > 0);
    // Half a turn or more already closes the ball by itself.
    compare(Globe.globeCapGeometry(20, quarter, 8, 3).positions.length, 0);
    compare(Globe.globeCapGeometry(0, 0.25, 8, 3).positions.length, 0);
  }

  function test_share_is_the_sphere_area() {
    // [share, cap half-angle in deg, band (full, 180 - 2 caps) in deg]. The
    // table is independent of the implementation (do not re-derive it).
    const table = [[17.5, 34.4, 111.1], [35, 49.5, 81.1], [50, 60.0, 60.0], [70, 72.5, 34.9], [90, 84.3, 11.5]];
    for (let entry of table) {
      const share = entry[0];
      const cap = Globe.globeCapHalfAngle(share);
      fuzzyCompare(cap, entry[1] * degree, 0.15 * degree, "cap share=" + share);
      const band = 2 * Globe.globeLuneHalfSpan(share);
      fuzzyCompare(band, entry[2] * degree, 0.15 * degree, "band share=" + share);
      // Band + two caps always close the meridian.
      fuzzyCompare(band + 2 * cap, Math.PI, 1e-12, "closed share=" + share);
    }
    // The share is the ONLY knob: the answer does not read the desktop count
    // (there is no per-desktop clamp) nor the face size.
    fuzzyCompare(Globe.globeCapHalfAngle(defaultShare), 49.4584 * degree, 1e-3 * degree);
    fuzzyCompare(Globe.globeLuneHalfSpan(defaultShare), 40.5416 * degree, 1e-3 * degree);
  }

  function test_share_range_and_garbage() {
    // 0 closes the band at the poles; 90 keeps an 11 deg band.
    compare(Globe.globeCapHalfAngle(0), 0);
    fuzzyCompare(Globe.globeCapHalfAngle(90), 84.2608 * degree, 1e-3 * degree);
    // Out of range clamps to the schema range; garbage answers the factory.
    compare(Globe.globeCapHalfAngle(-10), 0);
    fuzzyCompare(Globe.globeCapHalfAngle(200), 84.2608 * degree, 1e-3 * degree);
    fuzzyCompare(Globe.globeCapHalfAngle(NaN), 49.4584 * degree, 1e-3 * degree);
    fuzzyCompare(Globe.globeCapHalfAngle(undefined), 49.4584 * degree, 1e-3 * degree);
    fuzzyCompare(Globe.globeCapHalfAngle("x"), 49.4584 * degree, 1e-3 * degree);
    // The schema range and factory come from one source (cylinder.js).
    compare(defaultShare, 35);
    compare(shareMax, 90);
    compare(Constants.GLOBE_CAP_SHARE_MIN, 0);
    compare(Constants.globeCapSharePercent(null), 35);
    compare(Constants.globeCapSharePercent(undefined), 35);
    compare(Constants.globeCapSharePercent(99), 90);
    compare(Constants.globeCapSharePercent(-5), 0);
    compare(Constants.globeCapSharePercent("7"), 7);
    compare(Constants.globeCapSharePercent(17.6), 18);
  }

  function test_band_and_two_caps_close_the_ball() {
    for (let share of [0, 17.5, 35, 50, 70, 90]) {
      const band = Globe.globeLuneHalfSpan(share);
      const cap = Globe.globeCapHalfAngle(share);
      fuzzyCompare(band + cap, quarter, 1e-12, "share=" + share);
      fuzzyCompare(2 * (band + cap), Math.PI, 1e-12);
    }
    // The N lunes tile the equator (N * 2pi/N = 2pi), so there is no slit.
    for (let n = 1; n <= 12; ++n) {
      compare(Globe.globeCapSegU(n), n * Globe.globeSegU(n));
    }
  }

  function test_share_zero_closes_the_band_at_the_poles() {
    // capHalf 0: the band is the whole meridian, the lune rows land ON the
    // poles and there is no cap ring to draw.
    const width = 160;
    const height = 120;
    const count = 4;
    const radius = count * width / (2 * Math.PI);
    const segV = 6;
    const segU = Globe.globeSegU(count);
    fuzzyCompare(Globe.globeLuneHalfSpan(0), quarter, 1e-12);
    const lune = Globe.globeLuneGeometry(width, radius, segU, segV, 0, 0);
    verify(lune.positions.length > 0);
    const row = segU + 1;
    for (let i = 0; i <= segU; ++i) {
      fuzzyCompare(lune.positions[i].y, -radius, 1e-6, "south pole i=" + i);
      fuzzyCompare(lune.positions[segV * row + i].y, radius, 1e-6, "north pole i=" + i);
      const p = lune.positions[segV * row + i];
      fuzzyCompare(Math.hypot(p.x, p.y, p.z + radius), radius, 1e-6);
    }
    // Half-span pi/2 is rejected by the generator: no cap ring.
    compare(Globe.globeCapGeometry(radius, Globe.globeLuneHalfSpan(0), Globe.globeCapSegU(count), 4).positions.length, 0);
  }

  function test_caps_off_leaves_the_polar_hole() {
    const share = defaultShare;
    const cap = Globe.globeCapHalfAngle(share);
    const band = Globe.globeLuneHalfSpan(share);
    // The share still says exactly what the caps and the band own.
    fuzzyCompare(band + cap, quarter, 1e-12);
    // Caps off draws no cap ring...
    compare(Globe.globeCapGeometry(20, band, 8, 3, false).positions.length, 0);
    // ...and the band does NOT grow into the reserved area: the lune top row
    // stays below the pole (the polar area is a hole by design).
    const width = 160;
    const height = 120;
    const count = 4;
    const radius = count * width / (2 * Math.PI);
    const segU = Globe.globeSegU(count);
    const segV = 6;
    const lune = Globe.globeLuneGeometry(width, radius, segU, segV, 0, share);
    const topY = lune.positions[segV * (segU + 1)].y;
    fuzzyCompare(topY, radius * Math.sin(band), 1e-6);
    verify(topY < radius - 1e-3, "polar hole");
    // Caps on (or an unset flag) keeps the ring.
    verify(Globe.globeCapGeometry(20, band, 8, 3, true).positions.length > 0);
    verify(Globe.globeCapGeometry(20, band, 8, 3).positions.length > 0);
  }

  function test_band_radius_matches_the_sphere_at_the_band_floor() {
    for (const radius of [1, 100, 1234]) {
      const floor = Globe.globeBandY(radius);
      fuzzyCompare(Globe.globeBandRadius(radius), Globe.sphereRadiusAt(radius, floor), 1e-12);
    }
  }

  function test_cap_uvs_sample_the_side_image_slice() {
    // The cap mesh owns the equirect mapping: u wraps the ring and v runs from
    // the band edge (0) to the pole (1), so Cap.qml's per-side slice (top
    // image -> north band, bottom image -> south band) lands on the sphere
    // with its longitude unchanged; the south mesh mirrors it.
    const cap = Globe.globeCapGeometry(20, Globe.globeLuneHalfSpan(defaultShare), 8, 4);
    const row = 9;
    for (let i = 0; i <= 8; ++i) {
      fuzzyCompare(cap.uvs[i].x, i / 8, 1e-9);
      fuzzyCompare(cap.uvs[i].y, 0, 1e-9);
      fuzzyCompare(cap.uvs[4 * row + i].y, 1, 1e-9);
    }
    // The slice keeps the picture's full width and the cap's band height, so
    // the UV rect and the source rect share the same proportions.
    const slice = Globe.globeCapImageSlice(4000, 2000, Globe.globeCapHalfAngle(defaultShare), true);
    fuzzyCompare(slice.height / 2000, Globe.globeCapHalfAngle(defaultShare) / Math.PI, 1e-9);
    compare(slice.width, 4000);
  }

  function test_equirect_cap_image_slice() {
    // The north cap keeps the top capHalf/pi of the panorama; the south cap
    // keeps the bottom band and mirrors it (its mesh is turned 180 deg).
    const cap = Globe.globeCapHalfAngle(defaultShare);
    const north = Globe.globeCapImageSlice(4000, 2000, cap, true);
    compare(north.x, 0);
    compare(north.y, 0);
    compare(north.width, 4000);
    fuzzyCompare(north.height, 2000 * cap / Math.PI, 1e-6);
    const south = Globe.globeCapImageSlice(4000, 2000, cap, false);
    fuzzyCompare(south.y, 2000 - north.height, 1e-6);
    fuzzyCompare(south.height, north.height, 1e-6);
    // Degenerate sizes and angles answer an empty rect.
    compare(Globe.globeCapImageSlice(0, 2000, cap, true).width, 0);
    compare(Globe.globeCapImageSlice(4000, 0, cap, true).height, 0);
    compare(Globe.globeCapImageSlice(4000, 2000, 0, true).height, 0);
  }
}
