// SPDX-FileCopyrightText: 2026 Cesar Guzman
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest 1.0
import "../package/contents/ui/modelBytes.js" as ModelBytes
import "../package/contents/ui/domain/interior/gltfAnimation.js" as Gltf

TestCase {
  name: "ModelBytes"

  // The embedded blob must still BUILD a clip: every channel targets a node
  // index and is mapped by node name, so the generator has to keep "nodes".
  // Stripping them shipped the clips and never played one (fish frozen in the
  // rest pose) while the suite stayed green.
  function test_embedded_blob_builds_a_clip() {
    const urls = [
      "../package/contents/examples/clownfish.glb",
      "../package/contents/examples/reef-shark.glb",
      "../package/contents/examples/fox.glb"
    ];
    for (const url of urls) {
      const bytes = ModelBytes.bytesFor(Qt.resolvedUrl(url));
      verify(bytes !== null, "bytes for " + url);
      const parsed = Gltf.parseGlb(bytes);
      verify(parsed !== null, "parse " + url);
      verify(Gltf.clipCount(parsed) > 0, "clips in " + url);
      const clip = Gltf.buildClip(parsed, 0);
      verify(clip !== null, "clip builds for " + url);
      verify(clip.channels.length > 0, "channels in " + url);
    }
  }
}
