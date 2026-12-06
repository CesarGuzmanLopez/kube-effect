import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisFlora.js" as Flora

// Atlantis seabed decoration plan: deterministic static grass, rocks and
// corals on the rim. Pure JS, offscreen.
TestCase {
  name: "AtlantisFlora"

  function test_plan_deterministic() {
    const a = Flora.floraPlan(42, 350, 250);
    const b = Flora.floraPlan(42, 350, 250);
    compare(a.pieces.length, b.pieces.length);
    compare(a.corals.length, b.corals.length);
    for (let i = 0; i < a.pieces.length; i++) {
      compare(a.pieces[i].path, b.pieces[i].path);
      compare(a.pieces[i].x, b.pieces[i].x);
      compare(a.pieces[i].z, b.pieces[i].z);
      compare(a.pieces[i].height, b.pieces[i].height);
    }
    for (let i = 0; i < a.corals.length; i++) {
      compare(a.corals[i].path, b.corals[i].path);
      compare(a.corals[i].x, b.corals[i].x);
    }
  }

  function test_counts() {
    for (let seed = 0; seed < 12; seed++) {
      const p = Flora.floraPlan(seed, 350, 250);
      const grass = p.pieces.filter(function (x) {
        return x.kind === "grass";
      });
      const rocks = p.pieces.filter(function (x) {
        return x.kind === "rock";
      });
      // 3-4 groups of 2 blades; 4 rocks; 6 corals (3 paths x 2). Every piece
      // is a RuntimeLoader, so the plan stays small on purpose.
      compare(grass.length >= 6 && grass.length <= 8, true);
      compare(rocks.length, 4);
      compare(p.corals.length, 6);
    }
  }

  // Height budget: 8-15 % (grass), 6-10 % (rocks), 10-25 % (corals) of the
  // FULL interior height (2 * halfY).
  function test_heights() {
    const full = 500;
    const p = Flora.floraPlan(7, 350, full / 2);
    for (const piece of p.pieces) {
      if (piece.kind === "grass") {
        compare(piece.height >= 0.08 * full - 1e-9 && piece.height <= 0.15 * full + 1e-9, true);
      } else if (piece.kind === "rock") {
        compare(piece.height >= 0.06 * full - 1e-9 && piece.height <= 0.10 * full + 1e-9, true);
        compare(piece.width > piece.height, true);
      }
    }
    for (const coral of p.corals) {
      compare(coral.kind, "coral");
      compare(coral.height >= 0.10 * full - 1e-9 && coral.height <= 0.25 * full + 1e-9, true);
    }
  }

  // Rim placement: around the scene, never in the centre the school uses and
  // never through the walls (inscribed radius 0.94 r at most).
  function test_radius_band() {
    const r = 350;
    for (let seed = 0; seed < 12; seed++) {
      const p = Flora.floraPlan(seed, r, 250);
      const all = p.pieces.concat(p.corals);
      for (const piece of all) {
        const rad = Math.sqrt(piece.x * piece.x + piece.z * piece.z);
        compare(rad >= 0.49 * r - 1e-6, true);
        compare(rad <= 0.94 * r + 1e-6, true);
        compare(piece.y, 0);
      }
    }
  }

  function test_paths_and_assets() {
    const p = Flora.floraPlan(11, 350, 250);
    for (const piece of p.pieces) {
      if (piece.kind === "grass") {
        compare(Flora.GRASS_PATHS.indexOf(piece.path) >= 0, true);
      } else if (piece.kind === "rock") {
        compare(Flora.ROCK_PATHS.indexOf(piece.path) >= 0, true);
      }
      // bush1 is a terrestrial tree and is never part of a seabed plan.
      compare(piece.path.indexOf("bush") < 0, true);
      compare(piece.path.indexOf("flower") < 0, true);
      compare(piece.path.indexOf("mushroom") < 0, true);
    }
    for (const coral of p.corals) {
      compare(Flora.CORAL_PATHS.indexOf(coral.path) >= 0, true);
    }
  }

  // Static by construction: no sway data and no animation fields.
  function test_static_pieces() {
    const p = Flora.floraPlan(5, 350, 250);
    for (const piece of p.pieces.concat(p.corals)) {
      compare(piece.sway, undefined);
      compare(piece.kind !== "bush", true);
      compare(typeof piece.az, "number");
    }
  }

  // The three CC0 "tevy" corals travel in contents/examples/.
  function test_corals_included() {
    compare(Flora.CORAL_PATHS.length, 3);
    compare(Flora.CORAL_PATHS.indexOf("examples/brain-coral.glb") >= 0, true);
    compare(Flora.CORAL_PATHS.indexOf("examples/staghorn-coral.glb") >= 0, true);
    compare(Flora.CORAL_PATHS.indexOf("examples/table-coral.glb") >= 0, true);
    const p = Flora.floraPlan(13, 350, 250);
    const seen = {};
    for (const coral of p.corals) {
      seen[coral.path] = true;
    }
    for (const path of Flora.CORAL_PATHS) {
      compare(seen[path], true);
    }
  }
}
