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
  function test_grab_scale_pixel_cap() {
    // 4K face: the ratio says "full", the pixel cap says 2048/3840.
    const capped = G.grabScale(1, 3840, 2160);
    compare(Math.abs(capped - 2048 / 3840) < 1e-9, true);
    // 1080p face: no cap, the ratio alone decides.
    compare(G.grabScale(1, 1920, 1080), 1);
    // Both at once: the SMALLER wins (the quarter step is already below the cap).
    compare(G.grabScale(5, 3840, 2160), 0.25);
    compare(G.grabScale(null, 800, 600), 1);
    compare(G.grabScale(1, null, null), 1);
  }

  function test_grab_scale() {
    compare(G.grabScale(0.6), 1);
    compare(G.grabScale(1.99), 1);
    compare(G.grabScale(2), 0.5);
    compare(G.grabScale(3.99), 0.5);
    compare(G.grabScale(4), 0.25);
    compare(G.grabScale(8), 0.25);
    compare(G.grabScale(NaN), 1);
    compare(G.grabScale(null), 1);
    compare(G.grabScale("3"), 0.5);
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
  function test_shadow_resolver() {
    compare(G.shadowUnits(null), 0);
    compare(G.shadowUnits(5), 5);
    compare(G.shadowUnits(999), 120);
    var box = {
      x: 10,
      y: 10,
      w: 100,
      h: 80
    };
    compare(G.insetShadow(box, 0), box);
    compare(G.insetShadow(box, 5), {
      x: 15,
      y: 15,
      w: 90,
      h: 70
    });
    compare(G.insetShadow(box, 999), {
      x: 10,
      y: 10,
      w: 100,
      h: 80
    });
    compare(G.insetShadow(null, 5), null);
  }
}
