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
      "../package/contents/models/clownfish.glb",
      "../package/contents/assets/aquarium/reef-shark.glb",
      "../package/contents/models/fox.glb"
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

  // A distro that installs the package outside a ".../contents/..." tree
  // still finds the embedded clips by the DATA key the URL ends with; a user
  // file outside the package stays null so it goes through the XHR path.
  function test_key_falls_back_without_contents_marker() {
    const bytes = ModelBytes.bytesFor("file:///opt/flat/kube-effect/models/clownfish.glb");
    verify(bytes !== null, "fallback key for a non-contents layout");
    verify(Gltf.clipCount(Gltf.parseGlb(bytes)) > 0, "fallback clips");
    const reef = ModelBytes.bytesFor("file:///opt/flat/kube-effect/assets/aquarium/reef-shark.glb");
    verify(reef !== null, "fallback key for an aquarium asset");
    verify(Gltf.clipCount(Gltf.parseGlb(reef)) > 0, "aquarium asset clips");
    compare(ModelBytes.bytesFor("file:///models/my-fish.glb"), null);
    compare(ModelBytes.bytesFor(""), null);
  }
}
