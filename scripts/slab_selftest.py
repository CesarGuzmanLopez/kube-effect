"""Synthetic rejection tests for the SLAB oracle (ADR-028 clauses h-q).

Split out of slab_contract.py so the oracle stays a readable module: every
historical regression is a tiny mutation of a synthetic dump, and the oracle
must reject it. The authoritative prose is doc/ARQUITECTURA.md section 2.4
and doc/ADR.md ADR-028.
"""

from slab_contract import (
  EPSILON,
  LOADER_ERROR,
  _boxed_fixture,
  _failed_factory,
  _formula_factory,
  _formula_frameless_factory,
  _frameless_factory,
  _marker_factory,
  _pending_factory,
  _shadow_factory,
  _validate_slab,
  decorate,
)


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
  # Unset thickness now means the SCHEMA default 0: no rim, exact flat
  # parity (the user's 2026-11-29 default). Stamp the dump flat and leave
  # the raw key absent so the resolver is the one that answers 0.
  unset = decorate(_boxed_fixture(), thickness=0)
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
  runtime = _formula_factory()
  problems = _validate_slab(runtime)
  if problems:
    failures.append(f"the runtime-formula (bb=off) dump was rejected: {problems}")
  runtime_fl = _formula_frameless_factory()
  problems = _validate_slab(runtime_fl)
  if problems:
    failures.append(f"the runtime-formula frameless dump was rejected: {problems}")
  marker = _marker_factory()
  problems = _validate_slab(marker)
  if problems:
    failures.append(f"the diagnostic-marker dump was rejected: {problems}")
  shadow = _shadow_factory()
  problems = _validate_slab(shadow)
  if problems:
    failures.append(f"the shadow-band (crop + box inset) dump was rejected: {problems}")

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
    "marker dot off the row centre",
    lambda d: d["faces"][0]["markers"][0].__setitem__(
      "x", d["faces"][0]["markers"][0]["x"] + 40
    ),
    _marker_factory,
  )
  expects_rejection(
    "marker dot not on the ladder",
    lambda d: d["faces"][0]["markers"][0].__setitem__("z", 999),
    _marker_factory,
  )
  expects_rejection(
    "marker nodes with the key off",
    lambda d: d.__setitem__("markerRaw", False),
    _marker_factory,
  )
  expects_rejection(
    "marker blended or lit (floats over real geometry)",
    lambda d: d["faces"][0]["markers"][0].__setitem__("alphaMode", "blend"),
    _marker_factory,
  )
  expects_rejection(
    "shadow band cropped the texture but left the box at the row rect",
    lambda d: (
      d.__setitem__("shadowRaw", 30),
      d["faces"][0]["quads"][0].__setitem__(
        "sx", d["faces"][0]["quads"][0]["winW"] / 100
      ),
      d["faces"][0]["quads"][0].__setitem__(
        "sy", d["faces"][0]["quads"][0]["winH"] / 100
      ),
    ),
    _formula_factory,
  )
  expects_rejection(
    "rim inset shrank the box but left the crop at the full rect",
    lambda d: (
      d.__setitem__("rimModeRaw", 1),
      d.__setitem__("rimPercentRaw", 50),
      d["faces"][0]["quads"][0].__setitem__("texScaleU", 1.0),
      d["faces"][0]["quads"][0].__setitem__("texPosU", 0.0),
    ),
    _formula_factory,
  )
  expects_rejection(
    "percent 0 collapsed the box to a point",
    lambda d: (
      d.__setitem__("rimModeRaw", 1),
      d.__setitem__("rimPercentRaw", 0),
      d["faces"][0]["quads"][0].__setitem__("sx", 0.0),
      d["faces"][0]["quads"][0].__setitem__("sy", 0.0),
    ),
    _formula_factory,
  )
  expects_rejection(
    "shadow band cropped a maximized (shadowless) window",
    lambda d: d["faces"][0]["quads"][0].__setitem__("winMax", 3),
    _shadow_factory,
  )
  expects_rejection(
    "negative shadow band cropped anyway (resolver skipped)",
    lambda d: d.__setitem__("shadowRaw", -50),
    _shadow_factory,
  )
  expects_rejection(
    "dashed diagonals on a different rect than the row",
    lambda d: d["faces"][0]["dashes"][0].__setitem__("sx", 1.0),
    _marker_factory,
  )
  expects_rejection(
    "dashed diagonals not reaching the row centre",
    lambda d: d["faces"][0]["dashes"][0].__setitem__("x", 999),
    _marker_factory,
  )
  expects_rejection(
    "dashed diagonals with the key off",
    lambda d: d.__setitem__("markerRaw", False),
    _marker_factory,
  )
  expects_rejection(
    "dashed diagonals without the line mesh (Helpers missing)",
    lambda d: d.__setitem__("slabLoaderStatus", LOADER_ERROR),
    _marker_factory,
  )
  expects_rejection(
    "sides left visible on a face facing away (bare-bar regression)",
    lambda d: d["faces"][0].__setitem__("facing", 0.0),
    boxed_dump,
  )
  expects_rejection(
    "depth collapse moved the front off the ladder",
    lambda d: (
      d["faces"][0].__setitem__("facing", 0.0),
      d["faces"][0].__setitem__("slabDepth", 0.0),
      d["faces"][0]["quads"][0].__setitem__("sz", 0.0),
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
  # The runtime path itself (field 2026-11-28): zero grabs, formula-driven.
  expects_rejection(
    "pending collapses the ladder",
    lambda d: d["faces"][0]["quads"][0].__setitem__("z", EPSILON),
    _pending_factory,
  )
  expects_rejection(
    "failed collapses the ladder",
    lambda d: d["faces"][0]["quads"][1].__setitem__("z", EPSILON),
    _failed_factory,
  )
  expects_rejection(
    "pending loses rank monotony (siblings pinned together)",
    lambda d: d["faces"][0]["quads"][1].__setitem__(
      "z", d["faces"][0]["quads"][0]["z"]
    ),
    _pending_factory,
  )
  expects_rejection(
    "grab invoked on the runtime path",
    lambda d: d["faces"][0]["quads"][0].__setitem__("measureCalls", 1),
    _formula_factory,
  )
  expects_rejection(
    "measured bbox leaking into the runtime (off) scenario",
    lambda d: d["faces"][0]["quads"][0].__setitem__(
      "bbox", {"x": 20, "y": 10, "w": 260, "h": 155}
    ),
    _formula_factory,
  )
  expects_rejection(
    "runtime crop ignoring the formula",
    lambda d: d["faces"][0]["quads"][0].__setitem__("texScaleU", 0.5),
    _formula_factory,
  )
  expects_rejection(
    "runtime box left on the item (formula ignored)",
    lambda d: d["faces"][0]["quads"][0].__setitem__(
      "sx", d["faces"][0]["quads"][0]["winW"] / 100
    ),
    _formula_factory,
  )
  return failures
