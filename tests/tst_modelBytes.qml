/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtTest

import "../package/contents/ui/modelBytes.js" as Bytes

// Embedded animation data: only the bundled models answer, the bytes are a
// valid glTF container and the decode is cached per model.
TestCase {
  name: "ModelBytes"

  function test_key_for_bundled_url() {
    compare(Bytes.keyFor("file:///usr/share/kwin/effects/kube-effect/contents/examples/fox.glb"), "examples/fox.glb");
    compare(Bytes.keyFor("/home/u/.local/share/kwin/effects/kube-effect/contents/examples/manta-ray.glb"), "examples/manta-ray.glb");
    // A user file outside the package has no embedded data.
    compare(Bytes.keyFor("file:///home/u/models/mine.glb"), "");
  }

  function test_only_bundled_models_answer() {
    compare(Bytes.bytesFor("file:///tmp/mine.glb"), null);
    compare(Bytes.bytesFor("file:///x/contents/examples/not-shipped.glb"), null);
    verify(Bytes.bytesFor("file:///x/contents/examples/fox.glb") !== null);
  }

  function test_decoded_payload_is_a_glb() {
    const buffer = Bytes.bytesFor("file:///x/contents/examples/seahorse.glb");
    verify(buffer !== null);
    const view = new DataView(buffer);
    compare(view.getUint32(0, true), 0x46546C67); // "glTF"
    compare(view.getUint32(4, true), 2);
    compare(view.getUint32(8, true), buffer.byteLength);
    // Only animation data travels: metadata claims no meshes, but there is a
    // non-empty BIN chunk after the JSON.
    verify(buffer.byteLength > 1024);
  }

  function test_decode_is_cached() {
    const a = Bytes.bytesFor("file:///x/contents/examples/reef-fish.glb");
    const b = Bytes.bytesFor("/other/root/contents/examples/reef-fish.glb");
    verify(a !== null);
    verify(a === b); // same key -> the cached ArrayBuffer, no second decode
  }
}
