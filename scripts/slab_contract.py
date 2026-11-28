#!/usr/bin/env python3
"""Pure oracle clauses for the window SLAB (ADR-028 amendment 2026-11-28;
calibration pivot the SAME day: the visible rect is MEASURED, never derived
— the nested retest of 2026-11-28 disproved the fourth mental model of the
thumbnail: boundsMax, geometry-vs-frameGeometry, crop-comprimido, cero-crop
all fell to measurement or to the user's eyes). Stdlib only; sits apart
from layers_contract.py the way the slab sits on top of the ladder: the
ladder/rank/plate/hole clauses stay there.

Clauses:
  (h) thickness chain: resolved request (0-300, unset -> schema default 24);
      EFFECTIVE = min(request, fittedGap / 2) (two slabs never intersect);
      eff 0 -> the exact flat path (parity). A live box: z-scale eff/100 and
      the FRONT pinned on the ladder (z = (rank + 1) * fitted + EPSILON -
      eff/2), sized and centred by the MEASURED body rect (clause (l)).
  (i) crop == MEASURED bbox: the live Texture's positionU/scaleU/
      positionV/scaleV equal the normalised alpha-bbox of the stub's
      contentRect (bottom-left V flip) — never a fixed formula, never a
      second guess. Identity ONLY in the legitimate states: pending, failed,
      full (frameless A6) — and whenever the layer is NOT boxed (a crop on
      the flat item would stretch the content away from the twin, measured
      in the pre-calibration runs).
  (j) box material contract: THREE materials in the subset order
      (front/back/sides); materials[1] IS materials[0] (one capture, the
      mirrored back by static UVs + viewpoint, A4); front NoLighting, sides
      Fragment-lit 0.7/0.0 with the RESOLVED edge colour; a live box culls
      BackFace (the measured black-interior bezel); sides share the front's
      alphaMode.
  (k) A1 twin parity: the calibrated box covers the same body rect the
      DesktopView twin shows — both from the twin's live x/y plus the
      measured bbox; the twin's own rect stays the row rect (an ATTACHED
      row carries it as its size, A6 frame == grab == visible).
  (l) bbox truth: the measured bbox == the stub's contentRect by
      construction (Breeze-inset 20/10/40/35, or full under stubNoShadow).
      frameSource stays the live provenance (frameGeometry present or not).
  (m) Loader never-relax: flag on + thickness > 0 -> SlabMesh Loader Ready;
      Error FAILS unless QtQuick3D.Helpers is really absent on the engine's
      import paths (disk probe; the message match is the future-Qt
      fallback); flag off / thickness 0 -> Loader inactive.
  (n) headlight parity: the harness Repeater3D mirror counts 1 light node
      with the flag on, 0 with the flag off (A5 virgin tree).
  (o) calibration states and cost: each shown delegate is measured | full |
      pending | failed; pending and failed render FLAT (boxActive false —
      never a detached canto); a failure is legal only with the
      stubBboxFail knob (NOTE, never a silent OK); and the measurement runs
      at most MAX_MEASURES_PER_LAYER times per layer (one grab per SIZE
      change, debounced — more is the per-frame cost regression).
"""

THICK_MIN, THICK_MAX, THICK_DEFAULT = 0, 300, 24
EDGE_DEFAULT = "#141719"
# the built-in flat source (WindowLayers keeps it whenever there is no
# calibrated box: eff 0, pending, failed or mesh-less)
FLAT_SOURCE = "#Rectangle"
LOADER_NULL, LOADER_READY, LOADER_ERROR = 0, 1, 3
# layerGeometry.LAYER_EPSILON (the boxed FRONT, not the centre, on the
# ladder).
EPSILON = 0.01
# The stub's inset model (qml_check_harness "visible" mode): the row rect IS
# the full visible rect (window + asymmetric Breeze shadow), the opaque body
# is inset by these margins; stubNoShadow zeroes them (A6).
STUB_MARGINS = (20, 10, 40, 35)
# layerGeometry.ALPHA_THRESHOLD, justified on a measured QImage (halo alpha
# 6 excluded at 8 and 32, body recovered exactly; 4 swallowed the halo).
ALPHA_THRESHOLD = 8
# One debounced measurement per size change plus the harness re-arm.
MAX_MEASURES_PER_LAYER = 3

POSITION_TOL = 1e-3
UV_TOL = 1e-3


def close(actual, expected, tolerance=1e-6):
  return abs(float(actual) - float(expected)) <= tolerance


def resolved_thickness(raw):
  """Mirror of layerGeometry.thicknessUnits: unset/non-finite -> the SCHEMA
  DEFAULT 24 (never the range floor, the ADR-022 rule), else clamp 0..300."""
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


def quad_state(quad):
  """The calibration state of one shown delegate."""
  if quad.get("bboxFailed"):
    return "failed"
  bbox = quad.get("bbox")
  if bbox is None:
    return "pending"
  if bbox_is_full(bbox, quad["winW"], quad["winH"]):
    return "full"
  return "measured"


def validate_root(dump, problems):
  """(m) Loader never-relax + (n) headlight parity, once per scenario."""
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
  states = {q["id"]: quad_state(q) for q in shown}
  expected_boxes = (
    len([q for q in shown if states[q["id"]] in ("measured", "full")]) if can_box else 0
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
  state = quad_state(quad)
  _cost_problems(label, quad, state, problems)
  boxable = can_box and state in ("measured", "full")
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
  ground = expected_bbox(quad["winW"], quad["winH"], dump.get("stubNoShadow"))
  measured = quad.get("bbox")
  if measured is not None:
    _bbox_truth_problems(label, dump, quad, ground, measured, problems)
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


def _cost_problems(label, quad, state, problems):
  """(o) one debounced measurement per size change — never per frame."""
  calls = int(quad.get("measureCalls", 0))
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
  """(i) crop == measured bbox while boxed; identity otherwise (pending,
  failed, full, flat item)."""
  uv = (
    bbox_to_uv(ground, quad["winW"], quad["winH"])
    if boxable and state == "measured"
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
  _flat_rect_problems(label, quad, state, lx, ly, problems)


def _boxed_rect_problems(label, quad, ground, lx, ly, eff, face, problems):
  """The calibrated box: size == bbox, centre == bbox scene rect, z-scale ==
  eff, FRONT pinned on the ladder (centre half a thickness inboard)."""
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
  if not close(quad["sz"] * 100, eff, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} z-scale {quad['sz'] * 100} != eff {eff} "
      "(the unit box carries the depth through the scale, clause (h))"
    )
  ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
  if not close(quad["z"], ladder - eff / 2, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} z {quad['z']} != front-pinned "
      f"{ladder - eff / 2} (rank {int(quad['order'])}, eff {eff})"
    )


def _flat_rect_problems(label, quad, state, lx, ly, problems):
  """Flat parity: the exact quad of the amended model — item rect, z-scale
  1, built-in source, two-sided NoCulling."""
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


def _stub_no_shadow(dump):
  return bool(dump.get("stubNoShadow"))


def decorate(dump, thickness=24, edge=None):
  """Stamp the slab fields of the live engine onto a synthetic dump: eff
  per face from the fitted step, shown quads calibrated (bbox == the stub's
  contentRect, crop/rect derived from it, front pinned on the ladder).
  Also stamps the root fields the clauses read."""
  dump["thicknessRaw"] = thickness
  dump["edgeColorRaw"] = edge
  dump["slabLoaderStatus"] = (
    LOADER_READY if layering_requested(thickness) else LOADER_NULL
  )
  dump["slabLoaderError"] = ""
  dump["headlightCount"] = 1 if dump["layering"] else 0
  dump.setdefault("stubNoFrameGeometry", False)
  dump.setdefault("stubNoShadow", False)
  dump.setdefault("stubBboxFail", False)
  dump.setdefault("stubBboxPending", False)
  for face in dump["faces"]:
    eff = expected_effective(thickness, face["fittedGap"]) if face["active"] else 0
    face["slabEffNow"] = eff
    shown = [q for q in face["quads"] if q.get("showLayer")]
    _stamp_face(dump, face, shown, eff, edge)
    for row in face["grabs"]:
      stamp_stub_twin(row)
  return dump


def _stamp_face(dump, face, shown, eff, edge):
  face["boxLiveCount"] = len(shown) if eff > 0 and mesh_ready(dump) else 0
  for quad in face["quads"]:
    _stamp_quad(dump, face, quad, eff, edge)


def _stamp_quad(dump, face, quad, eff, edge):
  """One synthetic layer: the calibrated path when eff > 0, the flat parity
  path otherwise. Ground-truth bbox from the stub rows."""
  stamp_stub_row(quad)
  lx, ly = item_center(quad["id"], dump)
  rank = int(quad.get("order", 0))
  ladder = (rank + 1) * float(face["fittedGap"]) + EPSILON
  color = expected_edge(edge)
  quad["sidesColor"] = color
  quad["slabEff"] = eff
  quad["bboxFailed"] = False
  quad["matCount"] = 3
  quad["backSame"] = True
  quad["frontLight"] = "none"
  quad["sidesCull"] = "backface"
  quad["sidesLight"] = "fragment"
  quad["sidesRoughness"] = 0.7
  quad["sidesMetalness"] = 0.0
  quad["sidesAlphaMode"] = quad["alphaMode"]
  quad["frameSource"] = "grab" if dump["stubNoFrameGeometry"] else "frameGeometry"
  if eff <= 0:
    quad["bbox"] = None
    quad["measureCalls"] = 0
    quad["boxActive"] = False
    quad["texPosU"], quad["texScaleU"] = 0.0, 1.0
    quad["texPosV"], quad["texScaleV"] = 0.0, 1.0
    quad["sx"], quad["sy"] = quad["winW"] / 100, quad["winH"] / 100
    quad["sz"] = 1
    quad["x"], quad["y"] = lx, ly
    quad["z"] = ladder if quad.get("showLayer") else quad.get("z", EPSILON)
    quad["sourceName"] = FLAT_SOURCE
    quad["hasGeometry"] = False
    quad["frontCull"] = "none"
    return
  ground = expected_bbox(quad["winW"], quad["winH"], _stub_no_shadow(dump))
  quad["bbox"] = dict(ground)
  quad["measureCalls"] = 1
  quad["boxActive"] = True
  uv = bbox_to_uv(ground, quad["winW"], quad["winH"])
  if uv is None or bbox_is_full(ground, quad["winW"], quad["winH"]):
    quad["texPosU"], quad["texScaleU"] = 0.0, 1.0
    quad["texPosV"], quad["texScaleV"] = 0.0, 1.0
  else:
    quad["texPosU"], quad["texScaleU"] = uv["u0"], uv["su"]
    quad["texPosV"], quad["texScaleV"] = uv["v0"], uv["sv"]
  rect = bbox_scene_rect(ground, lx, ly, quad["winW"], quad["winH"])
  quad["sx"], quad["sy"] = rect["w"] / 100, rect["h"] / 100
  quad["sz"] = eff / 100
  quad["x"], quad["y"] = rect["x"], rect["y"]
  quad["z"] = ladder - eff / 2 if quad.get("showLayer") else quad.get("z", EPSILON)
  quad["sourceName"] = ""
  quad["hasGeometry"] = True
  quad["frontCull"] = "backface"


def stamp_stub_row(quad):
  w, h = stub_row_size(quad.get("id"))
  quad.setdefault("winW", w)
  quad.setdefault("winH", h)


def stamp_stub_twin(row):
  k = stub_row_index(row.get("id"))
  if k < 0:
    return
  w, h = stub_row_size(row.get("id"))
  row.setdefault("tx", 100 + 150 * k)
  row.setdefault("ty", 80 + 120 * k)
  row.setdefault("tw", w)
  row.setdefault("th", h)
  row.setdefault("fw", w)
  row.setdefault("fh", h)


def _boxed_fixture():
  """The smallest consistent slab dump: one active face, two shown rows
  (ids following the stub layout), fitted 20 -> eff min(24, 10) = 10. The
  geometry fields are stamped by decorate from the stub constants, so this
  fixture only carries the ladder-independent truth."""
  face = {
    "index": 0,
    "desktopNumber": 1,
    "active": True,
    "maxRank": 1,
    "fittedGap": 20,
    "layeredIds": ["stub-1-0", "stub-1-1"],
    "quads": [],
    "grabs": [],
  }
  for i in (0, 1):
    face["quads"].append(
      {
        "id": f"stub-1-{i}",
        "order": i,
        "x": 0,
        "y": 0,
        "z": 0,
        "showLayer": True,
        "visible": True,
        "alphaMode": "mask",
      }
    )
    face["grabs"].append({"id": f"stub-1-{i}", "wId": ""})
  dump = {"layering": True, "faceWidth": 1000, "faceHeight": 700, "faces": [face]}
  return dump


def _pending_factory():
  dump = decorate(_boxed_fixture(), thickness=24)
  dump["stubBboxPending"] = True
  for face in dump["faces"]:
    face["boxLiveCount"] = 0
    for quad in face["quads"]:
      quad["bbox"] = None
      quad["boxActive"] = False
      quad["measureCalls"] = 0
      quad["sz"] = 1
      quad["sx"], quad["sy"] = quad["winW"] / 100, quad["winH"] / 100
      lx, ly = item_center(quad["id"], dump)
      quad["x"], quad["y"] = lx, ly
      rank = int(quad["order"])
      quad["z"] = (rank + 1) * float(face["fittedGap"]) + EPSILON
      quad["sourceName"] = "#Rectangle"
      quad["hasGeometry"] = False
      quad["frontCull"] = "none"
      quad["texPosU"], quad["texScaleU"] = 0.0, 1.0
      quad["texPosV"], quad["texScaleV"] = 0.0, 1.0
  return dump


def _failed_factory():
  dump = _pending_factory()
  dump["stubBboxPending"] = False
  dump["stubBboxFail"] = True
  for face in dump["faces"]:
    for quad in face["quads"]:
      quad["bboxFailed"] = True
      quad["measureCalls"] = 1
  return dump


def _frameless_factory():
  dump = decorate(_boxed_fixture(), thickness=24)
  dump["stubNoShadow"] = True
  for face in dump["faces"]:
    for quad in face["quads"]:
      ground = expected_bbox(quad["winW"], quad["winH"], True)
      quad["bbox"] = dict(ground)
      quad["texPosU"], quad["texScaleU"] = 0.0, 1.0
      quad["texPosV"], quad["texScaleV"] = 0.0, 1.0
      rect = bbox_scene_rect(
        ground, *item_center(quad["id"], dump), quad["winW"], quad["winH"]
      )
      quad["sx"], quad["sy"] = rect["w"] / 100, rect["h"] / 100
      quad["x"], quad["y"] = rect["x"], rect["y"]
  return dump


def _validate_slab(dump):
  problems = []
  validate_root(dump, problems)
  for face in dump["faces"]:
    if not face["active"]:
      continue
    shown = [q for q in face["quads"] if q.get("showLayer")]
    validate_face(dump, face, shown, problems)
  return problems


def selftest():
  """Positive dumps pass; every historical slab regression is rejected."""
  failures = []

  def expects_rejection(name, mutate, factory):
    dump = factory()
    mutate(dump)
    if not _validate_slab(dump):
      failures.append(f"{name}: a broken scene passed the slab oracle")

  def boxed_dump():
    return decorate(_boxed_fixture(), thickness=24)

  good = boxed_dump()
  problems = _validate_slab(good)
  if problems:
    failures.append(f"the good boxed dump was rejected: {problems}")
  flat = decorate(_boxed_fixture(), thickness=0)
  problems = _validate_slab(flat)
  if problems:
    failures.append(f"the good flat (thickness 0) dump was rejected: {problems}")
  unset = boxed_dump()
  unset["thicknessRaw"] = None
  problems = _validate_slab(unset)
  if problems:
    failures.append(f"the unset-thickness dump was rejected: {problems}")
  pending = _pending_factory()
  problems = _validate_slab(pending)
  if problems:
    failures.append(f"the calibration-pending dump was rejected: {problems}")
  failed = _failed_factory()
  problems = _validate_slab(failed)
  if problems:
    failures.append(f"the documented-fallback dump was rejected: {problems}")
  frameless = _frameless_factory()
  problems = _validate_slab(frameless)
  if problems:
    failures.append(f"the frameless (A6) dump was rejected: {problems}")

  # The regressions.
  expects_rejection(
    "fixed-formula crop off the measured bbox",
    lambda d: d["faces"][0]["quads"][0].__setitem__("texScaleU", 0.81),
    boxed_dump,
  )
  expects_rejection(
    "crop offset (the wallpaper-band regression)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("texPosU", 0.06),
    boxed_dump,
  )
  expects_rejection(
    "crop stretched on the unboxed flat item",
    lambda d: d["faces"][0]["quads"][0].__setitem__("texScaleU", 0.75),
    _pending_factory,
  )
  expects_rejection(
    "rim sized to the item/halo instead of the measured body",
    lambda d: d["faces"][0]["quads"][0].__setitem__(
      "sx", d["faces"][0]["quads"][0]["winW"] / 100
    ),
    boxed_dump,
  )
  expects_rejection(
    "box z-scale ignores the clip",
    lambda d: d["faces"][0]["quads"][0].__setitem__("sz", 0.5),
    boxed_dump,
  )
  expects_rejection(
    "front off the ladder (centre pinned instead)",
    lambda d: d["faces"][0]["quads"][0].__setitem__(
      "z", d["faces"][0]["quads"][0]["z"] + d["faces"][0]["slabEffNow"] / 2
    ),
    boxed_dump,
  )
  expects_rejection(
    "measured bbox off the stub body (wrong calibration)",
    lambda d: d["faces"][0]["quads"][0]["bbox"].__setitem__("x", 99),
    boxed_dump,
  )
  expects_rejection(
    "back became its own dark panel",
    lambda d: d["faces"][0]["quads"][0].__setitem__("backSame", False),
    boxed_dump,
  )
  expects_rejection(
    "NoCulling box (interior leak)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("frontCull", "none"),
    boxed_dump,
  )
  expects_rejection(
    "unlit edge (flat shadow)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("sidesLight", "none"),
    boxed_dump,
  )
  expects_rejection(
    "edge colour drift from the resolver",
    lambda d: d["faces"][0]["quads"][0].__setitem__("sidesColor", "#ff00ff"),
    boxed_dump,
  )
  expects_rejection(
    "thickness beyond half the step",
    lambda d: d["faces"][0].__setitem__("slabEffNow", 24),
    boxed_dump,
  )
  expects_rejection(
    "light with the flag off",
    lambda d: (d.__setitem__("layering", False), d.__setitem__("headlightCount", 1)),
    boxed_dump,
  )
  expects_rejection(
    "Loader Error without the missing-module note",
    lambda d: (
      d.__setitem__("slabLoaderStatus", LOADER_ERROR),
      d.__setitem__("slabLoaderError", "SlabMesh.qml: syntax error"),
      d.__setitem__("helpersAbsentOnDisk", False),
    ),
    boxed_dump,
  )
  expects_rejection(
    "boxed while calibration is pending (detached canto)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("boxActive", True),
    _pending_factory,
  )
  expects_rejection(
    "silent fallback (failed without the knob)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("bboxFailed", True),
    boxed_dump,
  )
  expects_rejection(
    "per-frame recalibration",
    lambda d: d["faces"][0]["quads"][0].__setitem__("measureCalls", 9),
    boxed_dump,
  )
  expects_rejection(
    "row frame off the box (A6: frame must BE the row rect)",
    lambda d: d["faces"][0]["grabs"][0].__setitem__("fw", 999),
    boxed_dump,
  )
  expects_rejection(
    "attached twin item size off the frame (A6 live implicit)",
    lambda d: (
      d["faces"][0]["grabs"][0].__setitem__("wId", "stub-1-0"),
      d["faces"][0]["grabs"][0].__setitem__("tw", 999),
    ),
    boxed_dump,
  )
  expects_rejection(
    "quad shifted off its twin body (A1)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("x", 4321),
    boxed_dump,
  )
  return failures


if __name__ == "__main__":
  _failures = selftest()
  print("slab_contract --selftest:", "OK" if not _failures else "FAIL")
  for _failure in _failures:
    print(f" - {_failure}")
  import sys

  sys.exit(0 if not _failures else 1)
