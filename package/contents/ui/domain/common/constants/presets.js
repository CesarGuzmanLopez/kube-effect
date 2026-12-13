/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/
.import "./camera.js" as CameraMod
.import "./background.js" as BackgroundMod
.import "./interior.js" as InteriorMod

// Preset (main.xml order): one-click factory setups. None/Custom answer
// the manual KCM values; the five factory presets overlay eight solid keys
// (Shape, gap, zoom, caps, background, interior, floor) at runtime. Enum
// values are the stored kwinrc indexes, so they reuse the source tables.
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

// Virgin cube, glued cube, drum, aquarium and snow globe. The snow globe
// keeps both spherical caps ON: they close the reserved polar area and each
// side paints its own Caps-tab background (the preset never picks one); gap 0
// glues faces together.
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
