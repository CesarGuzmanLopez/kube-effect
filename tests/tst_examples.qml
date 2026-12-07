import QtTest 1.3
import "../package/contents/ui/constants.js" as C

// Included example models (contents/examples/): the ModelExample resolver
// (schema default Fox, textured and animated), the examplePath table and
// the override/fallback composition behind Interior.exampleSource. The QML
// binding itself needs the KWin scene and stays out of this pure suite; the
// composition test reproduces its selection logic on the pure pieces.
TestCase {
  name: "Examples"

  // The enum table mirrors main.xml (indexes 0..3, one binary .glb example
  // per model) and the schema default is Fox: KConfigXT supplies it when
  // the key is unset.
  function test_modelExample_enum_mirror() {
    compare(C.ModelExample.None, 0);
    compare(C.ModelExample.Melatonin, 1);
    compare(C.ModelExample.Clownfish, 2);
    compare(C.ModelExample.Fox, 3);
    compare(C.DEFAULT_MODEL_EXAMPLE, C.ModelExample.Fox);
  }

  function test_modelExample_valid_indexes_data() {
    return [
      { tag: "none", raw: C.ModelExample.None },
      { tag: "melatonin", raw: C.ModelExample.Melatonin },
      { tag: "clownfish", raw: C.ModelExample.Clownfish },
      { tag: "fox", raw: C.ModelExample.Fox }
    ];
  }
  function test_modelExample_valid_indexes(data) {
    compare(C.modelExample(data.raw), data.raw, data.tag);
  }

  // Unset/null and garbage answer the schema default (Fox), the
  // DEFAULT_* resolver pattern: a hand-edited kwinrc always lands on a
  // valid choice. stringIndex "1" (not "3") distinguishes rejection from
  // acceptance: a coerced "1" would answer Melatonin, not the default.
  // Out-of-range indexes (4, 7) answer the default too: a stored index
  // never conjures a wrong example.
  function test_modelExample_garbage_answers_default_data() {
    return [
      { tag: "null", raw: null },
      { tag: "undefined", raw: undefined },
      { tag: "empty", raw: "" },
      { tag: "whitespace", raw: "   " },
      { tag: "garbage", raw: "abc" },
      { tag: "stringIndex", raw: "1" },
      { tag: "aboveRange", raw: 4 },
      { tag: "farAboveRange", raw: 7 },
      { tag: "negative", raw: -1 },
      { tag: "nan", raw: NaN },
      { tag: "fraction", raw: 1.5 },
      { tag: "bool", raw: true },
      { tag: "object", raw: {} }
    ];
  }
  function test_modelExample_garbage_answers_default(data) {
    compare(C.modelExample(data.raw), C.ModelExample.Fox, data.tag);
  }

  function test_examplePath_table_data() {
    return [
      { tag: "none", index: C.ModelExample.None, path: "" },
      { tag: "melatonin", index: C.ModelExample.Melatonin, path: "examples/melatonin.glb" },
      { tag: "clownfish", index: C.ModelExample.Clownfish, path: "examples/clownfish.glb" },
      { tag: "fox", index: C.ModelExample.Fox, path: "examples/fox.glb" }
    ];
  }
  function test_examplePath_table(data) {
    compare(C.examplePath(data.index), data.path, data.tag);
  }

  function test_examplePath_garbage_is_empty_data() {
    return [
      { tag: "null", raw: null },
      { tag: "undefined", raw: undefined },
      { tag: "empty", raw: "" },
      { tag: "stringIndex", raw: "1" },
      { tag: "negative", raw: -1 },
      { tag: "aboveRange", raw: 4 },
      { tag: "farAboveRange", raw: 7 },
      { tag: "nan", raw: NaN },
      { tag: "fraction", raw: 1.5 },
      { tag: "bool", raw: true }
    ];
  }
  function test_examplePath_garbage_is_empty(data) {
    compare(C.examplePath(data.raw), "", data.tag);
  }

  // The selection Interior.exampleSource/modelSource performs, on the pure
  // pieces (the scene binding resolves "../" + path with Qt.resolvedUrl):
  // a picked example wins over the manual file; None answers an empty path
  // and the ModelFile filter stays in charge, so an empty example never
  // breaks the user's own model.
  function test_override_fallback_composition_data() {
    return [
      { tag: "noneKeepsManualFile", raw: C.ModelExample.None, file: "file:///home/u/model.glb", expected: "file:///home/u/model.glb" },
      { tag: "noneEmptyFile", raw: C.ModelExample.None, file: "", expected: "" },
      { tag: "noneRemoteFileDropped", raw: C.ModelExample.None, file: "https://example.invalid/m.glb", expected: "" },
      { tag: "pickedExampleWins", raw: C.ModelExample.Clownfish, file: "file:///home/u/model.glb", expected: "examples/clownfish.glb" },
      { tag: "unsetAnswersFox", raw: null, file: "file:///home/u/model.glb", expected: "examples/fox.glb" },
      { tag: "garbageAnswersFox", raw: "garbage", file: "", expected: "examples/fox.glb" }
    ];
  }
  function test_override_fallback_composition(data) {
    const resolved = C.modelExample(data.raw);
    const path = resolved === C.ModelExample.None ? "" : C.examplePath(resolved);
    const source = path.length > 0 ? path : C.modelSource(data.file);
    compare(source, data.expected, data.tag);
  }

  // Clean install (nothing saved): InteriorSource answers the schema
  // default Model and the example override feeds fox.glb, so the binding
  // chain behind Interior.modelActive is TRUE out of the box.
  function test_model_source_picks_example_data() {
    return [
      { tag: "nullBoth", sourceRaw: C.InteriorSource.Model, exampleRaw: null },
      { tag: "undefinedBoth", sourceRaw: C.InteriorSource.Model, exampleRaw: undefined },
      { tag: "garbageBoth", sourceRaw: C.InteriorSource.Model, exampleRaw: "garbage" }
    ];
  }
  // The source is pinned to Model here on purpose: the factory default is
  // Atlantis now, so the "example paints when Model is chosen" contract is
  // what this case proves.
  function test_model_source_picks_example(data) {
    const sourceResolved = C.interiorSource(data.sourceRaw);
    const path = C.examplePath(C.modelExample(data.exampleRaw));
    const modelSource = path.length > 0 ? path : C.modelSource("");
    compare(sourceResolved, C.InteriorSource.Model, data.tag);
    compare(path, "examples/fox.glb", data.tag);
    verify(modelSource.length > 0, data.tag);
  }
}