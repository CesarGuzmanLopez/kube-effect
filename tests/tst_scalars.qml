/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/common/scalars.js" as Scalars

TestCase {
  name: "Scalars"

  function test_clamp_inclusive_boundaries() {
    compare(Scalars.clamp(0, 0, 1), 0);
    compare(Scalars.clamp(1, 0, 1), 1);
    compare(Scalars.clamp(-1, 0, 1), 0);
    compare(Scalars.clamp(2, 0, 1), 1);
  }

  function test_finite_or_default_handles_coercion_and_garbage() {
    compare(Scalars.finiteOrDef(null, 7), 7);
    compare(Scalars.finiteOrDef(undefined, 7), 7);
    compare(Scalars.finiteOrDef(NaN, 7), 7);
    compare(Scalars.finiteOrDef("12.5", 7), 12.5);
    compare(Scalars.finiteOrDef("not-a-number", 7), 7);
  }

  function test_num_preserves_number_coercion_contract() {
    compare(Scalars.num(null, 7), 0);
    compare(Scalars.num("12.5", 7), 12.5);
    compare(Scalars.num(NaN, 7), 7);
    compare(Scalars.num("bad", 7), 7);
  }
}
