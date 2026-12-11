/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Shared library scope: the parse cache is one per engine and the top-level
// code evaluates once (per-context evaluation breaks against undefined during
// teardown).
.pragma library

// glTF animation reader behind InteriorModel.qml: parses .glb (JSON + BIN)
// into sampled channels; entry points answer null/0/[] on garbage and never
// throw. No KWin or scene imports; the caller owns the playback clock.
//
// Scope: float32 SCALAR/VEC3/VEC4, LINEAR/STEP; sparse, CUBICSPLINE and
// morph channels are discarded, never interpolated. The caller maps channel
// names onto RuntimeLoader nodes (objectName keeps the glTF node names).

// glb container constants (little-endian throughout).
const GLB_MAGIC = 0x46546c67; // "glTF"
const GLB_VERSION = 2;
const CHUNK_JSON = 0x4e4f534a; // "JSON"
const CHUNK_BIN = 0x004e4942; // "BIN\0"
const HEADER_BYTES = 12;
const CHUNK_HEADER_BYTES = 8;
// accessor.componentType float32: the only component type the player reads.
const COMPONENT_FLOAT = 5126;
const TYPE_COMPONENTS = { SCALAR: 1, VEC3: 3, VEC4: 4 };
// Animation-read size cap: a .glb above 64 MiB is never parsed (the caller
// warns once and keeps the static model). The cap bounds the synchronous
// JSON + accessor walk triggered by the file-read callback.
const MAX_GLB_BYTES = 64 * 1024 * 1024;

// UTF-8 lead-byte classes: [exclusive upper bound, continuation count,
// lead mask]. ASCII is the first class (zero continuation bytes).
const UTF8_LEAD = [[0x80, 0, 0x7f], [0xe0, 1, 0x1f], [0xf0, 2, 0x0f], [0xf8, 3, 0x07]];
// Minimum code point per sequence length (overlong forms are invalid).
const UTF8_MIN = [0, 0x80, 0x800, 0x10000];

// Code-point validity: Unicode range, no overlong form, no surrogates.
function utf8CodeOk(code, need) {
  return code <= 0x10ffff && code >= UTF8_MIN[need] && (code < 0xd800 || code > 0xdfff);
}

// One UTF-8 sequence at i: { code, size }. Invalid or truncated sequences
// answer U+FFFD with size 1 (never a throw, never a stall).
function utf8PointAt(bytes, i) {
  const b = bytes[i];
  let cls = UTF8_LEAD[3];
  for (const c of UTF8_LEAD) {
    if (b < c[0]) {
      cls = c;
      break;
    }
  }
  const need = cls[1];
  // Stray continuation bytes, overlong leads (0xc0/0xc1) and 5+-byte leads
  // (0xf5+) are invalid.
  if (need > 0 && (b < 0xc2 || b > 0xf4)) {
    return { code: 0xfffd, size: 1 };
  }
  if (i + need >= bytes.length) {
    return { code: 0xfffd, size: 1 };
  }
  let code = b & cls[2];
  for (let k = 1; k <= need; ++k) {
    const c = bytes[i + k];
    if ((c & 0xc0) !== 0x80) {
      return { code: 0xfffd, size: 1 };
    }
    code = (code << 6) | (c & 0x3f);
  }
  if (!utf8CodeOk(code, need)) {
    return { code: 0xfffd, size: 1 };
  }
  return { code: code, size: need + 1 };
}

// UTF-8 decode: glTF JSON is UTF-8 and node names may be non-ASCII (they
// must match RuntimeLoader's objectName exactly).
function utf8Decode(bytes) {
  let out = "";
  let i = 0;
  while (i < bytes.length) {
    const point = utf8PointAt(bytes, i);
    out += String.fromCodePoint(point.code);
    i += point.size;
  }
  return out;
}

// glb header + JSON chunk -> { json, binBase, view }, or null on garbage /
// truncation. binBase is the BIN payload start (right after the JSON chunk
// and the BIN chunk header); the BIN span itself is validated by binRange.
function parseGlb(buffer) {
  try {
    if (!buffer || typeof buffer.byteLength !== "number" || buffer.byteLength < HEADER_BYTES + CHUNK_HEADER_BYTES) {
      return null;
    }
    const view = new DataView(buffer);
    if (view.getUint32(0, true) !== GLB_MAGIC || view.getUint32(4, true) !== GLB_VERSION) {
      return null;
    }
    const total = view.getUint32(8, true);
    if (total < HEADER_BYTES + CHUNK_HEADER_BYTES || total > buffer.byteLength) {
      return null;
    }
    const jsonLen = view.getUint32(12, true);
    if (view.getUint32(16, true) !== CHUNK_JSON || jsonLen === 0 || HEADER_BYTES + CHUNK_HEADER_BYTES + jsonLen > total) {
      return null;
    }
    const json = JSON.parse(utf8Decode(new Uint8Array(buffer, HEADER_BYTES + CHUNK_HEADER_BYTES, jsonLen)));
    if (json === null || typeof json !== "object") {
      return null;
    }
    return { json: json, binBase: HEADER_BYTES + CHUNK_HEADER_BYTES + jsonLen + CHUNK_HEADER_BYTES, view: view };
  } catch (error) {
    // Garbage answers null by contract; the debug line keeps corrupted
    // containers diagnosable without spamming the normal path.
    console.debug("kube-effect: glb container rejected: " + error);
    return null;
  }
}

// BIN chunk span inside the buffer: its header sits right after the JSON
// chunk. Absent, truncated or foreign chunk -> null (every accessor is then
// out of bin and buildClip discards the channel).
function binRange(parsed) {
  const view = parsed.view;
  const headerAt = parsed.binBase - CHUNK_HEADER_BYTES;
  if (headerAt + CHUNK_HEADER_BYTES > view.byteLength || view.getUint32(headerAt + 4, true) !== CHUNK_BIN) {
    return null;
  }
  // The declared total bounds the chunk too (parseGlb validates it against
  // the buffer): a BIN claiming bytes past the container end is truncated.
  const end = Math.min(parsed.binBase + view.getUint32(headerAt, true), view.getUint32(8, true));
  return end > parsed.binBase ? { base: parsed.binBase, end: end } : null;
}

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

// One parse per asset URL, shared by every holder of it (original, mirror,
// same-species fish). Small LRU: each entry pins its whole ArrayBuffer, so
// cycling model files cannot accumulate parses inside kwin_wayland.
const PARSE_CACHE_MAX = 4;
const parseCache = Object.create(null);
// Oldest -> newest key order of parseCache.
const parseOrder = [];
let readCount = 0;

function cachedParse(url) {
  const key = String(url);
  const v = parseCache[key];
  if (v === undefined) {
    return null;
  }
  const at = parseOrder.indexOf(key);
  if (at >= 0) {
    parseOrder.splice(at, 1);
  }
  parseOrder.push(key);
  return v;
}

function storeParse(url, parsed) {
  const key = String(url);
  const at = parseOrder.indexOf(key);
  if (at >= 0) {
    parseOrder.splice(at, 1);
  }
  parseOrder.push(key);
  parseCache[key] = parsed;
  while (parseOrder.length > PARSE_CACHE_MAX) {
    const oldest = parseOrder.shift();
    delete parseCache[oldest];
  }
}

// Read counter lives inside the library (QML cannot write library globals).
function noteRead() {
  readCount++;
}

// A translation channel on a top-level node advances the model inside the
// clip; the aquarium ignores it (Boids owns the advance) and keeps every
// child joint channel.
function isRootTranslation(path, nodeName, rootNames) {
  return path === "translation" && rootNames !== null && rootNames !== undefined && rootNames.indexOf(nodeName) >= 0;
}

// Diagnostics of the ignored root translations: channel count and travel
// range (glTF units) sampled over the clip; a prebuilt clip skips a second
// accessor walk.
function rootTranslationReport(parsed, clipIndex, rootNames, prebuilt) {
  const clip = prebuilt !== undefined && prebuilt !== null ? prebuilt : buildClip(parsed, clipIndex);
  if (clip === null) {
    return { channels: 0, range: 0 };
  }
  let channels = 0;
  let range = 0;
  const out = [];
  for (const ch of clip.channels) {
    if (!isRootTranslation(ch.path, ch.name, rootNames)) {
      continue;
    }
    channels++;
    let lo = 1e9;
    let hi = -1e9;
    for (let i = 0; i <= 24; i++) {
      const t = clip.duration * i / 24;
      const v = sampleChannel(ch, t, out);
      if (v === null) {
        continue;
      }
      const m = Math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
      lo = Math.min(lo, m);
      hi = Math.max(hi, m);
    }
    range = Math.max(range, hi - lo);
  }
  return { channels: channels, range: range };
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

// Float32 samples of one accessor as component arrays. Strict glTF subset:
// componentType 5126, the expected type, no sparse, buffer 0 (the BIN chunk),
// range fully inside the bufferView and the chunk. Else null: channel dropped.
function readAccessor(parsed, bin, index, type) {
  const json = parsed.json;
  if (!Array.isArray(json.accessors) || !Array.isArray(json.bufferViews)) {
    return null;
  }
  const acc = json.accessors[index];
  if (acc?.componentType !== COMPONENT_FLOAT || acc?.type !== type || acc?.sparse !== undefined) {
    return null;
  }
  const components = TYPE_COMPONENTS[type];
  const count = acc.count;
  if (!Number.isInteger(count) || count < 1 || count > 65536) {
    // 64 MiB of BIN could expand to millions of row arrays: a clip channel
    // never needs more samples than frames, so refuse absurd counts.
    return null;
  }
  const bv = json.bufferViews[acc.bufferView];
  if (bv?.buffer !== 0 || !Number.isInteger(bv?.byteLength)) {
    return null;
  }
  // Interleaved views declare byteStride and compressed views (meshopt)
  // carry extensions: reading either as tightly packed yields finite garbage
  // (an exploded mesh) instead of an honest drop, so the channel is refused.
  if (bv.byteStride !== undefined && bv.byteStride !== components * 4) {
    return null;
  }
  if (bv.extensions !== undefined) {
    return null;
  }
  const bvOffset = bv.byteOffset === undefined ? 0 : bv.byteOffset;
  const accOffset = acc.byteOffset === undefined ? 0 : acc.byteOffset;
  if (!Number.isInteger(bvOffset) || bvOffset < 0 || !Number.isInteger(accOffset) || accOffset < 0) {
    return null;
  }
  const bvStart = bin.base + bvOffset;
  const accStart = bvStart + accOffset;
  if (bvStart + bv.byteLength > bin.end || accStart + count * components * 4 > bvStart + bv.byteLength) {
    return null;
  }
  const out = [];
  for (let i = 0; i < count; ++i) {
    const row = [];
    for (let k = 0; k < components; ++k) {
      row.push(parsed.view.getFloat32(accStart + (i * components + k) * 4, true));
    }
    // A corrupt NaN/Inf sample would poison every frame: discard the channel.
    if (!row.every(Number.isFinite)) {
      return null;
    }
    out.push(row);
  }
  return out;
}

// One animation channel -> { name, path, interp, times, values }, or null
// when unsupported: a named node (the caller maps by objectName), path
// translation/rotation/scale, sampler LINEAR or STEP.
function buildChannel(parsed, bin, anim, ch, nodes) {
  if (!Number.isInteger(ch?.target?.node)) {
    return null;
  }
  const node = nodes[ch.target.node];
  if (node === null || node === undefined || typeof node.name !== "string" || node.name.length === 0) {
    return null;
  }
  const path = ch.target.path;
  if (path !== "translation" && path !== "rotation" && path !== "scale") {
    return null;
  }
  const sampler = anim.samplers[ch.sampler];
  if (sampler === null || sampler === undefined) {
    return null;
  }
  const interp = sampler.interpolation === undefined ? "LINEAR" : sampler.interpolation;
  if (interp !== "LINEAR" && interp !== "STEP") {
    return null;
  }
  const times = readAccessor(parsed, bin, sampler.input, "SCALAR");
  const values = readAccessor(parsed, bin, sampler.output, path === "rotation" ? "VEC4" : "VEC3");
  if (times === null || values === null) {
    return null;
  }
  if (times.length !== values.length) {
    return null;
  }
  // A channel whose samples never change carries no motion: applying it only
  // overwrites the joint's rest TRS with a baked offset (deforms the fish for
  // nothing). Drop it.
  const first = values[0];
  const constant = values.every(row => row.every((v, i) => Math.abs(v - first[i]) < 1e-6));
  if (constant) {
    return null;
  }
  return { name: node.name, path: path, interp: interp, times: times.map(row => row[0]), values: values };
}

// Clip at index -> { name, duration, channels }, or null (out of range,
// unreadable bin, or EVERY channel discarded). duration is the last key
// time across the kept channels: the caller's clock wraps by it.
function buildClip(parsed, index) {
  try {
    const json = parsed?.json;
    if (json === null || json === undefined || !Number.isInteger(index) || index < 0) {
      return null;
    }
    const animations = clipAnimations(parsed);
    if (animations === null || index >= animations.length) {
      return null;
    }
    const anim = animations[index];
    if (anim === null || anim === undefined || !Array.isArray(anim.channels) || !Array.isArray(anim.samplers) || !Array.isArray(json.nodes)) {
      return null;
    }
    const bin = binRange(parsed);
    if (bin === null) {
      return null;
    }
    const channels = [];
    let duration = 0;
    for (const ch of anim.channels) {
      const built = buildChannel(parsed, bin, anim, ch, json.nodes);
      if (built === null) {
        continue;
      }
      channels.push(built);
      const lastKey = built.times.length - 1;
      duration = Math.max(duration, built.times[lastKey]);
    }
    if (channels.length === 0) {
      return null;
    }
    return { name: typeof anim.name === "string" ? anim.name : "", duration: duration, channels: channels };
  } catch (error) {
    // Garbage answers null by contract (the debug line keeps it diagnosable).
    console.debug("kube-effect: glTF clip rejected: " + error);
    return null;
  }
}

// Rotation interpolation: unit-quaternion slerp in glTF [x, y, z, w] order,
// shortest arc (flip on negative dot) and normalized lerp for nearly
// identical keys (sin(theta) ~ 0 there).
function slerp(a, b, u, out) {
  let dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3];
  // Shortest arc: a negative dot negates b through sign, no copy needed.
  const sign = dot < 0 ? -1 : 1;
  dot = Math.abs(dot);
  const target = Array.isArray(out) ? out : [];
  target.length = 4;
  if (dot > 0.9995) {
    for (let k = 0; k < 4; ++k) {
      target[k] = a[k] + (sign * b[k] - a[k]) * u;
    }
    const n = Math.hypot(target[0], target[1], target[2], target[3]);
    for (let k = 0; k < 4; ++k) {
      target[k] = n > 0 ? target[k] / n : a[k];
    }
    return target;
  }
  const th = Math.acos(Math.min(1, dot));
  const s = Math.sin(th);
  const wa = Math.sin((1 - u) * th) / s;
  const wb = Math.sin(u * th) / s;
  for (let k = 0; k < 4; ++k) {
    target[k] = a[k] * wa + sign * b[k] * wb;
  }
  return target;
}

// One value row into the caller's reusable buffer (out), or a fresh copy
// without it; a malformed row answers null (no throw).
function emitRow(row, out) {
  if (!Array.isArray(row)) {
    return null;
  }
  if (!Array.isArray(out)) {
    return row.slice();
  }
  out.length = row.length;
  for (let k = 0; k < row.length; ++k) {
    out[k] = row[k];
  }
  return out;
}

// Value at time t: clamped at both ends, STEP holds the previous key, LINEAR
// lerps (slerp for rotation); garbage answers null. The optional out array
// avoids per-frame allocation; callers never mutate the clip.
function sampleChannel(channel, t, out) {
  if (!channel || !Array.isArray(channel.times) || !Array.isArray(channel.values)) {
    return null;
  }
  const times = channel.times;
  const values = channel.values;
  if (times.length === 0 || values.length === 0 || times.length !== values.length || !Number.isFinite(t)) {
    return null;
  }
  if (t <= times[0]) {
    return emitRow(values[0], out);
  }
  const last = times.length - 1;
  if (t >= times[last]) {
    return emitRow(values[last], out);
  }
  // Binary search for the last key <= t (keys are time-ascending; scanning
  // from 0 costs O(keys) per bone per frame). <= keeps glTF semantics: at a
  // key time the next interval starts, STEP holds values[i] on
  // [times[i], times[i+1]) and LINEAR lands on u = 0 there.
  let lo = 0;
  let hi = last;
  while (lo < hi) {
    const mid = (lo + hi + 1) >> 1;
    if (times[mid] <= t) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  const i = Math.min(lo, last - 1);
  if (channel.interp === "STEP") {
    return emitRow(values[i], out);
  }
  const span = times[i + 1] - times[i];
  if (span <= 0 || !Number.isFinite(span)) {
    return emitRow(values[i], out);
  }
  const u = (t - times[i]) / span;
  const a = values[i];
  const b = values[i + 1];
  if (!Array.isArray(a) || !Array.isArray(b)) {
    return null;
  }
  if (channel.path === "rotation") {
    return slerp(a, b, u, out);
  }
  const target = Array.isArray(out) ? out : [];
  target.length = a.length;
  for (let k = 0; k < a.length; ++k) {
    target[k] = a[k] + (b[k] - a[k]) * u;
  }
  return target;
}
