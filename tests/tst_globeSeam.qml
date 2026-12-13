// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtTest 1.3
import "../package/contents/ui/domain/interior/globeGeometry.js" as Globe

TestCase {
  name: "GlobeSeam"

  // Azimuths of the cap's band-edge row in turn units (0..1), sorted.
  function ringAlphas(cap, ring) {
    var alphas = [];
    for (var i = 0; i < ring; ++i) {
      var a = Math.atan2(cap.positions[i].x, cap.positions[i].z) / (2 * Math.PI);
      alphas.push((a + 1) % 1);
    }
    alphas.sort(function (x, y) {
      return x - y;
    });
    return alphas;
  }

  function test_cap_columns_land_on_lune_vertices() {
    var W = 1920;
    var H = 1080;
    // Glued and separated faces: the cap ring still meets the band on the
    // lune's own vertex azimuths, so the seam is watertight on every gap.
    var gaps = [0, 80, 200];
    for (var g = 0; g < gaps.length; ++g) {
      for (var n = 2; n <= 10; ++n) {
        // The same tessellation Cube and the cap holder read (one source).
        var segU = Globe.globeSegU(n);
        var rows = 4;
        var r = (n * (W + gaps[g])) / (2 * Math.PI);
        var lune = Globe.globeLuneGeometry(W, r, segU, rows, 30);
        var half = Globe.globeLuneHalfSpan(30);
        var cap = Globe.globeCapGeometry(r, half, W, n, segU, 2);
        var row = segU + 1;
        var last = row * rows;
        var ring = cap.positions.length / 3;
        // Lune top row: (segU+1) vertices per lune, the band edge.
        for (var i = 0; i <= segU; ++i) {
          var p = lune.positions[last + i];
          var best = 1e9;
          for (var j = 0; j < ring; ++j) {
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

  function test_cap_ring_covers_the_whole_turn() {
    // The closing surface stays FULL: the cap columns only leave the desktop
    // slits, so the polar area is closed over the gaps (no radial hole).
    var W = 1920;
    var gaps = [0, 80, 200];
    for (var g = 0; g < gaps.length; ++g) {
      for (var n = 2; n <= 10; ++n) {
        var segU = Globe.globeSegU(n);
        var r = (n * (W + gaps[g])) / (2 * Math.PI);
        var half = Globe.globeLuneHalfSpan(30);
        var cap = Globe.globeCapGeometry(r, half, W, n, segU, 2);
        var ring = cap.positions.length / 3;
        var alphas = ringAlphas(cap, ring);
        var column = W / r / segU / (2 * Math.PI);
        var slit = gaps[g] / r / (2 * Math.PI);
        var stepped = Math.max(column, slit) + 1e-6;
        for (var i = 1; i < ring; ++i) {
          var step = alphas[i] - alphas[i - 1];
          verify(step <= stepped, "cap hole g=" + gaps[g] + " n=" + n + " step=" + step);
        }
        // Wrap from the last column to the first.
        var wrap = alphas[0] + 1 - alphas[ring - 1];
        verify(wrap <= stepped, "cap wrap g=" + gaps[g] + " n=" + n);
      }
    }
  }
}
