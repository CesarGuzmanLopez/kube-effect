/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./camera.js" as CameraMod
.import "./background.js" as BackgroundMod
.import "./interior.js" as InteriorMod

// Preset (main.xml order): None/Custom answer the manual KCM values; the five
// factory presets overlay eight solid keys (Shape, gap, zoom, caps, background,
// interior, floor) at runtime. Values are the stored kwinrc indexes.
const Preset = {
  None: 0,
  Classic: 1,
  Glued: 2,
  Cylinder: 3,
  Atlantis: 4,
  Snow: 5,
  Custom: 6
};

const DEFAULT_PRESET = Preset.None;
// PresetName: empty = no user preset. The KCM only stores the name; the file
// lives under ${XDG_DATA_HOME}/kwin/effects/kube-effect/presets/<name>.json.
const DEFAULT_PRESET_NAME = "";

// Classic, glued cube, drum, aquarium and snow globe. The snow globe keeps
// both spherical caps ON: they close the reserved polar area and each side
// paints its own Caps-tab background (the preset never picks one).
function presetTable(value) {
  if (value === Preset.Classic) {
    return {
      Shape: CameraMod.Shape.Polygon,
      CubeFaceDisplacement: 10,
      DistanceFactor: 1.75,
      CapTop: true,
      CapBottom: true,
      Background: BackgroundMod.Background.Image,
      InteriorSource: InteriorMod.InteriorSource.Off,
      Floor: false
    };
  }
  if (value === Preset.Glued) {
    return {
      Shape: CameraMod.Shape.Polygon,
      CubeFaceDisplacement: 0,
      DistanceFactor: 1.75,
      CapTop: true,
      CapBottom: true,
      Background: BackgroundMod.Background.Image,
      InteriorSource: InteriorMod.InteriorSource.Atlantis,
      Floor: true
    };
  }
  if (value === Preset.Cylinder) {
    return {
      Shape: CameraMod.Shape.Cylinder,
      CubeFaceDisplacement: 10,
      DistanceFactor: 1.75,
      CapTop: true,
      CapBottom: true,
      Background: BackgroundMod.Background.Image,
      InteriorSource: InteriorMod.InteriorSource.Atlantis,
      Floor: true
    };
  }
  if (value === Preset.Atlantis) {
    return {
      Shape: CameraMod.Shape.Cylinder,
      CubeFaceDisplacement: 0,
      DistanceFactor: 1.5,
      CapTop: false,
      CapBottom: false,
      Background: BackgroundMod.Background.Image,
      InteriorSource: InteriorMod.InteriorSource.Atlantis,
      Floor: true
    };
  }
  if (value === Preset.Snow) {
    return {
      Shape: CameraMod.Shape.Globe,
      CubeFaceDisplacement: 0,
      DistanceFactor: 1.5,
      CapTop: true,
      CapBottom: true,
      Background: BackgroundMod.Background.Color,
      InteriorSource: InteriorMod.InteriorSource.Christmas,
      Floor: true
    };
  }
  return null;
}

// Overlay pick: the factory value wins when the preset sets this key,
// otherwise the manual KCM value passes through untouched.
function presetPick(preset, key, raw) {
  // kwinrc can hold a hand-edited string: coerce before matching.
  const table = presetTable(Number(preset));
  if (table === null) {
    return raw;
  }
  const value = table[key];
  return value === undefined ? raw : value;
}

// --- user presets -----------------------------------------------------------
// One JSON file per name under ${XDG_DATA_HOME}/kwin/effects/kube-effect/
// presets. Contract: the eight core overlay keys below are the required
// overlay (old 8-key files stay valid and factory presets keep exactly those
// eight keys), and any subset of the optional extended keys may be present.
// Values are numeric/bool (enums as their kwinrc index). Unknown keys are
// ignored and a missing/garbage value is dropped so the factory/manual layer
// answers it; numbers are left raw for the existing resolvers to clamp after
// resolvePreset. The script scripts/kube-preset.sh writes and validates them;
// the effect only reads.
const USER_PRESET_KEYS = ["Shape", "CubeFaceDisplacement", "DistanceFactor", "CapTop", "CapBottom", "Background", "InteriorSource", "Floor"];
const USER_PRESET_REQUIRED_KEYS = USER_PRESET_KEYS;
const USER_PRESET_OPTIONAL_KEYS = ["Transition", "Fisheye", "BackgroundSpin", "DesktopLabels", "DesktopLabelPosition", "DesktopLabelSize", "DesktopLabelOpacity", "UnfoldOnOpen", "SnowOverlay", "SnowOverlayAmount", "ReflectHull", "WindowWobble", "WindowDragMove", "WallMode", "DragInertia", "WheelRotate", "MultiScreen"];
const USER_PRESET_NUMBERS = ["Shape", "CubeFaceDisplacement", "DistanceFactor", "Background", "InteriorSource", "Transition", "BackgroundSpin", "DesktopLabelPosition", "DesktopLabelSize", "DesktopLabelOpacity", "SnowOverlayAmount"];
const USER_PRESET_BOOLS = ["CapTop", "CapBottom", "Floor", "Fisheye", "DesktopLabels", "UnfoldOnOpen", "SnowOverlay", "ReflectHull", "WindowWobble", "WindowDragMove", "WallMode", "DragInertia", "WheelRotate", "MultiScreen"];
const USER_PRESET_OPTIONAL_NUMBERS = ["Transition", "BackgroundSpin", "DesktopLabelPosition", "DesktopLabelSize", "DesktopLabelOpacity", "SnowOverlayAmount"];
const USER_PRESET_OPTIONAL_BOOLS = ["Fisheye", "DesktopLabels", "UnfoldOnOpen", "SnowOverlay", "ReflectHull", "WindowWobble", "WindowDragMove", "WallMode", "DragInertia", "WheelRotate", "MultiScreen"];
// A preset is a handful of keys: anything bigger is not one.
const USER_PRESET_MAX_BYTES = 65536;

// A user preset is a file NAME, never a path: a hand-edited kwinrc must not
// escape the presets folder. Spaces and non-ASCII letters are fine (the
// script sanitizes what it creates).
function userPresetName(raw) {
  if (typeof raw !== "string") {
    return "";
  }
  const name = raw.trim();
  if (name.length === 0 || name.length > 128) {
    return "";
  }
  if (name.startsWith(".") || name.includes("..")) {
    return "";
  }
  if (name.includes("/") || name.includes("\\")) {
    return "";
  }
  return name;
}

// JSON numbers may arrive as strings after a hand edit: accept both.
function userPresetNumber(value) {
  if (typeof value === "number") {
    return Number.isFinite(value) ? value : null;
  }
  if (typeof value === "string") {
    const text = value.trim();
    if (text.length === 0) {
      return null;
    }
    const parsed = Number(text);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

function userPresetBool(value) {
  if (value === true || value === false) {
    return value;
  }
  if (value === 1 || value === 0) {
    return value === 1;
  }
  if (typeof value === "string") {
    const text = value.trim().toLowerCase();
    if (text === "true" || text === "1") {
      return true;
    }
    if (text === "false" || text === "0") {
      return false;
    }
  }
  return null;
}

// Defensive read of one preset file: only the known core+optional keys
// survive (an unknown one can never reach the scene), a missing or garbage key
// is DROPPED so the factory/manual layer answers it, and the numbers are left
// raw for the existing resolvers to clamp after resolvePreset. Returns
// {ok, values, error}.
function parseUserPreset(text) {
  if (typeof text !== "string" || text.trim().length === 0) {
    return { ok: false, values: null, error: "empty file" };
  }
  if (text.length > USER_PRESET_MAX_BYTES) {
    return { ok: false, values: null, error: "file larger than " + USER_PRESET_MAX_BYTES + " bytes" };
  }
  let data = null;
  try {
    data = JSON.parse(text);
  } catch (error) {
    return { ok: false, values: null, error: "invalid JSON (" + String(error) + ")" };
  }
  if (data === null || typeof data !== "object" || Array.isArray(data)) {
    return { ok: false, values: null, error: "the top level must be a JSON object" };
  }
  const values = {};
  const knownKeys = USER_PRESET_KEYS.concat(USER_PRESET_OPTIONAL_KEYS);
  for (const key of knownKeys) {
    const raw = data[key];
    if (raw === undefined) {
      continue;
    }
    let parsed = null;
    if (USER_PRESET_NUMBERS.includes(key)) {
      parsed = userPresetNumber(raw);
    } else if (USER_PRESET_BOOLS.includes(key)) {
      parsed = userPresetBool(raw);
    }
    if (parsed !== null) {
      values[key] = parsed;
    }
  }
  return { ok: true, values: values, error: "" };
}

// Layering: a key from the user file wins, then the factory preset table,
// then the manual KCM value. userValues may be null (no file) or partial.
// Factory tables only set the eight core keys, so an optional key resolves
// user > manual (presetPick passes the manual value through untouched).
function resolvePreset(userValues, factoryPreset, key, raw) {
  if (userValues !== null && userValues !== undefined) {
    const value = userValues[key];
    if (value !== undefined) {
      return value;
    }
  }
  return presetPick(factoryPreset, key, raw);
}
