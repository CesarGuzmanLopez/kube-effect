/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/constants/cylinder.js" as CylinderConstants

// Pure globe generators behind GlobePatchMesh.qml / GlobeCapMesh.qml; one
// responsibility per file like arcGeometry.js, no KWin or scene imports.

// Finite guard for raw kwinrc entries: values can arrive as strings, so
// Number() first. Single source of the rule: layerGeometry.js.
const isFiniteNumber = LayerGeometry.isFiniteNumber;

// GlobeCapShare range: the schema/factory value lives with the other globe
// constants (cylinder.js), so the KCM, the resolver and this geometric clamp
// read one source.
const CAP_SHARE_PERCENT_MAX = CylinderConstants.GLOBE_CAP_SHARE_MAX;
const CAP_SHARE_PERCENT_DEFAULT = CylinderConstants.DEFAULT_GLOBE_CAP_SHARE;

// Fallbacks for garbage segment args; in sync with GLOBE_SEGMENTS_* in core.
const FALLBACK_SEGMENTS_U = 64;
const FALLBACK_SEGMENTS_V = 32;

// Desktop count every lune/cap generator counts with: 1 desktop wraps the
// whole ball, garbage answers that single lune.
function globeFaces(count) {
  return Math.max(1, Math.floor(isFiniteNumber(Number(count)) ? Number(count) : 1));
}

// Columns of ONE lune: ~2 deg at the equator shared out over the N lunes and
// kept EVEN, so the polar cap ring lands on the lune vertices (watertight
// seam). 4 us per vertex in the QML engine, so this budget is what keeps a
// globe rebuild under one frame.
function globeSegU(count) {
  return Math.min(64, Math.max(8, 2 * Math.floor(32 / globeFaces(count))));
}

// Columns of the polar cap ring: N lunes times the lune columns, so the cap
// shares the lune vertex azimuths (2 deg per column at the equator).
function globeCapSegU(count) {
  const faces = globeFaces(count);
  return faces * globeSegU(faces);
}

// Equatorial band: the ball's floor is half a radius below the equator, the
// height whose sphere circle still leaves the band a wide disc. Every
// interior and tank consumer shares this band (aquarium, seabed, flora,
// water, snow and lights).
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

// Polar cap half-angle (latitude ONE cap owns) from its share of the sphere
// AREA. A spherical cap's area is 2*pi*R^2*(1-cos theta), so the two caps
// together take (1-cos theta) of the sphere: theta = acos(1 - share/100).
// GlobeCapShare is the only knob: no per-desktop clamp and no rim floor.
// The band is NOT isometric: its half-span owns pi/2 minus that cap, so the
// desktop is stretched vertically by design (0.566*N*band at 16:9).
function globeCapHalfAngle(sharePercent) {
  const rawShare = Number(sharePercent);
  const share = isFiniteNumber(rawShare) ? Math.min(CAP_SHARE_PERCENT_MAX, Math.max(0, rawShare)) : CAP_SHARE_PERCENT_DEFAULT;
  return Math.max(0, Math.acos(1 - share / 100));
}

// Latitude half-span of one desktop lune: everything the caps do not own.
// Caps off does NOT extend it: the reserved polar area stays a hole.
function globeLuneHalfSpan(sharePercent) {
  return Math.PI / 2 - globeCapHalfAngle(sharePercent);
}

// ONE desktop lune of the sphere of radius R, around the equator: the node
// sits on the equator at azimuth 0 and the sphere centre at (0, 0, -R), so
// the N lunes share the band and the caps close the poles (with the caps off
// the reserved polar band stays a hole: the lune does not extend). The
// desktop count only reaches this generator through segmentsU/segmentsV
// (globeSegU/globeCapSegU), so the lune never counts faces again.
//   phi = u * (W + g)/R (u in -0.5..0.5); theta = v * span
//   span = luneHalfSpan; g = face gap, so one lune owns a whole 2pi/N slot
//   P = (R sin phi cos theta, R sin theta, R (cos phi cos theta - 1))
//   normal = unit radial; uv = (u + 0.5, v + 0.5) bottom-left origin.
// The UV keeps width and latitude proportional, so the vertical stretch of
// the non-isometric band shows in the image, never in the mapping.
// Degenerate input returns EMPTY arrays: an empty ProceduralMesh paints
// nothing, the safe state.
function globeLuneGeometry(faceWidth, radius, segmentsU, segmentsV, gap, sharePercent) {
  const width = Number(faceWidth);
  const r = Number(radius);
  const halfSpan = globeLuneHalfSpan(sharePercent);
  const rawGap = Number(gap);
  const effectiveGap = isFiniteNumber(rawGap) ? Math.max(0, rawGap) : 0;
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
  // Chord includes the face gap: the N lunes tile the equator with no slit,
  // so the cap ring (a full ring) meets the band watertight.
  const phiSpan = (width + effectiveGap) / r;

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

// NORTH polar cap: the sphere ring from theta = halfSpan (the lune edge) up to
// the pole, radius R, centred on the sphere centre (0, 0, 0) so it is part of
// the same ball. The south cap reuses this geometry turned 180 deg (the
// material is NoCulling). UVs are equirectangular (u = phi/2pi, v = 0 at the
// lune edge, 1 at the pole), so a cap image wraps around the ring; the flat
// caps keep their planar mapping (Cap.qml states the contract). capsOn false
// draws no ring at all: the reserved polar area stays a hole.
// Degenerate input returns EMPTY arrays.
function globeCapGeometry(radius, halfSpan, segmentsU, segmentsV, capsOn) {
  const r = Number(radius);
  const edge = Number(halfSpan);
  if (capsOn === false || !isFiniteNumber(r) || r <= 0 || !isFiniteNumber(edge) || edge < 0 || edge >= Math.PI / 2) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const rawU = Number(segmentsU);
  const rawV = Number(segmentsV);
  const segU = isFiniteNumber(rawU) ? Math.max(3, Math.floor(rawU)) : FALLBACK_SEGMENTS_U;
  const segV = isFiniteNumber(rawV) ? Math.max(1, Math.floor(rawV)) : 16;

  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];

  const row = segU + 1;
  // Polar angle from +Y: the ring starts on the band edge (theta = pi/2 -
  // halfSpan) and closes on the pole (theta = 0).
  for (let j = 0; j <= segV; ++j) {
    const theta = (Math.PI / 2 - edge) * (1 - j / segV);
    const sineT = Math.sin(theta);
    const cosineT = Math.cos(theta);
    for (let i = 0; i <= segU; ++i) {
      const phi = (i / segU) * 2 * Math.PI;
      const nx = Math.sin(phi) * sineT;
      const ny = cosineT;
      const nz = Math.cos(phi) * sineT;
      positions.push(Qt.vector3d(r * nx, r * ny, r * nz));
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

// Source rectangle (Image.sourceClipRect) of ONE polar cap in an equirect
// panorama: the north cap keeps the top capHalf/pi of the image, the south
// cap the bottom band. The south cap mesh is turned 180 deg about Z (x and y
// flip), so Cap.qml mirrors its slice on both axes to keep the longitude
// aligned with the band. Empty rect while the image has no size yet.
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
