/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis seabed decoration: STATIC grass, rocks and corals. Pure JS: same
// seed, same reef.
//
// SWAY BUG (why this round is static): the previous flora swayed by rotating
// the WHOLE plant node about its base. That cannot read as a blade bending -
// a rigid fan either shears the plant or sweeps its leaves through the sand -
// and the real fix (a pivot at each blade base) needs per-leaf nodes. This
// plan keeps every piece planted and completely still: no sway clock, no
// rotation, so the bug is impossible by construction. bush1.glb is a
// terrestrial tree and is NOT a seabed asset (never listed here).
//
// Corals: three CC0 1.0 low-poly models by "tevy" (no attribution required;
// credited here anyway), https://tevy.dev/models/brain-coral ,
// https://tevy.dev/models/staghorn-coral and
// https://tevy.dev/models/table-coral. Static decoration only: they rest on
// the seabed and never animate. The source .glb also carried meshopt + KTX2
// maps that RuntimeLoader cannot read, so they were re-exported through
// Blender without textures and are tinted per species here. An empty list
// would yield zero coral pieces (floraPlan answers an empty corals array and
// the QML gate paints nothing, without errors); it is filled because the
// files travel in contents/examples/.
//
// Scale is deliberately small: grass spans 8-15 % of the interior height,
// rocks 6-10 %, corals 10-25 %. Pieces sit on the seabed rim (radius
// 0.55-0.92 of the inscribed radius), around the scene instead of clumping in
// the centre the school uses, and rest on the floor (no floating decor).

.import "layerGeometry.js" as LayerGeometry

const finiteOr = LayerGeometry.finiteOr;

const GRASS_PATHS = ["examples/grass1.glb", "examples/grass2.glb", "examples/grass3.glb"];
const ROCK_PATHS = ["examples/rock1.glb", "examples/rock2.glb", "examples/rock3.glb"];
// CC0 1.0 "tevy" corals (see the attribution comment above).
const CORAL_PATHS = ["examples/brain-coral.glb", "examples/staghorn-coral.glb", "examples/table-coral.glb"];

const GRASS_HEIGHT_MIN = 0.08;
const GRASS_HEIGHT_MAX = 0.15;
const ROCK_HEIGHT_MIN = 0.06;
const ROCK_HEIGHT_MAX = 0.10;
const CORAL_HEIGHT_MIN = 0.10;
const CORAL_HEIGHT_MAX = 0.25;
// Radius band as a fraction of the inscribed radius (safe for N-gon/drum).
const RADIUS_MIN = 0.55;
const RADIUS_MAX = 0.92;
// Grass tint: a muted submarine green; white leaves a model untouched.
const GRASS_TINT = "#9fc9a8";
// The re-exported corals carry no texture map (Qt cannot read KTX2), so the
// authored base colour is white: tint each species to a coral hue.
const CORAL_TINTS = {
  "examples/brain-coral.glb": "#d98f8a",
  "examples/staghorn-coral.glb": "#e0a46a",
  "examples/table-coral.glb": "#b98ac9"
};

function lcg(seed) {
  let s = (Math.floor(finiteOr(seed) === null ? 0 : seed) & 0x7fffffff) || 1;
  return function () {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  };
}

function pick(list, draw) {
  return list[Math.min(list.length - 1, Math.floor(draw() * list.length))];
}

// Clamp a horizontal point to a circle of the given radius (the inscribed
// circle of the solid: a point inside it is inside any face wall).
function clampRing(x, z, radius) {
  const d = Math.sqrt(x * x + z * z);
  if (d <= radius || d <= 0) {
    return {
      x: x,
      z: z
    };
  }
  const k = radius / d;
  return {
    x: x * k,
    z: z * k
  };
}

// One rim point: angle uniform, radius in [RADIUS_MIN, RADIUS_MAX] so the
// centre (the school) stays clear and pieces hug the walls.
function rimPoint(draw, inradius, minFrac, maxFrac) {
  const ang = 2 * Math.PI * draw();
  const rad = (minFrac + (maxFrac - minFrac) * draw()) * inradius;
  return {
    x: Math.cos(ang) * rad,
    z: Math.sin(ang) * rad
  };
}

function grassPiece(draw, inradius, fullHeight) {
  const p = rimPoint(draw, inradius, RADIUS_MIN, RADIUS_MAX);
  const hgt = fullHeight * (GRASS_HEIGHT_MIN + (GRASS_HEIGHT_MAX - GRASS_HEIGHT_MIN) * draw());
  return {
    kind: "grass",
    path: pick(GRASS_PATHS, draw),
    x: p.x,
    z: p.z,
    y: 0,
    az: 360 * draw(),
    height: hgt,
    width: hgt * 0.8,
    tint: GRASS_TINT
  };
}

function rockPiece(draw, inradius, fullHeight) {
  const p = rimPoint(draw, inradius, RADIUS_MIN, RADIUS_MAX);
  const hgt = fullHeight * (ROCK_HEIGHT_MIN + (ROCK_HEIGHT_MAX - ROCK_HEIGHT_MIN) * draw());
  return {
    kind: "rock",
    path: pick(ROCK_PATHS, draw),
    x: p.x,
    z: p.z,
    y: 0,
    az: 360 * draw(),
    height: hgt,
    width: hgt * 1.7,
    tint: "#ffffff"
  };
}

// Corals are optional decoration: no entries while CORAL_PATHS is empty.
function coralPieces(draw, inradius, fullHeight) {
  const out = [];
  if (CORAL_PATHS.length === 0) {
    return out;
  }
  const count = Math.min(8, CORAL_PATHS.length * 2);
  for (let i = 0; i < count; i++) {
    const p = rimPoint(draw, inradius, RADIUS_MIN, RADIUS_MAX);
    const hgt = fullHeight * (CORAL_HEIGHT_MIN + (CORAL_HEIGHT_MAX - CORAL_HEIGHT_MIN) * draw());
    const path = CORAL_PATHS[i % CORAL_PATHS.length];
    out.push({
      kind: "coral",
      path: path,
      x: p.x,
      z: p.z,
      y: 0,
      az: 360 * draw(),
      height: hgt,
      width: hgt * 1.2,
      tint: CORAL_TINTS[path] === undefined ? "#ffffff" : CORAL_TINTS[path]
    });
  }
  return out;
}

// Seabed plan: static grass groups + rocks on the rim, plus the optional
// corals. 'inradius' is the apothem (N-gon) or the drum radius; 'halfY' is
// half the interior height, so 2*halfY is the full height budget.
function floraPlan(seed, inradius, halfY) {
  const draw = lcg(seed);
  const r = finiteOr(inradius) === null || inradius <= 0 ? 100 : inradius;
  const h = finiteOr(halfY) === null || halfY <= 0 ? 100 : halfY;
  const fullHeight = 2 * h;
  const pieces = [];
  // Grass groups around the rim: 3-4 groups of 2 blades. Each piece is a
  // RuntimeLoader (its own .glb parse on the compositor thread), so the plan
  // stays small on purpose: the decoration must never cost more than the
  // school.
  const groups = 3 + Math.floor(draw() * 2);
  for (let g = 0; g < groups; g++) {
    const base = rimPoint(draw, r, RADIUS_MIN, RADIUS_MAX);
    const blades = 2;
    for (let i = 0; i < blades; i++) {
      const piece = grassPiece(draw, r, fullHeight);
      // Tight group around its anchor: jitter stays inside the wall band.
      const p = clampRing(base.x + (draw() - 0.5) * r * 0.10, base.z + (draw() - 0.5) * r * 0.10, r * 0.94);
      piece.x = p.x;
      piece.z = p.z;
      pieces.push(piece);
    }
  }
  // Rocks spread over the same rim: 4 pieces.
  const rocks = 4;
  for (let i = 0; i < rocks; i++) {
    pieces.push(rockPiece(draw, r, fullHeight));
  }
  return {
    pieces: pieces,
    corals: coralPieces(draw, r, fullHeight)
  };
}
