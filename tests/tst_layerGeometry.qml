import QtTest 1.3
import "../package/contents/ui/layerGeometry.js" as G

TestCase {
  name: "LayerGeometry"
  function test_lod_distance_and_depth() {
    verify(G.layerWithinLod(0, 0, 4, 0));
    verify(G.layerWithinLod(3, 0, 4, 1));
    verify(!G.layerWithinLod(2, 0, 4, 1));
    verify(G.layerWithinLod(3, 0, 4, 2));
    verify(!G.layerWithinLod(0, -1, 4, 1));
    compare(G.layerWithinLod(0, 0, 4, null), true);
    compare(G.fittedGap(100, 4), 30);
    compare(G.fittedGap(100, 9), 15);
    compare(G.layerDepthOut(2, 10), 30.01);
    compare(G.plateDepth(), 2);
  }
  function test_rectangles_and_uv_edges() {
    compare(G.visibleSubRect(100, 80, 100, 80), {
      x: 0,
      y: 0,
      w: 100,
      h: 80
    });
    compare(G.visibleSubRect(120, 100, 100, 80), {
      x: 10,
      y: 10,
      w: 100,
      h: 80
    });
    compare(G.visibleSubRect(0, 80, 100, 80), null);
    compare(G.applyRimInset({
      x: 10,
      y: 10,
      w: 100,
      h: 80
    }, 0, 5, 100), {
      x: 15,
      y: 15,
      w: 90,
      h: 70
    });
    compare(G.applyRimInset({
      x: 0,
      y: 0,
      w: 100,
      h: 80
    }, 0, 999, 100), {
      x: 0,
      y: 0,
      w: 100,
      h: 80
    });
    var uv = G.bboxToUv({
      x: -10,
      y: 10,
      w: 60,
      h: 50
    }, 100, 100);
    compare(uv.u0, 0);
    compare(uv.su, 0.5);
    compare(uv.v0, 0.4);
    compare(uv.sv, 0.5);
    compare(G.bboxToUv({
      x: 0,
      y: 0,
      w: 0,
      h: 3
    }, 100, 100), null);
    compare(G.bboxToUv({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, 100, 100), {
      u0: 0,
      su: 1,
      v0: 0,
      sv: 1
    });
    verify(G.bboxIsFull({
      x: 0,
      y: 0,
      w: 100,
      h: 100
    }, 100, 100));
    var scene = G.bboxSceneRect({
      x: 10,
      y: 20,
      w: 30,
      h: 40
    }, 50, 60, 100, 100);
    compare(scene.x, 25);
    compare(scene.y, 70);
    compare(scene.w, 30);
    compare(scene.h, 40);
  }
  function test_thickness_and_rim_resolvers() {
    compare(G.thicknessUnits(null), 0);
    compare(G.thicknessUnits(999), 300);
    compare(G.thicknessEffective(100, 20), 10);
    compare(G.thicknessEffective(100, 0), 0);
    compare(G.thicknessEffective(null, 20), 0);
    compare(G.shadowUnits(null), 0);
    compare(G.shadowUnits(999), 120);
    compare(G.rimMode(null), 0);
    compare(G.rimMode(1), 1);
    compare(G.rimPercent(null), 100);
    compare(G.rimPercent(-1), 0);
    var rim = G.applyRimInset({
      x: 0,
      y: 0,
      w: 100,
      h: 80
    }, 1, 0, 50);
    compare(rim.x, 25);
    compare(rim.y, 20);
    compare(rim.w, 50);
    compare(rim.h, 40);
    compare(G.edgeColor(null), "#141719");
    compare(G.edgeColor("#abc"), "#aabbcc");
    compare(G.edgeColor("#AABBCCDD"), "#141719");
  }
  function test_slab_invariants() {
    var s = G.slabVertices(20, 10, 4);
    compare(s.positions.length, 24);
    compare(s.normals.length, 24);
    compare(s.indexes.length, 36);
    compare(s.frontCount, 6);
    compare(s.backCount, 6);
    compare(s.sideCount, 24);
    for (var i = 0; i < s.positions.length; ++i) {
      var p = s.positions[i];
      var n = s.normals[i];
      verify(p.x * n.x + p.y * n.y + p.z * n.z > 0);
    }
    compare(G.slabVertices(0, 10, 4).positions.length, 0);
  }
  function test_dash_geometry() {
    var d = G.dashDiagonals(20);
    verify(d.positions.length > 0);
    compare(d.positions.length, d.normals.length);
    compare(d.positions.length, d.uvs.length);
    compare(d.indexes.length, 64);
  }
}
