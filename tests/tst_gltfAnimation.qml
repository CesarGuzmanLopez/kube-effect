import QtTest 1.3
import "../package/contents/ui/gltfAnimation.js" as G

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

  // json: object or raw string; floats: BIN payload as float32 LE.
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

  // One LINEAR translation clip on node "Joint": t [0,1], (0,0,0)->(10,20,30).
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

  // --- parseGlb -------------------------------------------------------------

  function test_parseGlb_rejects_garbage_data() {
    var good = baseGlb();
    return [
      {
        tag: "empty",
        buf: new ArrayBuffer(0)
      },
      {
        tag: "short",
        buf: new ArrayBuffer(19)
      },
      {
        tag: "null",
        buf: null
      },
      {
        tag: "plainObject",
        buf: {}
      },
      {
        tag: "string",
        buf: "glTF"
      },
      {
        tag: "number",
        buf: 42
      },
      {
        tag: "badMagic",
        buf: u32(good.slice(0), 0, 0x12345678)
      },
      {
        tag: "version1",
        buf: u32(good.slice(0), 4, 1)
      },
      {
        tag: "version3",
        buf: u32(good.slice(0), 4, 3)
      },
      {
        tag: "jsonTruncated",
        buf: good.slice(0, 24)
      },
      {
        tag: "declaredTooLong",
        buf: u32(good.slice(0), 8, good.byteLength + 16)
      },
      {
        tag: "badJson",
        buf: glbBytes("{oops", [])
      },
      {
        tag: "wrongChunkType",
        buf: u32(good.slice(0), 16, 0x004e4942)
      },
      {
        tag: "jsonLenZero",
        buf: u32(good.slice(0), 12, 0)
      }
    ];
  }
  function test_parseGlb_rejects_garbage(data) {
    compare(G.parseGlb(data.buf), null, data.tag);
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

  function test_clip_access_defensive() {
    compare(G.clipCount(null), 0);
    compare(G.clipCount({}), 0);
    compare(G.clipCount({
      json: {}
    }), 0);
    compare(G.clipCount({
      json: {
        animations: null
      }
    }), 0);
    compare(G.clipNames(null), []);
    compare(G.clipNames({
      json: {
        animations: "x"
      }
    }), []);
    var p = G.parseGlb(glbBytes({
      animations: [
        {}
      ]
    }, []));
    compare(G.clipCount(p), 1);
    compare(G.clipNames(p), [""]);
  }

  // --- buildClip ------------------------------------------------------------

  function test_buildClip_index_out_of_range_data() {
    return [
      {
        tag: "negative",
        index: -1
      },
      {
        tag: "pastEnd",
        index: 1
      },
      {
        tag: "far",
        index: 99
      },
      {
        tag: "fraction",
        index: 1.5
      },
      {
        tag: "null",
        index: null
      },
      {
        tag: "string",
        index: "0"
      },
      {
        tag: "nan",
        index: NaN
      },
      {
        tag: "undefined",
        index: undefined
      }
    ];
  }
  function test_buildClip_index_out_of_range(data) {
    compare(G.buildClip(G.parseGlb(baseGlb()), data.index), null, data.tag);
  }

  function test_buildClip_base_channel_and_duration() {
    var clip = G.buildClip(G.parseGlb(baseGlb()), 0);
    verify(clip !== null);
    compare(clip.name, "Clip");
    compare(clip.duration, 1);
    compare(clip.channels.length, 1);
    var ch = clip.channels[0];
    compare(ch.name, "Joint");
    compare(ch.path, "translation");
    compare(ch.interp, "LINEAR");
    compare(ch.times, [0, 1]);
    compare(ch.values, [[0, 0, 0], [10, 20, 30]]);
  }

  function test_accessor_and_bufferView_offsets() {
    var json = baseJson();
    // junk floats around the payloads: bufferView.byteOffset AND
    // accessor.byteOffset must both be honoured.
    json.bufferViews = [
      {
        buffer: 0,
        byteOffset: 4,
        byteLength: 8
      },
      {
        buffer: 0,
        byteOffset: 16,
        byteLength: 28
      }
    ];
    json.accessors[1].byteOffset = 4;
    var floats = [999, 0, 1, 999, 999, 0, 0, 0, 10, 20, 30];
    var clip = G.buildClip(G.parseGlb(glbBytes(json, floats)), 0);
    verify(clip !== null);
    compare(clip.channels[0].times, [0, 1]);
    compare(G.sampleChannel(clip.channels[0], 0), [0, 0, 0]);
    compare(G.sampleChannel(clip.channels[0], 0.5), [5, 10, 15]);
  }

  function test_unsupported_channels_discarded_data() {
    return [
      {
        tag: "cubicspline",
        mutate: function (j) {
          j.animations[0].samplers[0].interpolation = "CUBICSPLINE";
        }
      },
      {
        tag: "sparseOutput",
        mutate: function (j) {
          j.accessors[1].sparse = {
            count: 1
          };
        }
      },
      {
        tag: "sparseInput",
        mutate: function (j) {
          j.accessors[0].sparse = {
            count: 1
          };
        }
      },
      {
        tag: "ushortOutput",
        mutate: function (j) {
          j.accessors[1].componentType = 5123;
        }
      },
      {
        tag: "ushortInput",
        mutate: function (j) {
          j.accessors[0].componentType = 5123;
        }
      },
      {
        tag: "emptyNodeName",
        mutate: function (j) {
          j.nodes[0].name = "";
        }
      },
      {
        tag: "missingNodeName",
        mutate: function (j) {
          delete j.nodes[0].name;
        }
      },
      {
        tag: "weightsPath",
        mutate: function (j) {
          j.animations[0].channels[0].target.path = "weights";
        }
      },
      {
        tag: "rotationWithVec3",
        mutate: function (j) {
          j.animations[0].channels[0].target.path = "rotation";
        }
      },
      {
        tag: "bufferViewOutsideBin",
        mutate: function (j) {
          j.bufferViews[1].byteOffset = 1000;
        }
      },
      {
        tag: "accessorOutsideBufferView",
        mutate: function (j) {
          j.accessors[1].byteOffset = 100;
        }
      },
      {
        tag: "foreignBuffer",
        mutate: function (j) {
          j.bufferViews[1].buffer = 1;
        }
      },
      {
        tag: "missingSamplers",
        mutate: function (j) {
          j.animations[0].samplers = [];
        }
      },
      {
        tag: "badNodeIndex",
        mutate: function (j) {
          j.animations[0].channels[0].target.node = 5;
        }
      },
      {
        tag: "badSamplerIndex",
        mutate: function (j) {
          j.animations[0].channels[0].sampler = 7;
        }
      },
      {
        tag: "missingBufferViews",
        mutate: function (j) {
          delete j.bufferViews;
        }
      },
      {
        tag: "countMismatch",
        mutate: function (j) {
          j.accessors[0].count = 1;
        }
      }
    ];
  }
  function test_unsupported_channels_discarded(data) {
    compare(G.buildClip(G.parseGlb(mutatedGlb(data.mutate)), 0), null, data.tag);
  }

  function test_partial_discard_keeps_good_channel() {
    var json = baseJson();
    json.animations[0].channels.push({
      sampler: 1,
      target: {
        node: 0,
        path: "translation"
      }
    });
    json.animations[0].samplers.push({
      input: 0,
      output: 1,
      interpolation: "CUBICSPLINE"
    });
    var clip = G.buildClip(G.parseGlb(glbBytes(json, baseFloats())), 0);
    verify(clip !== null);
    compare(clip.channels.length, 1);
    compare(clip.channels[0].interp, "LINEAR");
    compare(clip.duration, 1);
  }

  function test_glb_without_bin_chunk() {
    var p = G.parseGlb(glbJsonOnly(baseJson()));
    verify(p !== null);
    compare(G.clipCount(p), 1);
    compare(G.buildClip(p, 0), null);
  }

  function test_utf8_node_name() {
    var json = baseJson();
    json.nodes[0].name = "caña";
    var clip = G.buildClip(G.parseGlb(glbBytes(json, baseFloats())), 0);
    verify(clip !== null);
    compare(clip.channels[0].name, "caña");
  }

  // --- sampleChannel ----------------------------------------------------------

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

  function test_clamp_before_and_after() {
    var ch = G.buildClip(G.parseGlb(baseGlb()), 0).channels[0];
    compare(G.sampleChannel(ch, -3), [0, 0, 0]);
    compare(G.sampleChannel(ch, 0), [0, 0, 0]);
    compare(G.sampleChannel(ch, 42), [10, 20, 30]);
    compare(G.sampleChannel(ch, 1), [10, 20, 30]);
  }

  function test_sampleChannel_empty_or_garbage_data() {
    var good = {
      name: "J",
      path: "translation",
      interp: "LINEAR",
      times: [0, 1],
      values: [[0, 0, 0], [1, 1, 1]]
    };
    return [
      {
        tag: "nullChannel",
        channel: null,
        t: 0.5
      },
      {
        tag: "emptyObject",
        channel: {},
        t: 0.5
      },
      {
        tag: "emptyArrays",
        channel: {
          times: [],
          values: []
        },
        t: 0.5
      },
      {
        tag: "noValues",
        channel: {
          times: [0],
          values: []
        },
        t: 0
      },
      {
        tag: "lengthMismatch",
        channel: {
          times: [0, 1],
          values: [[0, 0, 0]]
        },
        t: 0.5
      },
      {
        tag: "nanTime",
        channel: good,
        t: NaN
      },
      {
        tag: "stringTime",
        channel: good,
        t: "0.5"
      }
    ];
  }
  function test_sampleChannel_empty_or_garbage(data) {
    compare(G.sampleChannel(data.channel, data.t), null, data.tag);
  }

  function test_sample_returns_fresh_array() {
    var ch = G.buildClip(G.parseGlb(baseGlb()), 0).channels[0];
    var v = G.sampleChannel(ch, 0.5);
    v[0] = 999;
    compare(G.sampleChannel(ch, 0.5)[0], 5);
    var clamp = G.sampleChannel(ch, -1);
    clamp[0] = 999;
    compare(G.sampleChannel(ch, -1)[0], 0);
  }

  // Optional out buffer: filled and returned (the player caches one per
  // channel); without it the result stays a fresh array.
  function test_sampleChannel_out_reuse() {
    var ch = G.buildClip(G.parseGlb(baseGlb()), 0).channels[0];
    var buf = [];
    verify(G.sampleChannel(ch, 0.5, buf) === buf);
    compare(buf, [5, 10, 15]);
    G.sampleChannel(ch, -1, buf);
    compare(buf, [0, 0, 0]);
    G.sampleChannel(ch, 42, buf);
    compare(buf, [10, 20, 30]);
    G.sampleChannel(ch, 0.25, buf);
    compare(buf, [2.5, 5, 7.5]);
    // Garbage answers null and leaves the buffer untouched.
    compare(G.sampleChannel(null, 0.5, buf), null);
    compare(buf, [2.5, 5, 7.5]);
    // Without out the clip is never mutated through the returned array.
    var fresh = G.sampleChannel(ch, 0.5);
    fresh[0] = 999;
    compare(G.sampleChannel(ch, 0.5)[0], 5);
  }

  function test_sampleChannel_out_reuse_rotation_and_step() {
    var s45 = Math.sin(Math.PI / 4), c45 = Math.cos(Math.PI / 4);
    var rot = G.buildClip(G.parseGlb(rotationGlb([0, s45, 0, c45])), 0).channels[0];
    var buf = [9, 9, 9, 9, 9];
    verify(G.sampleChannel(rot, 0.5, buf) === buf);
    compare(buf.length, 4);
    fuzzyCompare(buf[1], Math.sin(Math.PI / 8), 1e-6);
    fuzzyCompare(buf[3], Math.cos(Math.PI / 8), 1e-6);
    // Shortest-arc flip writes the same midpoint into the reused buffer.
    var flipped = G.buildClip(G.parseGlb(rotationGlb([0, -s45, 0, -c45])), 0).channels[0];
    G.sampleChannel(flipped, 0.5, buf);
    fuzzyCompare(buf[1], Math.sin(Math.PI / 8), 1e-6);
    var json = baseJson();
    json.animations[0].samplers[0].interpolation = "STEP";
    var step = G.buildClip(G.parseGlb(glbBytes(json, baseFloats())), 0).channels[0];
    G.sampleChannel(step, 0.5, buf);
    compare(buf, [0, 0, 0]);
  }

  // --- regression: review fixes ---------------------------------------------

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

  function test_step_exact_intermediate_key() {
    var ch = G.buildClip(G.parseGlb(glbBytes(threeKeyJson("STEP"), threeKeyFloats())), 0).channels[0];
    // At t == times[1] the NEXT interval starts: STEP holds values[1].
    compare(G.sampleChannel(ch, 0.5), [10, 10, 10]);
    compare(G.sampleChannel(ch, 0.25), [0, 0, 0]);
    compare(G.sampleChannel(ch, 0.75), [10, 10, 10]);
    compare(G.sampleChannel(ch, 1), [20, 40, 60]);
  }

  function test_linear_three_keys() {
    var ch = G.buildClip(G.parseGlb(glbBytes(threeKeyJson("LINEAR"), threeKeyFloats())), 0).channels[0];
    compare(G.sampleChannel(ch, 0.5), [10, 10, 10]);
    var v = G.sampleChannel(ch, 0.75);
    fuzzyCompare(v[0], 15, 1e-6);
    fuzzyCompare(v[1], 25, 1e-6);
    fuzzyCompare(v[2], 35, 1e-6);
  }

  function test_non_finite_floats_discarded() {
    var nanValues = [0, 1, 0, 0, 0, 10, NaN, 30];
    compare(G.buildClip(G.parseGlb(glbBytes(baseJson(), nanValues)), 0), null);
    var infTimes = [0, Infinity, 0, 0, 0, 10, 20, 30];
    compare(G.buildClip(G.parseGlb(glbBytes(baseJson(), infTimes)), 0), null);
  }

  function test_bin_beyond_declared_total() {
    var buf = baseGlb();
    var dv = new DataView(buf);
    var jsonLen = dv.getUint32(12, true);
    // Container claims to end 4 bytes into the BIN payload: the accessors
    // no longer fit inside the declared span.
    dv.setUint32(8, 20 + jsonLen + 8 + 4, true);
    var p = G.parseGlb(buf);
    verify(p !== null);
    compare(G.buildClip(p, 0), null);
  }

  function test_sampleChannel_malformed_rows_data() {
    var times = [0, 1];
    return [
      {
        tag: "nullFirstRow",
        channel: {
          path: "translation",
          interp: "LINEAR",
          times: times,
          values: [null, [1, 1, 1]]
        },
        t: -1
      },
      {
        tag: "nullLastRow",
        channel: {
          path: "translation",
          interp: "LINEAR",
          times: times,
          values: [[0, 0, 0], null]
        },
        t: 2
      },
      {
        tag: "scalarRow",
        channel: {
          path: "translation",
          interp: "STEP",
          times: times,
          values: [5, [1, 1, 1]]
        },
        t: 0.5
      },
      {
        tag: "stringMidRow",
        channel: {
          path: "translation",
          interp: "LINEAR",
          times: [0, 0.5, 1],
          values: [[0, 0, 0], "x", [1, 1, 1]]
        },
        t: 0.75
      }
    ];
  }
  function test_sampleChannel_malformed_rows(data) {
    compare(G.sampleChannel(data.channel, data.t), null, data.tag);
  }

  function test_utf8_invalid_sequences() {
    function dec(arr) {
      return G.utf8Decode(new Uint8Array(arr));
    }
    compare(dec([0xc0, 0x80]), "\ufffd\ufffd");
    compare(dec([0xed, 0xa0, 0x80]), "\ufffd\ufffd\ufffd");
    compare(dec([0xf8, 0x88, 0x80, 0x80, 0x80]), "\ufffd\ufffd\ufffd\ufffd\ufffd");
    compare(dec([0xe2, 0x82]), "\ufffd\ufffd");
    compare(dec([0xf0, 0x80, 0x80, 0x80]), "\ufffd\ufffd\ufffd\ufffd");
    compare(dec([0x63, 0x61, 0xc3, 0xb1, 0x61]), "caña");
    compare(dec([0xf0, 0x9f, 0xa6, 0x8a]), "🦊");
  }

  // Swimming clip resolution: name-first with a safe chain, NEVER index 0.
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

  // Root motion: translation channels on top-level nodes are reported and
  // skipped by the aquarium player (Boids owns the advance).
  function test_root_translation_predicate_and_report() {
    compare(G.isRootTranslation("translation", "Root", ["Root"]), true);
    compare(G.isRootTranslation("translation", "Joint", ["Root"]), false);
    compare(G.isRootTranslation("rotation", "Root", ["Root"]), false);
    compare(G.isRootTranslation("translation", "Root", []), false);
    const json = baseJson();
    json.nodes = [
      {
        name: "Root"
      },
      {
        name: "Joint"
      }
    ];
    json.animations[0].channels = [
      {
        sampler: 0,
        target: {
          node: 0,
          path: "translation"
        }
      },
      {
        sampler: 1,
        target: {
          node: 1,
          path: "translation"
        }
      }
    ];
    json.animations[0].samplers = [
      {
        input: 0,
        output: 1,
        interpolation: "LINEAR"
      },
      {
        input: 2,
        output: 3,
        interpolation: "LINEAR"
      }
    ];
    json.accessors = [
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
      },
      {
        bufferView: 2,
        componentType: 5126,
        count: 2,
        type: "SCALAR"
      },
      {
        bufferView: 3,
        componentType: 5126,
        count: 2,
        type: "VEC3"
      }
    ];
    json.bufferViews = [
      {
        buffer: 0,
        byteOffset: 0,
        byteLength: 8
      },
      {
        buffer: 0,
        byteOffset: 8,
        byteLength: 24
      },
      {
        buffer: 0,
        byteOffset: 32,
        byteLength: 8
      },
      {
        buffer: 0,
        byteOffset: 40,
        byteLength: 24
      }
    ];
    json.buffers = [
      {
        byteLength: 64
      }
    ];
    const floats = [0, 1, 0, 0, 0, 0, 0, 40, 0, 1, 0, 0, 0, 5, 0, 0];
    const parsed = G.parseGlb(glbBytes(json, floats));
    const rep = G.rootTranslationReport(parsed, 0, ["Root"]);
    compare(rep.channels, 1);
    compare(Math.abs(rep.range - 40) < 1e-6, true);
    compare(G.rootTranslationReport(parsed, 0, ["Joint"]).channels, 1);
    compare(G.rootTranslationReport(parsed, 5, ["Root"]).channels, 0);
  }

  // glTF material factors: the color lives in baseColorFactor (linear) when
  // the file carries no image; RuntimeLoader leaves baseColor white.
  function test_material_base_colors_parse() {
    const parsed = {
      json: {
        materials: [
          {
            name: "Main",
            pbrMetallicRoughness: {
              baseColorFactor: [0.038, 0.1, 0.31, 1],
              roughnessFactor: 0.5,
              metallicFactor: 0.1
            }
          },
          {
            name: "NoPbr"
          },
          {
            name: "Short",
            pbrMetallicRoughness: {
              baseColorFactor: [0.2, 0.4, 0.6]
            }
          },
          {
            pbrMetallicRoughness: {}
          }
        ]
      }
    };
    const t = G.materialBaseColors(parsed);
    compare(t.Main.color[0], 0.038);
    compare(t.Main.roughness, 0.5);
    compare(t.Main.metalness, 0.1);
    compare(t.NoPbr.color[2], 1);
    compare(t.NoPbr.roughness, 1);
    compare(t.Short.color[3], 1);
    compare(G.materialFactorFor(parsed, "Main").color[1], 0.1);
    compare(G.materialFactorFor(parsed, "Absent"), null);
    compare(G.materialFactorFor(parsed, ""), null);
    compare(Object.keys(G.materialBaseColors(null)).length, 0);
  }

  function test_linear_to_srgb() {
    compare(G.linearToSrgb(0), 0);
    compare(G.linearToSrgb(1), 1);
    compare(Math.abs(G.linearToSrgb(0.5) - 0.7353569830524495) < 1e-9, true);
    compare(Math.abs(G.linearToSrgb(0.0031308) - 12.92 * 0.0031308) < 1e-9, true);
    compare(G.linearToSrgb(-1), 0);
    compare(G.linearToSrgb(2), 1);
    compare(G.linearToSrgb("garbage"), 0);
  }

  function test_multiply_tint() {
    const c = G.multiplyTint([0.5, 1, 0.25], [0.4, 0.6, 0.8]);
    compare(Math.abs(c[0] - 0.2) < 1e-9, true);
    compare(Math.abs(c[1] - 0.6) < 1e-9, true);
    compare(Math.abs(c[2] - 0.2) < 1e-9, true);
    const white = G.multiplyTint([1, 1, 1], [0.1, 0.2, 0.3]);
    compare(white[0], 0.1);
    compare(G.multiplyTint([2, 2, 2], [0.6, 0.6, 0.6])[0], 1);
  }

  // Name-based clip lookup: the aquarium asks for "Swim" without knowing
  // each file's clip order.
  // Parse cache: bounded LRU (drop the oldest entry past the cap) so cycling
  // model files never pins every parsed .glb for the session. The library
  // cache is per-engine, hence the unique key prefix.
  function test_parse_cache_lru_eviction() {
    const cap = G.PARSE_CACHE_MAX;
    verify(cap >= 1);
    const base = "cache-test://skill/";
    for (let i = 0; i <= cap; i++) {
      G.storeParse(base + i, {
        id: i
      });
    }
    // The oldest entry fell out past the cap; the newest cap survive.
    compare(G.cachedParse(base + "0"), null);
    for (let j = 1; j <= cap; j++) {
      compare(G.cachedParse(base + j).id, j);
    }
    // A hit refreshes recency: the next insert evicts the oldest UNTOUCHED
    // entry (base+2), not the one just read.
    compare(G.cachedParse(base + "1").id, 1);
    G.storeParse(base + "new", {
      id: "new"
    });
    compare(G.cachedParse(base + "2"), null);
    compare(G.cachedParse(base + "1").id, 1);
    compare(G.cachedParse(base + "new").id, "new");
  }

  function test_clipIndexByName() {
    const parsed = {
      json: {
        animations: [
          {
            name: "Swim"
          },
          {
            name: "Idle"
          }
        ]
      }
    };
    compare(G.clipIndexByName(parsed, "Swim"), 0);
    compare(G.clipIndexByName(parsed, "Idle"), 1);
    compare(G.clipIndexByName(parsed, "Dart"), -1);
    compare(G.clipIndexByName(parsed, ""), -1);
    compare(G.clipIndexByName(null, "Swim"), -1);
    compare(G.clipIndexByName({
      json: {}
    }, "Swim"), -1);
  }

}
