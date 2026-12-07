/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Christmas snow-globe resolvers and the prop table (Fuente = Christmas:
// decorated tree with a star, snowy pines, gifts, snowmen and a snow ground).
// Pure JS, no KWin, no scene. Paths are relative to contents/ and the caller
// resolves them with Qt.resolvedUrl("../" + path), the FISH_POOL pattern.
// Every model is CC0 or CC BY 4.0: the attributions travel in
// docs/xmas-attributions.md.

const XMAS_DIR = "examples/xmas/";

const CHRISTMAS_PROPS = {
  centralTree: XMAS_DIR + "tree-christmas-alex-safayan.glb",
  snowyPines: [XMAS_DIR + "tree-central-quaternius.glb", XMAS_DIR + "pines-quaternius.glb"],
  gifts: [XMAS_DIR + "gift-creativetrio-c0.glb", XMAS_DIR + "gift-parfait-uwu.glb", XMAS_DIR + "gift-j-toastie.glb", XMAS_DIR + "gift-jarlan-perez.glb", XMAS_DIR + "gift-minipoly.glb", XMAS_DIR + "gift-jeff-larson.glb", XMAS_DIR + "gift-alex-safayan.glb"],
  snowmen: [XMAS_DIR + "snowman-jeremy.glb", XMAS_DIR + "snowman-chris-lee.glb"],
  santas: [XMAS_DIR + "santa-j-toastie.glb", XMAS_DIR + "santa-surprised.glb"],
  groundTexture: "backgrounds/snow-01.jpg"
};

// Schema defaults (main.xml). Documented here because the resolvers below
// answer these on garbage, the DEFAULT_* contract of constants.js.
const DEFAULT_CHRISTMAS_TREES = 4;
const DEFAULT_CHRISTMAS_GIFTS = 5;
const DEFAULT_CHRISTMAS_SNOW = 60;
const DEFAULT_CHRISTMAS_SNOWMAN = true;
const DEFAULT_CHRISTMAS_SANTA = false;
const DEFAULT_CHRISTMAS_LIGHTS = true;
const DEFAULT_CHRISTMAS_GROUND = true;
const DEFAULT_CHRISTMAS_SEED = 0;
// ChristmasLightMode (append-last order): the KCM combo lists these in order.
const CHRISTMAS_LIGHT_MODES = ["Steady", "Blink", "Chase", "Twinkle"];
const DEFAULT_CHRISTMAS_LIGHT_MODE = 2; // Chase

// The lowest and highest number of trees the plan can place (the decorated
// one included) and the gift cap.
const CHRISTMAS_TREES_MAX = 12;
const CHRISTMAS_GIFTS_MAX = 12;

function clampInt(value, min, max, def) {
  if (value === undefined || value === null) {
    return def;
  }
  const n = Number(value);
  if (!Number.isFinite(n)) {
    return def;
  }
  return Math.min(max, Math.max(min, Math.round(n)));
}

function boolOr(value, def) {
  if (value === true || value === false) {
    return value;
  }
  if (value === "true" || value === 1) {
    return true;
  }
  if (value === "false" || value === 0) {
    return false;
  }
  return def;
}

function christmasTrees(value) {
  return clampInt(value, 0, CHRISTMAS_TREES_MAX, DEFAULT_CHRISTMAS_TREES);
}

function christmasGifts(value) {
  return clampInt(value, 0, CHRISTMAS_GIFTS_MAX, DEFAULT_CHRISTMAS_GIFTS);
}

function christmasSnow(value) {
  return clampInt(value, 0, 100, DEFAULT_CHRISTMAS_SNOW);
}

function christmasSnowman(value) {
  return boolOr(value, DEFAULT_CHRISTMAS_SNOWMAN);
}

function christmasSanta(value) {
  return boolOr(value, DEFAULT_CHRISTMAS_SANTA);
}

function christmasLights(value) {
  return boolOr(value, DEFAULT_CHRISTMAS_LIGHTS);
}

function christmasGround(value) {
  return boolOr(value, DEFAULT_CHRISTMAS_GROUND);
}

// Blink pattern index (0..3, see CHRISTMAS_LIGHT_MODES).
function christmasLightMode(value) {
  return clampInt(value, 0, CHRISTMAS_LIGHT_MODES.length - 1, DEFAULT_CHRISTMAS_LIGHT_MODE);
}

// Placement seed: 0..999999 like AtlantisSeed, a new value re-rolls the globe.
function christmasSeed(value) {
  return clampInt(value, 0, 999999, DEFAULT_CHRISTMAS_SEED);
}
