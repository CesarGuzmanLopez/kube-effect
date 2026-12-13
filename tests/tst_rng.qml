/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/rng.js" as Rng

TestCase {
  name: "SharedRng"

  function test_same_seed_reproduces_full_sequence_in_range() {
    const a = Rng.makeLcg(123.9);
    const b = Rng.makeLcg(123.9);
    for (let i = 0; i < 20; ++i) {
      const value = a();
      compare(value, b());
      verify(value >= 0 && value < 1);
    }
  }

  function test_degenerate_seeds_have_defined_sequences() {
    const zero = Rng.makeLcg(0);
    const nan = Rng.makeLcg(NaN);
    compare(zero(), Rng.makeLcg(1)());
    compare(nan(), Rng.makeLcg(1)());
    const negative = Rng.makeLcg(-1);
    verify(negative() >= 0 && negative() < 1);
    compare(Rng.makeLcg(1.9)(), Rng.makeLcg(1)());
  }
}
