import QtTest 1.3
import "../package/contents/ui/interiorGeometry.js" as G

// Contain-fit scale behind InteriorModel.fitScale: the largest uniform scale
// keeping a file model inside the inner volume on ALL three axes. Pure logic
// (no scene, no RuntimeLoader): a fox-like long model is width-capped, while
// a tall-narrow model still fits by height.
TestCase {
  name: "InteriorGeometry"

  function test_containFitScale_data() {
    return [
      // Height-only legacy path: width/depth limits 0 leave those axes free.
      { tag: "heightOnly", sx: 100, sy: 40, sz: 30, fw: 0, fh: 60, fd: 0, expected: 1.5 },
      // The reported bug: a model ~2.5x longer than tall, width-capped.
      { tag: "foxLike_widthCaps", sx: 100, sy: 40, sz: 30, fw: 80, fh: 60, fd: 80, expected: 0.8 },
      // Tall and narrow: height still governs (melatonin-like).
      { tag: "tallNarrow_heightCaps", sx: 10, sy: 100, sz: 10, fw: 80, fh: 60, fd: 80, expected: 0.6 },
      // Depth is the tightest axis.
      { tag: "depthCaps", sx: 30, sy: 40, sz: 100, fw: 80, fh: 60, fd: 80, expected: 0.8 },
      // Cube: height budget tighter than the wall span.
      { tag: "cube_heightCaps", sx: 100, sy: 100, sz: 100, fw: 80, fh: 60, fd: 80, expected: 0.6 },
      // Height and width tie exactly.
      { tag: "heightWidthTie", sx: 80, sy: 60, sz: 10, fw: 80, fh: 60, fd: 80, expected: 1 },
      // Flat model (zero X span): the X axis drops, height governs.
      { tag: "flatModel_zeroX", sx: 0, sy: 40, sz: 30, fw: 80, fh: 60, fd: 80, expected: 1.5 },
      // Flat model (zero Z span): the Z axis drops, width governs.
      { tag: "flatModel_zeroZ", sx: 100, sy: 40, sz: 0, fw: 80, fh: 60, fd: 80, expected: 0.8 },
      // ModelScale doubles every limit -> the scale doubles (foxLike x2).
      { tag: "modelScaleDoubled", sx: 100, sy: 40, sz: 30, fw: 160, fh: 120, fd: 160, expected: 1.6 },
      // Degenerate height answers 0 (the holder keeps the node invisible).
      { tag: "zeroHeightSize", sx: 100, sy: 0, sz: 30, fw: 80, fh: 60, fd: 80, expected: 0 },
      { tag: "zeroFitHeight", sx: 100, sy: 40, sz: 30, fw: 80, fh: 0, fd: 80, expected: 0 },
      { tag: "negativeHeightSize", sx: 100, sy: -5, sz: 30, fw: 80, fh: 60, fd: 80, expected: 0 },
      { tag: "nanHeightSize", sx: 100, sy: NaN, sz: 30, fw: 80, fh: 60, fd: 80, expected: 0 },
      { tag: "nanFitHeight", sx: 100, sy: 40, sz: 30, fw: 80, fh: NaN, fd: 80, expected: 0 },
      // A non-positive width limit leaves X unconstrained (imageFitSize maxW).
      { tag: "negativeWidthLimit", sx: 100, sy: 40, sz: 30, fw: -10, fh: 60, fd: 0, expected: 1.5 },
      // A non-finite X size drops the axis instead of collapsing the model.
      { tag: "nanWidthSize", sx: NaN, sy: 40, sz: 30, fw: 80, fh: 60, fd: 80, expected: 1.5 },
      // Non-finite sizes drop their axis: Infinity/-Infinity never collapse
      // the model (the finiteOr discard rule), height still governs.
      { tag: "infiniteSizes_dropped", sx: Infinity, sy: 40, sz: -Infinity, fw: 80, fh: 60, fd: 80, expected: 1.5 },
      // Depth-only limit: width 0 leaves X unconstrained, the Z cap governs.
      { tag: "depthOnly_widthFree", sx: 100, sy: 40, sz: 100, fw: 0, fh: 60, fd: 80, expected: 0.8 }
    ];
  }
  function test_containFitScale(data) {
    compare(G.containFitScale(data.sx, data.sy, data.sz, data.fw, data.fh, data.fd), data.expected, data.tag);
  }

  // The invariant the bug violated: post-fit extents never exceed the
  // available box on any CONSTRAINED axis (height always, width/depth when
  // their limit and size are positive).
  function test_extents_inside_volume_data() {
    return [
      { tag: "foxLike", sx: 100, sy: 40, sz: 30, fw: 80, fh: 60, fd: 80 },
      { tag: "tallNarrow", sx: 10, sy: 100, sz: 10, fw: 80, fh: 60, fd: 80 },
      { tag: "depthCaps", sx: 30, sy: 40, sz: 100, fw: 80, fh: 60, fd: 80 },
      { tag: "cube", sx: 100, sy: 100, sz: 100, fw: 80, fh: 60, fd: 80 },
      { tag: "longThin", sx: 500, sy: 20, sz: 5, fw: 80, fh: 60, fd: 80 },
      { tag: "scaleUp", sx: 100, sy: 40, sz: 30, fw: 160, fh: 120, fd: 160 }
    ];
  }
  function test_extents_inside_volume(data) {
    const s = G.containFitScale(data.sx, data.sy, data.sz, data.fw, data.fh, data.fd);
    verify(s > 0, data.tag);
    verify(s * data.sy <= data.fh + 1e-9, data.tag + " height");
    if (data.fw > 0 && data.sx > 0) {
      verify(s * data.sx <= data.fw + 1e-9, data.tag + " width");
    }
    if (data.fd > 0 && data.sz > 0) {
      verify(s * data.sz <= data.fd + 1e-9, data.tag + " depth");
    }
  }

  // KConfig-style string coercion (finiteOr): the same numbers as strings
  // answer the same scale.
  function test_string_coercion() {
    compare(G.containFitScale("100", "40", "30", "80", "60", "80"), 0.8);
    compare(G.containFitScale("10", "100", "10", "80", "60", "80"), 0.6);
  }

  // With no width/depth limits the helper is exactly the legacy height fit,
  // so presets/image and any unconstrained caller keep their old behavior.
  function test_height_only_legacy() {
    compare(G.containFitScale(250, 40, 90, 0, 60, 0), 60 / 40);
    compare(G.containFitScale(250, 40, 90, 0, 120, 0), 120 / 40);
  }
}
