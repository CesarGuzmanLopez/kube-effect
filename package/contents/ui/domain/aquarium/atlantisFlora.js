/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis seabed decoration: seeded STATIC grass, rocks and corals, pure JS.
// Rotating a whole plant node cannot read as blade sway, so every piece stays
// planted: no clock, no rotation, rim band clear of the school.
// Models ship in contents/assets/aquarium/ (see assets/README.js).

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/rng.js" as Rng

const finiteOr = LayerGeometry.finiteOr;

const GRASS_PATHS = ["assets/aquarium/grass1.glb", "assets/aquarium/grass2.glb", "assets/aquarium/grass3.glb"];
const ROCK_PATHS = ["assets/aquarium/rock1.glb", "assets/aquarium/rock2.glb", "assets/aquarium/rock3.glb"];
// CC0 1.0 "tevy" corals (attribution in REUSE.toml).
const CORAL_PATHS = ["assets/aquarium/brain-coral.glb", "assets/aquarium/staghorn-coral.glb", "assets/aquarium/table-coral.glb"];

const GRASS_HEIGHT_MIN = 0.08;
const GRASS_HEIGHT_MAX = 0.15;
const ROCK_HEIGHT_MIN = 0.06;
const ROCK_HEIGHT_MAX = 0.10;
const CORAL_HEIGHT_MIN = 0.10;
const CORAL_HEIGHT_MAX = 0.25;
// Radius band as a fraction of the inscribed radius (safe for N-gon/drum).
const RADIUS_MIN = 0.55;
const RADIUS_MAX = 0.92;
// Muted submarine green: white would leave a model untouched.
const GRASS_TINT = "#9fc9a8";
// Corals ship without texture maps (Qt cannot read KTX2) on a white base
// colour, so tint each species to a coral hue.
const CORAL_TINTS = {
  "assets/aquarium/brain-coral.glb": "#d98f8a",
  "assets/aquarium/staghorn-coral.glb": "#e0a46a",
  "assets/aquarium/table-coral.glb": "#b98ac9"
};

const lcg = Rng.makeLcg;

function pick(list, draw) {
  return list[Math.min(list.length - 1, Math.floor(draw() * list.length))];
}

// Clamp a point to the inscribed circle: inside it means inside any face wall.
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

// One rim point: uniform angle, radius fraction kept clear of the school.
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

// One coral per species: each extra copy costs another .glb parse per
// opening, and the seeded rim reads the same with three well-placed pieces.
function coralPieces(draw, inradius, fullHeight) {
  const out = [];
  if (CORAL_PATHS.length === 0) {
    return out;
  }
  const count = CORAL_PATHS.length;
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

// Seabed plan. 'inradius' is the apothem (N-gon) or the drum radius; 'halfY'
// is half the interior height, so 2*halfY is the full height budget.
function floraPlan(seed, inradius, halfY) {
  const draw = lcg(seed);
  const r = finiteOr(inradius) === null || inradius <= 0 ? 100 : inradius;
  const h = finiteOr(halfY) === null || halfY <= 0 ? 100 : halfY;
  const fullHeight = 2 * h;
  const pieces = [];
  // 3 groups of 2 blades: each piece is a RuntimeLoader parse on the
  // compositor thread, so decoration never costs more than the school.
  const groups = 3;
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
  const rocks = 4;
  for (let i = 0; i < rocks; i++) {
    pieces.push(rockPiece(draw, r, fullHeight));
  }
  return {
    pieces: pieces,
    corals: coralPieces(draw, r, fullHeight)
  };
}
