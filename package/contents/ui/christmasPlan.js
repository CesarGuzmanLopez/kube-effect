/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Seeded layout of the Christmas snow globe (Fuente = Christmas). Pure JS: it
// answers plain numbers (px, degrees) and the delegates only read them, so the
// whole arrangement is testable without a scene. Contract: every piece stands
// ON the floor (y = -halfY + height/2) and stays inside the solid's footprint;
// the decorated tree sits at the centre with the star above its apex.

.import "christmasConstants.js" as Christmas

// Seeded LCG: the same seed draws the same globe, a new seed re-rolls it.
function lcg(seed) {
  let s = (Math.floor(seed) & 0x7fffffff) || 1;
  return function () {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  };
}

function finiteOr(value, def) {
  const n = Number(value);
  return Number.isFinite(n) ? n : def;
}

// One tree: x/z on the floor, height budget and a per-piece azimuth so the
// props never face the same way.
function treePiece(x, z, height, az, path, draw) {
  return {
    x: x,
    y: -1, // replaced by the caller with the floor plane
    z: z,
    height: height,
    az: az,
    path: path,
    hue: 0.5 + 0.5 * draw()
  };
}

function christmasPlan(seed, inradius, halfY, trees, gifts, snowman, santa) {
  const r = Math.max(20, finiteOr(inradius, 100));
  const h = Math.max(20, finiteOr(halfY, 100));
  const full = 2 * h;
  const floorY = -h;
  const draw = lcg(seed);
  const nTrees = Christmas.christmasTrees(trees);
  const nGifts = Christmas.christmasGifts(gifts);

  // Central decorated tree: ~55 % of the interior height, always at the origin
  // so the star has a fixed place above it.
  const centralHeight = full * 0.68;
  const central = {
    path: Christmas.CHRISTMAS_PROPS.centralTree,
    x: 0,
    z: 0,
    y: floorY + centralHeight / 2,
    height: centralHeight,
    az: draw() * 360,
    hue: 0.5
  };
  // Snowy pines on a ring, one per slot with a seeded jitter and a minimum
  // angular separation so they never merge into one mass.
  const pines = [];
  const slots = Math.max(0, nTrees - 1);
  const step = slots > 0 ? 360 / slots : 0;
  for (let i = 0; i < slots; ++i) {
    const radius = r * (0.55 + 0.25 * draw());
    const az = i * step + (draw() - 0.5) * step * 0.5;
    const rad = az * Math.PI / 180;
    const height = full * (0.16 + 0.14 * draw());
    pines.push({
      path: Christmas.CHRISTMAS_PROPS.snowyPines[i % Christmas.CHRISTMAS_PROPS.snowyPines.length],
      x: Math.cos(rad) * radius,
      z: Math.sin(rad) * radius,
      y: floorY + height / 2,
      height: height,
      az: draw() * 360,
      hue: 0.5 + 0.5 * draw()
    });
  }

  // Gifts scattered around the base of the central tree.
  const giftList = [];
  for (let i = 0; i < nGifts; ++i) {
    const radius = r * (0.25 + 0.30 * draw());
    const az = draw() * 2 * Math.PI;
    const height = full * (0.06 + 0.06 * draw());
    giftList.push({
      path: Christmas.CHRISTMAS_PROPS.gifts[i % Christmas.CHRISTMAS_PROPS.gifts.length],
      x: Math.cos(az) * radius,
      z: Math.sin(az) * radius,
      y: floorY + height / 2,
      height: height,
      az: draw() * 360,
      hue: 0.5 + 0.5 * draw()
    });
  }

  function rimPiece(path, heightFrac) {
    const radius = r * (0.78 + 0.08 * draw());
    const az = draw() * 2 * Math.PI;
    const height = full * heightFrac;
    return {
      path: path,
      x: Math.cos(az) * radius,
      z: Math.sin(az) * radius,
      y: floorY + height / 2,
      height: height,
      az: draw() * 360,
      hue: 0.5 + 0.5 * draw()
    };
  }

  const snowmanPiece = snowman === true ? rimPiece(Christmas.CHRISTMAS_PROPS.snowmen[0], 0.22) : null;
  const santaPiece = santa === true ? rimPiece(Christmas.CHRISTMAS_PROPS.santas[0], 0.20) : null;

  // The decorated tree carries its OWN star on the apex, so no extra topper.
  return {
    central: central,
    pines: pines,
    gifts: giftList,
    snowman: snowmanPiece,
    santa: santaPiece,
    floorY: floorY,
    halfHeight: h,
    inradius: r
  };
}
