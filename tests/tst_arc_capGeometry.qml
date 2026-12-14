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
    // the REAL arc mesh's bottom row is placed exactly like Cube places a face
    // (rotate k*slot about +Y around the drum axis, then push it out to R) and
    // must land on a rim vertex, so the two meshes share their bottom edge (no
    // sub-pixel crack at the face edges) and the silhouette follows the wall.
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
        // Wall seam: the arc mesh's bottom row under the Cube placement.
        const arc = Arc.cylinderArcGeometry(width, height, radius, columns);
        for (let k = 0; k < n; ++k) {
          const angle = k * slot;
          const sine = Math.sin(angle);
          const cosine = Math.cos(angle);
          for (let i = 0; i <= columns; ++i) {
            const p = arc.positions[2 * i]; // bottom vertex of column i
            // Node offset (0, 0, R) then the face's yaw about +Y. The cap mesh
            // is local to its node (capPlan.y = +-H/2), so the seam is compared
            // in the cap plane: same x/z, y = 0.
            const x = p.x;
            const z = p.z + radius;
            const wall = Qt.vector3d(x * cosine + z * sine, 0, -x * sine + z * cosine);
            let best = 1e9;
            for (let v = 1; v <= rim; ++v) {
              const q = cap.positions[v];
              best = Math.min(best, Math.hypot(q.x - wall.x, q.y - wall.y, q.z - wall.z));
            }
            // Both arrays are float32 (Qt.vector3d): the seam is shared to ~1e-3 px.
            verify(best < 0.01, "seam N=" + n + " g=" + gap + " k=" + k + " i=" + i + " d=" + best);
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
    // Every triangle of a gapped and a glued ring faces +Y (CCW from above):
    // the winding must hold across the slit chords too, not just on the first
    // fan slice.
    for (const gap of [0, 80]) {
      const radius = Constants.cylinderRadius(3, 1600, gap);
      const cap = Cap.capDrumGeometry(radius, 1600, 3, 8, 50);
      for (let t = 0; t < cap.indexes.length; t += 3) {
        const a = cap.positions[cap.indexes[t]];
        const b = cap.positions[cap.indexes[t + 1]];
        const c = cap.positions[cap.indexes[t + 2]];
        const ab = Qt.vector3d(b.x - a.x, b.y - a.y, b.z - a.z);
        const ac = Qt.vector3d(c.x - a.x, c.y - a.y, c.z - a.z);
        const cross = Qt.vector3d(ab.y * ac.z - ab.z * ac.y, ab.z * ac.x - ab.x * ac.z, ab.x * ac.y - ab.y * ac.x);
        verify(cross.y > 0, "winding g=" + gap + " t=" + t);
      }
    }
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
    // A span wider than its own slot cannot come from cylinderRadius (the
    // faces would overlap): the ring refuses it instead of folding over.
    compare(Cap.capRingAlphas(3, 5000, 100, 8).length, 0);
  }

  function test_drum_lid_ring_edges() {
    // One desktop on a slot: the ring closes over the whole turn with a single
    // chord between the last and first column.
    const lone = Cap.capRingAlphas(1, 628.3185307179587, 100, 8);
    compare(lone.length, 8);
    // A gap as wide as the face (span = half its slot) keeps the arc columns
    // and adds one per join: no degenerate zero-length segment shows up.
    const wide = Cap.capRingAlphas(3, 1600, Constants.cylinderRadius(3, 1600, 1600), 8);
    compare(wide.length, 3 * 9);
    const glued = Cap.capRingAlphas(3, 1600, 3 * 1600 / (2 * Math.PI), 8);
    compare(glued.length, 3 * 8);
    // W/R within RING_GLUE_TOL of the slot counts as glued (the shared
    // boundary column is emitted once); a span PAST its slot is no wall this
    // generator can cap (the faces would overlap) and answers an empty ring,
    // which is also how float noise exactly at the slot is absorbed.
    const slotRadius = 3 * 1600 / (2 * Math.PI);
    compare(Cap.capRingAlphas(3, 1600, slotRadius * (1 + 1e-12), 8).length, 3 * 8);
    compare(Cap.capRingAlphas(3, 1600, slotRadius * (1 - 1e-6), 8).length, 0);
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
    const columns = Constants.CYLINDER_SEGMENTS;
    compare(Cap.capDrumGeometry(drum, 1600, 3, columns, 10).positions.length, 3 * columns + 1);
  }
}
