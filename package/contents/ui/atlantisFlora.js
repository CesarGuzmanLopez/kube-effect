/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// NOT INSTANTIATED (flora removed from the aquarium by user decision; the
// knob and assets are gone). Kept for a future round with two known bugs to
// fix first: (1) the sway must move the TOP of each blade about a pivot at
// the blade base (base planted on the substrate), NEVER rotate the whole
// plant from below; (2) Quaternius bush1 reads as a terrestrial tree and is
// not suitable for a seabed.
// Atlantis flora plan: seeded clusters (3-5) of 2-4 pieces over the seabed
// footprint, the two principal corals, and per-kind sway parameters (rad / Hz)
// for the 15 Hz parent-node sway. NO rocks at all (option A): the substrate
// is corals + grass/bush/flower/mushroom only, every piece footprint capped
// at ~0.45 of the apothem so the volume centre stays clear for the school. Submarine tints per group. Pure JS: same seed, same reef.
// Assets: Quaternius CC0 nature pieces + the curated coral .glb.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry

const finiteOr = LayerGeometry.finiteOr;

// Every flora asset the plan may reference (verify 7c checks they travel).
const FLORA_PATHS = [
  "examples/coral-reef.glb",
  "examples/lettuce-coral.glb",
  "examples/grass1.glb",
  "examples/grass2.glb",
  "examples/grass3.glb",
  "examples/bush1.glb",
  "examples/flower.glb",
  "examples/flower2.glb",
  "examples/mushroom.glb"
];

// Sway envelope per kind: amplitude (rad) and frequency (Hz) bands.
const SWAY = {
  grass: { a0: 0.06, a1: 0.14, f0: 0.35, f1: 0.70 },
  bush: { a0: 0.03, a1: 0.08, f0: 0.20, f1: 0.45 },
  flower: { a0: 0.05, a1: 0.12, f0: 0.25, f1: 0.50 },
  mushroom: { a0: 0.02, a1: 0.05, f0: 0.15, f1: 0.30 },
  coral: { a0: 0.0, a1: 0.03, f0: 0.10, f1: 0.20 },
};

const GRASS_PATHS = ["examples/grass1.glb", "examples/grass2.glb", "examples/grass3.glb"];
const FLOWER_PATHS = ["examples/flower.glb", "examples/flower2.glb"];

function lcg(seed) {
  let s = (Math.floor(finiteOr(seed) === null ? 0 : seed) & 0x7fffffff) || 1;
  return function () {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  };
}

function lerpHex(a, b, t) {
  const pa = [parseInt(a.substr(1, 2), 16), parseInt(a.substr(3, 2), 16), parseInt(a.substr(5, 2), 16)];
  const pb = [parseInt(b.substr(1, 2), 16), parseInt(b.substr(3, 2), 16), parseInt(b.substr(5, 2), 16)];
  let out = "#";
  for (let i = 0; i < 3; i++) {
    const v = Math.round(pa[i] + (pb[i] - pa[i]) * t);
    out += (v < 16 ? "0" : "") + v.toString(16);
  }
  return out;
}

// Sway parameters for one piece of a kind (seeded draw).
function swayFor(kind, draw) {
  const e = SWAY[kind] === undefined ? SWAY.coral : SWAY[kind];
  return {
    amp: e.a0 + (e.a1 - e.a0) * draw(),
    freq: e.f0 + (e.f1 - e.f0) * draw(),
    ph: 2 * Math.PI * draw(),
    ph2: 2 * Math.PI * draw()
  };
}

// The reef plan: pieces with cluster id, footprint position, base height,
// scale, azimuth and sway; plus the shared group tints.
function floraPlan(seed, inradius, halfY) {
  const draw = lcg(seed);
  const r = finiteOr(inradius) === null || inradius <= 0 ? 100 : inradius;
  const h = finiteOr(halfY) === null || halfY <= 0 ? 100 : halfY;
  const pieces = [];
  const clusters = 3 + Math.floor(draw() * 3); // 3..5
  let rocks = 0;
  for (let c = 0; c < clusters; c++) {
    // Placement: 60 % bottom ring, 25 % sides/corners, 10 % medium, 5 % high.
    const zone = draw();
    const rad = zone < 0.60 ? 0.45 + 0.35 * draw() : zone < 0.85 ? 0.72 + 0.16 * draw() : zone < 0.95 ? 0.50 + 0.20 * draw() : 0.45 + 0.25 * draw();
    const ang = 2 * Math.PI * draw();
    const cx = Math.cos(ang) * rad * r;
    const cz = Math.sin(ang) * rad * r;
    const baseY = zone >= 0.85 && zone < 0.95 ? h * 0.10 : 0; // medium: on rock tops
    const tall = zone >= 0.95 ? 1.3 : 1.0;
    const n = 2 + Math.floor(draw() * 2); // 2..3 (+ principal coral in 0/1)
    for (let i = 0; i < n; i++) {
      const pick = draw();
      let kind;
      let path;
      if (pick < 0.30) {
        kind = "bush";
        path = "examples/bush1.glb";
      } else if (pick < 0.62) {
        kind = "bush";
        path = "examples/bush1.glb";
      } else if (pick < 0.80) {
        kind = "flower";
        path = FLOWER_PATHS[Math.floor(draw() * 2)];
      } else if (pick < 0.92) {
        kind = "mushroom";
        path = "examples/mushroom.glb";
      } else {
        kind = "coral";
        path = "examples/lettuce-coral.glb";
      }
      const scale = Math.min(1.6, (kind === "grass" ? 0.7 + 0.6 * draw() : kind === "bush" ? 0.6 + 0.5 * draw() : kind === "flower" ? 0.5 + 0.4 * draw() : 0.6 + 0.5 * draw()) * tall);
      const off = Geometry.samplePoint({ sides: 6, apothem: r * 0.15, azimuth0: 0 }, draw, 4);
      const fp = Geometry.clampToWalls(cx + off.x, cz + off.z, { sides: 6, apothem: r * 0.94, azimuth0: 0 }, 6);
      pieces.push({
        cluster: c,
        kind: kind,
        path: path,
        x: fp.x,
        z: fp.z,
        y: baseY,
        scale: scale,
        az: 360 * draw(),
        sway: swayFor(kind, draw)
      });
    }
  }
  // Grass groups spread over the substrate: 3-5 groups, two hugging the
  // walls/corners, the rest medium; never an exclusive central clump.
  const groups = 3 + Math.floor(draw() * 3);
  for (let g = 0; g < groups; g++) {
    const wall = g < 2;
    const grad = wall ? 0.75 + 0.15 * draw() : 0.45 + 0.30 * draw();
    const gang = 2 * Math.PI * draw();
    const gx = Math.cos(gang) * grad * r;
    const gz = Math.sin(gang) * grad * r;
    const blades = 2 + Math.floor(draw() * 3);
    for (let i = 0; i < blades; i++) {
      const off = Geometry.samplePoint({ sides: 6, apothem: r * 0.12, azimuth0: 0 }, draw, 4);
      const fp = Geometry.clampToWalls(gx + off.x, gz + off.z, { sides: 6, apothem: r * 0.94, azimuth0: 0 }, 6);
      pieces.push({
        cluster: 100 + g,
        kind: "grass",
        path: GRASS_PATHS[Math.floor(draw() * 3)],
        x: fp.x,
        z: fp.z,
        y: 0,
        scale: 0.7 + 0.6 * draw(),
        az: 360 * draw(),
        sway: swayFor("grass", draw)
      });
    }
  }
  const flowerTints = ["#c2497f", "#d97b3f", "#e06a5a"];
  return {
    pieces: pieces,
    tints: {
      grass: lerpHex("#3F7F72", "#6FAF83", draw()),
      bush: "#2f5f5a",
      flower: flowerTints[Math.floor(draw() * 3)],
      mushroom: "#7a6f8a",
      coral: "#ffffff"
    }
  };
}

// Per-leaf sway parameters: distinct phase/frequency/amplitude per blade so
// a grass plant meces leaf by leaf instead of rotating as a rigid fan.
function leafSwayParams(seed, count) {
  const draw = lcg(seed);
  const out = [];
  const e = SWAY.grass;
  for (let i = 0; i < count; i++) {
    out.push({
      phase: 2 * Math.PI * draw(),
      freq: e.f0 + (e.f1 - e.f0) * draw(),
      amp: e.a0 + (e.a1 - e.a0) * draw(),
      axis: draw() < 0.5 ? 0 : 1
    });
  }
  return out;
}
