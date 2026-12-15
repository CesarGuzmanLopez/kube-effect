/* SPDX-FileCopyrightText: 2026 Cesar Guzman
   SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/layerGeometry.js" as G
import "../package/contents/ui/domain/interior/starGeometry.js" as Star

TestCase {
  name: "LayerGeometryPatch"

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
