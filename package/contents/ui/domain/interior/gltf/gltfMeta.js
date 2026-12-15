/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// glTF metadata: clip names, swim clip selection, materials and colour helpers.

// The animations array of a parsed glb, or null when absent/garbage.
function clipAnimations(parsed) {
  const json = parsed?.json;
  if (json === null || json === undefined) {
    return null;
  }
  const animations = json.animations;
  return Array.isArray(animations) ? animations : null;
}

function clipCount(parsed) {
  const animations = clipAnimations(parsed);
  return animations === null ? 0 : animations.length;
}

function clipNames(parsed) {
  const animations = clipAnimations(parsed);
  if (animations === null) {
    return [];
  }
  return animations.map(anim => {
    if (anim === null || anim === undefined || typeof anim.name !== "string") {
      return "";
    }
    return anim.name;
  });
}

// A translation channel on a top-level node advances the model inside the
// clip; the aquarium ignores it (Boids owns the advance) and keeps every
// child joint channel.
function isRootTranslation(path, nodeName, rootNames) {
  return path === "translation" && rootNames?.includes(nodeName) === true;
}

// Swim clip by name: preferred, then the listed alternates, then the first
// clip starting with "Swimming". Never index 0 (it may be Attack or Death);
// -1 means no swim clip and the holder keeps the static pose.
function resolveSwimClip(parsed, preferred, fallbacks) {
  const names = clipNames(parsed);
  if (names.length === 0) {
    return -1;
  }
  const want = [preferred].concat(Array.isArray(fallbacks) ? fallbacks : []);
  for (const w of want) {
    if (typeof w !== "string" || w.length === 0) {
      continue;
    }
    const i = names.indexOf(w);
    if (i >= 0) {
      return i;
    }
  }
  for (let i = 0; i < names.length; i++) {
    if (names[i].indexOf("Swimming") === 0) {
      return i;
    }
  }
  return -1;
}

// glTF material factors (baseColorFactor linear RGBA, roughness/metallic).
// RuntimeLoader keeps the material name as objectName but leaves baseColor
// white on texture-less materials: the colour lives only in the factor.
function materialBaseColors(parsed) {
  const json = parsed?.json;
  const out = Object.create(null);
  if (json === null || json === undefined || !Array.isArray(json.materials)) {
    return out;
  }
  for (const m of json.materials) {
    if (m === null || m === undefined || typeof m.name !== "string") {
      continue;
    }
    const pbr = m.pbrMetallicRoughness === null || m.pbrMetallicRoughness === undefined ? {} : m.pbrMetallicRoughness;
    const f = Array.isArray(pbr.baseColorFactor) && pbr.baseColorFactor.length >= 3 ? pbr.baseColorFactor : [1, 1, 1, 1];
    out[m.name] = {
      color: [f[0], f[1], f[2], f.length >= 4 ? f[3] : 1],
      roughness: typeof pbr.roughnessFactor === "number" ? pbr.roughnessFactor : 1,
      metalness: typeof pbr.metallicFactor === "number" ? pbr.metallicFactor : 0
    };
  }
  return out;
}

function materialFactorFor(parsed, name) {
  if (typeof name !== "string" || name.length === 0) {
    return null;
  }
  const table = materialBaseColors(parsed);
  return table[name] === undefined ? null : table[name];
}

// linear -> sRGB (glTF factors are linear; QML colors are sRGB).
function linearToSrgb(c) {
  const v = typeof c === "number" && Number.isFinite(c) ? Math.min(1, Math.max(0, c)) : 0;
  return v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
}

// Multiplicative tint (sRGB components): the group tint only hues the
// authored colour, never replaces it.
function multiplyTint(tint, base) {
  const out = [];
  for (let i = 0; i < 3; i++) {
    const t = typeof tint[i] === "number" ? tint[i] : 1;
    const b = typeof base[i] === "number" ? base[i] : 1;
    out.push(Math.min(1, Math.max(0, t * b)));
  }
  return out;
}
