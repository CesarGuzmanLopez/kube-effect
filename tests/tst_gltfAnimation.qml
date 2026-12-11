import QtTest 1.3
import "../package/contents/ui/domain/interior/gltfAnimation.js" as G

TestCase {
  name: "GltfAnimation"

  // --- synthetic glb builders (DataView, little-endian) -------------------


  function utf8Bytes(text) {
    var escaped = encodeURIComponent(text);
    var out = [];
    for (var i = 0; i < escaped.length; ++i) {
      if (escaped[i] === "%") {
        out.push(parseInt(escaped.substr(i + 1, 2), 16));
        i += 2;
      } else {
        out.push(escaped.charCodeAt(i));
      }
    }
    return out;
  }

  function glbBytes(json, floats) {
    var text = typeof json === "string" ? json : JSON.stringify(json);
    var jsonBytes = utf8Bytes(text);
    while (jsonBytes.length % 4 !== 0)
      jsonBytes.push(0x20);
    var binBytes = floats.length * 4;
    var total = 12 + 8 + jsonBytes.length + 8 + binBytes;
    var buf = new ArrayBuffer(total);
    var dv = new DataView(buf);
    dv.setUint32(0, 0x46546c67, true);
    dv.setUint32(4, 2, true);
    dv.setUint32(8, total, true);
    dv.setUint32(12, jsonBytes.length, true);
    dv.setUint32(16, 0x4e4f534a, true);
    var u8 = new Uint8Array(buf);
    for (var i = 0; i < jsonBytes.length; ++i)
      u8[20 + i] = jsonBytes[i];
    var binHeader = 20 + jsonBytes.length;
    dv.setUint32(binHeader, binBytes, true);
    dv.setUint32(binHeader + 4, 0x004e4942, true);
    for (var k = 0; k < floats.length; ++k)
      dv.setFloat32(binHeader + 8 + k * 4, floats[k], true);
    return buf;
  }


  function glbJsonOnly(json) {
    var jsonBytes = utf8Bytes(JSON.stringify(json));
    while (jsonBytes.length % 4 !== 0)
      jsonBytes.push(0x20);
    var total = 12 + 8 + jsonBytes.length;
    var buf = new ArrayBuffer(total);
    var dv = new DataView(buf);
    dv.setUint32(0, 0x46546c67, true);
    dv.setUint32(4, 2, true);
    dv.setUint32(8, total, true);
    dv.setUint32(12, jsonBytes.length, true);
    dv.setUint32(16, 0x4e4f534a, true);
    var u8 = new Uint8Array(buf);
    for (var i = 0; i < jsonBytes.length; ++i)
      u8[20 + i] = jsonBytes[i];
    return buf;
  }

  function baseJson() {
    return {
      asset: {
        version: "2.0"
      },
      nodes: [
        {
          name: "Joint"
        }
      ],
      animations: [
        {
          name: "Clip",
          channels: [
            {
              sampler: 0,
              target: {
                node: 0,
                path: "translation"
              }
            }
          ],
          samplers: [
            {
              input: 0,
              output: 1,
              interpolation: "LINEAR"
            }
          ]
        }
      ],
      accessors: [
        {
          bufferView: 0,
          componentType: 5126,
          count: 2,
          type: "SCALAR"
        },
        {
          bufferView: 1,
          componentType: 5126,
          count: 2,
          type: "VEC3"
        }
      ],
      bufferViews: [
        {
          buffer: 0,
          byteOffset: 0,
          byteLength: 8
        },
        {
          buffer: 0,
          byteOffset: 8,
          byteLength: 24
        }
      ],
      buffers: [
        {
          byteLength: 32
        }
      ]
    };
  }

  function baseFloats() {
    return [0, 1, 0, 0, 0, 10, 20, 30];
  }

  function baseGlb() {
    return glbBytes(baseJson(), baseFloats());
  }

  function mutatedGlb(mutate) {
    var json = baseJson();
    mutate(json);
    return glbBytes(json, baseFloats());
  }

  function u32(buf, offset, value) {
    new DataView(buf).setUint32(offset, value, true);
    return buf;
  }


  function test_parseGlb_valid_and_clip_access() {
    var json = baseJson();
    var buf = glbBytes(json, baseFloats());
    var p = G.parseGlb(buf);
    verify(p !== null);
    compare(p.json.nodes[0].name, "Joint");
    var jsonLen = utf8Bytes(JSON.stringify(json)).length;
    var padded = jsonLen + ((4 - (jsonLen % 4)) % 4);
    compare(p.binBase, 20 + padded + 8);
    verify(p.view instanceof DataView);
    compare(G.clipCount(p), 1);
    compare(G.clipNames(p), ["Clip"]);
  }


  function test_linear_midpoint() {
    var ch = G.buildClip(G.parseGlb(baseGlb()), 0).channels[0];
    var mid = G.sampleChannel(ch, 0.5);
    fuzzyCompare(mid[0], 5, 1e-6);
    fuzzyCompare(mid[1], 10, 1e-6);
    fuzzyCompare(mid[2], 15, 1e-6);
    var quarter = G.sampleChannel(ch, 0.25);
    fuzzyCompare(quarter[0], 2.5, 1e-6);
    fuzzyCompare(quarter[1], 5, 1e-6);
    fuzzyCompare(quarter[2], 7.5, 1e-6);
  }


  function test_step_holds_previous_key() {
    var json = baseJson();
    json.animations[0].samplers[0].interpolation = "STEP";
    var ch = G.buildClip(G.parseGlb(glbBytes(json, baseFloats())), 0).channels[0];
    compare(G.sampleChannel(ch, 0.5), [0, 0, 0]);
    compare(G.sampleChannel(ch, 0.999999), [0, 0, 0]);
    compare(G.sampleChannel(ch, 1), [10, 20, 30]);
  }


  function rotationGlb(q1) {
    var json = baseJson();
    json.animations[0].channels[0].target.path = "rotation";
    json.accessors[1].type = "VEC4";
    json.bufferViews[1].byteLength = 32;
    var floats = [0, 1, 0, 0, 0, 1].concat(q1);
    return glbBytes(json, floats);
  }


  function test_slerp_rotation_midpoint_flip_and_near() {
    var s45 = Math.sin(Math.PI / 4), c45 = Math.cos(Math.PI / 4);
    var ch = G.buildClip(G.parseGlb(rotationGlb([0, s45, 0, c45])), 0).channels[0];
    var mid = G.sampleChannel(ch, 0.5);
    fuzzyCompare(mid[0], 0, 1e-6);
    fuzzyCompare(mid[1], Math.sin(Math.PI / 8), 1e-6);
    fuzzyCompare(mid[2], 0, 1e-6);
    fuzzyCompare(mid[3], Math.cos(Math.PI / 8), 1e-6);
    // Negated target quaternion: shortest arc flips it back, same midpoint.
    var flipped = G.buildClip(G.parseGlb(rotationGlb([0, -s45, 0, -c45])), 0).channels[0];
    var mid2 = G.sampleChannel(flipped, 0.5);
    fuzzyCompare(mid2[1], Math.sin(Math.PI / 8), 1e-6);
    fuzzyCompare(mid2[3], Math.cos(Math.PI / 8), 1e-6);
    // Nearly identical keys (dot > 0.9995): normalized lerp, unit result.
    var a = Math.PI / 360; // 0.5 deg
    var near = G.buildClip(G.parseGlb(rotationGlb([0, Math.sin(a), 0, Math.cos(a)])), 0).channels[0];
    var mid3 = G.sampleChannel(near, 0.5);
    var norm = Math.sqrt(mid3[0] * mid3[0] + mid3[1] * mid3[1] + mid3[2] * mid3[2] + mid3[3] * mid3[3]);
    fuzzyCompare(norm, 1, 1e-6);
    fuzzyCompare(mid3[1], Math.sin(a / 2), 1e-6);
  }


  function threeKeyJson(interp) {
    var json = baseJson();
    json.animations[0].samplers[0].interpolation = interp;
    json.accessors[0].count = 3;
    json.accessors[1].count = 3;
    json.bufferViews[0].byteLength = 12;
    json.bufferViews[1].byteOffset = 12;
    json.bufferViews[1].byteLength = 36;
    return json;
  }

  function threeKeyFloats() {
    return [0, 0.5, 1, 0, 0, 0, 10, 10, 10, 20, 40, 60];
  }

  function test_resolve_swim_clip_chain() {
    function names(list) {
      return {
        json: {
          animations: list.map(function (n) {
            return {
              name: n
            };
          })
        }
      };
    }
    compare(G.resolveSwimClip(names(["Attack", "Swimming_Normal", "Death"]), "Swimming_Normal", ["Swimming_Fast", "Swimming_Impulse"]), 1);
    compare(G.resolveSwimClip(names(["Death", "Swimming_Fast"]), "Swimming_Normal", ["Swimming_Fast", "Swimming_Impulse"]), 1);
    compare(G.resolveSwimClip(names(["Attack", "Swimming_Impulse"]), "Swimming_Normal", ["Swimming_Fast", "Swimming_Impulse"]), 1);
    compare(G.resolveSwimClip(names(["Swimming_Weird"]), "Swimming_Normal", ["Swimming_Fast"]), 0);
    compare(G.resolveSwimClip(names(["Attack", "Death", "Out_Of_Water"]), "Swimming_Normal", ["Swimming_Fast", "Swimming_Impulse"]), -1);
    compare(G.resolveSwimClip(names([]), "Swimming_Normal", []), -1);
    compare(G.resolveSwimClip(null, "Swimming_Normal", []), -1);
  }
}
