/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Slab covers: front cover offset and the flat edge-wall quad.
.import "./layerCoerce.js" as Coerce
.import "./layerPatch.js" as Patch

// ---- slab covers: front cover and edge rim of one patch ---------------
// One patch vertex pushed out along its own normal: the single source of the
// slab displacement, shared by the front cover and the rim walls, so a cover
// and its wall always meet on the same line.
function offsetPoint(position, normal, distance) {
  return Qt.vector3d(position.x + normal.x * distance, position.y + normal.y * distance, position.z + normal.z * distance);
}

// Patch arrays behind the null/absent guards both slab builders share: a
// missing part answers an empty array, so the callers only test lengths.
function patchParts(patch) {
  const source = patch !== null && patch !== undefined ? patch : {};
  return {
    positions: source.positions !== undefined && source.positions !== null ? source.positions : [],
    normals: source.normals !== undefined && source.normals !== null ? source.normals : [],
    uvs: source.uvs !== undefined && source.uvs !== null ? source.uvs : [],
    indexes: source.indexes !== undefined && source.indexes !== null ? source.indexes : []
  };
}

// The whole patch pushed out along its vertex normals: the FRONT cover of a
// slab, in the same pose as the rear patch (the caller only adds the rank
// offset). UVs, normals and indexes are copied untouched: the depth introduces
// no new UV, so both covers show the same capture. distance 0 is an identity
// copy; a patch without positions (or with a normals array that does not match
// them) answers EMPTY arrays, like every generator here.
function patchOffset(patch, distance) {
  const parts = patchParts(patch);
  if (parts.positions.length === 0 || parts.normals.length !== parts.positions.length) {
    return Patch.emptyPatch();
  }
  const requested = Coerce.finiteOr(distance);
  const depth = requested === null ? 0 : requested;
  const shifted = [];
  for (let i = 0; i < parts.positions.length; ++i) {
    shifted.push(offsetPoint(parts.positions[i], parts.normals[i], depth));
  }
  return {
    positions: shifted,
    normals: parts.normals.slice(),
    uvs: parts.uvs.slice(),
    indexes: parts.indexes.slice()
  };
}

// One edge wall of a FLAT slab as a four-vertex quad in the wall's local
// frame, with capture-relative UVs (0..1 across the window). The old
// "#Rectangle" had no per-edge UV, so it needed its own Texture per wall;
// baking the UVs here lets the four walls share the front cover's cropped
// Texture (ONE capture per layer) and compose the bbox crop for free.
// Local axes match the old 100x100 #Rectangle scaled by thickness/100:
//   vertical   (left/right): x = slab depth (-t/2..t/2), y = -50..50
//   horizontal (top/bottom): x = -50..50, y = slab depth (-t/2..t/2)
// The caller keeps the same position and rotation, so local x (or y) maps to
// the slab depth through the parent's z scale (1 unit = 1 px there).
// Winding is CCW seen from local -Z, matching the stored normal (0,0,-1);
// the four rotations turn that into the outward wall normal (NoCulling is
// still required by the mirror's inverted scale). UVs: left samples u 0..t/W
// (u=0 at the front border), right 1-t/W..1; top v 1-t/H..1, bottom 0..t/H.
// Degenerate input answers empty arrays.
function slabWallGeometry(edge, thickness, faceWidth, faceHeight) {
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
  const t = Coerce.finiteOr(thickness);
  const w = Coerce.finiteOr(faceWidth);
  const h = Coerce.finiteOr(faceHeight);
  if (t === null || t <= 0 || w === null || w <= 0 || h === null || h <= 0) {
    return empty;
  }
  const vertical = edge === "left" || edge === "right";
  if (!vertical && edge !== "top" && edge !== "bottom") {
    return empty;
  }
  const half = t / 2;
  const corners = vertical ? [[-half, -50], [-half, 50], [half, 50], [half, -50]] : [[-50, -half], [-50, half], [50, half], [50, -half]];
  const positions = [];
  const uvs = [];
  for (const corner of corners) {
    const x = corner[0];
    const y = corner[1];
    positions.push(Qt.vector3d(x, y, 0));
    if (vertical) {
      const u = edge === "left" ? (x + half) / w : 1 - (half - x) / w;
      uvs.push(Qt.vector2d(u, (y + 50) / 100));
    } else {
      const v = edge === "top" ? 1 - (half - y) / h : (y + half) / h;
      uvs.push(Qt.vector2d((x + 50) / 100, v));
    }
  }
  const normal = Qt.vector3d(0, 0, -1);
  return {
    positions: positions,
    normals: [normal, normal, normal, normal],
    uvs: uvs,
    indexes: [0, 1, 2, 0, 2, 3]
  };
}
