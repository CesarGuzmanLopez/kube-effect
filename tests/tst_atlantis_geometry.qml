import QtQuick
import QtTest 1.0
import "../package/contents/ui/domain/common/geometry/hullGeometry.js" as Hull

// Atlantis footprint geometry: containment predicates, uniform-area sampler
// and emission corners. Pure JS, no KWin, no scene.
TestCase {
  name: "AtlantisGeometry"


  function test_face_normals_square() {
    const n = Hull.faceNormals(4, 0);
    compare(n.length, 4);
    compare(Math.abs(n[0].x - 0) < 1e-9 && Math.abs(n[0].z - 1) < 1e-9, true);
    compare(Math.abs(n[1].x - 1) < 1e-9 && Math.abs(n[1].z - 0) < 1e-9, true);
  }


  function test_polygon_corners_square() {
    const c = Hull.polygonCorners(4, 100, 0, false, 0);
    compare(c.length, 4);
    // rho = a/cos(pi/4); corners at 45 deg azimuths: (±100, ±100).
    compare(Math.abs(c[0].x - 100) < 1e-6, true);
    compare(Math.abs(c[0].z - 100) < 1e-6, true);
    // Every corner lies ON two face planes, never past them.
    for (const p of c) {
      compare(Hull.insideWalls(p.x, p.z, {
        sides: 4,
        apothem: 100,
        azimuth0: 0
      }, 0), true);
    }
  }

  function test_sample_point_uniform_inside() {
    let s = 12345;
    function draw() {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 0x80000000;
    }
    const walls = {
      sides: 6,
      apothem: 300,
      azimuth0: 0
    };
    let far = 0;
    for (let i = 0; i < 200; i++) {
      const p = Hull.samplePoint(walls, draw, 10);
      compare(Hull.insideWalls(p.x, p.z, walls, 10), true);
      far = Math.max(far, Math.sqrt(p.x * p.x + p.z * p.z));
    }
    compare(far > 0.7 * (300 / Math.cos(Math.PI / 6)), true);
  }

}
