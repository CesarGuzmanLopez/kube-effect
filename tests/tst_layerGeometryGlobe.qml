import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/layerGeometry.js" as G

TestCase {
  name: "LayerGeometryGlobe"

  function test_globe_layer_placement_lands_quad_centres_on_the_ball() {
    // Face-local px -> sphere point in the FACE frame: the sphere centre sits
    // at (0, 0, -R), like globeGeometry.globeLuneGeometry.
    const W = 1600;
    const H = 900;
    const R = 800;
    const halfSpan = Math.PI / 4;
    const rects = [
      { x: 0, y: 0 },
      { x: W / 2, y: H / 2 },
      { x: -W / 2, y: H / 2 },
      { x: W / 2, y: -H / 2 },
      { x: -W / 2, y: -H / 2 },
      { x: W / 4, y: -H / 8 }
    ];
    for (const rect of rects) {
      const p = G.globeLayerPlacement(rect.x, rect.y, H, R, halfSpan);
      compare(p.radius, R);
      // |p| == R measured from the sphere centre; normal == p/|p|.
      const dx = p.position.x;
      const dy = p.position.y;
      const dz = p.position.z + R;
      fuzzyCompare(Math.hypot(dx, dy, dz), R, 1e-6);
      fuzzyCompare(p.normal.x, dx / R, 1e-9);
      fuzzyCompare(p.normal.y, dy / R, 1e-9);
      fuzzyCompare(p.normal.z, dz / R, 1e-9);
      fuzzyCompare(Math.hypot(p.normal.x, p.normal.y, p.normal.z), 1, 1e-9);
      // The ball bulges BEHIND the face plane (towards -z).
      verify(p.position.z <= 1e-9);
    }
    // Face centre: equator at azimuth 0, the normal is the face's own +Z.
    const centre = G.globeLayerPlacement(0, 0, H, R, halfSpan);
    fuzzyCompare(centre.azimuth, 0, 1e-12);
    fuzzyCompare(centre.latitude, 0, 1e-12);
    fuzzyCompare(centre.normal.z, 1, 1e-12);
    fuzzyCompare(centre.position.z, 0, 1e-12);
    // Top/bottom rows land exactly on the band edge (never past the pole).
    const top = G.globeLayerPlacement(0, H / 2, H, R, halfSpan);
    fuzzyCompare(top.latitude, halfSpan, 1e-12);
    fuzzyCompare(top.position.y, R * Math.sin(halfSpan), 1e-6);
    const bottom = G.globeLayerPlacement(0, -H / 2, H, R, halfSpan);
    fuzzyCompare(bottom.latitude, -halfSpan, 1e-12);
    // The lune spans its own width: the face edge lands exactly on the lune
    // edge (W/2 px -> W/(2R) rad). The gap lives in the radius, never in the
    // span, so the mapping does not read it.
    const edge = G.globeLayerPlacement(W / 2, 0, H, R, halfSpan);
    fuzzyCompare(edge.azimuth, 0.5 * W / R, 1e-12);
    fuzzyCompare(Math.hypot(edge.position.x, edge.position.y, edge.position.z + R), R, 1e-6);
  }

  function test_globe_layer_mapping_is_monotone_across_the_face() {
    const W = 1600;
    const H = 900;
    const R = 800;
    const halfSpan = Math.PI / 4;
    // Longitude rises with x and latitude with y: a window keeps its side of
    // the lune and its row (no wrap, no inversion).
    let previousAzimuth = -Infinity;
    let previousLatitude = -Infinity;
    for (let step = 0; step <= 8; ++step) {
      const x = (step / 8 - 0.5) * W;
      const y = (step / 8 - 0.5) * H;
      const alongX = G.globeLayerPlacement(x, 0, H, R, halfSpan);
      const alongY = G.globeLayerPlacement(0, y, H, R, halfSpan);
      verify(alongX.azimuth >= previousAzimuth - 1e-12);
      verify(alongY.latitude >= previousLatitude - 1e-12);
      previousAzimuth = alongX.azimuth;
      previousLatitude = alongY.latitude;
    }
  }

  function test_globe_layer_placement_degrades_to_flat() {
    // No ball radius (flat face / failed globe mesh): radius 0 tells the quad
    // to keep its flat placement instead of collapsing onto the origin.
    const none = G.globeLayerPlacement(120, -80, 900, 0, 0);
    compare(none.radius, 0);
    compare(none.position.z, 0);
    fuzzyCompare(none.normal.z, 1, 1e-12);
    // Garbage coordinates answer the face centre, never NaN.
    const garbage = G.globeLayerPlacement(NaN, undefined, 900, 800, Math.PI / 4);
    compare(garbage.radius, 800);
    verify(Number.isFinite(garbage.position.x) && Number.isFinite(garbage.position.y));
  }

  function test_globe_patch_vertices_lie_on_the_ball() {
    // Face-local px -> the SAME sphere point the lune mesh maps that px to:
    // sphere centre at (0, 0, -R), so |p - centre| == R for EVERY vertex,
    // corners included, and the normal is p/|p|.
    const W = 1600;
    const H = 900;
    const R = 800;
    const halfSpan = Math.PI / 4;
    const rects = [{
      x: 0,
      y: 0,
      w: 400,
      h: 300
    }, {
      x: 0,
      y: 0,
      w: W,
      h: H
    }, {
      x: W / 2 - 50,
      y: H / 2 - 40,
      w: 400,
      h: 300
    }, {
      x: -W / 2 + 100,
      y: -H / 2 + 80,
      w: 600,
      h: 500
    }];
    for (const rect of rects) {
      const patch = G.globeLayerPatch(rect, {
        w: W,
        h: H
      }, {
        radius: R,
        halfSpan: halfSpan
      });
      const cols = G.layerPatchBudget(rect.w, rect.h).cols;
      const rows = G.layerPatchBudget(rect.w, rect.h).rows;
      compare(patch.positions.length, (cols + 1) * (rows + 1));
      compare(patch.normals.length, patch.positions.length);
      compare(patch.uvs.length, patch.positions.length);
      compare(patch.indexes.length, cols * rows * 6);
      for (let k = 0; k < patch.positions.length; ++k) {
        const p = patch.positions[k];
        const n = patch.normals[k];
        fuzzyCompare(Math.hypot(p.x, p.y, p.z + R), R, 1e-3, "on sphere");
        fuzzyCompare(Math.hypot(n.x, n.y, n.z), 1, 1e-6, "unit normal");
        fuzzyCompare(n.x, p.x / R, 1e-6, "radial x");
        fuzzyCompare(n.y, p.y / R, 1e-6, "radial y");
        fuzzyCompare(n.z, (p.z + R) / R, 1e-6, "radial z");
      }
    }
  }

  function test_globe_patch_mapping_and_uvs() {
    const W = 1600;
    const H = 900;
    const R = 800;
    const halfSpan = Math.PI / 4;
    const rect = {
      x: 100,
      y: -50,
      w: 480,
      h: 480
    };
    const patch = G.globeLayerPatch(rect, {
      w: W,
      h: H
    }, {
      radius: R,
      halfSpan: halfSpan
    });
    // 4 columns, 2 rows: 5 x 3 vertices, quad row-major from the bottom-left.
    compare(patch.positions.length, 15);
    compare(patch.uvs.length, 15);
    fuzzyCompare(patch.uvs[0].x, 0, 1e-9);
    fuzzyCompare(patch.uvs[0].y, 0, 1e-9);
    fuzzyCompare(patch.uvs[14].x, 1, 1e-9);
    fuzzyCompare(patch.uvs[14].y, 1, 1e-9);
    // Window-relative and monotone: u rises left to right, v bottom to top.
    for (let row = 0; row < 3; ++row) {
      for (let col = 1; col < 5; ++col) {
        verify(patch.uvs[row * 5 + col].x > patch.uvs[row * 5 + col - 1].x);
      }
    }
    for (let row = 1; row < 3; ++row) {
      for (let col = 0; col < 5; ++col) {
        verify(patch.uvs[row * 5 + col].y > patch.uvs[(row - 1) * 5 + col].y);
      }
    }
    // Every triangle winds CCW from outside: its face normal agrees with the
    // stored radial normal.
    for (let t = 0; t < patch.indexes.length; t += 3) {
      const p0 = patch.positions[patch.indexes[t]];
      const p1 = patch.positions[patch.indexes[t + 1]];
      const p2 = patch.positions[patch.indexes[t + 2]];
      const e1 = {
        x: p1.x - p0.x,
        y: p1.y - p0.y,
        z: p1.z - p0.z
      };
      const e2 = {
        x: p2.x - p0.x,
        y: p2.y - p0.y,
        z: p2.z - p0.z
      };
      const n = patch.normals[patch.indexes[t]];
      const cross = {
        x: e1.y * e2.z - e1.z * e2.y,
        y: e1.z * e2.x - e1.x * e2.z,
        z: e1.x * e2.y - e1.y * e2.x
      };
      verify(cross.x * n.x + cross.y * n.y + cross.z * n.z > 0, "winding");
    }
    // The window never reads the gap: a full-width window lands on the lune
    // edge (W/2R) exactly like the mesh, whose span is the face width.
    const full = G.globeLayerPatch({
      x: 0,
      y: 0,
      w: W,
      h: H
    }, {
      w: W,
      h: H
    }, {
      radius: R,
      halfSpan: halfSpan
    });
    const last = full.positions[full.positions.length - 1];
    fuzzyCompare(Math.atan2(last.x, last.z + R), W / (2 * R), 1e-5);
    fuzzyCompare(Math.asin(last.y / R), halfSpan, 1e-5);
  }

  function test_globe_patch_never_leaves_the_face() {
    const W = 1600;
    const H = 900;
    const R = 800;
    const halfSpan = Math.PI / 4;
    // A window wider and taller than the face, off centre: the patch clamps
    // to the lune borders (longitude +-W/(2R), latitude +-halfSpan).
    const patch = G.globeLayerPatch({
      x: 400,
      y: 300,
      w: 3 * W,
      h: 3 * H
    }, {
      w: W,
      h: H
    }, {
      radius: R,
      halfSpan: halfSpan
    });
    verify(patch.positions.length > 0);
    for (const p of patch.positions) {
      // float32 storage: compare with an absolute angle tolerance, not in ulps.
      verify(Math.abs(Math.atan2(p.x, p.z + R)) <= W / (2 * R) + 1e-5);
      verify(Math.abs(Math.asin(p.y / R)) <= halfSpan + 1e-5);
    }
  }

  function test_drum_patch_wraps_the_arc() {
    const W = 1600;
    const H = 900;
    const R = 400;
    // A window crossing the drum rim clamps to the arc: the drum does not
    // bend vertically, so only x is cut.
    const rect = {
      x: W / 2 - 100,
      y: 60,
      w: 400,
      h: 300
    };
    const patch = G.cylinderLayerPatch(rect, {
      w: W,
      h: H
    }, {
      radius: R
    });
    const cols = G.layerPatchBudget(rect.w, rect.h).cols;
    const rows = G.layerPatchBudget(rect.w, rect.h).rows;
    compare(patch.positions.length, (cols + 1) * (rows + 1));
    compare(patch.indexes.length, cols * rows * 6);
    for (let k = 0; k < patch.positions.length; ++k) {
      const p = patch.positions[k];
      const n = patch.normals[k];
      // Same drum as the arc mesh: axis at (0, 0, -R), radial normals.
      fuzzyCompare(Math.hypot(p.x, p.z + R), R, 1e-3, "on drum");
      verify(Math.abs(p.y) <= H / 2 + 1e-9);
      verify(Math.abs(Math.atan2(p.x, p.z + R)) <= W / (2 * R) + 1e-5);
      fuzzyCompare(n.y, 0, 1e-12);
      fuzzyCompare(n.x, p.x / R, 1e-6);
      fuzzyCompare(n.z, (p.z + R) / R, 1e-6);
    }
    // Vertically flat: y rises with the row, bottom row at the rect bottom.
    fuzzyCompare(patch.positions[0].y, 60 - 150, 1e-9);
    fuzzyCompare(patch.positions[patch.positions.length - 1].y, 60 + 150, 1e-9);
    // Window-relative UVs against the UNCLAMPED rect: the clamped right edge
    // lands at u = 0.75, so the capture crops the window instead of
    // stretching it.
    fuzzyCompare(patch.uvs[0].x, 0, 1e-9);
    fuzzyCompare(patch.uvs[0].y, 0, 1e-9);
    fuzzyCompare(patch.uvs[patch.uvs.length - 1].x, 0.75, 1e-6);
    fuzzyCompare(patch.uvs[patch.uvs.length - 1].y, 1, 1e-9);
  }

  function test_curved_patches_degenerate_to_empty() {
    // Degenerate input answers empty arrays: the caller keeps the flat quad
    // (never a NaN binding, never a mesh without vertices).
    compare(G.globeLayerPatch({
      x: 0,
      y: 0,
      w: 0,
      h: 100
    }, {
      w: 1600,
      h: 900
    }, {
      radius: 800,
      halfSpan: Math.PI / 4
    }).positions.length, 0);
    compare(G.globeLayerPatch({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, {
      w: 0,
      h: 900
    }, {
      radius: 800
    }).positions.length, 0);
    compare(G.globeLayerPatch({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, {
      w: 1600,
      h: 900
    }, {
      radius: 0
    }).indexes.length, 0);
    compare(G.cylinderLayerPatch({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, {
      w: 1600,
      h: 900
    }, {
      radius: NaN
    }).positions.length, 0);
    compare(G.cylinderLayerPatch({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, {
      w: 1600,
      h: 900
    }, {
      radius: -3
    }).positions.length, 0);
    // A window entirely off the face clamps to nothing.
    compare(G.globeLayerPatch({
      x: 5000,
      y: 0,
      w: 100,
      h: 100
    }, {
      w: 1600,
      h: 900
    }, {
      radius: 800,
      halfSpan: Math.PI / 4
    }).positions.length, 0);
    // Missing rect/face/layout objects answer empty arrays, never throw.
    compare(G.globeLayerPatch(null, null, null).positions.length, 0);
    compare(G.cylinderLayerPatch(undefined, undefined, undefined).positions.length, 0);
  }
}
