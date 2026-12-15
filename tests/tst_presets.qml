/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/constants/core.js" as Constants

TestCase {
  name: "Presets"

  function test_every_factory_preset_has_the_complete_overlay() {
    const expected = [
      [Constants.Preset.Classic, Constants.Shape.Polygon, 10, 1.75, true, true, Constants.Background.Image, Constants.InteriorSource.Off, false],
      [Constants.Preset.Glued, Constants.Shape.Polygon, 0, 1.75, true, true, Constants.Background.Image, Constants.InteriorSource.Atlantis, true],
      [Constants.Preset.Cylinder, Constants.Shape.Cylinder, 10, 1.75, true, true, Constants.Background.Image, Constants.InteriorSource.Atlantis, true],
      [Constants.Preset.Atlantis, Constants.Shape.Cylinder, 0, 1.5, false, false, Constants.Background.Image, Constants.InteriorSource.Atlantis, true],
      [Constants.Preset.Snow, Constants.Shape.Globe, 0, 1.5, true, true, Constants.Background.Color, Constants.InteriorSource.Christmas, true]
    ];
    for (let i = 0; i < expected.length; ++i) {
      const row = expected[i];
      const table = Constants.presetTable(row[0]);
      compare(table.Shape, row[1]);
      compare(table.CubeFaceDisplacement, row[2]);
      compare(table.DistanceFactor, row[3]);
      compare(table.CapTop, row[4]);
      compare(table.CapBottom, row[5]);
      compare(table.Background, row[6]);
      compare(table.InteriorSource, row[7]);
      compare(table.Floor, row[8]);
    }
  }

  function test_none_and_custom_passthrough_and_garbage_is_raw() {
    const raw = {value: "manual"};
    compare(Constants.presetTable(Constants.Preset.None), null);
    compare(Constants.presetTable(Constants.Preset.Custom), null);
    compare(Constants.presetPick(Constants.Preset.None, "Shape", raw), raw);
    compare(Constants.presetPick(Constants.Preset.Custom, "Floor", raw), raw);
    compare(Constants.presetPick("garbage", "Shape", raw), raw);
    compare(Constants.presetPick(99, "Shape", raw), raw);
  }

  function test_every_preset_value_resolves_and_uses_valid_enums() {
    const documented = ["Shape", "CubeFaceDisplacement", "DistanceFactor", "CapTop", "CapBottom", "Background", "InteriorSource", "Floor"];
    const factory = [Constants.Preset.Classic, Constants.Preset.Glued, Constants.Preset.Cylinder, Constants.Preset.Atlantis, Constants.Preset.Snow];
    // Every declared Preset value answers either the passthrough (None and
    // Custom) or a complete eight-key table; nothing returns a partial one.
    for (let value = Constants.Preset.None; value <= Constants.Preset.Custom; ++value) {
      const table = Constants.presetTable(value);
      if (factory.indexOf(value) < 0) {
        compare(table, null, "preset " + value);
        continue;
      }
      compare(Object.keys(table).length, documented.length, "preset " + value);
      for (const key of documented)
        verify(Object.prototype.hasOwnProperty.call(table, key), key + " in preset " + value);
    }
    // Every overlay value is a real member of its enum table.
    for (const value of factory) {
      const table = Constants.presetTable(value);
      verify(Object.values(Constants.Shape).indexOf(table.Shape) >= 0);
      verify(Object.values(Constants.Background).indexOf(table.Background) >= 0);
      verify(Object.values(Constants.InteriorSource).indexOf(table.InteriorSource) >= 0);
      compare(typeof table.CubeFaceDisplacement, "number");
      compare(typeof table.DistanceFactor, "number");
      compare(typeof table.CapTop, "boolean");
      compare(typeof table.CapBottom, "boolean");
      compare(typeof table.Floor, "boolean");
    }
  }

  function test_user_preset_parse_accepts_a_complete_file() {
    const text = '{"Shape": 2, "CubeFaceDisplacement": 5, "DistanceFactor": 1.6, "CapTop": false, "CapBottom": true, "Background": 0, "InteriorSource": 4, "Floor": true}';
    const parsed = Constants.parseUserPreset(text);
    verify(parsed.ok);
    compare(parsed.error, "");
    compare(parsed.values.Shape, 2);
    compare(parsed.values.CubeFaceDisplacement, 5);
    compare(parsed.values.DistanceFactor, 1.6);
    compare(parsed.values.CapTop, false);
    compare(parsed.values.CapBottom, true);
    compare(parsed.values.Background, 0);
    compare(parsed.values.InteriorSource, 4);
    compare(parsed.values.Floor, true);
    compare(Object.keys(parsed.values).length, Constants.USER_PRESET_KEYS.length);
  }

  function test_user_preset_missing_unknown_and_garbage_keys() {
    // A missing key is simply absent: the factory/manual layer answers it.
    const partial = Constants.parseUserPreset('{"Shape": 1, "Nope": 5}');
    verify(partial.ok);
    compare(partial.values.Shape, 1);
    compare(partial.values.Floor, undefined);
    compare(partial.values.Nope, undefined);
    // Garbage numbers drop; numeric strings coerce; bools accept 0/1 and text.
    const coerced = Constants.parseUserPreset('{"Shape": "3", "DistanceFactor": "abc", "CapTop": 0, "Floor": "true"}');
    verify(coerced.ok);
    compare(coerced.values.Shape, 3);
    compare(coerced.values.DistanceFactor, undefined);
    compare(coerced.values.CapTop, false);
    compare(coerced.values.Floor, true);
  }

  function test_user_preset_broken_files_fall_back() {
    const broken = ["", "   ", "{", "[]", "null", '"Shape"', "42"];
    for (let i = 0; i < broken.length; ++i) {
      const parsed = Constants.parseUserPreset(broken[i]);
      verify(!parsed.ok, broken[i]);
      compare(parsed.values, null, broken[i]);
      verify(parsed.error.length > 0, broken[i]);
    }
  }

  function test_resolve_preset_layers_user_then_factory_then_manual() {
    const manual = "manual";
    compare(Constants.resolvePreset(null, Constants.Preset.None, "Shape", manual), manual);
    compare(Constants.resolvePreset({}, Constants.Preset.None, "Shape", manual), manual);
    compare(Constants.resolvePreset({}, Constants.Preset.Classic, "Shape", manual), Constants.Shape.Polygon);
    // A user value wins over both; a missing user key leaves the factory.
    const user = { Shape: Constants.Shape.Globe, Floor: false };
    compare(Constants.resolvePreset(user, Constants.Preset.Classic, "Shape", manual), Constants.Shape.Globe);
    compare(Constants.resolvePreset(user, Constants.Preset.Classic, "Floor", manual), false);
    compare(Constants.resolvePreset(user, Constants.Preset.Classic, "DistanceFactor", manual), 1.75);
    compare(Constants.resolvePreset(user, Constants.Preset.None, "DistanceFactor", manual), manual);
    // Numbers still go through the enum/range resolvers at the call site.
    compare(Constants.shape(Constants.resolvePreset({ Shape: 99 }, Constants.Preset.None, "Shape", manual)), Constants.Shape.Polygon);
    compare(Constants.distanceFactor(Constants.resolvePreset({ DistanceFactor: 99 }, Constants.Preset.None, "DistanceFactor", 1)), 5);
  }

  function test_empty_user_name_means_factory_only() {
    compare(Constants.userPresetName(""), "");
    // No user file: the factory preset answers, exactly as before PresetName.
    compare(Constants.resolvePreset(null, Constants.Preset.Snow, "InteriorSource", Constants.InteriorSource.Off), Constants.InteriorSource.Christmas);
    compare(Constants.resolvePreset(null, Constants.Preset.Snow, "Shape", Constants.Shape.Polygon), Constants.Shape.Globe);
  }

  function test_user_preset_names_never_escape_the_folder() {
    compare(Constants.userPresetName("Navidad 2026"), "Navidad 2026");
    compare(Constants.userPresetName("  Nieva ñ  "), "Nieva ñ");
    const invalid = ["", "   ", ".", "..", "../evil", "a/b", "a\\b", ".hidden", new Array(130).join("x")];
    for (let i = 0; i < invalid.length; ++i)
      compare(Constants.userPresetName(invalid[i]), "", invalid[i]);
    compare(Constants.userPresetName(null), "");
    compare(Constants.userPresetName(7), "");
  }

  function test_factory_overlay_contains_only_schema_keys() {
    const schemaKeys = ["Shape", "CubeFaceDisplacement", "DistanceFactor", "CapTop", "CapBottom", "Background", "InteriorSource", "Floor"];
    const factory = [Constants.Preset.Classic, Constants.Preset.Glued, Constants.Preset.Cylinder, Constants.Preset.Atlantis, Constants.Preset.Snow];
    for (let i = 0; i < factory.length; ++i) {
      const table = Constants.presetTable(factory[i]);
      const keys = Object.keys(table);
      for (let j = 0; j < keys.length; ++j)
        verify(schemaKeys.indexOf(keys[j]) >= 0, keys[j]);
      compare(keys.length, schemaKeys.length);
    }
  }

  // Extended preset contract: the eight core keys stay required by the
  // script/overlay and old 8-key files resolve exactly as before; the
  // optional extended keys are accepted as any subset, typed (numbers/bools),
  // dropped when garbage and ignored when unknown.
  function test_legacy_core_only_file_still_resolves() {
    const legacy = '{"Shape": 0, "CubeFaceDisplacement": 10, "DistanceFactor": 1.75, "CapTop": true, "CapBottom": true, "Background": 1, "InteriorSource": 0, "Floor": false}';
    const parsed = Constants.parseUserPreset(legacy);
    verify(parsed.ok);
    compare(parsed.error, "");
    for (const key of Constants.USER_PRESET_KEYS)
      verify(parsed.values[key] !== undefined, key);
    compare(parsed.values.Transition, undefined);
    compare(parsed.values.Fisheye, undefined);
    compare(Constants.resolvePreset(parsed.values, Constants.Preset.None, "Shape", 3), 0);
    compare(Constants.resolvePreset(parsed.values, Constants.Preset.None, "Floor", true), false);
    // A factory preset still answers an optional key with the manual value.
    compare(Constants.resolvePreset(parsed.values, Constants.Preset.Classic, "BackgroundSpin", 0.4), 0.4);
  }

  function test_optional_extended_keys_parse_all_types() {
    const text = '{"Shape": 1, "Transition": 5, "Fisheye": true, "BackgroundSpin": "0.5", "DesktopLabels": false, "DesktopLabelPosition": 2, "DesktopLabelSize": 140, "DesktopLabelOpacity": 80, "UnfoldOnOpen": true, "SnowOverlay": 1, "SnowOverlayAmount": 220, "ReflectHull": true, "WindowWobble": 0, "WindowDragMove": "true", "WallMode": false, "DragInertia": false, "WheelRotate": true, "MultiScreen": 1}';
    const parsed = Constants.parseUserPreset(text);
    verify(parsed.ok);
    compare(parsed.values.Transition, Constants.Transition.Zoom);
    compare(parsed.values.Fisheye, true);
    compare(parsed.values.BackgroundSpin, 0.5);
    compare(parsed.values.DesktopLabels, false);
    compare(parsed.values.DesktopLabelPosition, 2);
    compare(parsed.values.DesktopLabelSize, 140);
    compare(parsed.values.DesktopLabelOpacity, 80);
    compare(parsed.values.UnfoldOnOpen, true);
    compare(parsed.values.SnowOverlay, true);
    compare(parsed.values.SnowOverlayAmount, 220);
    compare(parsed.values.ReflectHull, true);
    compare(parsed.values.WindowWobble, false);
    compare(parsed.values.WindowDragMove, true);
    compare(parsed.values.WallMode, false);
    compare(parsed.values.DragInertia, false);
    compare(parsed.values.WheelRotate, true);
    compare(parsed.values.MultiScreen, true);
    compare(Object.keys(parsed.values).length, 18);
  }

  function test_invalid_optional_types_and_unknown_keys_are_rejected() {
    const parsed = Constants.parseUserPreset('{"Transition": "garbage", "Fisheye": "yes", "BackgroundSpin": "nan", "DesktopLabels": 7, "SnowOverlayAmount": [], "WallMode": {}, "UnknownKey": 12, "UnknownBool": true}');
    verify(parsed.ok);
    compare(parsed.values.Transition, undefined);
    compare(parsed.values.Fisheye, undefined);
    compare(parsed.values.BackgroundSpin, undefined);
    compare(parsed.values.DesktopLabels, undefined);
    compare(parsed.values.SnowOverlayAmount, undefined);
    compare(parsed.values.WallMode, undefined);
    compare(parsed.values.UnknownKey, undefined);
    compare(parsed.values.UnknownBool, undefined);
    compare(Object.keys(parsed.values).length, 0);
  }

  function test_resolve_preset_optional_precedence_and_validation() {
    const user = { Transition: Constants.Transition.Zoom, Fisheye: true, BackgroundSpin: 99, DesktopLabelPosition: 1, WallMode: true };
    // User wins over the manual value; the factory table has no extras.
    compare(Constants.resolvePreset(user, Constants.Preset.Classic, "Transition", Constants.Transition.Glide), Constants.Transition.Zoom);
    compare(Constants.resolvePreset(user, Constants.Preset.Classic, "Fisheye", false), true);
    compare(Constants.resolvePreset(user, Constants.Preset.Classic, "WallMode", false), true);
    compare(Constants.resolvePreset({}, Constants.Preset.Classic, "Transition", Constants.Transition.Glide), Constants.Transition.Glide);
    // A missing user extra falls through to the manual value.
    compare(Constants.resolvePreset(user, Constants.Preset.None, "WheelRotate", false), false);
    // Resolved values still run through each module's resolver afterwards.
    compare(Constants.backgroundSpin(Constants.resolvePreset(user, Constants.Preset.None, "BackgroundSpin", 0.15)), 5);
    compare(Constants.transition(Constants.resolvePreset({ Transition: 99 }, Constants.Preset.None, "Transition", 0)), Constants.Transition.Glide);
    compare(Constants.desktopLabelPosition(Constants.resolvePreset(user, Constants.Preset.None, "DesktopLabelPosition", 0)), Constants.DesktopLabelPosition.Center);
    compare(Constants.flag(Constants.resolvePreset({ Fisheye: "bad" }, Constants.Preset.None, "Fisheye", true), Constants.DEFAULT_FISHEYE), false);
    const parsedBad = Constants.parseUserPreset('{"Fisheye": "bad"}');
    verify(parsedBad.ok);
    compare(Constants.flag(Constants.resolvePreset(parsedBad.values, Constants.Preset.None, "Fisheye", true), Constants.DEFAULT_FISHEYE), true);
  }

  function test_optional_key_lists_match_contract() {
    const expected = ["Transition", "Fisheye", "BackgroundSpin", "DesktopLabels", "DesktopLabelPosition", "DesktopLabelSize", "DesktopLabelOpacity", "UnfoldOnOpen", "SnowOverlay", "SnowOverlayAmount", "ReflectHull", "WindowWobble", "WindowDragMove", "WallMode", "DragInertia", "WheelRotate", "MultiScreen"];
    compare(Constants.USER_PRESET_OPTIONAL_KEYS, expected);
    compare(Constants.USER_PRESET_REQUIRED_KEYS, Constants.USER_PRESET_KEYS);
    for (const key of Constants.USER_PRESET_OPTIONAL_KEYS) {
      const numeric = Constants.USER_PRESET_OPTIONAL_NUMBERS.indexOf(key) >= 0;
      const boolean = Constants.USER_PRESET_OPTIONAL_BOOLS.indexOf(key) >= 0;
      verify(numeric !== boolean, key);
      compare(Constants.USER_PRESET_NUMBERS.indexOf(key) >= 0, numeric, key);
      compare(Constants.USER_PRESET_BOOLS.indexOf(key) >= 0, boolean, key);
    }
  }
}
