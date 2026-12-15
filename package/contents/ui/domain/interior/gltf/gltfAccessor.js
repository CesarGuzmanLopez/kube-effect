/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// glTF accessor reader and clip/channel builder (float32 SCALAR/VEC3/VEC4,
// LINEAR/STEP only; sparse, CUBICSPLINE and morph channels are dropped).
.import "./gltfGlb.js" as Glb
.import "./gltfMeta.js" as Meta

// Float32 samples of one accessor as component arrays. Strict glTF subset:
// componentType 5126, the expected type, no sparse, buffer 0 (the BIN chunk),
// range inside the bufferView and the chunk. Else null: the channel drops.
function readAccessor(parsed, bin, index, type) {
  const json = parsed.json;
  if (!Array.isArray(json.accessors) || !Array.isArray(json.bufferViews)) {
    return null;
  }
  const acc = json.accessors[index];
  if (acc?.componentType !== Glb.COMPONENT_FLOAT || acc?.type !== type || acc?.sparse !== undefined) {
    return null;
  }
  const components = Glb.TYPE_COMPONENTS[type];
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
  // Interleaved views declare byteStride and compressed (meshopt) views carry
  // extensions: read as tightly packed they yield finite garbage (an exploded
  // mesh) instead of an honest drop, so the channel is refused.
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
  // overwrites the joint's rest TRS with a baked offset. Drop it.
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
    const animations = Meta.clipAnimations(parsed);
    if (animations === null || index >= animations.length) {
      return null;
    }
    const anim = animations[index];
    if (anim === null || anim === undefined || !Array.isArray(anim.channels) || !Array.isArray(anim.samplers) || !Array.isArray(json.nodes)) {
      return null;
    }
    const bin = Glb.binRange(parsed);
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
