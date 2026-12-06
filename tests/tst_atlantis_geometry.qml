import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisGeometry.js" as Geo

// Atlantis footprint geometry: containment predicates, uniform-area sampler
// and emission corners. Pure JS, no KWin, no scene.
TestCase {
  name: "AtlantisGeometry"

  function test_face_normals_square() {
    const n = Geo.faceNormals(4, 0);
    compare(n.length, 4);
    compare(Math.abs(n[0].x - 0) < 1e-9 && Math.abs(n[0].z - 1) < 1e-9, true);
    compare(Math.abs(n[1].x - 1) < 1e-9 && Math.abs(n[1].z - 0) < 1e-9, true);
  }

  function test_polygon_corners_square() {
    const c = Geo.polygonCorners(4, 100, 0, false, 0);
    compare(c.length, 4);
    // rho = a/cos(pi/4); corners at 45 deg azimuths: (±100, ±100).
    compare(Math.abs(c[0].x - 100) < 1e-6, true);
    compare(Math.abs(c[0].z - 100) < 1e-6, true);
    // Every corner lies ON two face planes, never past them.
    for (const p of c) {
      compare(Geo.insideWalls(p.x, p.z, {
        sides: 4,
        apothem: 100,
        azimuth0: 0
      }, 0), true);
    }
  }

  function test_polygon_corners_triangle_and_hex() {
    const t = Geo.polygonCorners(3, 100, 0, false, 0);
    compare(t.length, 3);
    for (const p of t) {
      compare(Math.abs(Math.sqrt(p.x * p.x + p.z * p.z) - 200) < 1e-6, true);
      compare(Geo.insideWalls(p.x, p.z, {
        sides: 3,
        apothem: 100,
        azimuth0: 0
      }, 0), true);
    }
    const h = Geo.polygonCorners(6, 300, 0, false, 0);
    compare(h.length, 6);
    for (const p of h) {
      compare(Geo.insideWalls(p.x, p.z, {
        sides: 6,
        apothem: 300,
        azimuth0: 0
      }, 0), true);
    }
  }

  function test_corners_azimuth_offset() {
    const a = Geo.polygonCorners(4, 100, 0, false, 0);
    const b = Geo.polygonCorners(4, 100, 0, false, 90);
    // +90 deg azimuth: x' = z, z' = -x.
    compare(Math.abs(a[0].z - b[0].x) < 1e-6, true);
    compare(Math.abs(a[0].x + b[0].z) < 1e-6, true);
  }

  function test_corners_cylinder() {
    const c = Geo.polygonCorners(5, 100, 200, true, 0);
    compare(c.length, 5);
    for (const p of c) {
      compare(Math.abs(Math.sqrt(p.x * p.x + p.z * p.z) - 200) < 1e-6, true);
    }
    compare(Math.abs(c[0].x - 0) < 1e-6, true);
    compare(Math.abs(c[0].z - 200) < 1e-6, true);
  }

  function test_corners_degenerate() {
    compare(Geo.polygonCorners(2, 100, 0, false, 0).length, 0);
    compare(Geo.polygonCorners(4, 0, 0, false, 0).length, 0);
    compare(Geo.polygonCorners(4, -5, 0, false, 0).length, 0);
    compare(Geo.polygonCorners(4, 100, 0, true, 0).length, 0);
    compare(Geo.polygonCorners(NaN, 100, 0, false, 0).length, 0);
  }

  function test_sheet_ends() {
    const e = Geo.sheetEnds(700);
    compare(e.length, 2);
    compare(e[0].x, -350);
    compare(e[1].x, 350);
    compare(Geo.sheetEnds(0).length, 0);
    compare(Geo.sheetEnds("garbage").length, 0);
  }

  function test_inside_walls_modes() {
    compare(Geo.insideWalls(0, 0, {
      halfX: 100,
      halfZ: 100
    }, 0), true);
    compare(Geo.insideWalls(99, 0, {
      halfX: 100,
      halfZ: 100
    }, 0), true);
    compare(Geo.insideWalls(101, 0, {
      halfX: 100,
      halfZ: 100
    }, 0), false);
    compare(Geo.insideWalls(95, 0, {
      halfX: 100,
      halfZ: 100
    }, 10), false);
    compare(Geo.insideWalls(0, 190, {
      cylinder: true,
      radius: 200
    }, 0), true);
    compare(Geo.insideWalls(0, 201, {
      cylinder: true,
      radius: 200
    }, 0), false);
    // Bounding-box corner region: inside [-rho, rho]^2 but OUTSIDE the N-gon.
    compare(Geo.insideWalls(400, 400, {
      sides: 4,
      apothem: 350,
      azimuth0: 0
    }, 0), false);
    compare(Geo.insideWalls(340, 0, {
      sides: 4,
      apothem: 350,
      azimuth0: 0
    }, 0), true);
    compare(Geo.insideWalls(0, 0, null, 0), false);
    compare(Geo.insideWalls(0, 0, {
      sides: 4,
      apothem: 0
    }, 0), false);
  }

  // Uniform-area sampling: every draw lands inside, and the cloud reaches
  // the outer footprint (no centre ring bias).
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
      const p = Geo.samplePoint(walls, draw, 10);
      compare(Geo.insideWalls(p.x, p.z, walls, 10), true);
      far = Math.max(far, Math.sqrt(p.x * p.x + p.z * p.z));
    }
    compare(far > 0.7 * (300 / Math.cos(Math.PI / 6)), true);
  }

  function test_clamp_to_walls_polygon() {
    const walls = {
      sides: 4,
      apothem: 350,
      azimuth0: 0
    };
    const out = Geo.clampToWalls(400, 400, walls, 12);
    compare(Geo.insideWalls(out.x, out.z, walls, 12), true);
    const edge = Geo.clampToWalls(349, 0, walls, 12);
    compare(edge.x <= 338 + 1e-9, true);
    const mid = Geo.clampToWalls(10, -20, walls, 12);
    compare(mid.x, 10);
    compare(mid.z, -20);
  }

  function test_clamp_to_walls_cylinder_and_box() {
    const c = Geo.clampToWalls(0, 600, {
      cylinder: true,
      radius: 557
    }, 12);
    compare(Math.abs(Math.sqrt(c.x * c.x + c.z * c.z) - 545) < 1e-6, true);
    const b = Geo.clampToWalls(200, -200, {
      halfX: 100,
      halfZ: 100
    }, 10);
    compare(b.x, 90);
    compare(b.z, -90);
    const d = Geo.clampToWalls(50, 50, {
      sides: 4,
      apothem: 0
    }, 0);
    compare(d.x, 0);
    compare(d.z, 0);
  }

  // Mirror reflection LOD: only front-facing faces contribute quads.
  function test_front_facing() {
    compare(Geo.frontFacing(0, 0), true);
    compare(Geo.frontFacing(90, 0), false);
    compare(Geo.frontFacing(180, 0), false);
    compare(Geo.frontFacing(45, 0), true);
    compare(Geo.frontFacing(0, 180), false);
    compare(Geo.frontFacing(180, 180), true);
    compare(Geo.frontFacing(90, 90), true);
  }

  function test_sample_point_degenerate() {
    const p = Geo.samplePoint({
      sides: 2,
      apothem: 0
    }, function () {
      return 0.5;
    }, 0);
    compare(p.x, 0);
    compare(p.z, 0);
  }
}
