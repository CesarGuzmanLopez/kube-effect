"""Synthetic dumps and factories for the SLAB oracle (ADR-028).

Split out of slab_contract.py: this module only BUILDS fake dumps
(measured/full/pending/failed/runtime-formula/rim variants); the clause
checks stay in slab_contract.py and the rejection cases in slab_selftest.py.
"""

from slab_contract import (
  DASH_COLOR,
  DASH_Z,
  EPSILON,
  FLAT_SOURCE,
  LOADER_NULL,
  LOADER_READY,
  MARKER_COLOR,
  MARKER_SIZE,
  MARKER_Z,
  bbox_is_full,
  bbox_scene_rect,
  bbox_to_uv,
  expected_bbox,
  expected_edge,
  expected_effective,
  ground_box,
  item_center,
  layering_requested,
  mesh_ready,
  stub_row_index,
  stub_row_size,
)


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
  dump.setdefault("stubBboxOff", False)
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


def _marker_factory():
  """The boxed dump plus one consistent dot per row (clause (p) positive)."""
  dump = decorate(_boxed_fixture(), thickness=24)
  dump["markerRaw"] = True
  for face in dump["faces"]:
    dots = []
    for quad in face["quads"]:
      lx, ly = item_center(quad["id"], dump)
      ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
      dots.append(
        {
          "id": quad["id"],
          "visible": bool(quad.get("showLayer")),
          "showLayer": bool(quad.get("showLayer")),
          "x": lx,
          "y": ly,
          "z": ladder + MARKER_Z,
          "sx": MARKER_SIZE / 100,
          "sy": MARKER_SIZE / 100,
          "depth": ladder,
          "alphaMode": "opaque",
          "lighting": "none",
          "color": MARKER_COLOR,
        }
      )
    face["markers"] = dots
    lines = []
    for quad in face["quads"]:
      lx, ly = item_center(quad["id"], dump)
      ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
      lines.append(
        {
          "id": quad["id"],
          "visible": bool(quad.get("showLayer")),
          "showLayer": bool(quad.get("showLayer")),
          "x": lx,
          "y": ly,
          "z": ladder + DASH_Z,
          "sx": quad["winW"] / 100,
          "sy": quad["winH"] / 100,
          "hasGeometry": True,
          "sourceName": "",
          "lighting": "none",
          "color": DASH_COLOR,
        }
      )
    face["dashes"] = lines
  dump["slabLoaderStatus"] = LOADER_READY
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


def _stamp_off(dump):
  """Flip a decorated (seam-measured) dump to the RUNTIME formula path:
  no probe, no measurement calls, crop/box derived from the row vs the
  scripting frameGeometry sizes (visibleSubRect mirror)."""
  dump["stubBboxOff"] = True
  for face in dump["faces"]:
    shown = [q for q in face["quads"] if q.get("showLayer")]
    for quad in face["quads"]:
      _stamp_off_quad(dump, face, quad)
    face["boxLiveCount"] = (
      len(shown) if mesh_ready(dump) and face["slabEffNow"] > 0 else 0
    )
  return dump


def _stamp_off_quad(dump, face, quad):
  quad["bbox"] = None
  quad["bboxFailed"] = False
  quad["measureCalls"] = 0
  quad["winFW"] = quad["winW"] - (0 if dump.get("stubNoShadow") else 60)
  quad["winFH"] = quad["winH"] - (0 if dump.get("stubNoShadow") else 45)
  quad["winMax"] = 3 if dump.get("stubNoShadow") else 0
  quad["winFull"] = False
  quad["winNoBorder"] = False
  box = ground_box(dump, quad)
  full = bbox_is_full(box, quad["winW"], quad["winH"])
  quad["boxActive"] = face["slabEffNow"] > 0 and mesh_ready(dump)
  uv = None if full else bbox_to_uv(box, quad["winW"], quad["winH"])
  if uv is None:
    quad["texPosU"], quad["texScaleU"] = 0.0, 1.0
    quad["texPosV"], quad["texScaleV"] = 0.0, 1.0
  else:
    quad["texPosU"], quad["texScaleU"] = uv["u0"], uv["su"]
    quad["texPosV"], quad["texScaleV"] = uv["v0"], uv["sv"]
  if not quad["boxActive"]:
    return
  lx, ly = item_center(quad["id"], dump)
  rect = bbox_scene_rect(box, lx, ly, quad["winW"], quad["winH"])
  quad["sx"], quad["sy"] = rect["w"] / 100, rect["h"] / 100
  quad["x"], quad["y"] = rect["x"], rect["y"]
  rank = int(quad["order"])
  quad["z"] = (rank + 1) * float(face["fittedGap"]) + EPSILON - face["slabEffNow"] / 2
  quad["sz"] = face["slabEffNow"] / 100


def _shadow_factory(band=30):
  """The runtime formula path with WindowLayerShadow: crop AND box inset by
  the band (clause (q) positive)."""
  dump = decorate(_boxed_fixture(), thickness=24)
  dump["shadowRaw"] = band
  return _stamp_off(dump)


def _formula_factory():
  return _stamp_off(decorate(_boxed_fixture(), thickness=24))


def _formula_frameless_factory():
  dump = _formula_factory()
  dump["stubNoShadow"] = True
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
