#!/usr/bin/env python3
"""Pure oracle clauses for the window SLAB (ADR-028 amendment 2026-11-28,
rebuilt from zero), stdlib only. Sits apart from layers_contract.py the way
the slab sits on top of the ladder: the ladder/rank/plate/hole clauses stay
there; this module mirrors the thickness/edge resolvers of layerGeometry.js
and pins the live box against the dump check-layers.py takes from the real
Cube (via check-layers.qml).

Clauses:
  (h) thickness chain: the resolved request (0-300, unset -> schema default
      24 — the measured bug of the reverted attempt was a default that never
      read AND an unset key coerced to 0), the EFFECTIVE value
      min(request, fittedGap / 2) (two slabs can never intersect), eff 0 ->
      the exact flat path (source "#Rectangle", no geometry, z-scale 1,
      NoCulling — the pixel-parity contract), eff > 0 with the mesh ready ->
      the closed box sized to the FRAME rect x eff, front pinned on the
      ladder (the z mirror itself lives in layers_contract, which subtracts
      eff/2 here).
  (i) crop identity: positionU/positionV == 0 and scaleU/scaleV == 1 on
      every textured layer, boxed or flat. The thumbnail item is sized to
      the frame rect and the REAL WindowThumbnailItem maps the frame's
      content exactly onto that rect (verified in
      src/scripting/windowthumbnailitem.cpp:400-406 + :407-428 — the same
      class org.kde.kwin WindowThumbnail registers, QML_NAMED_ELEMENT at
      windowthumbnailitem.h:73, symbols in /usr/lib/libkwin.so 6.8.3), so
      cropping the already-aligned capture AGAIN is exactly the
      proportional shrink the reverted attempt shipped (A1). Rule: the crop
      is exact or there is no crop — and here the exact crop IS identity.
  (j) box material contract: THREE materials (subset order front/back/sides
      of SlabMesh.qml), materials[1] IS materials[0] (one capture, the
      mirrored back by static UVs + viewpoint — A4, never a dark panel);
      front NoLighting (the grab contract), sides Fragment-lit with roughness
      0.7 / metalness 0 and the RESOLVED edge colour (A5); a live box culls
      BackFace on front AND sides (NoCulling leaked the black interior
      through the buffer's transparent pixels — the measured bezel,
      2026-11-28); the sides share the front's alphaMode threshold.
  (k) A1 twin parity: the quad's rect equals the DESKTOPVIEW thumbnail item
      of the same id (the flat twin the flag-off cube paints through: live
      x/y/width/height from the stub mirroring the real implicit-size rule),
      centre and size — not merely the model rows.
  (l) frame == grab == visible (A6): the scripting class exposes ONE rect
      (window.h:143-164 == :612, the stub mirrors it), so the box dims must
      equal the row's width/height AND the twin's live size; frameSource
      reads "frameGeometry" unless the noframe knob cut the property (then
      "grab" — the geometry NEVER branches on it, the box is identical).
  (m) Loader never-relax: with the flag on and an effective thickness above
      0 the SlabMesh Loader must be Ready (status 1); Error FAILS unless the
      message really is "QtQuick3D.Helpers ... not installed" (the only
      documented relaxation, a visible NOTE, flat degradation). An
      invented-API SlabMesh once sat in permanent Error while a false
      missing-module relaxation hid it (measured, twice).
  (n) headlight parity (A5): the harness's Repeater3D mirror — the same
      model expression ScreenView.qml holds on the real camera — counts
      exactly 1 light node with the flag on, 0 with the flag off: a virgin
      cube never instantiates a light.
"""

# The layerGeometry.js thickness constants (drift fails the gate — the point
# of mirroring them here, same rule as CAP/EPSILON in layers_contract.py).
THICK_MIN, THICK_MAX, THICK_DEFAULT = 0, 300, 24
EDGE_DEFAULT = "#141719"

LOADER_NULL, LOADER_READY, LOADER_ERROR = 0, 1, 3
# the built-in flat source (WindowLayers keeps it whenever eff == 0)
FLAT_SOURCE = "#Rectangle"
# layerGeometry.LAYER_EPSILON: the boxed FRONT (not the centre) lands on the
# ladder, z = (rank + 1) * fitted + EPSILON - eff/2 (the cap and the
# no-intersection guarantee are measured at the front).
EPSILON = 0.01

# float32 scene positions (the ladder's POSITION_TOL, same value).
POSITION_TOL = 1e-3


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
  """Mirror of layerGeometry.edgeColor: lower-cased 3/6-digit hex survives
  (3 expands), anything else is the default."""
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
  """QML stringifies a colour as "#rrggbb" or "#aarrggbb" (alpha first):
  strip a leading full alpha, lower-case the rest."""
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


def helpers_missing(dump):
  """The only legitimate slab degradation (clause (m)): the module really
  is absent. Truth order: check-layers.py's probe of the ENGINE's own
  import paths on disk (Loader.errorString does not exist on the QtQuick
  Loader of Qt 6.12 — measured), then the message match as the future-Qt
  fallback."""
  if int(dump.get("slabLoaderStatus", LOADER_NULL)) != LOADER_ERROR:
    return False
  if "helpersAbsentOnDisk" in dump:
    return bool(dump["helpersAbsentOnDisk"])
  error = str(dump.get("slabLoaderError", ""))
  return "QtQuick3D.Helpers" in error and "not installed" in error


def layering_requested(thickness):
  """The Cube Loader rule mirrored: active with the flag on (the dump is a
  layered scenario here) and a thickness request above 0."""
  return resolved_thickness(thickness) > 0


def mesh_ready(dump):
  """The shared unit box exists iff Cube's Loader reached Ready."""
  return int(dump.get("slabLoaderStatus", LOADER_NULL)) == LOADER_READY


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
        f"loader: SlabMesh Loader status {status}, expected Ready (1) with "
        f"the flag on and thickness {thickness} (clause (m))"
      )
  elif status != LOADER_NULL:
    problems.append(
      f"loader: the SlabMesh Loader must stay inactive (status {LOADER_NULL}) "
      f"with flag {layering} and thickness {thickness} (clause (m))"
    )
  # (n) the mirror of ScreenView's headlight gate: 1 light iff the flag is on.
  expected_lights = 1 if layering else 0
  if int(dump.get("headlightCount", -1)) != expected_lights:
    problems.append(
      f"light: headlight mirror count {dump.get('headlightCount')} != "
      f"{expected_lights} with the flag {'on' if layering else 'off'} — the "
      "virgin cube (flag off) instantiates ZERO light nodes (clause (n), A5)"
    )


def face_thickness(dump, face):
  """The mirrored effective thickness of one face (its own fitted step)."""
  return expected_effective(dump.get("thicknessRaw"), face["fittedGap"])


def validate_face(dump, face, shown, problems):
  """The slab clauses of one ACTIVE face. eff/box mirrors, per quad: crop
  identity, geometry/material contract, twin parity, provenance."""
  label = f"face {face['index']} (desktop {face['desktopNumber']})"
  eff = face_thickness(dump, face)
  if not close(face["slabEffNow"], eff, POSITION_TOL):
    problems.append(
      f"{label}: slabEffNow {face['slabEffNow']} != mirrored min(resolved, "
      f"fitted/2) = {eff} for fitted {face['fittedGap']} (clause (h))"
    )
  boxed = eff > 0 and mesh_ready(dump)
  expected_boxes = len(shown) if boxed else 0
  if int(face.get("boxLiveCount", -1)) != expected_boxes:
    problems.append(
      f"{label}: boxLiveCount {face.get('boxLiveCount')} != {expected_boxes} "
      f"(eff {eff}, mesh ready {mesh_ready(dump)})"
    )
  twins = {row["id"]: row for row in face["grabs"]}
  for quad in shown:
    _quad_problems(label, dump, quad, twins, boxed, eff, face, problems)


def _quad_problems(label, dump, quad, twins, boxed, eff, face, problems):
  """One live layer: crop (i), geometry (h), frame agreement (l), twin parity
  (k), material contract (j), front-pin z. Splits for cognitive complexity
  (Sonar S3776); the clause order is the original one."""
  _crop_identity_problems(label, quad, problems)
  _geometry_problems(label, dump, quad, boxed, eff, face, problems)
  _frame_agreement_problems(label, dump, quad, problems)
  _twin_problems(label, dump, quad, twins, problems)
  if boxed:
    _box_material_problems(label, dump, quad, problems)


def _crop_identity_problems(label, quad, problems):
  """(i) flat and boxed alike: the texture never lies."""
  if (
    not close(quad["texPosU"], 0)
    or not close(quad["texScaleU"], 1)
    or not close(quad["texPosV"], 0)
    or not close(quad["texScaleV"], 1)
  ):
    problems.append(
      f"{label}: quad {quad['id']} texture crop {quad['texPosU']}+"
      f"{quad['texScaleU']}u x {quad['texPosV']}+{quad['texScaleV']}v != "
      "identity — the capture is already frame-aligned, ANY crop is the "
      "shrunk-content regression (clause (i), A1)"
    )


def _geometry_problems(label, dump, quad, boxed, eff, face, problems):
  """(h) the path switch: boxActive mirror, source/geometry, z-scale, and
  the front-pin z (the centre sits eff/2 INBOARD of the ladder so the FRONT
  lands ON it; pinning the CENTRE instead overshoots the cap by eff/2)."""
  if quad["boxActive"] is not boxed:
    problems.append(
      f"{label}: quad {quad['id']} boxActive {quad['boxActive']} != mirrored "
      f"{boxed} (eff {eff}, loader status {dump.get('slabLoaderStatus')})"
    )
  if not close(quad["slabEff"], eff, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} slabEff {quad['slabEff']} != face eff {eff}"
    )
  expected_source = "" if boxed else FLAT_SOURCE
  if quad["sourceName"] != expected_source:
    problems.append(
      f"{label}: quad {quad['id']} source {quad['sourceName']!r} != "
      f"{expected_source!r} for the {'boxed' if boxed else 'flat'} path"
    )
  if quad["hasGeometry"] is not boxed:
    problems.append(
      f"{label}: quad {quad['id']} hasGeometry {quad['hasGeometry']} != {boxed}"
    )
  _path_scale_problems(label, quad, boxed, eff, problems)
  # The stub ordering has rank == order; the z mirror is (rank+1)*fitted +
  # EPSILON (layerDepthOut), minus eff/2 for a boxed centre.
  ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
  expected_z = ladder - eff / 2 if boxed else ladder
  if not close(quad["z"], expected_z, POSITION_TOL):
    problems.append(
      f"{label}: quad {quad['id']} z {quad['z']} != "
      f"{'front-pinned' if boxed else 'ladder'} {expected_z} (rank {int(quad['order'])}, "
      f"fitted {face['fittedGap']}, eff {eff})"
    )


def _path_scale_problems(label, quad, boxed, eff, problems):
  """The z-scale half of clause (h), split for cognitive complexity."""
  if boxed:
    if not close(quad["sz"] * 100, eff, POSITION_TOL):
      problems.append(
        f"{label}: quad {quad['id']} z-scale {quad['sz'] * 100} != eff {eff} "
        "(the unit box carries the depth through the scale, clause (h))"
      )
    return
  # Flat parity: the exact quad of HEAD (z-scale 1, two-sided NoCulling).
  if not close(quad["sz"], 1):
    problems.append(f"{label}: quad {quad['id']} flat path z-scale {quad['sz']} != 1")
  if quad["frontCull"] != "none":
    problems.append(
      f"{label}: quad {quad['id']} flat path cull {quad['frontCull']} != "
      "none (the two-sided mirror of the flat model)"
    )


def _frame_agreement_problems(label, dump, quad, problems):
  """(l) the box spans the window (frame) rect on x/y — never the shadow-
  bearing halo, never an inset: sx*100 == winW, sy*100 == winH."""
  if not close(quad["sx"] * 100, quad["winW"], POSITION_TOL) or not close(
    quad["sy"] * 100, quad["winH"], POSITION_TOL
  ):
    problems.append(
      f"{label}: quad {quad['id']} box {quad['sx'] * 100}x{quad['sy'] * 100} "
      f"!= frame rect {quad['winW']}x{quad['winH']} — the rim must hug the "
      "visible edge by exactly the frame rect (clause (l), A2/A6)"
    )
  expected = "grab" if dump.get("stubNoFrameGeometry") else "frameGeometry"
  if quad["frameSource"] != expected:
    problems.append(
      f"{label}: quad {quad['id']} frameSource {quad['frameSource']!r} != "
      f"{expected!r} (stub knob stubNoFrameGeometry) — the provenance the "
      "overlay prints must be live-true"
    )


def _twin_problems(label, dump, quad, twins, problems):
  """(k) the FLAT twin: the same id's grab-row, live. x/y come from the
  model even while the row is RELEASED for the hole; the frame rect is
  fw/fh (the scripting Window's width/height, == frameGeometry). An
  ATTACHED item (the flag-off parity case, wId == id) must carry exactly
  that rect as its own size (updateImplicitSize, wti.cpp:400-406) — that
  is what A6 measures ("frame == grab == visible"); a released item is
  0x0 by the same class (the hole) and says nothing about the rect."""
  row = twins.get(quad["id"])
  if row is None:
    return
  fw = row.get("fw", row["tw"])
  fh = row.get("fh", row["th"])
  if not close(fw, quad["winW"], POSITION_TOL) or not close(
    fh, quad["winH"], POSITION_TOL
  ):
    problems.append(
      f"{label}: twin {quad['id']} frame {fw}x{fh} != box window "
      f"{quad['winW']}x{quad['winH']} (clause (k))"
    )
  if row.get("wId") == row.get("id") and (
    not close(row["tw"], fw, POSITION_TOL) or not close(row["th"], fh, POSITION_TOL)
  ):
    problems.append(
      f"{label}: attached twin {quad['id']} item {row['tw']}x{row['th']} "
      f"!= frame {fw}x{fh} — the implicit size mirrors the scripting frame "
      "rect (A6: frame == grab == visible, halo clipped by the capture)"
    )
  center_x = row["tx"] + fw / 2 - float(dump["faceWidth"]) / 2
  center_y = float(dump["faceHeight"]) / 2 - (row["ty"] + fh / 2)
  if not close(quad["x"], center_x, POSITION_TOL) or not close(
    quad["y"], center_y, POSITION_TOL
  ):
    problems.append(
      f"{label}: quad {quad['id']} centre ({quad['x']}, {quad['y']}) != "
      f"twin centre ({center_x}, {center_y}) — the front must sit exactly "
      "over the flat window it replaces (clause (k), A1 ±0)"
    )


def _box_material_problems(label, dump, quad, problems):
  """(j) the material contract of a live box."""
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
      f"{label}: quad {quad['id']} culling {quad['frontCull']}/"
      f"{quad['sidesCull']} != backface/backface — NoCulling leaks the "
      "black interior (the measured bezel, clause (j))"
    )
  if quad["frontLight"] != "none":
    problems.append(
      f"{label}: quad {quad['id']} front lighting {quad['frontLight']} != "
      "none — the textured grab is never re-illuminated (ADR-026)"
    )
  if quad["sidesLight"] != "fragment":
    problems.append(
      f"{label}: quad {quad['id']} edge lighting {quad['sidesLight']} != "
      "fragment — an unlit rim reads as flat shadow, not volume "
      "(clause (j), A5)"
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
      f"{label}: quad {quad['id']} edge alphaMode {quad['sidesAlphaMode']} "
      f"!= front {quad['alphaMode']} — the whole box shares the "
      "Mask/Blend threshold"
    )


# ---------------------------------------------------------------------------
# selftest support: decorate a synthetic dump with consistent slab fields.


def decorate(dump, boxed=None, thickness=0, edge=None):
  """Stamp the slab fields of the live engine onto a synthetic dump.
  boxed=None: derive (eff > 0 and the Loader is Ready). thickness is the
  raw request; every face gets its own eff/fitted mirror. Also stamps the
  root fields the clauses read (loader status, headlight mirror)."""
  dump["thicknessRaw"] = thickness
  dump["edgeColorRaw"] = edge
  dump["slabLoaderStatus"] = (
    LOADER_READY if layering_requested(thickness) else LOADER_NULL
  )
  dump["slabLoaderError"] = ""
  dump["headlightCount"] = 1 if dump["layering"] else 0
  dump.setdefault("stubNoFrameGeometry", False)
  for face in dump["faces"]:
    eff = expected_effective(thickness, face["fittedGap"]) if face["active"] else 0
    is_boxed = eff > 0 if boxed is None else boxed
    face["slabEffNow"] = eff
    shown = [q for q in face["quads"] if q.get("showLayer")]
    face["boxLiveCount"] = len(shown) if (is_boxed and face["active"]) else 0
    for quad in face["quads"]:
      _stamp_quad(quad, face, dump, eff, is_boxed)
    for row in face["grabs"]:
      stamp_stub_twin(row)
  return dump


def _stamp_quad(quad, face, dump, eff, is_boxed):
  """One synthetic layer, stamped to the documented stub-row geometry
  (qml_check_harness: row k has x=100+150k, y=80+120k, w=320-40k,
  h=200+30k) when the fixture did not carry it: the twin/frame clauses then
  see a self-consistent scene (the live dump reads all of it from the
  engine)."""
  stamp_stub_row(quad)
  rank = int(quad.get("order", 0))
  quad["z"] = (
    (rank + 1) * float(face["fittedGap"]) + EPSILON - (eff / 2 if is_boxed else 0)
  )
  quad["texPosU"] = 0
  quad["texScaleU"] = 1
  quad["texPosV"] = 0
  quad["texScaleV"] = 1
  quad.setdefault("sx", 3.2)
  quad.setdefault("sy", 2.0)
  quad["sz"] = eff / 100 if is_boxed else 1
  quad["boxActive"] = is_boxed
  quad["slabEff"] = eff
  quad["frameSource"] = "grab" if dump["stubNoFrameGeometry"] else "frameGeometry"
  quad["winW"] = quad.get("winW", quad["sx"] * 100)
  quad["winH"] = quad.get("winH", quad["sy"] * 100)
  quad["sourceName"] = "" if is_boxed else FLAT_SOURCE
  quad["hasGeometry"] = is_boxed
  quad["matCount"] = 3
  quad["backSame"] = True
  quad["frontCull"] = "backface" if is_boxed else "none"
  quad["frontLight"] = "none"
  quad["sidesCull"] = "backface"
  quad["sidesLight"] = "fragment"
  quad["sidesRoughness"] = 0.7
  quad["sidesMetalness"] = 0.0
  quad["sidesColor"] = expected_edge(dump["edgeColorRaw"])
  quad["sidesAlphaMode"] = quad["alphaMode"]


def stub_row_index(win_id):
  parts = str(win_id).rsplit("-", 1)
  try:
    return int(parts[1])
  except (TypeError, ValueError, IndexError):
    return -1


def stub_frame(win_id):
  k = stub_row_index(win_id)
  if k < 0:
    return None
  return 100 + 150 * k, 80 + 120 * k, 320 - 40 * k, 200 + 30 * k


def stamp_stub_row(quad):
  frame = stub_frame(quad.get("id"))
  if frame is None:
    return
  _, _, w, h = frame
  quad.setdefault("sx", w / 100)
  quad.setdefault("sy", h / 100)
  quad.setdefault("winW", w)
  quad.setdefault("winH", h)


def stamp_stub_twin(row):
  frame = stub_frame(row.get("id"))
  if frame is None:
    return
  tx, ty, tw, th = frame
  row.setdefault("tx", tx)
  row.setdefault("ty", ty)
  # Synthetic good dumps model the ATTACHED state (flag-off parity, the
  # rows layers_contract keeps intact); live dumps override with the reads.
  row.setdefault("tw", tw)
  row.setdefault("th", th)
  row.setdefault("fw", tw)
  row.setdefault("fh", th)


def selftest():
  """Every historical slab regression, mutated from a GOOD boxed dump (and
  the twin fields must reject the flat regressions too). Self-contained:
  layers_contract.selftest merges its failures into the shared verdict."""
  failures = []

  def boxed_dump():
    return decorate(_boxed_fixture(), boxed=None, thickness=24, edge=None)

  def expects_rejection(name, mutate, factory):
    dump = factory()
    mutate(dump)
    if not _validate_slab(dump):
      failures.append(f"{name}: a broken scene passed the slab oracle")

  good = boxed_dump()
  problems = _validate_slab(good)
  if problems:
    failures.append(f"the good boxed dump was rejected: {problems}")
  flat = decorate(_boxed_fixture(), boxed=False, thickness=0)
  problems = _validate_slab(flat)
  if problems:
    failures.append(f"the good flat (thickness 0) dump was rejected: {problems}")
  # Unset raw: the schema default 24 survives the whole chain (the measured
  # coercion bug of the reverted attempt).
  unset = boxed_dump()
  unset["thicknessRaw"] = None
  problems = _validate_slab(unset)
  if problems:
    failures.append(f"the unset-thickness dump was rejected: {problems}")
  # The ONLY relaxation, positive: QtQuick3D.Helpers really absent -> the
  # Loader is in Error with its own message, the box degrades to the flat
  # quad and every boxed clause flips to the flat contract (never a silent
  # OK: the NOTE is check-layers.py's job; here the clauses stay exact).
  missing = _boxed_fixture()
  decorate(missing, boxed=False, thickness=24)
  missing["slabLoaderStatus"] = LOADER_ERROR
  missing["slabLoaderError"] = 'module "QtQuick3D.Helpers" is not installed'
  for face in missing["faces"]:
    face["boxLiveCount"] = 0
    for quad in face["quads"]:
      quad["boxActive"] = False
      quad["sz"] = 1
      quad["sourceName"] = "#Rectangle"
      quad["hasGeometry"] = False
      quad["frontCull"] = "none"
      rank = int(quad["order"])
      quad["z"] = (rank + 1) * float(face["fittedGap"]) + EPSILON
  problems = _validate_slab(missing)
  if problems:
    failures.append(f"the helpers-missing degradation dump was rejected: {problems}")

  expects_rejection(
    "crop shrinks the front",
    lambda d: d["faces"][0]["quads"][0].__setitem__("texScaleU", 0.81),
    boxed_dump,
  )
  expects_rejection(
    "crop offset (wallpaper band regression)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("texPosU", 0.06),
    boxed_dump,
  )
  expects_rejection(
    "rim sized to the grab halo",
    lambda d: d["faces"][0]["quads"][0].__setitem__("sx", 3.8),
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
    ),
    boxed_dump,
  )
  expects_rejection(
    "row frame off the box (A6: frame must BE the box rect)",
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
    "quad centred off its twin (A1)",
    lambda d: d["faces"][0]["quads"][0].__setitem__("x", 4321),
    boxed_dump,
  )
  return failures


def _validate_slab(dump):
  """Run every slab clause over a synthetic dump (what the check-layers
  oracle calls for the faces too; kept standalone for the selftest)."""
  problems = []
  validate_root(dump, problems)
  for face in dump["faces"]:
    if not face["active"]:
      continue
    shown = [q for q in face["quads"] if q.get("showLayer")]
    validate_face(dump, face, shown, problems)
  return problems


def _boxed_fixture():
  """The smallest consistent face dump the slab selftest decorates (one
  face, two shown rows with real stub geometry, plus their twin grabs). The
  ladder values follow the HEAD formula: fitted 20 -> z = (rank+1)*20+EPS."""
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
    w = 320 - 40 * i
    h = 200 + 30 * i
    face["quads"].append(
      {
        "id": f"stub-1-{i}",
        "order": i,
        "x": 100 + 150 * i + w / 2 - 500,
        "y": 350 - (80 + 120 * i + h / 2),
        "z": (i + 1) * 20 + 0.01,
        "sx": w / 100,
        "sy": h / 100,
        "showLayer": True,
        "visible": True,
        "alphaMode": "mask",
      }
    )
    face["grabs"].append(
      {
        "id": f"stub-1-{i}",
        "wId": "",
        "tx": 100 + 150 * i,
        "ty": 80 + 120 * i,
        "tw": w,
        "th": h,
      }
    )
  dump = {
    "layering": True,
    "faceWidth": 1000,
    "faceHeight": 700,
    "faces": [face],
  }
  return dump


if __name__ == "__main__":
  _failures = selftest()
  print("slab_contract --selftest:", "OK" if not _failures else "FAIL")
  for _failure in _failures:
    print(f" - {_failure}")
  import sys

  sys.exit(0 if not _failures else 1)
