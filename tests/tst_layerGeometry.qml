import QtTest 1.3
import "../package/contents/ui/domain/common/geometry/layerGeometry.js" as G

TestCase {
  name: "LayerGeometry"

  function test_fitted_gap_and_coercion_helpers() {
    // The stack caps at 150 px: a fitting gap is never stretched, a large one
    // shrinks to cap/(rank+1).
    compare(G.fittedGap(100, 4), 30);
    compare(G.fittedGap(100, 9), 15);
    compare(G.fittedGap(10, 4), 10);
    compare(G.fittedGap(0, 4), 0);
    // KConfig arrives as strings; null/empty fall back (not clamp) and a
    // non-finite value answers null.
    compare(G.finiteOr(null), null);
    compare(G.finiteOr(undefined), null);
    compare(G.finiteOr(""), null);
    compare(G.finiteOr("12.5"), 12.5);
    compare(G.finiteOr(NaN), null);
  }

  function test_plate_opacity_default_zero_and_clamp() {
    // Factory default is 0: no veil at all (WindowLayers.qml hides the plate
    // at plateOpacity <= 0.001).
    compare(G.plateOpacity(undefined), 0);
    compare(G.plateOpacity(null), 0);
    compare(G.plateOpacity(""), 0);
    compare(G.plateOpacity("not-a-number"), 0);
    compare(G.plateOpacity(0), 0);
    compare(G.plateOpacity(0.35), 0.35);
    compare(G.plateOpacity("0.5"), 0.5);
    compare(G.plateOpacity(1), 1);
    compare(G.plateOpacity(-2), 0);
    compare(G.plateOpacity(9), 1);
  }

  function test_window_layer_thickness_clamp_and_default() {
    // WindowLayerThickness: Int 0..120, factory 24; 0 is real (flat
    // windows), garbage keeps the factory.
    compare(G.DEFAULT_WINDOW_LAYER_THICKNESS, 24);
    compare(G.windowLayerThickness(undefined), 24);
    compare(G.windowLayerThickness(null), 24);
    compare(G.windowLayerThickness(""), 24);
    compare(G.windowLayerThickness("garbage"), 24);
    compare(G.windowLayerThickness(NaN), 24);
    compare(G.windowLayerThickness(0), 0);
    compare(G.windowLayerThickness(-5), 0);
    compare(G.windowLayerThickness(37), 37);
    compare(G.windowLayerThickness(37.9), 37);
    compare(G.windowLayerThickness("48"), 48);
    compare(G.windowLayerThickness(120), 120);
    compare(G.windowLayerThickness(999), 120);
  }

  function test_gap_and_lod_clamps_fall_back_to_schema_defaults() {
    // GAP 0 is a real "flat pile" value; only unset/garbage uses 41.
    compare(G.gapUnits(undefined), 41);
    compare(G.gapUnits(null), 41);
    compare(G.gapUnits(""), 41);
    compare(G.gapUnits("garbage"), 41);
    compare(G.gapUnits(0), 0);
    compare(G.gapUnits(100), 100);
    compare(G.gapUnits(-5), 0);
    compare(G.gapUnits(601), 600);
    // LOD 0 = all faces; indexes are rounded, then clamped to 0..8.
    compare(G.lodFaces(undefined), 1);
    compare(G.lodFaces(""), 1);
    compare(G.lodFaces(0), 0);
    compare(G.lodFaces(-1), 0);
    compare(G.lodFaces(9), 8);
    compare(G.lodFaces(3.4), 3);
    compare(G.lodFaces(3.6), 4);
    compare(G.lodFaces("4"), 4);
  }

  function test_lod_enables_the_aimed_face_and_its_neighbours() {
    // Six faces on the ring, current face 0, budget 1: 0, 1 and 5 (wrap)
    // instantiate; 2, 3 and 4 pay no capture.
    compare(G.layerWithinLod(0, 0, 6, 1), true);
    compare(G.layerWithinLod(1, 0, 6, 1), true);
    compare(G.layerWithinLod(5, 0, 6, 1), true);
    compare(G.layerWithinLod(2, 0, 6, 1), false);
    compare(G.layerWithinLod(3, 0, 6, 1), false);
    compare(G.layerWithinLod(4, 0, 6, 1), false);
    // Budget 2 on the same ring reaches the two nearest on each side.
    compare(G.layerWithinLod(2, 0, 6, 2), true);
    compare(G.layerWithinLod(4, 0, 6, 2), true);
    compare(G.layerWithinLod(3, 0, 6, 2), false);
    // Budget 0 means every face; a face with no known centre never pays.
    for (let i = 0; i < 6; ++i)
      compare(G.layerWithinLod(i, 0, 6, 0), true);
    compare(G.layerWithinLod(0, -1, 6, 1), false);
  }

  function test_plate_depth_is_behind_every_quad() {
    // Quads sit at +epsilon outward, rank after rank; the plate sits at -2
    // (callers flip the sign), strictly behind all of them and in front of
    // the interior.
    compare(G.plateDepth(), 2);
    for (let rank = 0; rank <= 8; ++rank) {
      verify(G.layerDepthOut(rank, 0) >= 0.01);
      verify(G.layerDepthOut(rank, 600) > -G.plateDepth());
    }
    verify(-G.plateDepth() < G.layerDepthOut(0, 0));
    compare(G.layerDepthOut(0, 0), 0.01);
    compare(G.layerDepthOut(2, 10), 30.01);
  }

  function test_grab_scale_lod_steps_and_pixel_cap() {
    compare(G.grabScale(0, 1920, 1080), 1);
    compare(G.grabScale(1.99, 1920, 1080), 1);
    compare(G.grabScale(2, 1920, 1080), 0.5);
    compare(G.grabScale(3.99, 1920, 1080), 0.5);
    compare(G.grabScale(4, 1920, 1080), 0.25);
    compare(G.grabScale(99, 1920, 1080), 0.25);
    compare(G.grabScale(undefined, 1920, 1080), 1);
    // Absolute pixel ceiling wins over the ratio step.
    compare(G.grabScale(1, 4096, 2160), 0.5);
    compare(G.grabScale(4, 4096, 2160), 0.25);
    compare(G.grabScale(1, 1024, 768), 1);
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

  function test_deform_switch_defaults_on() {
    // WindowLayerDeform: factory ON; only an explicit boolean false is the
    // classic tangent plane (same convention as WindowLayering).
    compare(G.DEFORM_DEFAULT, true);
    compare(G.deformEnabled(undefined), true);
    compare(G.deformEnabled(null), true);
    compare(G.deformEnabled(true), true);
    compare(G.deformEnabled(false), false);
  }

  function test_tangent_plane_placement_is_the_face_plane() {
    // Deform off (and every flat face): the quad sits on the plane tangent to
    // the face centre, z = 0 in the face frame, +Z normal.
    const p = G.planeLayerPlacement(120, -80);
    compare(p.position, { x: 120, y: -80, z: 0 });
    compare(p.normal, { x: 0, y: 0, z: 1 });
    const garbage = G.planeLayerPlacement(NaN, undefined);
    compare(garbage.position.x, 0);
    compare(garbage.position.y, 0);
  }

  function test_cylinder_placement_rides_the_arc() {
    const R = 400;
    const centre = G.cylinderLayerPlacement(0, 0, R);
    compare(centre.azimuth, 0);
    compare(centre.position, { x: 0, y: 0, z: 0 });
    compare(centre.normal, { x: 0, y: 0, z: 1 });
    // Same grab px the arc mesh maps: phi = x/R, point on the drum, axis at
    // (0, 0, -R). Latitude is free, so y passes through untouched.
    for (const x of [-R, -R / 2, R / 3, R]) {
      const p = G.cylinderLayerPlacement(x, 120, R);
      const phi = x / R;
      fuzzyCompare(p.azimuth, phi, 1e-12);
      fuzzyCompare(p.position.x, R * Math.sin(phi), 1e-9);
      fuzzyCompare(p.position.y, 120, 1e-9);
      fuzzyCompare(p.position.z, R * Math.cos(phi) - R, 1e-9);
      fuzzyCompare(Math.hypot(p.position.x, p.position.z + R), R, 1e-7);
      fuzzyCompare(p.normal.x, Math.sin(phi), 1e-12);
      fuzzyCompare(p.normal.y, 0, 1e-12);
      fuzzyCompare(p.normal.z, Math.cos(phi), 1e-12);
      verify(p.position.z <= 1e-9);
    }
    // Degenerate radius answers the flat tangent placement, never a collapse.
    const none = G.cylinderLayerPlacement(150, -40, 0);
    compare(none.radius, 0);
    compare(none.position, { x: 150, y: -40, z: 0 });
    compare(none.normal, { x: 0, y: 0, z: 1 });
  }
}
