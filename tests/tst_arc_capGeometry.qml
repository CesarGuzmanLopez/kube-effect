import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants
import "../package/contents/ui/domain/interior/arcGeometry.js" as Arc
import "../package/contents/ui/domain/interior/capGeometry.js" as Cap

TestCase {
  name: "ArcAndCapGeometry"

  function test_cylinder_arc_geometry_winding_normals_uvs() {
    var g = Arc.cylinderArcGeometry(20, 10, 20, 4);
    compare(g.positions.length, 10);
    compare(g.normals.length, 10);
    compare(g.uvs.length, 10);
    compare(g.indexes.length, 24);
    for (var i = 0; i < g.normals.length; ++i) {
      var n = g.normals[i];
      compare(Math.hypot(n.x, n.y, n.z), 1);
      verify(g.uvs[i].x >= 0 && g.uvs[i].x <= 1);
      verify(g.uvs[i].y >= 0 && g.uvs[i].y <= 1);
    }
    var a = g.positions[g.indexes[0]], b = g.positions[g.indexes[1]], c = g.positions[g.indexes[2]];
    var ab = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z);
    var ac = Qt.vector3d(c.x - a.x, c.y - a.y, c.z - a.z);
    var cross = Qt.vector3d(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x);
    var nn = g.normals[g.indexes[0]];
    verify(cross.x * nn.x + cross.y * nn.y + cross.z * nn.z > 0);
    compare(Arc.cylinderArcGeometry(0, 10, 20, 4).positions.length, 0);
  }

  function test_cap_touching_and_separated_branches() {
    var touching = Cap.capPolygonGeometry(10, 2 * 10 * Math.tan(Math.PI / 4), 4, 5);
    compare(touching.positions.length, 5);
    compare(touching.indexes.length, 12);
    var separated = Cap.capPolygonGeometry(10, 2, 4, 5);
    compare(separated.positions.length, 9);
    compare(separated.indexes.length, 24);
    var normal = touching.normals[1];
    compare(normal.x, 0);
    compare(normal.y, 1);
    compare(normal.z, 0);
    for (var i = 0; i < separated.uvs.length; ++i) {
      verify(separated.uvs[i].x >= 0 && separated.uvs[i].x <= 1);
      verify(separated.uvs[i].y >= 0 && separated.uvs[i].y <= 1);
    }
    compare(Cap.capPolygonGeometry(0, 2, 4, 5).positions.length, 0);
    compare(Cap.capPolygonGeometry(10, -2, 4, 5).positions.length, 0);
  }

  // Azimuth of a rim vertex in the solid frame (cap frame == solid frame).
  function azimuth(p) {
    return Math.atan2(p.x, p.z);
  }

  function ringDistance(a, b) {
    return Math.abs(((a - b + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI);
  }

  function test_drum_lid_rim_lands_on_the_wall_columns() {
    // The drum lid is the wall's closing surface, not an independent polygon:
    // every arc bottom vertex has a rim vertex at the same azimuth and radius,
    // so the two meshes share their bottom edge (no sub-pixel crack at the
    // face edges) and the silhouette follows the wall tessellation.
    const width = 1600;
    const height = 900;
    const columns = Constants.CYLINDER_SEGMENTS;
    const gaps = [0, 80, 200];
    for (const gap of gaps) {
      for (const n of [3, 4, 5, 10]) {
        const radius = Constants.cylinderRadius(n, width, gap);
        const cap = Cap.capDrumGeometry(radius, width, n, columns, height / 2);
        const rim = cap.positions.length - 1; // vertex 0 is the fan centre
        const slot = 2 * Math.PI / n;
        const span = width / radius;
        // Glued faces share their boundary column; a gap adds one per join.
        compare(rim, gap > 0 ? n * (columns + 1) : n * columns, "rim N=" + n + " g=" + gap);
        // Every wall column exists on the rim (the wall's own bottom row).
        for (let k = 0; k < n; ++k) {
          for (let i = 0; i <= columns; ++i) {
            const alpha = k * slot + (i / columns - 0.5) * span;
            let best = 1e9;
            for (let v = 1; v <= rim; ++v) {
              best = Math.min(best, ringDistance(azimuth(cap.positions[v]), alpha));
            }
            verify(best < 1e-4, "column N=" + n + " g=" + gap + " k=" + k + " i=" + i + " off=" + best);
          }
        }
        // Rim on the drum circle: same radius the wall measures, flat cap.
        // Positions travel as float32 (Qt.vector3d), so the rim is compared
        // with an explicit px tolerance instead of a relative one.
        for (let v = 1; v <= rim; ++v) {
          const p = cap.positions[v];
          verify(Math.abs(Math.hypot(p.x, p.z) - radius) < 1e-3, "rim radius v=" + v);
          verify(Math.abs(p.y) < 1e-9, "rim y v=" + v);
          verify(Math.abs(cap.normals[v].y - 1) < 1e-9, "rim normal v=" + v);
          verify(cap.uvs[v].x >= 0 && cap.uvs[v].x <= 1);
          verify(cap.uvs[v].y >= 0 && cap.uvs[v].y <= 1);
        }
        // No radial hole: the ring never steps more than one wall column or
        // one desktop slit (the cap closes over the gaps).
        const alphas = [];
        for (let v = 1; v <= rim; ++v) {
          alphas.push((azimuth(cap.positions[v]) + 2 * Math.PI) % (2 * Math.PI));
        }
        alphas.sort((x, y) => x - y);
        const stepped = Math.max(span / columns, gap / radius) + 1e-6;
        for (let i = 1; i < alphas.length; ++i) {
          verify(alphas[i] - alphas[i - 1] <= stepped, "hole N=" + n + " g=" + gap);
        }
        verify(alphas[0] + 2 * Math.PI - alphas[alphas.length - 1] <= stepped, "wrap N=" + n + " g=" + gap);
      }
    }
  }

  function test_drum_lid_winding_and_degenerate_input() {
    const cap = Cap.capDrumGeometry(100, 160, 3, 8, 50);
    const a = cap.positions[cap.indexes[0]];
    const b = cap.positions[cap.indexes[1]];
    const c = cap.positions[cap.indexes[2]];
    const ab = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z);
    const ac = Qt.vector3d(c.x - a.x, c.y - a.y, c.z - a.z);
    const cross = Qt.vector3d(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x);
    verify(cross.y > 0);
    // Degenerate input answers EMPTY arrays (an empty ProceduralMesh paints
    // nothing): the holder's other values are still unset mid-sync.
    compare(Cap.capDrumGeometry(0, 160, 3, 8, 50).positions.length, 0);
    compare(Cap.capDrumGeometry(100, 0, 3, 8, 50).positions.length, 0);
    compare(Cap.capDrumGeometry(100, 160, 0, 8, 50).positions.length, 0);
    compare(Cap.capDrumGeometry(100, 160, 3, 8, 0).positions.length, 0);
    compare(Cap.capRingAlphas(0, 160, 100, 8).length, 0);
    compare(Cap.capRingAlphas(3, 0, 100, 8).length, 0);
    compare(Cap.capRingAlphas(3, 160, 100, 0).length, 0);
    compare(Cap.capRingAlphas(3, 160, 100, NaN).length, 0);
  }

  function test_closing_disc_density_covers_the_turn() {
    // The plain disc (floor plate, a lid with no wall to follow) is declared
    // in ONE full turn: a 600 % plate must still keep a sub-pixel facet, or
    // its rim reads as a polygon against the hull.
    const segments = Constants.CAP_DISC_SEGMENTS;
    verify(segments >= 128);
    const disc = Cap.capDiscGeometry(4600, segments, 10);
    compare(disc.positions.length, segments + 1);
    verify(4600 * (1 - Math.cos(Math.PI / segments)) < 1, "sagitta");
    // The drum lid does not use this disc: it reuses the arc column count, so
    // it is N times finer per turn at the same perimeter (glued factory ring).
    const drum = Constants.cylinderRadius(3, 1600, 0);
    compare(Cap.capDrumGeometry(drum, 1600, 3, 64, 10).positions.length, 3 * 64 + 1);
  }

}
