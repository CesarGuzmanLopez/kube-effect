import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/layerGeometry.js" as G
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

TestCase {
  name: "LayerGeometryStar"

  function test_star_surface_lies_on_the_panel_halves() {
    const W = 1600;
    const H = 900;
    // Folded (inverted V): the shipped panel mesh owns the planes.
    const tent = 20;
    const folded = Star.starPanelGeometry(W, H, tent);
    const depth = 0.5 * W * Math.sin(tent * Math.PI / 180);
    for (const px of [-W / 2, -W / 4, -1, 1, W / 4, W / 2]) {
      const s = G.starLayerSurface(px, 100, W, H, false, tent);
      const half = px < 0 ? 0 : 4;
      const v = folded.positions[half];
      const n = folded.normals[half];
      // Flat half: the surface point is ON its panel plane and the normal is
      // the panel's outward unit.
      // The mesh stores float32: compare in px, not in ulps.
      fuzzyCompare(n.x * (s.position.x - v.x) + n.z * (s.position.z - v.z), 0, 0.05);
      fuzzyCompare(s.normal.x, n.x, 1e-9);
      fuzzyCompare(s.normal.z, n.z, 1e-9);
      // Exact mapping of the face texture px.
      fuzzyCompare(s.position.x, Math.cos(tent * Math.PI / 180) * px, 1e-6);
      fuzzyCompare(s.position.z, depth * (Math.abs(px) / (W / 2) - 1), 1e-6);
      fuzzyCompare(s.position.y, 100, 1e-9);
    }
    const foldCrease = G.starLayerSurface(0, 0, W, H, false, tent);
    fuzzyCompare(foldCrease.position.z, -depth, 1e-9);
    compare(foldCrease.normal, { x: 0, y: 0, z: 1 });
    // Point layout (one panel per star point): same check against its mesh.
    const phi = Star.starPointAngle(W, 6, 70);
    const point = Star.starPointPanelGeometry(W, H, phi);
    for (const px of [-W / 2, -W / 8, W / 8, W / 2]) {
      const s = G.starLayerSurface(px, -50, W, H, true, phi);
      const half = px < 0 ? 0 : 4;
      const v = point.positions[half];
      const n = point.normals[half];
      // The mesh stores float32: compare in px, not in ulps.
      fuzzyCompare(n.x * (s.position.x - v.x) + n.z * (s.position.z - v.z), 0, 0.05);
      fuzzyCompare(s.normal.x, n.x, 1e-9);
      fuzzyCompare(s.normal.z, n.z, 1e-9);
      fuzzyCompare(s.position.x, Math.sin(phi * Math.PI / 360) * px, 1e-6);
      fuzzyCompare(s.position.z, -Math.cos(phi * Math.PI / 360) * Math.abs(px), 1e-6);
    }
    fuzzyCompare(G.starLayerSurface(0, 0, W, H, true, phi).position.z, 0, 1e-12);
    // Degenerate input keeps the caller on the flat placement.
    compare(G.starLayerSurface(0, 0, 0, H, false, tent), null);
    compare(G.starLayerSurface(0, 0, W, H, false, NaN), null);
  }

  function test_star_patch_splits_at_the_crease() {
    const W = 1600;
    const H = 900;
    const tent = 20;
    const depth = 0.5 * W * Math.sin(tent * Math.PI / 180);
    // Window centred on the crease: two flat halves, UV split 0..0.5/0.5..1.
    const full = G.starLayerPatch({ x: 0, y: 0, w: W, h: H }, { w: W, h: H }, { pointPanels: false, angle: tent });
    compare(full.positions.length, 8);
    compare(full.normals.length, 8);
    compare(full.uvs.length, 8);
    compare(full.indexes.length, 12);
    const us = full.uvs.map((uv) => uv.x);
    fuzzyCompare(Math.min(us[0], us[1], us[2], us[3]), 0, 1e-9);
    fuzzyCompare(Math.max(us[0], us[1], us[2], us[3]), 0.5, 1e-9);
    fuzzyCompare(Math.min(us[4], us[5], us[6], us[7]), 0.5, 1e-9);
    fuzzyCompare(Math.max(us[4], us[5], us[6], us[7]), 1, 1e-9);
    // Each half is coplanar with its panel half and keeps its normal.
    for (const half of [0, 4]) {
      const n = full.normals[half];
      for (let k = 0; k < 4; ++k) {
        const p = full.positions[half + k];
        fuzzyCompare(n.x * p.x + n.z * (p.z + depth), 0, 0.05);
        verify(Math.abs(p.x) <= 0.5 * W * Math.cos(tent * Math.PI / 180) + 1e-6);
      }
    }
    // The two halves share the crease edge exactly (no crack).
    for (const i of [1, 2]) {
      fuzzyCompare(full.positions[i].x, 0, 1e-6);
      fuzzyCompare(full.positions[i].z, -depth, 0.01);
    }
    for (const i of [4, 7]) {
      fuzzyCompare(full.positions[i].x, 0, 1e-6);
      fuzzyCompare(full.positions[i].z, -depth, 0.01);
    }
    // CCW from outside: every triangle winds along its stored half normal.
    for (let t = 0; t < full.indexes.length; t += 3) {
      const p0 = full.positions[full.indexes[t]];
      const p1 = full.positions[full.indexes[t + 1]];
      const p2 = full.positions[full.indexes[t + 2]];
      const e1 = { x: p1.x - p0.x, y: p1.y - p0.y, z: p1.z - p0.z };
      const e2 = { x: p2.x - p0.x, y: p2.y - p0.y, z: p2.z - p0.z };
      const n = full.normals[full.indexes[t]];
      const cx = e1.y * e2.z - e1.z * e2.y;
      const cz = e1.x * e2.y - e1.y * e2.x;
      const len = Math.hypot(cx, cz);
      fuzzyCompare(cx / len, n.x, 1e-6, "winding folded x");
      fuzzyCompare(cz / len, n.z, 1e-6, "winding folded z");
    }
    // A window fully on one half is a single flat quad.
    const leftOnly = G.starLayerPatch({ x: -200, y: 0, w: 200, h: H }, { w: W, h: H }, { pointPanels: false, angle: tent });
    compare(leftOnly.positions.length, 4);
    compare(leftOnly.indexes.length, 6);
    fuzzyCompare(leftOnly.uvs[0].x, 0, 1e-9);
    fuzzyCompare(leftOnly.uvs[1].x, 1, 1e-9);
    // Straddling: the crease is the middle of the window (u = 0.5).
    const straddle = G.starLayerPatch({ x: 0, y: 0, w: W / 2, h: H }, { w: W, h: H }, { pointPanels: false, angle: tent });
    compare(straddle.positions.length, 8);
    fuzzyCompare(Math.max(straddle.uvs[0].x, straddle.uvs[1].x, straddle.uvs[2].x, straddle.uvs[3].x), 0.5, 1e-9);
    fuzzyCompare(Math.min(straddle.uvs[4].x, straddle.uvs[5].x, straddle.uvs[6].x, straddle.uvs[7].x), 0.5, 1e-9);
    // A window wider than the face is clamped to the panel: never outside it.
    const wide = G.starLayerPatch({ x: 0, y: 0, w: 3 * W, h: H }, { w: W, h: H }, { pointPanels: false, angle: tent });
    for (const p of wide.positions) {
      verify(Math.abs(p.x) <= 0.5 * W * Math.cos(tent * Math.PI / 180) + 1e-6);
      verify(p.z <= 0.05 && p.z >= -depth - 0.05);
    }
    // Point layout: same split, halves on the point panel planes.
    const phi = Star.starPointAngle(W, 6, 70);
    const pointPatch = G.starLayerPatch({ x: 0, y: 0, w: W, h: H }, { w: W, h: H }, { pointPanels: true, angle: phi });
    compare(pointPatch.positions.length, 8);
    fuzzyCompare(Math.max(pointPatch.uvs[0].x, pointPatch.uvs[1].x, pointPatch.uvs[2].x, pointPatch.uvs[3].x), 0.5, 1e-9);
    fuzzyCompare(Math.min(pointPatch.uvs[4].x, pointPatch.uvs[5].x, pointPatch.uvs[6].x, pointPatch.uvs[7].x), 0.5, 1e-9);
    const spanX = 0.5 * W * Math.sin(phi * Math.PI / 360);
    for (const p of pointPatch.positions) {
      verify(Math.abs(p.x) <= spanX + 0.01);
      verify(p.z <= 0.01);
    }
    for (const half of [0, 4]) {
      const n = pointPatch.normals[half];
      for (let k = 0; k < 4; ++k) {
        const p = pointPatch.positions[half + k];
        fuzzyCompare(n.x * p.x + n.z * p.z, 0, 0.05);
      }
    }
    for (let t = 0; t < pointPatch.indexes.length; t += 3) {
      const p0 = pointPatch.positions[pointPatch.indexes[t]];
      const p1 = pointPatch.positions[pointPatch.indexes[t + 1]];
      const p2 = pointPatch.positions[pointPatch.indexes[t + 2]];
      const e1 = { x: p1.x - p0.x, y: p1.y - p0.y, z: p1.z - p0.z };
      const e2 = { x: p2.x - p0.x, y: p2.y - p0.y, z: p2.z - p0.z };
      const n = pointPatch.normals[pointPatch.indexes[t]];
      const cx = e1.y * e2.z - e1.z * e2.y;
      const cz = e1.x * e2.y - e1.y * e2.x;
      const len = Math.hypot(cx, cz);
      fuzzyCompare(cx / len, n.x, 1e-6, "winding point x");
      fuzzyCompare(cz / len, n.z, 1e-6, "winding point z");
    }
    // Degenerate rect / no fold angle draws nothing (never a NaN binding).
    compare(G.starLayerPatch({ x: 0, y: 0, w: W, h: H }, { w: W, h: H }, { pointPanels: false, angle: NaN }).positions.length, 0);
    compare(G.starLayerPatch({ x: 0, y: 0, w: W, h: H }, { w: W, h: H }, { pointPanels: true }).positions.length, 0);
    compare(G.starLayerPatch({ x: 0, y: 0, w: 0, h: H }, { w: W, h: H }, { pointPanels: false, angle: tent }).positions.length, 0);
    compare(G.starLayerPatch({ x: 0, y: 0, w: W, h: H }, { w: 0, h: H }, { pointPanels: false, angle: tent }).positions.length, 0);
  }

  function test_layer_patch_budget_follows_the_window_px() {
    // One column per 120 px, one row per 240 px, clamped to 16 x 8: the
    // vertex budget of one bent window never outgrows the face mesh.
    compare(G.layerPatchBudget(800, 600), {
      cols: 7,
      rows: 3
    });
    compare(G.layerPatchBudget(1920, 1080), {
      cols: 16,
      rows: 5
    });
    compare(G.layerPatchBudget(120, 240), {
      cols: 1,
      rows: 1
    });
    compare(G.layerPatchBudget(121, 241), {
      cols: 2,
      rows: 2
    });
    compare(G.layerPatchBudget(4000, 4000), {
      cols: 16,
      rows: 8
    });
    // Degenerate sizes still answer one cell (never 0 vertices per axis).
    compare(G.layerPatchBudget(0, 0), {
      cols: 1,
      rows: 1
    });
    compare(G.layerPatchBudget(undefined, NaN), {
      cols: 1,
      rows: 1
    });
  }
}
