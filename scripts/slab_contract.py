#!/usr/bin/env python3
"""Pure oracle for the window SLAB (ADR-028, clauses h-q).
Runtime derives the visible rect by formula from windowthumbnailitem.cpp
(v6.8.3 paintedRect); grabToImage on a Texture.sourceItem is forbidden
(field 2026-11-28). Stdlib only, separate from layers_contract.py: the
rank/plate/hole clauses live there. The authoritative prose of every clause
is doc/ARQUITECTURA.md section 2.4 and doc/ADR.md ADR-028; the rejection
selftest below pins each one against synthetic dumps.
"""

import math

THICK_MIN, THICK_MAX, THICK_DEFAULT = 0, 300, 0
EDGE_DEFAULT = "#141719"
# WindowLayerShadow (the crop band): 0-120 px, unset -> 0 (no crop at all,
# the exact behaviour before the band existed).
SHADOW_MIN, SHADOW_MAX, SHADOW_DEFAULT = 0, 120, 0
# the built-in flat source (WindowLayers keeps it whenever there is no
# calibrated box: eff 0, pending, failed or mesh-less)
FLAT_SOURCE = "#Rectangle"
LOADER_NULL, LOADER_READY, LOADER_ERROR = 0, 1, 3
# layerGeometry.LAYER_EPSILON (the boxed FRONT, not the centre, on the
# ladder).
EPSILON = 0.01
# The rim's side fade (layerGeometry.facingFade, mirrored here line for
# line): the sides read while the face faces the camera and the box DEPTH
# collapses on faces turned away (field 2026-11-28: detached black bars =
# other faces' boxes seen edge-on; the front/back and the ladder never
# change). Keep the two constants in sync with layerGeometry.js.
FACING_FADE_MIN = 0.2
FACING_FADE_FULL = 0.65


def facing_fade(cos_facing):
  """layerGeometry.facingFade: smoothstep between MIN and FULL, 1 on null."""
  if cos_facing is None:
    return 1.0
  t = (float(cos_facing) - FACING_FADE_MIN) / (FACING_FADE_FULL - FACING_FADE_MIN)
  t = min(1.0, max(0.0, t))
  return t * t * (3.0 - 2.0 * t)


def expected_slab_depth(eff, facing):
  """The live box depth: eff scaled by the facing fade (layerGeometry)."""
  return eff * facing_fade(facing)


# The stub's inset model (qml_check_harness "visible" mode): the row rect IS
# the full visible rect (window + asymmetric Breeze shadow), the opaque body
# is inset by these margins; stubNoShadow zeroes them (A6).
STUB_MARGINS = (20, 10, 40, 35)
# One debounced measurement per size change plus the harness re-arm.
MAX_MEASURES_PER_LAYER = 3

POSITION_TOL = 1e-3
UV_TOL = 1e-3


def close(actual, expected, tolerance=1e-6):
  return abs(float(actual) - float(expected)) <= tolerance


def resolved_thickness(raw):
  """Mirror of layerGeometry.thicknessUnits: unset/non-finite -> the SCHEMA
  DEFAULT 0 (2026-11-29), else clamp 0..300."""
  try:
    value = float(raw)
  except (TypeError, ValueError):
    return float(THICK_DEFAULT)
  return min(THICK_MAX, max(THICK_MIN, value))


def expected_effective(raw, fitted):
  """Mirror of layerGeometry.thicknessEffective: min(request, fitted / 2)."""
  try:
    step = float(fitted)
  except (TypeError, ValueError):
    step = float(THICK_MAX)
  limit = max(0.0, step) / 2
  return min(resolved_thickness(raw), limit)


def shadow_units(raw):
  """Mirror of layerGeometry.shadowUnits: unset/non-finite -> the schema
  default 0; anything else clamped to 0-120. Never a negative crop."""
  if raw is None:
    return float(SHADOW_DEFAULT)
  try:
    value = float(raw)
  except (TypeError, ValueError):
    return float(SHADOW_DEFAULT)
  if math.isnan(value):
    return float(SHADOW_DEFAULT)
  return min(float(SHADOW_MAX), max(float(SHADOW_MIN), value))


def expected_edge(raw):
  """Mirror of layerGeometry.edgeColor."""
  if not isinstance(raw, str):
    return EDGE_DEFAULT
  value = raw.strip().lower()
  if len(value) == 7 and value.startswith("#") and is_hex(value[1:]):
    return value
  if len(value) == 4 and value.startswith("#") and is_hex(value[1:]):
    return "#" + "".join(c * 2 for c in value[1:])
  return EDGE_DEFAULT


def is_hex(text):
  return all(c in "0123456789abcdef" for c in text)


def normalize_live_color(value):
  if (
    isinstance(value, str)
    and len(value) == 9
    and value.startswith("#")
    and value[1:3] == "ff"
  ):
    return "#" + value[3:]
  if isinstance(value, str):
    return value.lower()
  return value


def stub_row_index(win_id):
  parts = str(win_id).rsplit("-", 1)
  try:
    return int(parts[1])
  except (TypeError, ValueError, IndexError):
    return -1


def stub_row_size(win_id):
  k = stub_row_index(win_id)
  return 320 - 40 * k, 200 + 30 * k


def expected_bbox(win_w, win_h, stub_no_shadow):
  """The body rect in item px the stub paints: the measurement's ground
  truth by construction (inset by the Breeze margins; full when there is no
  shadow — frame == grab == visible, A6)."""
  if stub_no_shadow:
    return {"x": 0.0, "y": 0.0, "w": float(win_w), "h": float(win_h)}
  l, t, r, b = STUB_MARGINS
  return {
    "x": float(l),
    "y": float(t),
    "w": max(0.0, float(win_w) - l - r),
    "h": max(0.0, float(win_h) - t - b),
  }


def bbox_to_uv(bbox, item_w, item_h):
  """Mirror of layerGeometry.bboxToUv (Texture transform, bottom-left V)."""
  x0 = max(0.0, min(float(item_w), bbox["x"]))
  x1 = max(0.0, min(float(item_w), bbox["x"] + bbox["w"]))
  y0 = max(0.0, min(float(item_h), bbox["y"]))
  y1 = max(0.0, min(float(item_h), bbox["y"] + bbox["h"]))
  if x1 - x0 <= 0 or y1 - y0 <= 0:
    return None
  return {
    "u0": x0 / float(item_w),
    "su": (x1 - x0) / float(item_w),
    "v0": (float(item_h) - y1) / float(item_h),
    "sv": (y1 - y0) / float(item_h),
  }


def bbox_is_full(bbox, item_w, item_h, tol=1.001):
  return (
    abs(bbox["x"]) <= tol
    and abs(bbox["y"]) <= tol
    and abs(bbox["w"] - float(item_w)) <= tol
    and abs(bbox["h"] - float(item_h)) <= tol
  )


def bbox_scene_rect(bbox, local_x, local_y, item_w, item_h):
  """Mirror of layerGeometry.bboxSceneRect (face-local px, Y up)."""
  return {
    "x": local_x + (bbox["x"] + bbox["w"] / 2 - float(item_w) / 2),
    "y": local_y + (float(item_h) / 2 - (bbox["y"] + bbox["h"] / 2)),
    "w": bbox["w"],
    "h": bbox["h"],
  }


def item_center(win_id, dump):
  """The ITEM-rect centre in face coords (mirror of the delegate's
  localX/localY at the harness's 1000x700 face, screen origin 0)."""
  w, h = stub_row_size(win_id)
  k = stub_row_index(win_id)
  return (
    100 + 150 * k + w / 2 - float(dump["faceWidth"]) / 2,
    float(dump["faceHeight"]) / 2 - (80 + 120 * k + h / 2),
  )


def layering_requested(thickness):
  return resolved_thickness(thickness) > 0


def mesh_ready(dump):
  return int(dump.get("slabLoaderStatus", LOADER_NULL)) == LOADER_READY


def helpers_missing(dump):
  """The only legitimate degradation (clause (m)): the module really is
  absent. Truth order: check-layers.py's disk probe of the ENGINE's own
  import paths (Loader.errorString does not exist on this Qt's QtQuick
  Loader — measured), then the message match for future Qt versions."""
  if int(dump.get("slabLoaderStatus", LOADER_NULL)) != LOADER_ERROR:
    return False
  if "helpersAbsentOnDisk" in dump:
    return bool(dump["helpersAbsentOnDisk"])
  error = str(dump.get("slabLoaderError", ""))
  return "QtQuick3D.Helpers" in error and "not installed" in error


def inset_shadow(box, band):
  """layerGeometry.insetShadow: shrink by the band on every side, and keep
  the rect untouched when the band would eat it (a crop of nothing is
  worse than no crop)."""
  if box is None or band <= 0:
    return box
  w = box["w"] - 2 * band
  h = box["h"] - 2 * band
  if w <= 0 or h <= 0:
    return box
  return {"x": box["x"] + band, "y": box["y"] + band, "w": w, "h": h}


def formula_box(win_w, win_h, fg_w, fg_h, band=0.0):
  """Mirror of layerGeometry.visibleSubRect (RUNTIME calibration, the
  v6.8.3 paintedRect algebra) inset by WindowLayerShadow: the shadow span
  (row − frame) splits evenly around the painted body — the L/R asymmetry
  cancels against the item's own centering term. extra 0 (frameless/
  maximized) -> the full item (the identity state, A6), then shrunk by the
  band. Null only on degenerate input."""
  try:
    iw, ih = float(win_w), float(win_h)
    fw, fh = float(fg_w), float(fg_h)
  except (TypeError, ValueError):
    return None
  if iw <= 0 or ih <= 0 or fw <= 0 or fh <= 0:
    return None
  ex = max(0.0, iw - fw)
  ey = max(0.0, ih - fh)
  box = {"x": ex / 2, "y": ey / 2, "w": min(fw, iw), "h": min(fh, ih)}
  return inset_shadow(box, float(band))


def face_shadow(dump):
  """The resolved WindowLayerShadow band in force (Cube clamps it through
  layerGeometry.shadowUnits; the dump carries the raw key per scenario)."""
  return shadow_units(dump.get("shadowRaw"))


def shadow_for(dump, quad):
  """The band THIS row gets: zero for maximized / fullscreen / borderless
  windows (they carry no shadow — cropping them would cut real content),
  the resolved key otherwise. Mirror of WindowLayers.shadowBand."""
  if int(quad.get("winMax", 0)) > 0 or quad.get("winFull") or quad.get("winNoBorder"):
    return 0.0
  return face_shadow(dump)


RIM_MODE_PIXELS, RIM_MODE_PERCENT = 0, 1
RIM_PERCENT_DEFAULT, RIM_PERCENT_MIN, RIM_PERCENT_MAX = 100.0, 0.0, 100.0


def rim_mode(raw):
  """Mirror of layerGeometry.rimMode: unset -> pixels; percent only on 1."""
  if raw is None:
    return RIM_MODE_PIXELS
  try:
    return (
      RIM_MODE_PERCENT if round(float(raw)) == RIM_MODE_PERCENT else RIM_MODE_PIXELS
    )
  except (TypeError, ValueError):
    return RIM_MODE_PIXELS


def rim_percent(raw):
  """Mirror of layerGeometry.rimPercent: unset -> 100, else clamped 0-100."""
  if raw is None:
    return RIM_PERCENT_DEFAULT
  try:
    value = float(raw)
  except (TypeError, ValueError):
    return RIM_PERCENT_DEFAULT
  if math.isnan(value):
    return RIM_PERCENT_DEFAULT
  return min(RIM_PERCENT_MAX, max(RIM_PERCENT_MIN, value))


def scale_rect(box, f):
  """Mirror of layerGeometry.scaleRect: scale about the centre; f <= 0 is
  the full rect (a point-sized box would blank the layer)."""
  if box is None or f <= 0 or not math.isfinite(f):
    return box
  w = box["w"] * f
  h = box["h"] * f
  return {
    "x": box["x"] + (box["w"] - w) / 2,
    "y": box["y"] + (box["h"] - h) / 2,
    "w": w,
    "h": h,
  }


def apply_rim_inset(box, mode, px, percent):
  """Mirror of layerGeometry.applyRimInset: percent scales about the centre,
  pixels insets per side. Crop and box always move together."""
  if box is None:
    return None
  if rim_mode(mode) == RIM_MODE_PERCENT:
    return scale_rect(box, rim_percent(percent) / 100.0)
  return inset_shadow(box, shadow_units(px))


def ground_box(dump, quad):
  """The expected body rect for one layer: the seam's measured ground truth
  (the stub contentRect) or the FORMULA's (runtime, stubBboxOff)."""
  if dump.get("stubBboxOff"):
    # The inset is applied ONCE, by apply_rim_inset below (px or percent);
    # formula_box itself stays the pure row-vs-frame algebra.
    box = formula_box(
      quad["winW"],
      quad["winH"],
      quad.get("winFW", -1),
      quad.get("winFH", -1),
    )
    if box is None:
      box = {"x": 0.0, "y": 0.0, "w": float(quad["winW"]), "h": float(quad["winH"])}
  else:
    box = expected_bbox(quad["winW"], quad["winH"], dump.get("stubNoShadow"))
  # The rim inset (mode px / percent) shrinks crop AND box together.
  return apply_rim_inset(
    box, dump.get("rimModeRaw"), shadow_for(dump, quad), dump.get("rimPercentRaw")
  )


def quad_state(dump, quad):
  """The calibration state of one shown delegate. Without a probe (the
  runtime, stubBboxOff in the gate) there is no measurement at all: the
  state is "off" and the geometry follows the formula."""
  if dump.get("stubBboxOff"):
    return "off"
  if quad.get("bboxFailed"):
    return "failed"
  bbox = quad.get("bbox")
  if bbox is None:
    return "pending"
  if bbox_is_full(bbox, quad["winW"], quad["winH"]):
    return "full"
  return "measured"


MARKER_SIZE = 24
MARKER_Z = 1
MARKER_COLOR = "#ff2222"
# The dotted diagonals (same diagnostic): DASH_STEPS segments per corner of
# the row rect, DASH_Z units in front (coplanar with the dot they would
# z-fight), unlit DefaultMaterial in yellow.
DASH_Z = 2
DASH_COLOR = "#ffee00"


def marker_problems(dump, face, problems):
  """Lazy bridge to the split diagnostic clause (p)."""
  from slab_diagnostics import marker_problems as impl

  impl(dump, face, problems)


def dash_problems(dump, face, problems):
  """Lazy bridge to the split dotted-diagonals clause (p)."""
  from slab_diagnostics import dash_problems as impl

  impl(dump, face, problems)


def validate_root(dump, problems):
  """(m) Loader never-relax + (n) headlight parity + (p) the marker family."""
  status = int(dump.get("slabLoaderStatus", LOADER_NULL))
  layering = bool(dump["layering"])
  thickness = resolved_thickness(dump.get("thicknessRaw"))
  want_mesh = layering and thickness > 0
  if want_mesh:
    if status == LOADER_ERROR:
      if not helpers_missing(dump):
        problems.append(
          "loader: SlabMesh Loader in Error WITHOUT a missing QtQuick3D.Helpers: "
          f"error {dump.get('slabLoaderError')!r} — a broken SlabMesh.qml must "
          "never relax through the missing-module note (clause (m))"
        )
    elif status != LOADER_READY:
      problems.append(
        f"loader: SlabMesh Loader status {status}, expected Ready (1) with the "
        f"flag on and thickness {thickness} (clause (m))"
      )
  elif status != LOADER_NULL:
    problems.append(
      f"loader: the SlabMesh Loader must stay inactive (status {LOADER_NULL}) "
      f"with flag {layering} and thickness {thickness} (clause (m))"
    )
  for face in dump["faces"]:
    marker_problems(dump, face, problems)
    dash_problems(dump, face, problems)
  expected_lights = 1 if layering else 0
  if int(dump.get("headlightCount", -1)) != expected_lights:
    problems.append(
      f"light: headlight mirror count {dump.get('headlightCount')} != "
      f"{expected_lights} with the flag {'on' if layering else 'off'} — the "
      "virgin cube (flag off) instantiates ZERO light nodes (clause (n), A5)"
    )


def face_thickness(dump, face):
  return expected_effective(dump.get("thicknessRaw"), face["fittedGap"])


def validate_face(dump, face, shown, problems):
  """The slab clauses of one ACTIVE face."""
  label = f"face {face['index']} (desktop {face['desktopNumber']})"
  eff = face_thickness(dump, face)
  if not close(face["slabEffNow"], eff, POSITION_TOL):
    problems.append(
      f"{label}: slabEffNow {face['slabEffNow']} != mirrored min(resolved, "
      f"fitted/2) = {eff} for fitted {face['fittedGap']} (clause (h))"
    )
  can_box = eff > 0 and mesh_ready(dump)
  states = {q["id"]: quad_state(dump, q) for q in shown}
  expected_boxes = (
    len([q for q in shown if states[q["id"]] in ("measured", "full", "off")])
    if can_box
    else 0
  )
  if int(face.get("boxLiveCount", -1)) != expected_boxes:
    problems.append(
      f"{label}: boxLiveCount {face.get('boxLiveCount')} != {expected_boxes} "
      f"(eff {eff}, mesh ready {mesh_ready(dump)})"
    )
  twins = {row["id"]: row for row in face["grabs"]}
  for quad in shown:
    _quad_problems(label, dump, quad, twins, can_box, eff, face, problems)


def _quad_problems(label, dump, quad, twins, can_box, eff, face, problems):
  """One live layer: cost (o), box mirror, crop (i), bbox truth (l), rect
  (h/k), twin (k), materials (j)."""
  state = quad_state(dump, quad)
  _cost_problems(label, dump, quad, state, problems)
  boxable = can_box and state in ("measured", "full", "off")
  if bool(quad["boxActive"]) is not boxable:
    problems.append(
      f"{label}: quad {quad['id']} boxActive {quad['boxActive']} != mirrored "
      f"{boxable} (state {state}, eff {eff}, loader {dump.get('slabLoaderStatus')}) "
      "— pending/failed layers must render FLAT (clause (o))"
    )
  if not close(quad["slabEff"], eff, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} slabEff {quad['slabEff']} != face eff {eff}"
    )
  ground = ground_box(dump, quad)
  measured = quad.get("bbox")
  if measured is not None and not dump.get("stubBboxOff"):
    _bbox_truth_problems(label, dump, quad, ground, measured, problems)
  if dump.get("stubBboxOff") and measured is not None:
    problems.append(
      f"{label}: quad {quad['id']} carries a measured bbox in the stubBboxOff "
      "(runtime formula) scenario — the seam must be OFF there (clause (o))"
    )
  _crop_problems(label, quad, state, boxable, ground, problems)
  if state == "failed" and not dump.get("stubBboxFail"):
    problems.append(
      f"{label}: quad {quad['id']} fell back to FLAT with a failed calibration "
      "outside the stubBboxFail scenario — never a silent OK (clause (o))"
    )
  _rect_problems(label, dump, quad, state, boxable, ground, eff, face, problems)
  _twin_problems(label, dump, quad, twins, state, ground, problems)
  if quad["boxActive"]:
    _box_material_problems(label, dump, quad, problems)


def _cost_problems(label, dump, quad, state, problems):
  """(o) THE RUNTIME (stubBboxOff) NEVER MEASURES: a single grab call there
  is the field-proven regression (grabToImage on a Texture.sourceItem never
  completes AND disturbs the shared texture — pending forever + jumping
  quads during rotation, 2026-11-28). Seam scenarios: at most
  MAX_MEASURES_PER_LAYER calls (one per size change, never per frame)."""
  calls = int(quad.get("measureCalls", 0))
  if dump.get("stubBboxOff"):
    if calls != 0:
      problems.append(
        f"{label}: quad {quad['id']} ran {calls} calibration measures in the "
        "RUNTIME (stubBboxOff) scenario — grabToImage on a Texture.sourceItem "
        "is forbidden (clause (o))"
      )
    return
  if calls > MAX_MEASURES_PER_LAYER:
    problems.append(
      f"{label}: quad {quad['id']} measured {calls} times (> "
      f"{MAX_MEASURES_PER_LAYER}) — calibration re-runs per FRAME, the cost "
      "regression clause (o) exists to reject"
    )
  if state in ("measured", "full", "failed") and calls < 1:
    problems.append(
      f"{label}: quad {quad['id']} has state {state} with 0 measure calls"
    )


def _bbox_truth_problems(label, dump, quad, ground, measured, problems):
  """(l) the measurement recovers the stub's contentRect by construction."""
  for key in ("x", "y", "w", "h"):
    if not close(measured[key], ground[key], 1.0):
      problems.append(
        f"{label}: quad {quad['id']} measured bbox {measured} != stub "
        f"contentRect {ground} (key {key!r}, clause (l)) — the calibration is "
        "not reading what the item paints"
      )
      return
  expected = "grab" if dump.get("stubNoFrameGeometry") else "frameGeometry"
  if quad.get("frameSource") != expected:
    problems.append(
      f"{label}: quad {quad['id']} frameSource {quad.get('frameSource')!r} != "
      f"{expected!r} (noframe knob) — the provenance the overlay prints must "
      "be live-true"
    )


def _crop_problems(label, quad, state, boxable, ground, problems):
  """(i) crop == the ground-truth rect while boxed: the measured bbox (seam
  "measured") or the formula box (runtime "off" — the full-item case
  normalises to identity on its own, covering A6). Identity otherwise
  (pending, failed, flat item)."""
  uv = (
    bbox_to_uv(ground, quad["winW"], quad["winH"])
    if boxable and state in ("measured", "off")
    else None
  )
  exp_u0, exp_su = (uv["u0"], uv["su"]) if uv else (0.0, 1.0)
  exp_v0, exp_sv = (uv["v0"], uv["sv"]) if uv else (0.0, 1.0)
  if (
    not close(quad["texPosU"], exp_u0, UV_TOL)
    or not close(quad["texScaleU"], exp_su, UV_TOL)
    or not close(quad["texPosV"], exp_v0, UV_TOL)
    or not close(quad["texScaleV"], exp_sv, UV_TOL)
  ):
    problems.append(
      f"{label}: quad {quad['id']} crop {quad['texPosU']}+{quad['texScaleU']}u "
      f"x {quad['texPosV']}+{quad['texScaleV']}v != the measured bbox "
      f"({exp_u0}+{exp_su}u x {exp_v0}+{exp_sv}) for state {state!r} boxed="
      f"{boxable} — the crop is DERIVED from the measurement, never a fixed "
      "formula nor a stretch on the flat item (clause (i), A1/A2)"
    )


def _rect_problems(label, dump, quad, state, boxable, ground, eff, face, problems):
  """(h) the box rect from the measurement; the flat path keeps the exact
  item rect of the amended model (split for cognitive complexity)."""
  lx, ly = item_center(quad["id"], dump)
  if quad["boxActive"] and boxable:
    _boxed_rect_problems(label, quad, ground, lx, ly, eff, face, problems)
    return
  if quad["boxActive"]:
    problems.append(f"{label}: quad {quad['id']} boxed in state {state} (clause (o))")
  _flat_rect_problems(label, quad, state, lx, ly, face, problems)


def _boxed_rect_problems(label, quad, ground, lx, ly, eff, face, problems):
  """The calibrated box: size == bbox, centre == bbox scene rect, z-scale ==
  the facing-scaled depth, FRONT pinned on the ladder (centre half of that
  depth inboard). A face turned away collapses the depth to 0 (no bare
  side bar) while the front stays exactly on the ladder."""
  rect = bbox_scene_rect(ground, lx, ly, quad["winW"], quad["winH"])
  if not close(quad["sx"] * 100, rect["w"], POSITION_TOL) or not close(
    quad["sy"] * 100, rect["h"], POSITION_TOL
  ):
    problems.append(
      f"{label}: quad {quad['id']} box {quad['sx'] * 100}x{quad['sy'] * 100} "
      f"!= measured body {rect['w']}x{rect['h']} — the rim hugs the "
      "MEASURED body, never the item/halo (clause (l), A2)"
    )
  if not close(quad["x"], rect["x"], POSITION_TOL) or not close(
    quad["y"], rect["y"], POSITION_TOL
  ):
    problems.append(
      f"{label}: quad {quad['id']} position ({quad['x']}, {quad['y']}) != "
      f"body rect centre ({rect['x']}, {rect['y']}) (clause (k), A1)"
    )
  facing = face.get("facing", 1.0)
  depth = expected_slab_depth(eff, facing)
  live_depth = face.get("slabDepth", depth)
  if not close(live_depth, depth, POSITION_TOL):
    problems.append(
      f"{label}: face {face.get('index')} slabDepth {live_depth} != "
      f"eff x facing fade {depth} (facing {facing}) — the depth collapse "
      "mirrors layerGeometry.facingFade (clause (h))"
    )
  if not close(quad["sz"] * 100, depth, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} z-scale {quad['sz'] * 100} != depth {depth} "
      "(eff scaled by the facing fade; the unit box carries it through the "
      "scale, clause (h))"
    )
  ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
  if not close(quad["z"], ladder - depth / 2, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} z {quad['z']} != front-pinned "
      f"{ladder - depth / 2} (rank {int(quad['order'])}, depth {depth})"
    )


def _flat_rect_problems(label, quad, state, lx, ly, face, problems):
  """Flat parity: the exact quad of the amended model — item rect, z-scale
  1, built-in source, two-sided NoCulling — AND THE LADDER ALWAYS ON Z:
  pending/failed/off-flat/meshless layers keep strict rank separation
  (field rule 2026-11-28: coupling the order to the canto calibration
  collapsed every layer onto one plane and killed the feature in runtime;
  'pending collapses the ladder' is now a named regression)."""
  ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
  if not close(quad["z"], ladder, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} flat path z {quad['z']} != ladder "
      f"{ladder} (rank {int(quad['order'])}, state {state}) — the ORDER is "
      "law in every calibration state (clause (o), the field regression)"
    )
  if not close(quad["sx"] * 100, quad["winW"], POSITION_TOL) or not close(
    quad["sy"] * 100, quad["winH"], POSITION_TOL
  ):
    problems.append(
      f"{label}: quad {quad['id']} flat box {quad['sx'] * 100}x{quad['sy'] * 100} "
      f"!= item {quad['winW']}x{quad['winH']} (state {state}) — the flat path "
      "keeps the item rect exactly (parity)"
    )
  if not close(quad["x"], lx, POSITION_TOL) or not close(quad["y"], ly, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} flat centre ({quad['x']}, {quad['y']}) != "
      f"item centre ({lx}, {ly}) (state {state})"
    )
  if not close(quad["sz"], 1):
    problems.append(f"{label}: quad {quad['id']} flat path z-scale {quad['sz']} != 1")
  if quad["sourceName"] != FLAT_SOURCE or quad["hasGeometry"]:
    problems.append(
      f"{label}: quad {quad['id']} flat path source {quad['sourceName']!r}/"
      f"geometry {quad['hasGeometry']} != the built-in quad"
    )
  if quad["frontCull"] != "none":
    problems.append(
      f"{label}: quad {quad['id']} flat path cull {quad['frontCull']} != none "
      "(the two-sided mirror of the flat model)"
    )


def _twin_problems(label, dump, quad, twins, state, ground, problems):
  """(k) the FLAT twin: the same id's DesktopView row, live. An ATTACHED
  row carries the row rect as its size (A6); the twin's BODY rect (row x/y
  + the inset the stub paints) is exactly what the calibrated front must
  cover — the stub and the measurement must agree or A1 is fiction."""
  row = twins.get(quad["id"])
  if row is None:
    return
  fw = row.get("fw", row["tw"])
  fh = row.get("fh", row["th"])
  if not close(fw, quad["winW"], POSITION_TOL) or not close(
    fh, quad["winH"], POSITION_TOL
  ):
    problems.append(
      f"{label}: twin {quad['id']} row rect {fw}x{fh} != box row "
      f"{quad['winW']}x{quad['winH']} (clause (k))"
    )
  if row.get("wId") == row.get("id") and (
    not close(row["tw"], fw, POSITION_TOL) or not close(row["th"], fh, POSITION_TOL)
  ):
    problems.append(
      f"{label}: attached twin {quad['id']} item {row['tw']}x{row['th']} != "
      f"row rect {fw}x{fh} (A6 frame == grab == visible)"
    )
  body_x = row["tx"] + ground["x"] + ground["w"] / 2 - float(dump["faceWidth"]) / 2
  body_y = float(dump["faceHeight"]) / 2 - (row["ty"] + ground["y"] + ground["h"] / 2)
  lx, ly = item_center(quad["id"], dump)
  exp = bbox_scene_rect(ground, lx, ly, quad["winW"], quad["winH"])
  if not close(exp["x"], body_x, POSITION_TOL) or not close(
    exp["y"], body_y, POSITION_TOL
  ):
    problems.append(
      f"{label}: quad {quad['id']} body rect ({exp['x']}, {exp['y']}) != twin "
      f"body rect ({body_x}, {body_y}) — the stub drawing and the calibrated "
      f"front disagree (clause (k), A1); state {state}"
    )


def _box_material_problems(label, dump, quad, problems):
  """(j) the material contract of a live box."""
  if quad["sourceName"] != "":
    problems.append(
      f"{label}: quad {quad['id']} boxed source {quad['sourceName']!r} != ''"
    )
  if not quad["hasGeometry"]:
    problems.append(f"{label}: quad {quad['id']} boxed without geometry")
  if int(quad["matCount"]) != 3:
    problems.append(
      f"{label}: quad {quad['id']} {quad['matCount']} materials != 3 "
      "(the subset order front/back/sides of SlabMesh.qml)"
    )
  if not quad["backSame"]:
    problems.append(
      f"{label}: quad {quad['id']} back is NOT the front's material object "
      "— a separate/coloured back is the measured dark slab, not the "
      "mirrored glass (clause (j), A4)"
    )
  if quad["frontCull"] != "backface" or quad["sidesCull"] != "backface":
    problems.append(
      f"{label}: quad {quad['id']} culling {quad['frontCull']}/{quad['sidesCull']} "
      "!= backface/backface — NoCulling leaks the black interior "
      "(the measured bezel, clause (j))"
    )
  if quad["frontLight"] != "none":
    problems.append(
      f"{label}: quad {quad['id']} front lighting {quad['frontLight']} != none "
      "— the textured grab is never re-illuminated (ADR-026)"
    )
  if quad["sidesLight"] != "fragment":
    problems.append(
      f"{label}: quad {quad['id']} edge lighting {quad['sidesLight']} != "
      "fragment — an unlit rim reads as flat shadow, not volume (clause (j), A5)"
    )
  if not close(quad["sidesRoughness"], 0.7) or not close(quad["sidesMetalness"], 0.0):
    problems.append(
      f"{label}: quad {quad['id']} edge roughness/metalness "
      f"{quad['sidesRoughness']}/{quad['sidesMetalness']} != 0.7/0.0"
    )
  expected_color = expected_edge(dump.get("edgeColorRaw"))
  if normalize_live_color(quad["sidesColor"]) != expected_color:
    problems.append(
      f"{label}: quad {quad['id']} edge colour "
      f"{normalize_live_color(quad['sidesColor'])!r} != resolved "
      f"{expected_color!r} (clause (j))"
    )
  if quad["sidesAlphaMode"] != quad["alphaMode"]:
    problems.append(
      f"{label}: quad {quad['id']} edge alphaMode {quad['sidesAlphaMode']} != "
      f"front {quad['alphaMode']} — the whole box shares the Mask/Blend threshold"
    )


# ---------------------------------------------------------------------------
# selftest support: decorate a synthetic dump with consistent slab fields.


def _validate_slab(dump):
  problems = []
  validate_root(dump, problems)
  for face in dump["faces"]:
    if not face["active"]:
      continue
    shown = [q for q in face["quads"] if q.get("showLayer")]
    validate_face(dump, face, shown, problems)
  return problems


# Synthetic dump factories live in slab_fixtures.py. They are re-exported
# LAZILY: an eager import here would recurse when this file runs as __main__
# (Python would load a second copy of the module while slab_fixtures imports
# the helpers above).
_FIXTURE_NAMES = (
  "_stub_no_shadow",
  "decorate",
  "_stamp_face",
  "_stamp_quad",
  "stamp_stub_row",
  "stamp_stub_twin",
  "_boxed_fixture",
  "_marker_factory",
  "_pending_factory",
  "_failed_factory",
  "_stamp_off",
  "_stamp_off_quad",
  "_shadow_factory",
  "_formula_factory",
  "_formula_frameless_factory",
  "_frameless_factory",
  "_dot_geometry_problems",
  "_dot_material_problems",
  "_dot_row_problems",
  "_dash_row_problems",
  "_dash_rows_problems",
  "dash_problems",
  "marker_problems",
)


def __getattr__(name):
  if name in _FIXTURE_NAMES:
    import slab_fixtures

    return getattr(slab_fixtures, name)
  raise AttributeError(f"module {__name__!r} has no attribute {name!r}")


if __name__ == "__main__":
  from slab_selftest import selftest

  _failures = selftest()
  print("slab_contract --selftest:", "OK" if not _failures else "FAIL")
  for _failure in _failures:
    print(f" - {_failure}")
  import sys

  sys.exit(0 if not _failures else 1)
