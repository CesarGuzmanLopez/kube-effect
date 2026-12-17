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

const MAX_GLB_BYTES = Glb.MAX_GLB_BYTES;
function parseGlb(buffer) { return Glb.parseGlb(buffer); }

function clipCount(parsed) { return Meta.clipCount(parsed); }
function clipNames(parsed) { return Meta.clipNames(parsed); }
function isRootTranslation(path, nodeName, rootNames) { return Meta.isRootTranslation(path, nodeName, rootNames); }
function resolveSwimClip(parsed, preferred, fallbacks) { return Meta.resolveSwimClip(parsed, preferred, fallbacks); }
function materialFactorFor(parsed, name) { return Meta.materialFactorFor(parsed, name); }
function linearToSrgb(c) { return Meta.linearToSrgb(c); }
function multiplyTint(tint, base) { return Meta.multiplyTint(tint, base); }

function cachedParse(url) { return Cache.cachedParse(url); }
function storeParse(url, parsed) { return Cache.storeParse(url, parsed); }

function buildClip(parsed, index) { return Accessor.buildClip(parsed, index); }

function slerp(a, b, u, out) { return Sample.slerp(a, b, u, out); }
function sampleChannel(channel, t, out) { return Sample.sampleChannel(channel, t, out); }
