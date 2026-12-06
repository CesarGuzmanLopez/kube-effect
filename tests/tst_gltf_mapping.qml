import QtTest 1.3
import "../package/contents/ui/gltfAnimation.js" as G

// Synthetic .glb mapping regression: the runtime maps channels by NODE NAME
// onto the loaded subtree; a cross-map or an off-by-one sample would show a
// bone playing another bone's keyframes. This test builds a two-bone glb.
TestCase {
  name: "GltfMapping"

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

  function test_two_bone_rotation_mapping() {
    const json = {
      asset: {
        version: "2.0"
      },
      nodes: [
        {
          name: "BoneA"
        },
        {
          name: "BoneB"
        }
      ],
      animations: [
        {
          name: "TwoBones",
          channels: [
            {
              sampler: 0,
              target: {
                node: 0,
                path: "rotation"
              }
            },
            {
              sampler: 1,
              target: {
                node: 1,
                path: "rotation"
              }
            }
          ],
          samplers: [
            {
              input: 0,
              output: 1,
              interpolation: "LINEAR"
            },
            {
              input: 0,
              output: 2,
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
          type: "VEC4"
        },
        {
          bufferView: 2,
          componentType: 5126,
          count: 2,
          type: "VEC4"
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
          byteLength: 32
        },
        {
          buffer: 0,
          byteOffset: 40,
          byteLength: 32
        }
      ],
      buffers: [
        {
          byteLength: 72
        }
      ]
    };
    // times [0,1]; A = identity -> 90 deg about Z; B = identity -> 90 deg about X.
    // glTF order is [x,y,z,w].
    const s = 0.70710678;
    const floats = [0, 1, 0, 0, 0, 1, 0, 0, s, s, 0, 0, 0, 1, s, 0, 0, s];
    const parsed = G.parseGlb(glbBytes(json, floats));
    compare(parsed !== null, true);
    const clip = G.buildClip(parsed, 0);
    compare(clip !== null, true);
    compare(clip.channels.length, 2);
    // Runtime mapping: name -> the node the holder would write.
    const nodes = {
      BoneA: {
        rotation: [0, 0, 0, 1]
      },
      BoneB: {
        rotation: [0, 0, 0, 1]
      }
    };
    const half = 0.5;
    for (const ch of clip.channels) {
      const v = G.sampleChannel(ch, half, []);
      // glTF [x,y,z,w] -> Qt.quaternion(w,x,y,z).
      nodes[ch.name].rotation = [v[3], v[0], v[1], v[2]];
    }
    // Stored in Qt order [w,x,y,z]. A: 45 deg about Z; B: 45 deg about X.
    verify(Math.abs(nodes.BoneA.rotation[0] - 0.92387953) < 1e-4);
    verify(Math.abs(nodes.BoneA.rotation[1]) < 1e-4);
    verify(Math.abs(nodes.BoneA.rotation[2]) < 1e-4);
    verify(Math.abs(nodes.BoneA.rotation[3] - 0.38268343) < 1e-4);
    verify(Math.abs(nodes.BoneB.rotation[0] - 0.92387953) < 1e-4);
    verify(Math.abs(nodes.BoneB.rotation[1] - 0.38268343) < 1e-4);
    verify(Math.abs(nodes.BoneB.rotation[2]) < 1e-4);
    verify(Math.abs(nodes.BoneB.rotation[3]) < 1e-4);
    // Not crossed: A never picks B's axis and vice versa.
    verify(Math.abs(nodes.BoneA.rotation[1]) < 1e-4);
    verify(Math.abs(nodes.BoneB.rotation[3]) < 1e-4);
    // motionGain analogy: slerp(rest identity, sampled at t=1, 0.5) = 45 deg.
    const rest = [0, 0, 0, 1];
    const eased = G.slerp(rest, [0, 0, s, s], 0.5, []);
    verify(Math.abs(eased[2] - 0.38268343) < 1e-4);
    verify(Math.abs(eased[3] - 0.92387953) < 1e-4);
  }
}
