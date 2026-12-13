/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisConstants.js" as Atlantis

TestCase {
  name: "AtlantisConstants"

  function test_spin_speed_and_disturbance() {
    const half = Math.sin(Math.PI / 4);
    compare(Atlantis.spinSpeedDeg([1, 0, 0, 0], [Math.cos(Math.PI / 4), 0, half, 0], 1000), 90);
    compare(Atlantis.spinSpeedDeg(null, null, 16), 0);
    compare(Atlantis.spinDisturbance(70), 0);
    verify(Atlantis.spinDisturbance(100) > 0);
    compare(Atlantis.spinDisturbance(260), 1);
    compare(Atlantis.spinDisturbance(9999), 1);
  }

  function test_volume_gate_and_resolvers() {
    // Cube.volumeClosed is the single source: the sheet and the 1-2 desktop
    // star answer false, every closed solid true.
    compare(Atlantis.atlantisVolumeOk(true), true);
    compare(Atlantis.atlantisVolumeOk(false), false);
    compare(Atlantis.atlantisVolumeOk(undefined), false);
    compare(Atlantis.atlantisVolumeOk(1), false);
    compare(Atlantis.atlantisFishCount(1), 1);
    compare(Atlantis.atlantisFishCount(0), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishCount(41), Atlantis.DEFAULT_ATLANTIS_FISH_COUNT);
    compare(Atlantis.atlantisFishSpeed(0), 0.25);
    compare(Atlantis.atlantisFishSpeed(5), 2.5);
    compare(Atlantis.atlantisFishSize(-1), Atlantis.DEFAULT_ATLANTIS_FISH_SIZE);
  }

  function test_pool_entries_are_runtime_models() {
    compare(Atlantis.FISH_POOL.length, 9);
    for (const fish of Atlantis.FISH_POOL) {
      verify(fish.path.indexOf("examples/") === 0);
      verify(fish.clips.length > 0);
      compare(fish.attack, "");
    }
  }
}
