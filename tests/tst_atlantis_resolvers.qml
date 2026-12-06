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
    compare(Atlantis.atlantisFishCount(41), 10);
    compare(Atlantis.atlantisFishCount(null), 10);
    compare(Atlantis.atlantisFishCount("garbage"), 10);
    compare(Atlantis.atlantisFishCount(undefined), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount("abc"), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount(0), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount(99), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
  }

  function test_atlantis_fish_speed_default() {
    compare(typeof Atlantis.atlantisFishSpeed, "function");
    compare(Atlantis.atlantisFishSpeed(0), 0);
    compare(Atlantis.atlantisFishSpeed(null), Atlantis.DEFAULT_ATLANTIS_FISH_SPEED);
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

  function test_atlantis_bools_default_false() {
    compare(Atlantis.atlantisWaterOn(false), false);
    compare(Atlantis.atlantisWaterOn(null), false);
    compare(Atlantis.atlantisWaterOn(true), true);
    compare(Atlantis.atlantisFishOn(null), false);
    compare(Atlantis.atlantisSeabedOn(null), false);
    compare(Atlantis.atlantisBubblesOn(null), false);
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

  // Species pool: more species than the 24-fish cap, distinct per index.
  function test_fish_pool_size_and_distinct() {
    compare(Atlantis.FISH_POOL.length, 10);
    const seen = {};
    for (let i = 0; i < 10; i++) {
      const e = Atlantis.fishPoolEntry(i);
      compare(typeof e.path, "string");
      compare(typeof e.clip, "string");
      compare(e.clip.length > 0, true);
      compare(seen[e.path] === undefined, true);
      seen[e.path] = true;
    }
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
