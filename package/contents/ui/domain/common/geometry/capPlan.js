/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Per-side cap plan of the solid (pure JS): WHICH mesh closes each side, the
// numbers that mesh needs and where the side sits (the sphere's centre or the
// +/-H/2 cap plane). Resolved from the ACTIVE meshes, never the shape intent:
// a globe whose lune mesh failed keeps the flat polygon lids. CapsPair binds
// this and capGeometry.js/globeGeometry.js build the meshes from it, so one
// wrong mapping cannot hide in the QML layer.

.import "../scalars.js" as Scalars
.import "../constants/cylinder.js" as CylinderConstants

const num = Scalars.num;

// Ring step of a polar cap, in radians (cylinder.js owns the degrees): the row
// count follows the cap's own curvature, so the silhouette facet never grows
// with GlobeCapShare.
const CAP_ROW_STEP = CylinderConstants.GLOBE_CAP_ROW_DEG * Math.PI / 180;
// Enough rows to stay sub-pixel, never a degenerate or runaway ring.
const CAP_ROWS_MIN = 2;
const CAP_ROWS_MAX = 40;

const KIND = {
  Polygon: "polygon",
  Disc: "disc",
  Gear: "gear",
  Star: "star",
  Globe: "globe"
};

function plan(kind, values) {
  return {
    kind: kind,
    sphere: kind === KIND.Globe,
    useDisc: kind === KIND.Disc,
    useGear: kind === KIND.Gear,
    useStar: kind === KIND.Star,
    sides: Math.floor(num(values.sides, 0)),
    faceWidth: Math.max(0, num(values.faceWidth, 0)),
    apothem: Math.max(0, num(values.apothem, 0)),
    radius: Math.max(0, num(values.radius, 0)),
    gearOuter: Math.max(0, num(values.gearOuter, 0)),
    gearInner: Math.max(0, num(values.gearInner, 0)),
    gearCorner: Math.max(0, num(values.gearCorner, 0)),
    gearCornerAngle: Math.max(0, num(values.gearCornerAngle, 0)),
    starPoints: Math.floor(num(values.starPoints, 0)),
    starOuter: Math.max(0, num(values.starOuter, 0)),
    starInner: Math.max(0, num(values.starInner, 0)),
    halfSpan: num(values.halfSpan, 0),
    // Polar cap rows band edge -> pole (globe only; 0 elsewhere).
    rows: Math.floor(num(values.rows, 0)),
    halfHeight: Math.max(0, num(values.halfHeight, 0)),
    y: num(values.y, 0)
  };
}

// Rows from the band edge to the pole: the cap half angle from the lune half
// span (they add up to the quarter turn) over a constant angular step.
function capRows(halfSpan) {
  const edge = Math.min(Math.PI / 2, Math.max(0, num(halfSpan, 0)));
  const cap = Math.PI / 2 - edge;
  return Math.max(CAP_ROWS_MIN, Math.min(CAP_ROWS_MAX, Math.ceil(cap / CAP_ROW_STEP)));
}

// Cap plan for one solid. The sphere wins: its polar ring closes the reserved
// area; the folded star uses the gear, the point star its 2N outline, the
// drum the disc and everything else the N-gon lid.
function capPlan(inputs) {
  const source = inputs !== null && inputs !== undefined ? inputs : {};
  const halfHeight = Math.max(0, num(source.halfHeight, 0));
  const sphere = source.globeActive === true;
  if (sphere) {
    return plan(KIND.Globe, {
      radius: source.globeRadius,
      halfSpan: source.globeHalfSpan,
      rows: capRows(source.globeHalfSpan),
      faceWidth: source.faceWidth,
      halfHeight: halfHeight,
      y: 0
    });
  }
  const star = source.starFolded === true || source.starPoint === true;
  const values = {
    sides: source.sides,
    faceWidth: source.faceWidth,
    apothem: star ? source.starWallRadius : source.wallRadius,
    radius: source.cylinderRadius,
    halfHeight: halfHeight,
    y: halfHeight
  };
  if (source.starFolded === true) {
    values.gearOuter = source.starFoldOuter;
    values.gearInner = source.starCrease;
    values.gearCorner = source.starFoldCorner;
    values.gearCornerAngle = source.starFoldCornerAngle;
    return plan(KIND.Gear, values);
  }
  if (source.starPoint === true) {
    values.starPoints = source.starPoints;
    values.starOuter = source.starOuter;
    values.starInner = source.starInner;
    return plan(KIND.Star, values);
  }
  if (source.cylinderActive === true) {
    return plan(KIND.Disc, values);
  }
  return plan(KIND.Polygon, values);
}
