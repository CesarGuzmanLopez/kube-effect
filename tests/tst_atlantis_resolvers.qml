import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisConstants.js" as Atlantis

// Atlantis resolvers: pure JS, no KWin, no scene. Run with qmltestrunner.
TestCase {
  name: "AtlantisResolvers"

  function test_atlantis_fish_count_clamp() {
    compare(Atlantis.atlantisFishCount(1), 1);
    compare(Atlantis.atlantisFishCount(6), 6);
    compare(Atlantis.atlantisFishCount(24), 24);
    compare(Atlantis.atlantisFishCount(40), 40);
    compare(Atlantis.atlantisFishCount(41), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount(null), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount("garbage"), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.DEFAULT_ATLANTIS_FISH_COUNT, 10);
    compare(Atlantis.atlantisFishCount(undefined), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount("abc"), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount(0), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount(99), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
  }

  // Speed knob: 0..5 maps linearly onto the 0.25..2.5 multiplier band and
  // never saturates; garbage falls back to the schema default's multiplier.
  function test_atlantis_fish_speed_multiplier_map() {
    compare(typeof Atlantis.atlantisFishSpeed, "function");
    compare(Atlantis.atlantisFishSpeed(0), Atlantis.FISH_SPEED_MIN_MULTIPLIER);
    compare(Atlantis.atlantisFishSpeed(5), Atlantis.FISH_SPEED_MAX_MULTIPLIER);
    let prev = -1;
    for (let v = 0; v <= 5; v++) {
      const m = Atlantis.atlantisFishSpeed(v);
      compare(m > prev, true);
      prev = m;
    }
    compare(Atlantis.atlantisFishSpeed(null), Atlantis.atlantisFishSpeed(Atlantis.DEFAULT_ATLANTIS_FISH_SPEED));
    compare(Atlantis.atlantisFishSpeed("garbage"), Atlantis.atlantisFishSpeed(Atlantis.DEFAULT_ATLANTIS_FISH_SPEED));
  }

  function test_atlantis_water_level_clamp() {
    compare(Atlantis.atlantisWaterLevel(0), 0);
    compare(Atlantis.atlantisWaterLevel(100), 100);
    compare(Atlantis.atlantisWaterLevel(50), 50);
    compare(Atlantis.atlantisWaterLevel(null), Atlantis.DEFAULT_ATLANTIS_WATER_LEVEL);
    compare(Atlantis.atlantisWaterLevel(-5), Atlantis.DEFAULT_ATLANTIS_WATER_LEVEL);
    compare(Atlantis.atlantisWaterLevel(150), Atlantis.DEFAULT_ATLANTIS_WATER_LEVEL);
  }

  function test_atlantis_water_opacity_clamp() {
    compare(Atlantis.atlantisWaterOpacity(0), 0);
    compare(Atlantis.atlantisWaterOpacity(100), 100);
    compare(Atlantis.atlantisWaterOpacity(null), Atlantis.DEFAULT_ATLANTIS_WATER_OPACITY);
  }

  function test_atlantis_bools_default_true() {
    compare(Atlantis.atlantisWaterOn(false), false);
    compare(Atlantis.atlantisWaterOn(null), true);
    compare(Atlantis.atlantisWaterOn(undefined), true);
    compare(Atlantis.atlantisWaterOn(true), true);
    compare(Atlantis.atlantisFishOn(null), true);
    compare(Atlantis.atlantisFishOn(false), false);
    compare(Atlantis.atlantisSeabedOn(null), true);
    compare(Atlantis.atlantisSeabedOn(false), false);
    compare(Atlantis.atlantisBubblesOn(null), true);
    compare(Atlantis.atlantisBubblesOn(false), false);
    compare(Atlantis.atlantisBreachOn(null), true);
    compare(Atlantis.atlantisBreachOn(false), false);
    compare(Atlantis.atlantisBreachOn(true), true);
  }

  function test_atlantis_fish_size_clamp() {
    compare(Atlantis.atlantisFishSize(null), Atlantis.DEFAULT_ATLANTIS_FISH_SIZE);
    compare(Atlantis.atlantisFishSize(4), 4);
    compare(Atlantis.atlantisFishSize(60), 60);
    compare(Atlantis.atlantisFishSize(3), Atlantis.DEFAULT_ATLANTIS_FISH_SIZE);
    compare(Atlantis.atlantisFishSize(61), Atlantis.DEFAULT_ATLANTIS_FISH_SIZE);
    compare(Atlantis.atlantisFishSize("garbage"), Atlantis.DEFAULT_ATLANTIS_FISH_SIZE);
  }

  function test_atlantis_seed_toggle() {
    compare(typeof Atlantis.atlantisSeed, "function");
    compare(Atlantis.atlantisSeed(null), Atlantis.DEFAULT_ATLANTIS_SEED);
    compare(Atlantis.atlantisSeed(1), 1);
    compare(Atlantis.atlantisSeed(999999), 999999);
    compare(Atlantis.atlantisSeed(1000000), Atlantis.DEFAULT_ATLANTIS_SEED);
    compare(Atlantis.atlantisSeed(-1), Atlantis.DEFAULT_ATLANTIS_SEED);
    compare(Atlantis.atlantisSeed("garbage"), Atlantis.DEFAULT_ATLANTIS_SEED);
  }

  // Wave knobs: schema ranges, garbage -> schema default.
  function test_wave_knobs_clamp() {
    compare(Atlantis.atlantisWaveAmplitude(8), 8);
    compare(Atlantis.atlantisWaveAmplitude(0), 0);
    compare(Atlantis.atlantisWaveAmplitude(30), 30);
    compare(Atlantis.atlantisWaveAmplitude(31), Atlantis.DEFAULT_ATLANTIS_WAVE_AMPLITUDE);
    compare(Atlantis.atlantisWaveAmplitude(null), Atlantis.DEFAULT_ATLANTIS_WAVE_AMPLITUDE);
    compare(Atlantis.atlantisWaveSpeed(0), 0);
    compare(Atlantis.atlantisWaveSpeed(2), 2);
    compare(Atlantis.atlantisWaveSpeed(2.5), Atlantis.DEFAULT_ATLANTIS_WAVE_SPEED);
    compare(Atlantis.atlantisWaterQuality(0), 0);
    compare(Atlantis.atlantisWaterQuality(2), 2);
    compare(Atlantis.atlantisWaterQuality(3), Atlantis.DEFAULT_ATLANTIS_WATER_QUALITY);
    compare(Atlantis.atlantisWaterQuality(null), Atlantis.DEFAULT_ATLANTIS_WATER_QUALITY);
  }

  // Species pool: 9 distinct models, distinct per index. Every species
  // declares a non-empty swim rotation, an axis and an attack field
  // ("" = no attack); the contain-fit box is the shared FISH_BODY_ASPECT.
  function test_fish_pool_size_and_distinct() {
    compare(Atlantis.FISH_POOL.length, 9);
    const seen = {};
    for (let i = 0; i < 9; i++) {
      const e = Atlantis.fishPoolEntry(i);
      compare(typeof e.path, "string");
      compare(Array.isArray(e.clips), true);
      compare(e.clips.length >= 1, true);
      for (const c of e.clips) {
        compare(typeof c, "string");
        compare(c.length > 0, true);
        compare(c !== "Attack", true);
        compare(c !== "attack", true);
        compare(c.indexOf("turn_") !== 0, true);
      }
      compare(typeof e.attack, "string");
      compare(["Zp", "Zm", "Xp", "Xm"].indexOf(e.axis) >= 0, true);
      compare(typeof e.roll, "number");
      compare(typeof e.pitchOff, "number");
      compare(seen[e.path] === undefined, true);
      seen[e.path] = true;
    }
    compare(Atlantis.FISH_BODY_ASPECT > 1, true);
  }

  // Proximity attacks are disabled on purpose: the school crosses the
  // 1.2-body range constantly, so every swimmer spent its time striking.
  function test_fish_pool_attacks_disabled() {
    for (const e of Atlantis.FISH_POOL) {
      compare(e.attack, "");
    }
  }

  // Breaching is per species: the shark and both turtles never jump.
  function test_fish_pool_jump_gate() {
    const jump = {};
    for (const e of Atlantis.FISH_POOL) {
      jump[e.path] = e.jump === undefined ? true : e.jump;
    }
    compare(jump["examples/reef-shark.glb"], false);
    compare(jump["examples/sea-turtle.glb"], false);
    compare(jump["examples/sea-turtle-vuena.glb"], false);
    compare(jump["examples/clownfish.glb"], true);
    compare(jump["examples/clownfish-vuena.glb"], true);
    compare(jump["examples/reef-fish.glb"], true);
    compare(jump["examples/manta-ray.glb"], true);
    compare(jump["examples/seahorse.glb"], true);
  }

  // Skinned only where the asset has a skin; the three Vinish files do not.
  function test_fish_pool_skinned_flags() {
    const skinned = {};
    for (const e of Atlantis.FISH_POOL) {
      skinned[e.path] = e.skinned === true;
    }
    compare(skinned["examples/clownfish.glb"], false);
    compare(skinned["examples/seahorse.glb"], false);
    compare(skinned["examples/reef-fish-vinish.glb"], false);
    for (const path of ["examples/clownfish-vuena.glb", "examples/reef-fish.glb", "examples/reef-shark.glb", "examples/manta-ray.glb", "examples/sea-turtle.glb", "examples/sea-turtle-vuena.glb"]) {
      compare(skinned[path], true);
    }
  }

  // Measured orientation: the tevy reef-fish rolls 90 and faces -Z; the tevy
  // sea-turtle faces -Z; everything else faces +Z.
  function test_fish_pool_measured_orientation() {
    const axis = {};
    const roll = {};
    for (const e of Atlantis.FISH_POOL) {
      axis[e.path] = e.axis;
      roll[e.path] = e.roll;
    }
    // Both were measured again with fiducial spheres (+X red, +Z green) and a
    // top camera: nose toward +Z, dorsal up at identity -> Zp, roll 0.
    compare(axis["examples/reef-fish.glb"], "Zp");
    compare(roll["examples/reef-fish.glb"], 0);
    compare(axis["examples/sea-turtle.glb"], "Zp");
    compare(axis["examples/clownfish-vuena.glb"], "Zp");
    compare(axis["examples/reef-shark.glb"], "Zp");
    compare(axis["examples/manta-ray.glb"], "Zp");
    compare(axis["examples/sea-turtle-vuena.glb"], "Zp");
  }

  function test_fish_pool_entry_wrap_and_garbage() {
    const n = Atlantis.FISH_POOL.length;
    compare(Atlantis.fishPoolEntry(n).path, Atlantis.FISH_POOL[0].path);
    compare(Atlantis.fishPoolEntry(n + 1).path, Atlantis.FISH_POOL[1].path);
    compare(Atlantis.fishPoolEntry(null).path, Atlantis.FISH_POOL[0].path);
    compare(Atlantis.fishPoolEntry("garbage").path, Atlantis.FISH_POOL[0].path);
    compare(Atlantis.fishPoolEntry(-3).path, Atlantis.FISH_POOL[0].path);
  }

  // Volume gate: any closed solid with 3 OR MORE desktops paints; only the
  // flat sheet (1-2) stays hidden.
  function test_atlantis_volume_ok_data() {
    return [
      {
        tag: "zero",
        faceCount: 0,
        isSheet: true,
        ok: false
      },
      {
        tag: "one",
        faceCount: 1,
        isSheet: true,
        ok: false
      },
      {
        tag: "two",
        faceCount: 2,
        isSheet: true,
        ok: false
      },
      {
        tag: "three",
        faceCount: 3,
        isSheet: false,
        ok: true
      },
      {
        tag: "four",
        faceCount: 4,
        isSheet: false,
        ok: true
      },
      {
        tag: "five",
        faceCount: 5,
        isSheet: false,
        ok: true
      },
      {
        tag: "six",
        faceCount: 6,
        isSheet: false,
        ok: true
      },
      {
        tag: "twelve",
        faceCount: 12,
        isSheet: false,
        ok: true
      },
      {
        tag: "sheetFlag",
        faceCount: 6,
        isSheet: true,
        ok: false
      },
      {
        tag: "nullCount",
        faceCount: null,
        isSheet: false,
        ok: false
      },
      {
        tag: "undefinedCount",
        faceCount: undefined,
        isSheet: false,
        ok: false
      },
      {
        tag: "garbageCount",
        faceCount: "abc",
        isSheet: false,
        ok: false
      },
      {
        tag: "stringCount",
        faceCount: "4",
        isSheet: false,
        ok: false
      },
      {
        tag: "nanCount",
        faceCount: NaN,
        isSheet: false,
        ok: false
      }
    ];
  }

  function test_atlantis_volume_ok(data) {
    compare(Atlantis.atlantisVolumeOk(data.faceCount, data.isSheet), data.ok);
  }
}
