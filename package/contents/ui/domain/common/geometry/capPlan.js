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

const num = Scalars.num;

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
    halfHeight: Math.max(0, num(values.halfHeight, 0)),
    y: num(values.y, 0)
  };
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
