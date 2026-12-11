import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/layerGeometry.js" as G

TestCase {
  name: "LayerGeometry"

  function test_lod_distance_and_depth() {
    verify(G.layerWithinLod(0, 0, 4, 0));
    verify(G.layerWithinLod(3, 0, 4, 1));
    verify(!G.layerWithinLod(2, 0, 4, 1));
    verify(G.layerWithinLod(3, 0, 4, 2));
    verify(!G.layerWithinLod(0, -1, 4, 1));
    compare(G.layerWithinLod(0, 0, 4, null), true);
    compare(G.finiteOr(null), null);
    compare(G.finiteOr(undefined), null);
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
    verify(!G.bboxIsFull({
      x: 5,
      y: 0,
      w: 90,
      h: 100
    }, 100, 100));
  }

}
