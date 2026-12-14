import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/layerGeometry.js" as G
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

TestCase {
  name: "LayerGeometry"

  function test_fitted_gap_and_coercion_helpers() {
    // The stack caps at 150 px: a fitting gap is never stretched, a large one
    // shrinks to cap/(rank+1).
    compare(G.fittedGap(100, 4), 30);
    compare(G.fittedGap(100, 9), 15);
    compare(G.fittedGap(10, 4), 10);
    compare(G.fittedGap(0, 4), 0);
    // KConfig arrives as strings; null/empty fall back (not clamp) and a
    // non-finite value answers null.
    compare(G.finiteOr(null), null);
    compare(G.finiteOr(undefined), null);
    compare(G.finiteOr(""), null);
    compare(G.finiteOr("12.5"), 12.5);
    compare(G.finiteOr(NaN), null);
  }

  function test_plate_opacity_default_zero_and_clamp() {
    // Factory default is 0: no veil at all (WindowLayers.qml hides the plate
    // at plateOpacity <= 0.001).
    compare(G.plateOpacity(undefined), 0);
    compare(G.plateOpacity(null), 0);
    compare(G.plateOpacity(""), 0);
    compare(G.plateOpacity("not-a-number"), 0);
    compare(G.plateOpacity(0), 0);
    compare(G.plateOpacity(0.35), 0.35);
    compare(G.plateOpacity("0.5"), 0.5);
    compare(G.plateOpacity(1), 1);
    compare(G.plateOpacity(-2), 0);
    compare(G.plateOpacity(9), 1);
  }

  function test_window_layer_thickness_clamp_and_default() {
    // WindowLayerThickness: Int 0..120, factory 24; 0 is real (flat
    // windows), garbage keeps the factory.
    compare(G.DEFAULT_WINDOW_LAYER_THICKNESS, 24);
    compare(G.windowLayerThickness(undefined), 24);
    compare(G.windowLayerThickness(null), 24);
    compare(G.windowLayerThickness(""), 24);
    compare(G.windowLayerThickness("garbage"), 24);
    compare(G.windowLayerThickness(NaN), 24);
    compare(G.windowLayerThickness(0), 0);
    compare(G.windowLayerThickness(-5), 0);
    compare(G.windowLayerThickness(37), 37);
    compare(G.windowLayerThickness(37.9), 37);
    compare(G.windowLayerThickness("48"), 48);
    compare(G.windowLayerThickness(120), 120);
    compare(G.windowLayerThickness(999), 120);
  }

  function test_gap_and_lod_clamps_fall_back_to_schema_defaults() {
    // GAP 0 is a real "flat pile" value; only unset/garbage uses 41.
    compare(G.gapUnits(undefined), 41);
    compare(G.gapUnits(null), 41);
    compare(G.gapUnits(""), 41);
    compare(G.gapUnits("garbage"), 41);
    compare(G.gapUnits(0), 0);
    compare(G.gapUnits(100), 100);
    compare(G.gapUnits(-5), 0);
    compare(G.gapUnits(601), 600);
    // LOD 0 = all faces; indexes are rounded, then clamped to 0..8.
    compare(G.lodFaces(undefined), 1);
    compare(G.lodFaces(""), 1);
    compare(G.lodFaces(0), 0);
    compare(G.lodFaces(-1), 0);
    compare(G.lodFaces(9), 8);
    compare(G.lodFaces(3.4), 3);
    compare(G.lodFaces(3.6), 4);
    compare(G.lodFaces("4"), 4);
  }

  function test_lod_enables_the_aimed_face_and_its_neighbours() {
    // Six faces on the ring, current face 0, budget 1: 0, 1 and 5 (wrap)
    // instantiate; 2, 3 and 4 pay no capture.
    compare(G.layerWithinLod(0, 0, 6, 1), true);
    compare(G.layerWithinLod(1, 0, 6, 1), true);
    compare(G.layerWithinLod(5, 0, 6, 1), true);
    compare(G.layerWithinLod(2, 0, 6, 1), false);
    compare(G.layerWithinLod(3, 0, 6, 1), false);
    compare(G.layerWithinLod(4, 0, 6, 1), false);
    // Budget 2 on the same ring reaches the two nearest on each side.
    compare(G.layerWithinLod(2, 0, 6, 2), true);
    compare(G.layerWithinLod(4, 0, 6, 2), true);
    compare(G.layerWithinLod(3, 0, 6, 2), false);
    // Budget 0 means every face; a face with no known centre never pays.
    for (let i = 0; i < 6; ++i)
      compare(G.layerWithinLod(i, 0, 6, 0), true);
    compare(G.layerWithinLod(0, -1, 6, 1), false);
  }

  function test_plate_depth_is_behind_every_quad() {
    // Quads sit at +epsilon outward, rank after rank; the plate sits at -2
    // (callers flip the sign), strictly behind all of them and in front of
    // the interior.
    compare(G.plateDepth(), 2);
    for (let rank = 0; rank <= 8; ++rank) {
      verify(G.layerDepthOut(rank, 0) >= 0.01);
      verify(G.layerDepthOut(rank, 600) > 0);
    }
    verify(-G.plateDepth() < G.layerDepthOut(0, 0));
    compare(G.layerDepthOut(0, 0), 0.01);
    compare(G.layerDepthOut(2, 10), 30.01);
  }

  function test_grab_scale_lod_steps_and_pixel_cap() {
    compare(G.grabScale(0, 1920, 1080), 1);
    compare(G.grabScale(1.99, 1920, 1080), 1);
    compare(G.grabScale(2, 1920, 1080), 0.5);
    compare(G.grabScale(3.99, 1920, 1080), 0.5);
    compare(G.grabScale(4, 1920, 1080), 0.25);
    compare(G.grabScale(99, 1920, 1080), 0.25);
    compare(G.grabScale(undefined, 1920, 1080), 1);
    // Absolute pixel ceiling wins over the ratio step.
    compare(G.grabScale(1, 4096, 2160), 0.5);
    compare(G.grabScale(4, 4096, 2160), 0.25);
    compare(G.grabScale(1, 1024, 768), 1);
  }

  function test_rectangles_and_uv_edges() {
    compare(G.visibleSubRect(100, 80, 100, 80), {
      x: 0,
      y: 0,
      w: 100,
      h: 80
    });
    compare(G.visibleSubRect(120, 100, 100, 80), {
      x: 10,
      y: 10,
      w: 100,
      h: 80
    });
    compare(G.visibleSubRect(0, 80, 100, 80), null);
    var uv = G.bboxToUv({
      x: -10,
      y: 10,
      w: 60,
      h: 50
    }, 100, 100);
    compare(uv.u0, 0);
    compare(uv.su, 0.5);
    compare(uv.v0, 0.4);
    compare(uv.sv, 0.5);
    compare(G.bboxToUv({
      x: 0,
      y: 0,
      w: 0,
      h: 3
    }, 100, 100), null);
    compare(G.bboxToUv({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, 100, 100), {
      u0: 0,
      su: 1,
      v0: 0,
      sv: 1
    });
    verify(G.bboxIsFull({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, 100, 100));
    verify(!G.bboxIsFull({
      x: 5,
      y: 0,
      w: 90,
      h: 100
    }, 100, 100));
  }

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

  function test_deform_switch_defaults_on() {
    // WindowLayerDeform: factory ON; only an explicit boolean false is the
    // classic tangent plane (same convention as WindowLayering).
    compare(G.DEFORM_DEFAULT, true);
    compare(G.deformEnabled(undefined), true);
    compare(G.deformEnabled(null), true);
    compare(G.deformEnabled(true), true);
    compare(G.deformEnabled(false), false);
  }

  function test_tangent_plane_placement_is_the_face_plane() {
    // Deform off (and every flat face): the quad sits on the plane tangent to
    // the face centre, z = 0 in the face frame, +Z normal.
    const p = G.planeLayerPlacement(120, -80);
    compare(p.position, { x: 120, y: -80, z: 0 });
    compare(p.normal, { x: 0, y: 0, z: 1 });
    const garbage = G.planeLayerPlacement(NaN, undefined);
    compare(garbage.position.x, 0);
    compare(garbage.position.y, 0);
  }

  function test_cylinder_placement_rides_the_arc() {
    const R = 400;
    const centre = G.cylinderLayerPlacement(0, 0, R);
    compare(centre.azimuth, 0);
    compare(centre.position, { x: 0, y: 0, z: 0 });
    compare(centre.normal, { x: 0, y: 0, z: 1 });
    // Same grab px the arc mesh maps: phi = x/R, point on the drum, axis at
    // (0, 0, -R). Latitude is free, so y passes through untouched.
    for (const x of [-R, -R / 2, R / 3, R]) {
      const p = G.cylinderLayerPlacement(x, 120, R);
      const phi = x / R;
      fuzzyCompare(p.azimuth, phi, 1e-12);
      fuzzyCompare(p.position.x, R * Math.sin(phi), 1e-9);
      fuzzyCompare(p.position.y, 120, 1e-9);
      fuzzyCompare(p.position.z, R * Math.cos(phi) - R, 1e-9);
      fuzzyCompare(Math.hypot(p.position.x, p.position.z + R), R, 1e-7);
      fuzzyCompare(p.normal.x, Math.sin(phi), 1e-12);
      fuzzyCompare(p.normal.y, 0, 1e-12);
      fuzzyCompare(p.normal.z, Math.cos(phi), 1e-12);
      verify(p.position.z <= 1e-9);
    }
    // Degenerate radius answers the flat tangent placement, never a collapse.
    const none = G.cylinderLayerPlacement(150, -40, 0);
    compare(none.radius, 0);
    compare(none.position, { x: 150, y: -40, z: 0 });
    compare(none.normal, { x: 0, y: 0, z: 1 });
  }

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
      // float32 storage: compare in px, not in ulps.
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

  // Smallest patch with a known boundary: the 10 x 10 square in the z = 0
  // plane as two CCW triangles, +Z normals, u/v = x/y / 10. The 0-2 diagonal
  // is shared, so exactly four edges are on the boundary.
  function squarePatch() {
    return {
      positions: [Qt.vector3d(0, 0, 0), Qt.vector3d(10, 0, 0), Qt.vector3d(10, 10, 0), Qt.vector3d(0, 10, 0)],
      normals: [Qt.vector3d(0, 0, 1), Qt.vector3d(0, 0, 1), Qt.vector3d(0, 0, 1), Qt.vector3d(0, 0, 1)],
      uvs: [Qt.vector2d(0, 0), Qt.vector2d(1, 0), Qt.vector2d(1, 1), Qt.vector2d(0, 1)],
      indexes: [0, 1, 2, 0, 2, 3]
    };
  }

  function test_patch_offset_is_the_slab_front_cover() {
    const square = squarePatch();
    // distance 0 is the identity copy: same pose, same UV frame, same
    // triangles (the front cover never resamples the capture).
    const same = G.patchOffset(square, 0);
    compare(same.positions.length, 4);
    compare(same.positions[0], {
      x: 0,
      y: 0,
      z: 0
    });
    compare(same.positions[2], {
      x: 10,
      y: 10,
      z: 0
    });
    compare(same.normals.length, 4);
    compare(same.uvs.length, 4);
    compare(same.indexes.length, 6);
    for (let i = 0; i < 6; ++i) {
      compare(same.indexes[i], square.indexes[i]);
    }
    // Garbage distance answers the identity too, never a NaN geometry.
    compare(G.patchOffset(square, undefined).positions[1], {
      x: 10,
      y: 0,
      z: 0
    });
    compare(G.patchOffset(square, "garbage").positions[3], {
      x: 0,
      y: 10,
      z: 0
    });
    // Positive distance: every vertex exactly the distance along its own
    // normal, x/y and UVs untouched.
    const out = G.patchOffset(square, 3);
    for (let i = 0; i < 4; ++i) {
      fuzzyCompare(out.positions[i].x, square.positions[i].x, 1e-12);
      fuzzyCompare(out.positions[i].y, square.positions[i].y, 1e-12);
      fuzzyCompare(out.positions[i].z, 3, 1e-12);
      fuzzyCompare(out.uvs[i].x, square.uvs[i].x, 1e-12);
      fuzzyCompare(out.uvs[i].y, square.uvs[i].y, 1e-12);
    }
    // The rim reuses the same displacement: its shifted corners land on the
    // front cover.
    const rim = G.edgeRimPatch(square, 3);
    for (let wall = 0; wall < rim.positions.length / 4; ++wall) {
      fuzzyCompare(rim.positions[wall * 4 + 2].z, 3, 1e-12);
      fuzzyCompare(rim.positions[wall * 4 + 3].z, 3, 1e-12);
    }
    // Degenerate: no patch, or a normals array that does not match.
    compare(G.patchOffset(null, 3).positions.length, 0);
    compare(G.patchOffset(undefined, 3).positions.length, 0);
    compare(G.patchOffset({
      positions: [Qt.vector3d(1, 2, 3)],
      normals: []
    }, 3).positions.length, 0);
  }

  function test_edge_rim_patch_extrudes_the_boundary_loop() {
    const square = squarePatch();
    const thickness = 4;
    const rim = G.edgeRimPatch(square, thickness);
    // Four boundary edges -> four walls -> four vertices and two triangles
    // each.
    compare(rim.positions.length, 16);
    compare(rim.normals.length, 16);
    compare(rim.uvs.length, 16);
    compare(rim.indexes.length, 24);
    for (let wall = 0; wall < 4; ++wall) {
      const base = wall * 4;
      // Quad (a, b, b', a'): a and b sit on the rear cover, b' and a' exactly
      // the slab depth out along their patch normal (+Z here).
      fuzzyCompare(rim.positions[base].z, 0, 1e-12);
      fuzzyCompare(rim.positions[base + 1].z, 0, 1e-12);
      fuzzyCompare(rim.positions[base + 2].z, thickness, 1e-12);
      fuzzyCompare(rim.positions[base + 3].z, thickness, 1e-12);
      for (const shifted of [2, 3]) {
        const source = rim.positions[base + 3 - shifted];
        const target = rim.positions[base + shifted];
        fuzzyCompare(target.x, source.x, 1e-12);
        fuzzyCompare(target.y, source.y, 1e-12);
        fuzzyCompare(Math.hypot(target.x - source.x, target.y - source.y, target.z - source.z), thickness, 1e-12);
      }
      // UVs are copied from the source vertex (the depth adds none).
      for (let k = 0; k < 4; ++k) {
        fuzzyCompare(rim.uvs[base + k].x, rim.positions[base + k].x / 10, 1e-12);
        fuzzyCompare(rim.uvs[base + k].y, rim.positions[base + k].y / 10, 1e-12);
      }
      // One flat wall: four identical unit normals, in the patch plane and
      // pointing away from the patch centre (5, 5).
      const normal = rim.normals[base];
      for (let k = 1; k < 4; ++k) {
        fuzzyCompare(rim.normals[base + k].x, normal.x, 1e-12);
        fuzzyCompare(rim.normals[base + k].y, normal.y, 1e-12);
        fuzzyCompare(rim.normals[base + k].z, normal.z, 1e-12);
      }
      fuzzyCompare(Math.hypot(normal.x, normal.y, normal.z), 1, 1e-12);
      fuzzyCompare(normal.z, 0, 1e-12);
      const midX = (rim.positions[base].x + rim.positions[base + 1].x) / 2;
      const midY = (rim.positions[base].y + rim.positions[base + 1].y) / 2;
      verify(normal.x * (midX - 5) + normal.y * (midY - 5) > 0, "wall faces away from the patch");
    }
    // Winding agrees with the stored normal (CCW seen from outside).
    for (let t = 0; t < rim.indexes.length; t += 3) {
      const p0 = rim.positions[rim.indexes[t]];
      const p1 = rim.positions[rim.indexes[t + 1]];
      const p2 = rim.positions[rim.indexes[t + 2]];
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
      const n = rim.normals[rim.indexes[t]];
      const cx = e1.y * e2.z - e1.z * e2.y;
      const cy = e1.z * e2.x - e1.x * e2.z;
      const cz = e1.x * e2.y - e1.y * e2.x;
      verify(cx * n.x + cy * n.y + cz * n.z > 0, "winding");
    }
    // Curved patch: the rim rides the same drum, so a shifted vertex sits
    // exactly the thickness further from the axis than its source.
    const W = 1600;
    const H = 900;
    const R = 400;
    const drum = G.cylinderLayerPatch({
      x: 0,
      y: 0,
      w: 400,
      h: 300
    }, {
      w: W,
      h: H
    }, {
      radius: R
    });
    const drumRim = G.edgeRimPatch(drum, 6);
    verify(drumRim.positions.length > 0);
    compare(drumRim.indexes.length, drumRim.positions.length / 4 * 6);
    for (let wall = 0; wall < drumRim.positions.length / 4; ++wall) {
      const rear = drumRim.positions[wall * 4];
      const front = drumRim.positions[wall * 4 + 3];
      fuzzyCompare(Math.hypot(rear.x, rear.z + R), R, 1e-3);
      fuzzyCompare(Math.hypot(front.x, front.z + R), R + 6, 1e-3);
    }
    // Degenerate: no patch, an empty patch, a closed surface (a tetrahedron
    // whose every edge appears twice) and a non-positive depth build nothing.
    // The tetrahedron normals only need to match the vertex count: no edge of
    // it is a boundary, so they are never read.
    compare(G.edgeRimPatch(null, 4).positions.length, 0);
    compare(G.edgeRimPatch(undefined, 4).positions.length, 0);
    compare(G.edgeRimPatch({
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    }, 4).indexes.length, 0);
    const tetra = {
      positions: [Qt.vector3d(0, 0, 0), Qt.vector3d(1, 0, 0), Qt.vector3d(0, 1, 0), Qt.vector3d(0, 0, 1)],
      normals: [Qt.vector3d(0, 0, 1), Qt.vector3d(0, 0, 1), Qt.vector3d(0, 0, 1), Qt.vector3d(0, 0, 1)],
      uvs: [Qt.vector2d(0, 0), Qt.vector2d(1, 0), Qt.vector2d(0, 1), Qt.vector2d(0, 0)],
      indexes: [0, 2, 1, 0, 1, 3, 1, 2, 3, 0, 3, 2]
    };
    compare(G.edgeRimPatch(tetra, 2).positions.length, 0);
    compare(G.edgeRimPatch(square, 0).positions.length, 0);
    compare(G.edgeRimPatch(square, -2).positions.length, 0);
    compare(G.edgeRimPatch(square, undefined).positions.length, 0);
  }

  function test_edge_colour_resolvers() {
    // WindowLayerEdgeColor: a valid #rrggbb / #aarrggbb string passes through
    // (alpha kept: the mirror replaces it with its own fade), everything else
    // answers the factory grey.
    compare(G.DEFAULT_WINDOW_LAYER_EDGE_COLOR, "#8c8c8c");
    compare(G.edgeColor(undefined), "#8c8c8c");
    compare(G.edgeColor(null), "#8c8c8c");
    compare(G.edgeColor(""), "#8c8c8c");
    compare(G.edgeColor("   "), "#8c8c8c");
    compare(G.edgeColor("garbage"), "#8c8c8c");
    compare(G.edgeColor("#f00"), "#8c8c8c");
    compare(G.edgeColor(16711680), "#8c8c8c");
    compare(G.edgeColor("#ff0000"), "#ff0000");
    compare(G.edgeColor("  #FF0000  "), "#ff0000");
    compare(G.edgeColor("#ff0000ff"), "#ff0000ff");
    compare(G.edgeColor("#ff000080"), "#ff000080");
  }

  function test_slab_depth_stair_relations_and_cap() {
    const step = 15;
    const thickness = 24;
    // Slab rear-to-rear step is fittedGap + t; the front cover adds t.
    compare(G.slabDepthOut(0, step, thickness), G.layerDepthOut(0, step) + thickness);
    for (let rank = 0; rank < 6; ++rank) {
      fuzzyCompare(G.slabDepthOut(rank + 1, step, thickness) - G.slabDepthOut(rank, step, thickness), step + thickness, 1e-9, "rear to rear");
      const front = G.slabDepthOut(rank, step, thickness) + thickness;
      fuzzyCompare(G.slabDepthOut(rank + 1, step, thickness) - front, step, 1e-9, "front to next rear");
    }
    // Cap: fittedGap bounds the rear stair only; the front adds t on top.
    compare(G.fittedGap(600, 9), 15);
    fuzzyCompare(G.slabDepthOut(9, G.fittedGap(600, 9), thickness), 390.01, 1e-9);
    fuzzyCompare(G.slabDepthOut(9, G.fittedGap(600, 9), thickness) + thickness, 414.01, 1e-9);
    compare(G.slabDepthOut(9, G.fittedGap(600, 9), 120), 10 * (15 + 120) + 0.01);
    // Thickness 0 or garbage keeps the plain stair (no slab).
    compare(G.slabDepthOut(2, 10, 0), G.layerDepthOut(2, 10));
    compare(G.slabDepthOut(2, 10, undefined), G.layerDepthOut(2, 10));
    compare(G.slabDepthOut(2, 10, "garbage"), G.layerDepthOut(2, 10));
    // Garbage rank/step answers the epsilon floor, never NaN.
    compare(G.slabDepthOut(undefined, 10, 24), G.LAYER_EPSILON);
    compare(G.slabDepthOut(2, undefined, 24), G.LAYER_EPSILON);
  }

  function test_slab_wall_geometry_uvs_winding_and_crop_space() {
    const W = 1000;
    const H = 500;
    const t = 20;
    const fracW = t / W;
    const fracH = t / H;
    const edges = ["left", "right", "top", "bottom"];
    for (const edge of edges) {
      const g = G.slabWallGeometry(edge, t, W, H);
      compare(g.positions.length, 4);
      compare(g.normals.length, 4);
      compare(g.uvs.length, 4);
      compare(g.indexes.length, 6);
      // Winding outward: cross product agrees with the stored -Z normal.
      for (let k = 0; k < g.positions.length; ++k) {
        compare(g.normals[k], {
          x: 0,
          y: 0,
          z: -1
        });
      }
      const p0 = g.positions[g.indexes[0]];
      const p1 = g.positions[g.indexes[1]];
      const p2 = g.positions[g.indexes[2]];
      const cz = (p1.x - p0.x) * (p2.y - p0.y) - (p1.y - p0.y) * (p2.x - p0.x);
      verify(cz < 0, "wall winding faces -Z: " + edge);
      // Stripe UVs in capture space: the border line is at the front, the
      // strip spans t/W (vertical) or t/H (horizontal) going back.
      const us = g.uvs.map((uv) => uv.x);
      const vs = g.uvs.map((uv) => uv.y);
      const minU = Math.min(...us);
      const maxU = Math.max(...us);
      const minV = Math.min(...vs);
      const maxV = Math.max(...vs);
      if (edge === "left") {
        fuzzyCompare(minU, 0, 1e-12);
        fuzzyCompare(maxU, fracW, 1e-12);
        fuzzyCompare(minV, 0, 1e-12);
        fuzzyCompare(maxV, 1, 1e-12);
      } else if (edge === "right") {
        fuzzyCompare(minU, 1 - fracW, 1e-12);
        fuzzyCompare(maxU, 1, 1e-12);
        fuzzyCompare(minV, 0, 1e-12);
        fuzzyCompare(maxV, 1, 1e-12);
      } else if (edge === "top") {
        fuzzyCompare(minU, 0, 1e-12);
        fuzzyCompare(maxU, 1, 1e-12);
        fuzzyCompare(minV, 1 - fracH, 1e-12);
        fuzzyCompare(maxV, 1, 1e-12);
      } else {
        fuzzyCompare(minU, 0, 1e-12);
        fuzzyCompare(maxU, 1, 1e-12);
        fuzzyCompare(minV, 0, 1e-12);
        fuzzyCompare(maxV, fracH, 1e-12);
      }
    }
    // The UVs are window-relative, so the front cover's Texture crop
    // (bboxToUv) composes on top: a capture UV maps to u0 + su * uv.x.
    const uv = G.bboxToUv({
      x: 10,
      y: 20,
      w: 800,
      h: 400
    }, 1000, 500);
    const wall = G.slabWallGeometry("left", t, W, H);
    for (const corner of wall.uvs) {
      const captureU = uv.u0 + uv.su * corner.x;
      verify(captureU >= uv.u0 - 1e-12 && captureU <= uv.u0 + uv.su + 1e-12);
    }
    // Degenerate input builds nothing.
    compare(G.slabWallGeometry("left", 0, W, H).positions.length, 0);
    compare(G.slabWallGeometry("left", -2, W, H).positions.length, 0);
    compare(G.slabWallGeometry("left", t, 0, H).positions.length, 0);
    compare(G.slabWallGeometry("left", t, W, 0).positions.length, 0);
    compare(G.slabWallGeometry("diagonal", t, W, H).positions.length, 0);
    compare(G.slabWallGeometry("left", "garbage", W, H).positions.length, 0);
    compare(G.slabWallGeometry(undefined, t, W, H).positions.length, 0);
  }

  function test_star_crease_is_not_an_edge_wall() {
    const W = 1600;
    const H = 900;
    const tent = 20;
    const patch = G.starLayerPatch({
      x: 0,
      y: 0,
      w: W,
      h: H
    }, {
      w: W,
      h: H
    }, {
      pointPanels: false,
      angle: tent
    });
    const rim = G.edgeRimPatch(patch, 5);
    // Without dedupe the two halves would add two coincident crease walls
    // (8 walls total); the shared x=0 seam is skipped, leaving the 6 outer
    // boundary segments (3 per half).
    const wallCount = rim.positions.length / 4;
    compare(wallCount, 6);
    compare(rim.indexes.length, wallCount * 6);
    for (let wall = 0; wall < wallCount; ++wall) {
      const base = wall * 4;
      const bothOnCrease = Math.abs(rim.positions[base].x) < 1e-6 && Math.abs(rim.positions[base + 1].x) < 1e-6;
      verify(!bothOnCrease, "crease wall must be skipped");
    }
    // A window fully on one half has no seam to dedupe: its outer boundary
    // is a single quad (4 walls).
    const leftOnly = G.starLayerPatch({
      x: -200,
      y: 0,
      w: 200,
      h: H
    }, {
      w: W,
      h: H
    }, {
      pointPanels: false,
      angle: tent
    });
    compare(G.edgeRimPatch(leftOnly, 5).positions.length / 4, 4);
  }
}
