/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Shared library scope: one parse cache per engine, so the top-level code
// must evaluate once.
.pragma library

// glTF animation reader behind InteriorModel.qml: parses .glb (JSON + BIN)
// into sampled channels. Entry points answer null/0/[] on garbage and never
// throw. The caller owns the playback clock and maps channel names onto
// RuntimeLoader nodes by objectName.
//
// Facade over gltf/*: container/UTF-8 (gltfGlb), clip metadata/material
// helpers (gltfMeta), LRU parse cache (gltfCache), accessor/clip builder
// (gltfAccessor) and channel sampling (gltfSample).
//
// Supported: float32 SCALAR/VEC3/VEC4, LINEAR/STEP. Sparse, CUBICSPLINE and
// morph channels are discarded, never interpolated.

.import "./gltf/gltfGlb.js" as Glb
.import "./gltf/gltfMeta.js" as Meta
.import "./gltf/gltfCache.js" as Cache
.import "./gltf/gltfAccessor.js" as Accessor
.import "./gltf/gltfSample.js" as Sample

const GLB_MAGIC = Glb.GLB_MAGIC;
const GLB_VERSION = Glb.GLB_VERSION;
const CHUNK_JSON = Glb.CHUNK_JSON;
const CHUNK_BIN = Glb.CHUNK_BIN;
const HEADER_BYTES = Glb.HEADER_BYTES;
const CHUNK_HEADER_BYTES = Glb.CHUNK_HEADER_BYTES;
const COMPONENT_FLOAT = Glb.COMPONENT_FLOAT;
const TYPE_COMPONENTS = Glb.TYPE_COMPONENTS;
const MAX_GLB_BYTES = Glb.MAX_GLB_BYTES;
const UTF8_LEAD = Glb.UTF8_LEAD;
const UTF8_MIN = Glb.UTF8_MIN;
function utf8CodeOk(code, need) { return Glb.utf8CodeOk(code, need); }
function utf8PointAt(bytes, i) { return Glb.utf8PointAt(bytes, i); }
function utf8Decode(bytes) { return Glb.utf8Decode(bytes); }
function parseGlb(buffer) { return Glb.parseGlb(buffer); }
function binRange(parsed) { return Glb.binRange(parsed); }

function clipAnimations(parsed) { return Meta.clipAnimations(parsed); }
function clipCount(parsed) { return Meta.clipCount(parsed); }
function clipNames(parsed) { return Meta.clipNames(parsed); }
function isRootTranslation(path, nodeName, rootNames) { return Meta.isRootTranslation(path, nodeName, rootNames); }
function resolveSwimClip(parsed, preferred, fallbacks) { return Meta.resolveSwimClip(parsed, preferred, fallbacks); }
function materialBaseColors(parsed) { return Meta.materialBaseColors(parsed); }
function materialFactorFor(parsed, name) { return Meta.materialFactorFor(parsed, name); }
function linearToSrgb(c) { return Meta.linearToSrgb(c); }
function multiplyTint(tint, base) { return Meta.multiplyTint(tint, base); }

const PARSE_CACHE_MAX = Cache.PARSE_CACHE_MAX;
const parseCache = Cache.parseCache;
const parseOrder = Cache.parseOrder;
function cachedParse(url) { return Cache.cachedParse(url); }
function storeParse(url, parsed) { return Cache.storeParse(url, parsed); }

function readAccessor(parsed, bin, index, type) { return Accessor.readAccessor(parsed, bin, index, type); }
function buildChannel(parsed, bin, anim, ch, nodes) { return Accessor.buildChannel(parsed, bin, anim, ch, nodes); }
function buildClip(parsed, index) { return Accessor.buildClip(parsed, index); }

function slerp(a, b, u, out) { return Sample.slerp(a, b, u, out); }
function emitRow(row, out) { return Sample.emitRow(row, out); }
function sampleChannel(channel, t, out) { return Sample.sampleChannel(channel, t, out); }
