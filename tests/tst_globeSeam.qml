// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "GlobeSeam"

  function test_cap_ring_lands_on_lune_vertices() {
    var W = 1920;
    var H = 1080;
    // Glued and separated faces: the lune chord includes the gap, so the cap
    // ring still meets the band on the same azimuths.
    var gaps = [0, 80];
    for (var g = 0; g < gaps.length; ++g) {
      for (var n = 2; n <= 8; ++n) {
        // The same tessellation Cube and the cap holder read (one source).
        var segU = Globe.globeSegU(n);
        var capSegU = Globe.globeCapSegU(n);
        var r = (n * (W + gaps[g])) / (2 * Math.PI);
        var lune = Globe.globeLuneGeometry(W, r, segU, 4, gaps[g], 30);
        var half = Globe.globeLuneHalfSpan(30);
        var cap = Globe.globeCapGeometry(r, half, capSegU, 2);
        // Lune top row: (segU+1) * (rows) vertices, top row is the last row.
        var row = segU + 1;
        var last = row * 4;
        // Every lune top-row vertex must exist on the cap's first ring (same
        // latitude, same radius, same azimuth) -> watertight seam.
        var capRing = capSegU + 1;
        for (var i = 0; i <= segU; ++i) {
          var p = lune.positions[last + i];
          var best = 1e9;
          for (var j = 0; j < capRing; ++j) {
            var c = cap.positions[j];
            // The lune lives in the face frame (sphere centre at z = -R); the
            // cap lives in the solid frame (centre at the origin).
            var d = Math.hypot(c.x - p.x, c.y - p.y, c.z - (p.z + r));
            if (d < best) {
              best = d;
            }
          }
          // Qt.vector3d is float32: the seam is watertight to ~1e-5 px.
          verify(best < 0.01, "g=" + gaps[g] + " n=" + n + " i=" + i + " d=" + best);
        }
      }
    }
  }
}
