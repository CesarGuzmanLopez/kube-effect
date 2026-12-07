import QtTest 1.3
import "../package/contents/ui/constants.js" as C

// Installation defaults through the pure constants.js layer: the mirror
// floor ships ON with FloorOpacity 0 (pure mirror, no mat), FloorSize 150
// and FloorDistance 120; Background ships Image, and an empty SkyBox answer
// is the cue for the included panorama (DEFAULT_PANORAMA_PATH, resolved by
// ScreenView.qml with Qt.resolvedUrl). The schema side of the defaults is
// check-schema.py's contract; the QML fallback itself needs the KWin scene
// and stays out of this pure suite.
TestCase {
  name: "Defaults"

  function test_floorOpacity_unset_is_pure_mirror_data() {
    return [
      { tag: "null", raw: null },
      { tag: "undefined", raw: undefined },
      { tag: "empty", raw: "" },
      { tag: "whitespace", raw: "   " },
      { tag: "garbage", raw: "abc" }
    ];
  }
  function test_floorOpacity_unset_is_pure_mirror(data) {
    compare(C.floorOpacity(data.raw), 0, data.tag);
  }

  function test_floorOpacity_explicit_values_data() {
    return [
      { tag: "zero", raw: 0, fraction: 0 },
      { tag: "formerDefault", raw: 60, fraction: 0.6 },
      { tag: "solidMat", raw: 100, fraction: 1 },
      { tag: "belowRange", raw: -5, fraction: 0 },
      { tag: "aboveRange", raw: 150, fraction: 1 },
      { tag: "string", raw: "25", fraction: 0.25 }
    ];
  }
  function test_floorOpacity_explicit_values(data) {
    compare(C.floorOpacity(data.raw), data.fraction, data.tag);
  }

  function test_floorDistance_default_data() {
    return [
      { tag: "null", raw: null },
      { tag: "undefined", raw: undefined },
      { tag: "empty", raw: "" },
      { tag: "whitespace", raw: "  " },
      { tag: "garbage", raw: "abc" }
    ];
  }
  function test_floorDistance_default(data) {
    compare(C.floorDistance(data.raw), 120, data.tag);
  }

  function test_floorSizePercent_default_data() {
    return [
      { tag: "null", raw: null },
      { tag: "undefined", raw: undefined },
      { tag: "empty", raw: "" },
      { tag: "whitespace", raw: "  " },
      { tag: "garbage", raw: "abc" }
    ];
  }
  function test_floorSizePercent_default(data) {
    compare(C.floorSizePercent(data.raw), 150, data.tag);
  }

  function test_floorReflect_only_explicit_false_drops_data() {
    return [
      { tag: "null", raw: null },
      { tag: "undefined", raw: undefined },
      { tag: "empty", raw: "" },
      { tag: "garbage", raw: "garbage" },
      { tag: "zero", raw: 0 },
      { tag: "nan", raw: NaN }
    ];
  }
  function test_floorReflect_only_explicit_false_drops(data) {
    compare(C.floorReflectWindows(data.raw), true, data.tag);
    compare(C.floorReflectInterior(data.raw), true, data.tag);
  }

  function test_floorReflect_explicit_flags_data() {
    return [
      { tag: "false", raw: false, expected: false },
      { tag: "true", raw: true, expected: true }
    ];
  }
  function test_floorReflect_explicit_flags(data) {
    compare(C.floorReflectWindows(data.raw), data.expected, data.tag);
    compare(C.floorReflectInterior(data.raw), data.expected, data.tag);
  }

  // Floor ships ON (DEFAULT_FLOOR true): only an explicit false turns the
  // mirror floor off, the floorReflectWindows pattern.
  function test_floor_default_is_on() {
    compare(C.DEFAULT_FLOOR, true);
  }

  function test_floorEnabled_only_explicit_false_drops_data() {
    return [
      { tag: "true", raw: true, expected: true },
      { tag: "undefined", raw: undefined, expected: true },
      { tag: "null", raw: null, expected: true },
      { tag: "stringYes", raw: "yes", expected: true },
      { tag: "false", raw: false, expected: false }
    ];
  }
  function test_floorEnabled_only_explicit_false_drops(data) {
    compare(C.floorEnabled(data.raw), data.expected, data.tag);
  }

  // InteriorSource ships Atlantis: a clean install paints the aquarium.
  // Garbage answers the schema default too, and every other source stays
  // reachable as an explicit choice.
  function test_interiorSource_default_is_atlantis() {
    compare(C.DEFAULT_INTERIOR_SOURCE, C.InteriorSource.Atlantis);
    compare(C.interiorSource(null), C.InteriorSource.Atlantis);
    compare(C.interiorSource(undefined), C.InteriorSource.Atlantis);
    compare(C.interiorSource("garbage"), C.InteriorSource.Atlantis);
    compare(C.interiorSource(C.InteriorSource.Off), C.InteriorSource.Off);
  }

  // The enum table mirrors main.xml, where Image (index 1) is the schema
  // default: KConfigXT supplies it when the key is unset.
  function test_background_enum_mirror() {
    compare(C.Background.Color, 0);
    compare(C.Background.Image, 1);
    compare(C.Background.Gradient, 2);
    compare(C.Background.Video, 3);
    compare(C.backgroundMode(C.Background.Image), C.Background.Image);
  }

  // Every valid enum value survives: Color (0) is falsy but a real mode that
  // paints a flat colour, not the included panorama.
  function test_background_mode_keeps_valid_values() {
    compare(C.backgroundMode(C.Background.Color), C.Background.Color);
    compare(C.backgroundMode(C.Background.Image), C.Background.Image);
    compare(C.backgroundMode(C.Background.Gradient), C.Background.Gradient);
    compare(C.backgroundMode(C.Background.Video), C.Background.Video);
    compare(C.backgroundMode(-1), C.Background.Image);
    compare(C.backgroundMode(1.5), C.Background.Image);
  }

  // The resolver's garbage fallback is Image, the schema default: a
  // hand-edited kwinrc paints the included panorama.
  function test_background_garbage_uses_schema_default() {
    compare(C.backgroundMode(null), C.Background.Image);
    compare(C.backgroundMode("1"), C.Background.Image);
    compare(C.backgroundMode(99), C.Background.Image);
  }

  function test_included_panorama_path() {
    compare(C.DEFAULT_PANORAMA_PATH, "../backgrounds/default-360.jpg");
  }

  // Local-only filter behind the fallback: an empty answer in Image mode is
  // exactly what makes ScreenView paint the included panorama.
  function test_backgroundImageSource_local_only_data() {
    return [
      { tag: "fileUrl", raw: "file:///home/u/pano.jpg", expected: "file:///home/u/pano.jpg" },
      { tag: "bareAbsolute", raw: "/home/u/pano.jpg", expected: "/home/u/pano.jpg" },
      { tag: "imageProvider", raw: "image://theme/pano", expected: "image://theme/pano" },
      { tag: "empty", raw: "", expected: "" },
      { tag: "null", raw: null, expected: "" },
      { tag: "undefined", raw: undefined, expected: "" },
      { tag: "https", raw: "https://example.invalid/pano.jpg", expected: "" },
      { tag: "http", raw: "http://example.invalid/pano.jpg", expected: "" },
      { tag: "ftp", raw: "ftp://host/pano.jpg", expected: "" },
      { tag: "relative", raw: "pano.jpg", expected: "" },
      { tag: "dotdot", raw: "../pano.jpg", expected: "" },
      { tag: "dotdotSegment", raw: "file:///tmp/../pano.jpg", expected: "" }
    ];
  }
  function test_backgroundImageSource_local_only(data) {
    compare(C.backgroundImageSource(data.raw), data.expected, data.tag);
  }

  // CubeFaceDisplacement ships 0: faces glued together (virgin-cube
  // parity). The schema side of the default is check-schema.py's contract.
  // Faces ship 10 px apart: a visible separation between desktops out of the
  // box (0 was the virgin-cube look).
  function test_cubeFaceDisplacement_default_is_ten() {
    compare(C.DEFAULT_CUBE_FACE_DISPLACEMENT, 10);
  }

  // The floor-mirror cap copy fades with ONE composition (FloorMirror.qml):
  // the cap's resolved opacity times the mirror's strength from FloorIOR.
  // Both factors stay 0..1, so the product never outshines either; the
  // installation defaults (CapTopOpacity 80, FloorIOR 1.5) answer 0.8*0.25.
  function test_mirror_cap_fade_data() {
    return [
      { tag: "defaults", cap: 80, ior: 1.5, expected: 0.2 },
      { tag: "airNoReflection", cap: 80, ior: 1.0, expected: 0 },
      { tag: "diamondSolidCap", cap: 100, ior: 3.0, expected: 1 },
      { tag: "invisibleCap", cap: 0, ior: 2.0, expected: 0 },
      { tag: "garbageInputs", cap: "abc", ior: "abc", expected: 0.2 }
    ];
  }
  function test_mirror_cap_fade(data) {
    const fade = C.capOpacity(data.cap) * C.floorStrength(C.floorIor(data.ior));
    fuzzyCompare(fade, data.expected, 1e-9, data.tag);
    verify(fade >= 0 && fade <= 1, data.tag);
  }
}
