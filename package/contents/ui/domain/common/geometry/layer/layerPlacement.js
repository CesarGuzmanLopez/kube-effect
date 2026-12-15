/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Per-shape layer placement: tangent plane, globe lune, drum arc and star
// halves (surface point plus bent window patch).
.import "./layerCoerce.js" as Coerce

// ---- globe lune: window quads on the ball -----------------------------
// Face-local px (x, y; origin at the face centre, y UP) -> the point the SAME
// grab px lands on when the lune mesh maps the face texture onto the sphere.
// The face node frame puts the sphere centre at (0, 0, -R) and the lune
// generator maps texture px LINEARLY to angles: the lune spans its own width,
// W/R rad, so one grab px owns 1/R rad (x/R). The gap lives in the sphere
// radius, never in the lune span. Latitude = y/H * 2*halfSpan: every
// longitude shares the band's vertical span, so the desktop is stretched on
// purpose. A very large window's corners still float off the curve (a quad is
// flat by construction).
// normal is the outward radial unit (the quad's local +Z) and position is the
// quad centre in the face frame. A quad is FLAT: its centre hugs the ball,
// its corners float off it (inherent to a flat quad on a sphere).
// Degenerate input answers radius 0 so the caller keeps the flat placement.
function globeLayerPlacement(faceX, faceY, faceHeight, radius, halfSpan) {
  const r = Coerce.finiteOr(radius);
  if (r === null || r <= 0) {
    return {
      azimuth: 0,
      latitude: 0,
      radius: 0,
      normal: {
        x: 0,
        y: 0,
        z: 1
      },
      position: {
        x: 0,
        y: 0,
        z: 0
      }
    };
  }
  const x = Coerce.finiteOr(faceX) === null ? 0 : Number(faceX);
  const y = Coerce.finiteOr(faceY) === null ? 0 : Number(faceY);
  const height = Coerce.finiteOr(faceHeight);
  const span = Coerce.finiteOr(halfSpan);
  // A garbage/zero band would collapse the placement onto the equator: keep
  // the mesh's own maximum latitude as the safe answer.
  const latitudeSpan = span === null || span <= 0 ? Math.PI / 4 : Math.min(Math.PI / 2 * 0.999, span);
  const azimuth = x / r;
  const latitude = height === null || height <= 0 ? 0 : y / height * 2 * latitudeSpan;
  const sinLatitude = Math.sin(latitude);
  const cosLatitude = Math.cos(latitude);
  const normal = {
    x: Math.sin(azimuth) * cosLatitude,
    y: sinLatitude,
    z: Math.cos(azimuth) * cosLatitude
  };
  return {
    azimuth: azimuth,
    latitude: latitude,
    radius: r,
    normal: normal,
    position: {
      x: r * normal.x,
      y: r * normal.y,
      z: r * normal.z - r
    }
  };
}

// Flat/tangent placement of every shape: the quad lies on the plane tangent
// to the face CENTRE (the face node's own XY plane, z = 0) and keeps its +Z
// normal there. Sphere, cylinder, star and polygon all answer this when
// WindowLayerDeform is off.
function planeLayerPlacement(faceX, faceY) {
  const x = Coerce.finiteOr(faceX);
  const y = Coerce.finiteOr(faceY);
  return {
    position: {
      x: x === null ? 0 : x,
      y: y === null ? 0 : y,
      z: 0
    },
    normal: {
      x: 0,
      y: 0,
      z: 1
    }
  };
}

// ---- cylinder arc: window quads on the drum ---------------------------
// Face-local px -> the SAME point the arc mesh maps that grab px to:
// phi = x/R with the node on the drum and the axis at (0, 0, -R), so
//   position = (R sin phi, y, R cos phi - R), normal = (sin phi, 0, cos phi).
// Latitude is free (the drum does not bend vertically). Degenerate radius
// answers radius 0 and the flat placement, like the globe helper.
function cylinderLayerPlacement(faceX, faceY, radius) {
  const r = Coerce.finiteOr(radius);
  const x = Coerce.finiteOr(faceX);
  const y = Coerce.finiteOr(faceY);
  if (r === null || r <= 0) {
    return {
      azimuth: 0,
      radius: 0,
      normal: {
        x: 0,
        y: 0,
        z: 1
      },
      position: {
        x: x === null ? 0 : x,
        y: y === null ? 0 : y,
        z: 0
      }
    };
  }
  const azimuth = (x === null ? 0 : x) / r;
  const sin = Math.sin(azimuth);
  const cos = Math.cos(azimuth);
  return {
    azimuth: azimuth,
    radius: r,
    normal: {
      x: sin,
      y: 0,
      z: cos
    },
    position: {
      x: r * sin,
      y: y === null ? 0 : y,
      z: r * cos - r
    }
  };
}

// ---- star panels: window quads on the fold ----------------------------
// One desktop is folded along the face centre (local x = 0). Two layouts,
// the same crease the desktop and the panel mesh use:
//   folded (inverted V): x' = cos(tent)*px, z' = depth*(|px|/halfW - 1)
//     with depth = halfW*sin(tent): outer ends on the panel plane (z' = 0),
//     the crease `depth` towards the axis.
//   point (one panel per star point): x' = sin(point/2)*px,
//     z' = -cos(point/2)*|px|: crease at the outer point (z' = 0), the ends
//     on the two inner sides.
// px is face-local px (the SAME px the face texture maps), y stays vertical.
// The normal is the OUTWARD unit of the half the point falls on; on the
// crease itself the bisector +Z is the safe answer. Null on degenerate input.
const STAR_LAYER_MAX_TENT = 80;

// Local surface of one half of a FOLDED (inverted V) star panel.
function foldedHalfSurface(x, halfWidth, angleDegrees) {
  const tent = Math.min(STAR_LAYER_MAX_TENT, Math.max(0, angleDegrees)) * Math.PI / 180;
  const sine = Math.sin(tent);
  const cosine = Math.cos(tent);
  const sign = x < 0 ? -1 : 1;
  return {
    x: cosine * x,
    z: halfWidth * sine * (Math.abs(x) / halfWidth - 1),
    nx: x === 0 ? 0 : -sign * sine,
    nz: x === 0 ? 1 : cosine
  };
}

// Local surface of one half of a POINT star panel (crease on the point).
function pointHalfSurface(x, angleDegrees) {
  const half = Math.min(89, Math.max(0, angleDegrees)) * Math.PI / 360;
  const sine = Math.sin(half);
  const cosine = Math.cos(half);
  const sign = x < 0 ? -1 : 1;
  return {
    x: sine * x,
    z: -cosine * Math.abs(x),
    nx: x === 0 ? 0 : sign * cosine,
    nz: x === 0 ? 1 : sine
  };
}

function starLayerSurface(faceX, faceY, faceWidth, faceHeight, pointPanels, angleDegrees) {
  const width = Coerce.finiteOr(faceWidth);
  const height = Coerce.finiteOr(faceHeight);
  const angle = Coerce.finiteOr(angleDegrees);
  if (width === null || width <= 0 || height === null || height <= 0 || angle === null) {
    return null;
  }
  const x = Coerce.finiteOr(faceX) === null ? 0 : Number(faceX);
  const y = Coerce.finiteOr(faceY) === null ? 0 : Number(faceY);
  const local = pointPanels === true ? pointHalfSurface(x, angle) : foldedHalfSurface(x, width / 2, angle);
  return {
    position: {
      x: local.x,
      y: y,
      z: local.z
    },
    normal: {
      x: local.nx,
      y: 0,
      z: local.nz
    }
  };
}

// One layered window as a BENT quad on the folded star panel: the window is
// split at the crease (face px x = 0) into at most two flat quads, each on
// its own half, sharing the crease edge. UVs stay window-relative (0..1
// across the rect), so the texture crop still applies; a window centred on
// the crease spans u 0..0.5 / 0.5..1. The rect is clamped to the panel so a
// layer never pokes outside its half. The caller shifts the whole patch out
// along the face +Z by its rank depth (a PARALLEL ladder: the per-half gap is
// depth*cos(fold) and grows a tangential shear, never a coplanar layer).
// Empty arrays on degenerate input.
// rect {x, y, w, h} in face px, face {w, h}, layout {pointPanels, angle}.
function starLayerPatch(rect, face, layout) {
  const source = rect !== null && rect !== undefined ? rect : {};
  const panel = face !== null && face !== undefined ? face : {};
  const mode = layout !== null && layout !== undefined ? layout : {};
  const faceW = Coerce.finiteOr(panel.w);
  const faceH = Coerce.finiteOr(panel.h);
  const w = Coerce.finiteOr(source.w);
  const h = Coerce.finiteOr(source.h);
  const lx = Coerce.finiteOr(source.x);
  const ly = Coerce.finiteOr(source.y);
  const pointPanels = mode.pointPanels === true;
  const angleDegrees = Coerce.finiteOr(mode.angle);
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
  if (faceW === null || faceW <= 0 || faceH === null || faceH <= 0 || w === null || w <= 0 || h === null || h <= 0 || lx === null || ly === null || angleDegrees === null) {
    return empty;
  }
  const halfWidth = faceW / 2;
  const left = lx - w / 2;
  const right = lx + w / 2;
  const x0 = Math.max(-halfWidth, Math.min(halfWidth, left));
  const x1 = Math.max(-halfWidth, Math.min(halfWidth, right));
  if (x1 <= x0) {
    return empty;
  }
  const y0 = ly - h / 2;
  const y1 = ly + h / 2;
  const ranges = [];
  if (x0 < 0) {
    ranges.push([x0, Math.min(x1, 0)]);
  }
  if (x1 > 0) {
    ranges.push([Math.max(x0, 0), x1]);
  }
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  for (const range of ranges) {
    const a = range[0];
    const b = range[1];
    if (b - a <= 0) {
      continue;
    }
    const normal = starLayerSurface((a + b) / 2, 0, faceW, faceH, pointPanels, angleDegrees).normal;
    const base = positions.length;
    const corners = [{
      x: a,
      y: y0
    }, {
      x: b,
      y: y0
    }, {
      x: b,
      y: y1
    }, {
      x: a,
      y: y1
    }];
    for (const corner of corners) {
      const surface = starLayerSurface(corner.x, corner.y, faceW, faceH, pointPanels, angleDegrees);
      positions.push(Qt.vector3d(surface.position.x, surface.position.y, surface.position.z));
      normals.push(Qt.vector3d(normal.x, normal.y, normal.z));
      uvs.push(Qt.vector2d((corner.x - left) / w, (corner.y - (ly - h / 2)) / h));
    }
    indexes.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}
