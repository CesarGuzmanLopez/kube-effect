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
  readonly property real capColumns: 8

  function test_cap_ring_from_band_edge_to_pole() {
    // Radius 20, a 20 px lune at 6 desktops: the span (1 rad) fits the slot.
    const columns = 8;
    const rows = 3;
    // One column set per lune (8 + the shared boundary at g = 0) plus the
    // duplicated seam column that closes the ring at 2pi.
    const ring = 6 * (columns + 1) + 1;
    var c = Globe.globeCapGeometry(20, 0.25, 20, 6, columns, rows);
    compare(c.positions.length, ring * (rows + 1));
    compare(c.indexes.length, ring * rows * 6);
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
    var t0 = 0;
    var a = c.positions[c.indexes[t0]];
    var b = c.positions[c.indexes[t0 + 1]];
    var d = c.positions[c.indexes[t0 + 2]];
    var e1 = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z);
    var e2 = Qt.vector3d(d.x - a.x, d.y - a.y, d.z - a.z);
    var cr = Qt.vector3d(e1.y * e2.z - e1.z * e2.y, e1.z * e2.x - e1.x * e2.z, e1.x * e2.y - e1.y * e2.x);
    var nn = c.normals[c.indexes[t0]];
    verify(cr.x * nn.x + cr.y * nn.y + cr.z * nn.z > 0);
    // Half a turn or more already closes the ball by itself.
    compare(Globe.globeCapGeometry(20, quarter, 20, 6, columns, rows).positions.length, 0);
    compare(Globe.globeCapGeometry(0, 0.25, 20, 6, columns, rows).positions.length, 0);
    // No lune width, no ring: the columns are the lune spans.
    compare(Globe.globeCapGeometry(20, 0.25, 0, 6, columns, rows).positions.length, 0);
  }

  function test_cap_columns_follow_the_lunes() {
    // The ring closes the whole turn with one column set per lune: every lune
    // contributes its own span (so the seam shares vertices), the ring starts
    // on the lune-0 centre column and closes with a duplicate at 2pi, leaving
    // the desktop slits as the only narrow steps.
    const width = 160;
    const columns = 8;
    const gaps = [0, 80, 200];
    for (let n = 2; n <= 10; ++n) {
      for (const gap of gaps) {
        const radius = Constants.globeRadius(n, width, gap);
        const cap = Globe.globeCapGeometry(radius, Globe.globeLuneHalfSpan(30), width, n, columns, 2);
        const ring = cap.positions.length / 3;
        const span = width / radius;
        const slot = (2 * Math.PI) / n;
        // Glued lunes share their boundary column; a gap opens one per join.
        const per = gap > 0 ? columns + 1 : columns;
        compare(ring, n * per + 1, "columns N=" + n + " g=" + gap);
        // The seam column sits on the lune-0 centre (phi = 0) and the ring
        // closes with its duplicate at 2pi.
        fuzzyCompare(Math.atan2(cap.positions[0].x, cap.positions[0].z), 0, 1e-5);
        fuzzyCompare(Math.atan2(cap.positions[ring - 1].x, cap.positions[ring - 1].z), 0, 1e-5);
        // Every lune column exists somewhere on the ring.
        for (let k = 0; k < n; ++k) {
          for (let i = 0; i < per; ++i) {
            const expected = (k * slot + (i / columns - 0.5) * span + 2 * Math.PI) % (2 * Math.PI);
            let best = 1e9;
            for (let j = 0; j < ring; ++j) {
              const p = cap.positions[j];
              const actual = Math.atan2(p.x, p.z);
              const off = Math.abs(((actual - expected + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI);
              best = Math.min(best, off);
            }
            verify(best < 1e-5, "column N=" + n + " g=" + gap + " k=" + k + " i=" + i + " off=" + best);
          }
        }
      }
    }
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
    // The N lunes tile the equator only while glued; a gap opens a slit. One
    // desktop wraps the whole ball and has no neighbour, so its gap is
    // ignored and the single lune still closes the turn.
    const width = 160;
    for (let n = 1; n <= 12; ++n) {
      const radius = Constants.globeRadius(n, width, 0);
      fuzzyCompare(Globe.globeLuneSpan(width, radius), (2 * Math.PI) / n, 1e-9, "glued N=" + n);
      const gapped = Constants.globeRadius(n, width, 120);
      if (n === 1) {
        fuzzyCompare(Globe.globeLuneSpan(width, gapped), 2 * Math.PI, 1e-12, "lone N=1");
        fuzzyCompare(gapped, width / (2 * Math.PI), 1e-12);
      } else {
        fuzzyCompare((2 * Math.PI) / n - Globe.globeLuneSpan(width, gapped), 120 / gapped, 1e-9, "gap N=" + n);
      }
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
    const lune = Globe.globeLuneGeometry(width, radius, segU, segV, 0);
    verify(lune.positions.length > 0);
    const row = segU + 1;
    for (let i = 0; i <= segU; ++i) {
      fuzzyCompare(lune.positions[i].y, -radius, 1e-6, "south pole i=" + i);
      fuzzyCompare(lune.positions[segV * row + i].y, radius, 1e-6, "north pole i=" + i);
      const p = lune.positions[segV * row + i];
      fuzzyCompare(Math.hypot(p.x, p.y, p.z + radius), radius, 1e-6);
    }
    // Half-span pi/2 is rejected by the generator: no cap ring.
    compare(Globe.globeCapGeometry(radius, Globe.globeLuneHalfSpan(0), width, count, segU, 4).positions.length, 0);
  }

  function test_caps_off_leaves_the_polar_hole() {
    const share = defaultShare;
    const cap = Globe.globeCapHalfAngle(share);
    const band = Globe.globeLuneHalfSpan(share);
    // The share still says exactly what the caps and the band own.
    fuzzyCompare(band + cap, quarter, 1e-12);
    // Caps off draws no cap ring...
    compare(Globe.globeCapGeometry(20, band, 20, 6, 8, 3, false).positions.length, 0);
    // ...and the band does NOT grow into the reserved area: the lune top row
    // stays below the pole (the polar area is a hole by design).
    const width = 160;
    const count = 4;
    const radius = count * width / (2 * Math.PI);
    const segU = Globe.globeSegU(count);
    const segV = 6;
    const lune = Globe.globeLuneGeometry(width, radius, segU, segV, share);
    const topY = lune.positions[segV * (segU + 1)].y;
    fuzzyCompare(topY, radius * Math.sin(band), 1e-6);
    verify(topY < radius - 1e-3, "polar hole");
    // Caps on (or an unset flag) keeps the ring.
    verify(Globe.globeCapGeometry(20, band, 20, 6, 8, 3, true).positions.length > 0);
    verify(Globe.globeCapGeometry(20, band, 20, 6, 8, 3).positions.length > 0);
  }

  function test_band_radius_matches_the_sphere_at_the_band_floor() {
    for (const radius of [1, 100, 1234]) {
      const floor = Globe.globeBandY(radius);
      fuzzyCompare(Globe.globeBandRadius(radius), Globe.sphereRadiusAt(radius, floor), 1e-12);
    }
  }

  function test_cap_uvs_sample_the_side_image_slice() {
    // The cap mesh owns the equirect mapping: u is the vertex longitude over
    // the turn, v runs from the band edge (0) to the pole (1), so Cap.qml's
    // per-side slice (top image -> north band, bottom image -> south band)
    // lands on the sphere with its longitude unchanged; the south mesh
    // mirrors it.
    const width = 160;
    const count = 4;
    const columns = 8;
    const radius = count * width / (2 * Math.PI);
    const cap = Globe.globeCapGeometry(radius, Globe.globeLuneHalfSpan(defaultShare), width, count, columns, 4);
    const rows = 5;
    const ring = cap.positions.length / rows;
    compare(ring, count * columns + 1);
    // u runs 0 (lune-0 centre) to 1 (the seam duplicate), monotone, so no
    // column interpolates the whole panorama.
    compare(cap.uvs[0].x, 0);
    compare(cap.uvs[ring - 1].x, 1);
    for (let i = 1; i < ring; ++i) {
      verify(cap.uvs[i].x >= cap.uvs[i - 1].x, "monotone u i=" + i);
      verify(cap.uvs[i].x - cap.uvs[i - 1].x <= 0.25, "no seam streak i=" + i);
    }
    for (let i = 0; i < ring; ++i) {
      fuzzyCompare(cap.uvs[i].y, 0, 1e-9);
      fuzzyCompare(cap.uvs[4 * ring + i].y, 1, 1e-9);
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
