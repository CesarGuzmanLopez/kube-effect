/* SPDX-License-Identifier: GPL-3.0-or-later */
import QtTest 1.3
import "../package/contents/ui/domain/aquarium/atlantisFlora.js" as Flora

TestCase {
  name: "AtlantisFlora"

  function test_plan_places_every_piece_inside_inradius() {
    const radius = 200;
    const plan = Flora.floraPlan(3, radius, 150);
    verify(plan.pieces.length >= 10);
    for (const piece of plan.pieces) {
      verify(Math.hypot(piece.x, piece.z) <= radius + 1e-6);
      verify(piece.y === 0);
      verify(piece.height > 0 && piece.width > 0);
      verify(piece.path.indexOf("assets/aquarium/") === 0);
      if (piece.kind === "grass")
        verify(Flora.GRASS_PATHS.indexOf(piece.path) >= 0);
      if (piece.kind === "rock")
        verify(Flora.ROCK_PATHS.indexOf(piece.path) >= 0);
    }
    for (const coral of plan.corals) {
      verify(Math.hypot(coral.x, coral.z) <= radius + 1e-6);
      verify(Flora.CORAL_PATHS.indexOf(coral.path) >= 0);
      verify(coral.kind === "coral");
    }
  }

  function test_invalid_dimensions_use_safe_geometry() {
    const plan = Flora.floraPlan(NaN, NaN, NaN);
    for (const piece of plan.pieces.concat(plan.corals))
      verify(Number.isFinite(piece.x) && Number.isFinite(piece.z));
    verify(plan.pieces.length > 0);
  }
}
