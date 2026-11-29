"""Diagnostic marker clauses (p) for the SLAB oracle, ADR-028.

Split out of slab_contract.py: the red dot and the dotted diagonals are
opt-in developer tools, not the slab contract itself. The oracle re-exports
these checks lazily so validate_root() keeps one entry point.
"""

from slab_contract import (
  DASH_COLOR,
  DASH_Z,
  EPSILON,
  LOADER_NULL,
  LOADER_READY,
  MARKER_COLOR,
  MARKER_SIZE,
  MARKER_Z,
  POSITION_TOL,
  close,
  item_center,
  normalize_live_color,
)


def _dot_geometry_problems(label, dump, face, quad, dot, problems):
  """The dot sits where the layer is: row centre (the slab's own formula),
  ladder depth + MARKER_Z, MARKER_SIZE px."""
  lx, ly = item_center(quad["id"], dump)
  if not close(dot["x"], lx, POSITION_TOL) or not close(dot["y"], ly, POSITION_TOL):
    problems.append(
      f"{label}: dot {quad['id']} ({dot['x']}, {dot['y']}) != row centre "
      f"({lx}, {ly}) — the marker must reuse the slab's own centre formula "
      "(clause (p))"
    )
  ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
  if not close(dot["z"], ladder + MARKER_Z, POSITION_TOL):
    problems.append(
      f"{label}: dot {quad['id']} z {dot['z']} != ladder+{MARKER_Z} "
      f"{ladder + MARKER_Z} (clause (p))"
    )
  if not close(dot["sx"] * 100, MARKER_SIZE, POSITION_TOL) or not close(
    dot["sy"] * 100, MARKER_SIZE, POSITION_TOL
  ):
    problems.append(
      f"{label}: dot {quad['id']} size {dot['sx'] * 100}x{dot['sy'] * 100} != "
      f"{MARKER_SIZE} px (clause (p))"
    )


def _dot_material_problems(label, quad, dot, problems):
  """Unlit, OPAQUE (a diagnostic writes depth instead of floating over the
  pile) and the fixed red."""
  if dot["alphaMode"] != "opaque" or dot["lighting"] != "none":
    problems.append(
      f"{label}: dot {quad['id']} pass {dot['alphaMode']}/{dot['lighting']} != "
      "opaque/none — a diagnostic writes depth and is never lit (clause (p))"
    )
  if normalize_live_color(dot["color"]) != MARKER_COLOR:
    problems.append(
      f"{label}: dot {quad['id']} colour {normalize_live_color(dot['color'])!r} "
      f"!= {MARKER_COLOR} (clause (p))"
    )


def _dot_row_problems(label, dump, face, quad, dot, problems):
  """One dot against its row: dropped rows stay dotless, shown rows get the
  full geometry + material contract."""
  if not quad.get("showLayer"):
    if dot["visible"]:
      problems.append(
        f"{label}: dot visible on a dropped row {quad['id']} (clause (p): the "
        "ADR-028 discards get no marker)"
      )
    return
  if not dot["visible"]:
    problems.append(
      f"{label}: dot {quad['id']} hidden while its layer shows (clause (p))"
    )
  _dot_geometry_problems(label, dump, face, quad, dot, problems)
  _dot_material_problems(label, quad, dot, problems)


def _dash_row_problems(label, dump, face, quad, line, problems):
  """One dotted-diagonal model against its row: the SAME centre formula as
  the dot, the row rect as scale, in front of the dot, unlit yellow."""
  if not line["hasGeometry"] or line["sourceName"] != "":
    problems.append(
      f"{label}: dash {quad['id']} source {line['sourceName']!r}/geometry "
      f"{line['hasGeometry']} != the shared line mesh (clause (p))"
    )
  lx, ly = item_center(quad["id"], dump)
  if not close(line["x"], lx, POSITION_TOL) or not close(line["y"], ly, POSITION_TOL):
    problems.append(
      f"{label}: dash {quad['id']} ({line['x']}, {line['y']}) != row centre "
      f"({lx}, {ly}) (clause (p))"
    )
    return
  if not close(line["sx"] * 100, quad["winW"], POSITION_TOL) or not close(
    line["sy"] * 100, quad["winH"], POSITION_TOL
  ):
    problems.append(
      f"{label}: dash {quad['id']} rect {line['sx'] * 100}x{line['sy'] * 100} != "
      f"row {quad['winW']}x{quad['winH']} — the X must reach the corners of the "
      "row the slab is built on (clause (p))"
    )
  ladder = (int(quad["order"]) + 1) * float(face["fittedGap"]) + EPSILON
  if not close(line["z"], ladder + DASH_Z, POSITION_TOL):
    problems.append(
      f"{label}: dash {quad['id']} z {line['z']} != ladder+{DASH_Z} "
      f"{ladder + DASH_Z} (clause (p))"
    )
  if line["lighting"] != "none" or normalize_live_color(line["color"]) != DASH_COLOR:
    problems.append(
      f"{label}: dash {quad['id']} {line['lighting']}/{line['color']!r} != "
      f"none/{DASH_COLOR} (clause (p))"
    )


def _dash_rows_problems(label, dump, face, by_id, problems):
  """Per row: dropped rows get no X, shown rows the full geometry and
  material contract."""
  for quad in face["quads"]:
    line = by_id.get(quad["id"])
    if line is None:
      problems.append(
        f"{label}: quad {quad['id']} has no dotted diagonals (clause (p))"
      )
      continue
    if not quad.get("showLayer"):
      if line["visible"]:
        problems.append(
          f"{label}: dashes visible on a dropped row {quad['id']} (clause (p))"
        )
      continue
    if not line["visible"]:
      problems.append(f"{label}: dashes hidden while {quad['id']} shows (clause (p))")
    _dash_row_problems(label, dump, face, quad, line, problems)


def dash_problems(dump, face, problems):
  """(p) the dotted diagonals: one model per row while the marker is on and
  the line mesh exists (no QtQuick3D.Helpers -> zero nodes, the dots alone
  still diagnose)."""
  lines = face.get("dashes")
  if lines is None:
    return  # pre-diagonal dumps (synthetic fixtures without the field)
  label = f"face {face['index']} (desktop {face['desktopNumber']})"
  want = bool(dump.get("markerRaw")) and bool(face["active"]) and bool(dump["layering"])
  # The mesh comes from the same Loader as the box: without Helpers there is
  # nothing to instance and zero nodes is the documented degradation.
  mesh_ready = int(dump.get("slabLoaderStatus", LOADER_NULL)) == LOADER_READY
  if not want or not mesh_ready:
    if lines:
      reason = "the diagnostic off" if not want else "no line mesh ready"
      problems.append(
        f"{label}: {len(lines)} dash nodes with {reason} (clause (m)/(p))"
      )
    return
  if len(lines) != len(face["quads"]):
    problems.append(
      f"{label}: {len(lines)} dashes != {len(face['quads'])} rows (clause (p))"
    )
  _dash_rows_problems(label, dump, face, {l["id"]: l for l in lines}, problems)


def marker_problems(dump, face, problems):
  """(p) the diagnostic dot (WindowLayerMarker): ZERO nodes unless the key is
  on; with it on, one dot per row at the row centre the slab itself uses
  (the same formula, never a second one), one unit in front of the ladder
  depth, MARKER_SIZE px, unlit, OPAQUE and red. Dropped rows get no dot."""
  dots = face.get("markers")
  if dots is None:
    return  # pre-marker dumps (synthetic fixtures without the field)
  label = f"face {face['index']} (desktop {face['desktopNumber']})"
  want = bool(dump.get("markerRaw")) and bool(face["active"]) and bool(dump["layering"])
  if not want:
    if dots:
      problems.append(
        f"{label}: {len(dots)} marker nodes with the diagnostic off — the key "
        "off (or the face inactive) instantiates ZERO dots (clause (p))"
      )
    return
  by_id = {d["id"]: d for d in dots}
  if len(dots) != len(face["quads"]):
    problems.append(
      f"{label}: {len(dots)} markers != {len(face['quads'])} rows (clause (p))"
    )
  for quad in face["quads"]:
    dot = by_id.get(quad["id"])
    if dot is None:
      problems.append(f"{label}: quad {quad['id']} has no diagnostic dot (clause (p))")
      continue
    _dot_row_problems(label, dump, face, quad, dot, problems)
