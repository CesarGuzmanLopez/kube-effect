/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// glb container reader: header, JSON chunk, UTF-8 decode and BIN span.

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
// Read cap: a .glb above 64 MiB is never parsed (the caller warns once and
// keeps the static model), bounding the synchronous JSON + accessor walk.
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
    // Corrupt containers answer null; the debug line keeps them diagnosable.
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
