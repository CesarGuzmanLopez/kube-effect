/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/constants/cylinder.js" as CylinderConstants

// Pure globe generators behind GlobePatchMesh.qml / GlobeCapMesh.qml; no KWin
// imports.

// Finite guard for raw kwinrc entries, which can arrive as strings.
const isFiniteNumber = LayerGeometry.isFiniteNumber;

// GlobeCapShare bounds come from cylinder.js, so the KCM, the resolver and
// this clamp read one source.
const CAP_SHARE_PERCENT_MAX = CylinderConstants.GLOBE_CAP_SHARE_MAX;
const CAP_SHARE_PERCENT_DEFAULT = CylinderConstants.DEFAULT_GLOBE_CAP_SHARE;

// Fallbacks for garbage segment args: U is the core column count, V a row
// default with no schema entry.
const FALLBACK_SEGMENTS_U = CylinderConstants.GLOBE_SEGMENTS_U;
const FALLBACK_SEGMENTS_V = 32;

// Desktop count for the lune/cap generators: 1 desktop wraps the whole
// ball, and garbage answers that single lune.
function globeFaces(count) {
  return Math.max(1, Math.floor(isFiniteNumber(Number(count)) ? Number(count) : 1));
}

// Columns of one lune: about 192 columns over the whole turn (the 3-slot
// drum's density, 64 per face x 3) split over the N lunes, kept even so the
// cap ring lands on the lune vertices (watertight seam). The 64-per-lune
// ceiling bounds the rebuild at ~3.3 k vertices for the common 3-4 desktop
// counts; the 8 column floor keeps the 32+ desktop grid sane.
function globeSegU(count) {
  return Math.min(64, Math.max(8, 2 * Math.floor(96 / globeFaces(count))));
}

// Equatorial band floor: half a radius below the equator, where the sphere
// circle still leaves a wide disc. Every interior consumer shares it.
function globeBandY(radius) {
  const r = Number(radius);
  if (!isFiniteNumber(r) || r <= 0) {
    return 0;
  }
  return -r / 2;
}

// Radius of the sphere's horizontal circle at height y (0 outside the ball).
function sphereRadiusAt(radius, y) {
  const r = Number(radius);
  const h = Number(y);
  if (!isFiniteNumber(r) || r <= 0 || !isFiniteNumber(h)) {
    return 0;
  }
  return Math.sqrt(Math.max(0, r * r - h * h));
}

// Disc of the equatorial band: the sphere circle at the band floor.
function globeBandRadius(radius) {
  return sphereRadiusAt(radius, globeBandY(radius));
}

// Polar cap half-angle (the latitude one cap owns) from its share of the
// sphere AREA: a cap covers 2*pi*R^2*(1-cos theta), so the two together take
// (1-cos theta) of the sphere and theta = acos(1 - share/100). GlobeCapShare
// is the only knob (no per-desktop clamp, no rim floor). The band is not
// isometric: the desktop stretches vertically by design (0.566*N*band at
// 16:9).
function globeCapHalfAngle(sharePercent) {
  const rawShare = Number(sharePercent);
  const share = isFiniteNumber(rawShare) ? Math.min(CAP_SHARE_PERCENT_MAX, Math.max(0, rawShare)) : CAP_SHARE_PERCENT_DEFAULT;
  return Math.max(0, Math.acos(1 - share / 100));
}

// Latitude half-span of one desktop lune: everything the caps do not own.
// Caps off leaves the polar area reserved as a hole.
function globeLuneHalfSpan(sharePercent) {
  return Math.PI / 2 - globeCapHalfAngle(sharePercent);
}

// Half height of the equatorial band: the lune rim sits at latitude
// +-halfSpan, so the band tops out at R*sin(halfSpan) = R*sin(pi/2 - capHalf)
// = R*(1 - share/100). This is the interior height on the sphere: the model/
// image fit, the Christmas props, the water/snow column, the flora, the
// bubbles and the school size from it. The caps, the floor plate and the
// mirror keep wallHalfHeight (the ball radius). GlobeCapShare is the only
// knob: the cap switches decide whether the reserved polar area is painted,
// never how tall the band is.
function globeBandHalfHeight(radius, sharePercent) {
  const r = Number(radius);
  if (!isFiniteNumber(r) || r <= 0) {
    return 0;
  }
  return r * Math.sin(Math.PI / 2 - globeCapHalfAngle(sharePercent));
}

// Longitude span of one desktop lune: its OWN width W over the radius. The
// sphere radius already carries the gap (R = N(W + g)/2pi), so the slot is
// (W + g)/R and the slit g/R between neighbours stays open. Degenerate input
// answers 0.
function globeLuneSpan(faceWidth, radius) {
  const width = Number(faceWidth);
  const r = Number(radius);
  if (!isFiniteNumber(width) || !isFiniteNumber(r) || width <= 0 || r <= 0) {
    return 0;
  }
  return width / r;
}

// One desktop lune of the sphere of radius R, around the equator: the node
// sits on the equator at azimuth 0 and the sphere centre at (0, 0, -R), so
// the N lunes share the band and the caps close the poles.
//   phi = u * (W/R) (u in -0.5..0.5); theta = 2 * v * span
//   span = luneHalfSpan; the slot (W + g)/R comes from the radius
//   P = (R sin phi cos theta, R sin theta, R (cos phi cos theta - 1))
//   normal = unit radial; uv = (u + 0.5, v + 0.5) bottom-left origin.
// The UV keeps width and latitude proportional, so the stretch of the
// non-isometric band shows in the image, never in the mapping. Degenerate
// input returns EMPTY arrays (an empty ProceduralMesh paints nothing).
function globeLuneGeometry(faceWidth, radius, segmentsU, segmentsV, sharePercent) {
  const width = Number(faceWidth);
  const r = Number(radius);
  const halfSpan = globeLuneHalfSpan(sharePercent);
  if (!isFiniteNumber(width) || !isFiniteNumber(r) || width <= 0 || r <= 0 || halfSpan <= 0) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const rawU = Number(segmentsU);
  const rawV = Number(segmentsV);
  const segU = isFiniteNumber(rawU) ? Math.max(1, Math.floor(rawU)) : FALLBACK_SEGMENTS_U;
  const segV = isFiniteNumber(rawV) ? Math.max(1, Math.floor(rawV)) : FALLBACK_SEGMENTS_V;
  // The lune spans its own width only: the slot of the sphere is (W + g)/R,
  // so g/R of empty equator stays between neighbours.
  const phiSpan = width / r;

  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];

  const row = segU + 1;
  for (let j = 0; j <= segV; ++j) {
    const v = j / segV - 0.5;
    const theta = v * 2 * halfSpan;
    const sineT = Math.sin(theta);
    const cosineT = Math.cos(theta);
    for (let i = 0; i <= segU; ++i) {
      const phi = (i / segU - 0.5) * phiSpan;
      const sineP = Math.sin(phi);
      const cosineP = Math.cos(phi);
      const nx = sineP * cosineT;
      const ny = sineT;
      const nz = cosineP * cosineT;
      positions.push(Qt.vector3d(r * nx, r * ny, r * (nz - 1)));
      normals.push(Qt.vector3d(nx, ny, nz));
      uvs.push(Qt.vector2d(i / segU, j / segV));
    }
  }

  for (let j = 0; j < segV; ++j) {
    for (let i = 0; i < segU; ++i) {
      const a = j * row + i;
      const b = a + row;
      const c = a + 1;
      const d = b + 1;
      // Same winding as the cylinder arc: CCW seen from outside.
      indexes.push(a, c, b, c, d, b);
    }
  }

  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// Azimuths of one cap ring row: every lune contributes its OWN longitude
// span split into `columns` columns, so the ring columns land exactly on the
// lune top-row vertices (watertight seam) while the ring still closes the
// whole turn: the cap covers the slits, only the desktops are separated.
function globeCapAlphas(count, faceWidth, radius, columns) {
  const faces = globeFaces(count);
  const span = globeLuneSpan(faceWidth, radius);
  const slot = (2 * Math.PI) / faces;
  // Glued lunes (gap 0) share their boundary column: skip the duplicate so
  // the ring has no zero-length segment at the factory value.
  const glued = slot - span <= 1e-9;
  const raw = [];
  for (let k = 0; k < faces; ++k) {
    for (let i = 0; i <= columns; ++i) {
      if (glued && i === columns) {
        continue; // the boundary column is the next lune's first one
      }
      raw.push(k * slot + (i / columns - 0.5) * span);
    }
  }
  // Start on the lune-0 centre column (phi = 0) and wrap the rest into
  // 0..2pi: the equirect u then rises across the whole ring and the caller
  // only closes the seam with a duplicate column at 2pi.
  const seam = Math.floor(columns / 2);
  const alphas = [];
  for (let n = 0; n < raw.length; ++n) {
    const value = raw[(seam + n) % raw.length];
    alphas.push(value < 0 ? value + 2 * Math.PI : value);
  }
  return alphas;
}

// North polar cap: the sphere ring from theta = pi/2 - halfSpan (the lune
// edge) up to the pole, radius R, centred on the sphere centre (0, 0, 0) so
// it is part of the same ball. It is ONE closed ring (it closes over the
// desktop slits); its columns follow the lune spans so the seam with the
// band shares vertices.
// The south cap reuses this geometry turned 180 deg: the column set is
// symmetric under azimuth negation, so it lands on the south lune vertices for
// every count (the material is NoCulling). UVs are equirectangular (u =
// phi/2pi, v = 0 at the lune edge, 1 at the pole), so a cap image wraps around
// the ring; the flat caps keep their planar mapping (Cap.qml states the
// contract). capsOn false draws no ring: the reserved polar area stays a hole.
// Degenerate input returns EMPTY arrays.
function globeCapGeometry(radius, halfSpan, faceWidth, count, columns, rows, capsOn) {
  const r = Number(radius);
  const edge = Number(halfSpan);
  const width = Number(faceWidth);
  if (capsOn === false || !isFiniteNumber(r) || r <= 0 || !isFiniteNumber(edge) || edge < 0 || edge >= Math.PI / 2 || !isFiniteNumber(width) || width <= 0) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const rawU = Number(columns);
  const rawV = Number(rows);
  // Columns per lune: the ring seam sits on a lune-centre column, so the
  // count is even (globeSegU already is).
  const segU = isFiniteNumber(rawU) ? Math.max(2, 2 * Math.floor(Math.max(2, Math.floor(rawU)) / 2)) : FALLBACK_SEGMENTS_U;
  const segV = isFiniteNumber(rawV) ? Math.max(1, Math.floor(rawV)) : 16;
  const alphas = globeCapAlphas(count, width, r, segU);
  // Close the ring on the seam column at 2pi (same position as 0, u = 1).
  alphas.push(2 * Math.PI);
  const ring = alphas.length;

  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];

  // Polar angle from +Y: the ring starts on the band edge (theta = pi/2 -
  // halfSpan) and closes on the pole (theta = 0).
  for (let j = 0; j <= segV; ++j) {
    const theta = (Math.PI / 2 - edge) * (1 - j / segV);
    const sineT = Math.sin(theta);
    const cosineT = Math.cos(theta);
    for (let i = 0; i < ring; ++i) {
      const phi = alphas[i];
      const nx = Math.sin(phi) * sineT;
      const ny = cosineT;
      const nz = Math.cos(phi) * sineT;
      positions.push(Qt.vector3d(r * nx, r * ny, r * nz));
      normals.push(Qt.vector3d(nx, ny, nz));
      // Equirect longitude of the vertex: the ring runs 0..2pi, so u never
      // wraps inside a column span.
      uvs.push(Qt.vector2d(phi / (2 * Math.PI), j / segV));
    }
  }

  for (let j = 0; j < segV; ++j) {
    for (let i = 0; i < ring; ++i) {
      const next = (i + 1) % ring;
      const a = j * ring + i;
      const b = (j + 1) * ring + i;
      const c = j * ring + next;
      const d = (j + 1) * ring + next;
      indexes.push(a, c, b, c, d, b);
    }
  }

  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// Source rect (Image.sourceClipRect) of one polar cap in an equirect
// panorama: the north cap keeps the top capHalf/pi of the image, the south
// cap the bottom band. The south mesh is turned 180 deg about Z, so Cap.qml
// mirrors its slice on both axes to keep the longitude aligned with the band.
// Empty rect while the image has no size.
function globeCapImageSlice(imageWidth, imageHeight, capHalf, north) {
  const width = Number(imageWidth);
  const height = Number(imageHeight);
  const cap = Number(capHalf);
  if (!isFiniteNumber(width) || !isFiniteNumber(height) || width <= 0 || height <= 0 || !isFiniteNumber(cap) || cap <= 0) {
    return {
      x: 0,
      y: 0,
      width: 0,
      height: 0
    };
  }
  const sliceHeight = Math.min(0.5, cap / Math.PI) * height;
  if (north) {
    return {
      x: 0,
      y: 0,
      width: width,
      height: sliceHeight
    };
  }
  return {
    x: 0,
    y: height - sliceHeight,
    width: width,
    height: sliceHeight
  };
}
