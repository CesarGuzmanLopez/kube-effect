/* SPDX-License-Identifier: CC0-1.0 */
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
}
