import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisFlora.js" as Flora
import "../package/contents/ui/atlantisGeometry.js" as Geo

// Atlantis reef plan: seeded clusters, rock anchors, debris, sway envelopes
// and footprint containment. Pure JS, deterministic, offscreen.
TestCase {
  name: "AtlantisFlora"

  function test_plan_deterministic() {
    const a = Flora.floraPlan(42, 350, 250);
    const b = Flora.floraPlan(42, 350, 250);
    compare(a.pieces.length, b.pieces.length);
    for (let i = 0; i < a.pieces.length; i++) {
      compare(a.pieces[i].x, b.pieces[i].x);
      compare(a.pieces[i].sway.ph, b.pieces[i].sway.ph);
    }
    compare(a.tints.grass, b.tints.grass);
  }

  function test_clusters_and_rocks_counts() {
    for (let seed = 0; seed < 12; seed++) {
      const p = Flora.floraPlan(seed, 350, 250);
      const clusters = {};
      const floraPer = {};
      let rocks = 0;
      let debris = 0;
      for (const piece of p.pieces) {
        if (piece.kind === "rock") {
          rocks++; // gravel lives outside the clusters (cluster -1)
        }
        if (piece.cluster >= 0) {
          clusters[piece.cluster] = true;
          if (piece.kind !== "rock") {
            floraPer[piece.cluster] = (floraPer[piece.cluster] || 0) + 1;
          }
        } else if (piece.kind !== "rock") {
          debris++;
        }
      }
      const nc = Object.keys(clusters).filter(function (k) {
        return parseInt(k, 10) < 100;
      }).length;
      compare(nc >= 3 && nc <= 5, true);
      const gg = Object.keys(clusters).filter(function (k) {
        return parseInt(k, 10) >= 100;
      }).length;
      compare(gg >= 3 && gg <= 5, true);
      for (const k of Object.keys(floraPer)) {
        compare(floraPer[k] >= 2 && floraPer[k] <= 4, true);
      }
      // Option A: no rocks at all.
      compare(rocks, 0);
      compare(debris, 0);
    }
  }

  // Option A: no rock pieces; every footprint stays under ~0.45 apothem
  // (fitWidth = 0.55 * inradius * scale, half-width <= 0.45) and the centre
  // of the volume is clear.
  function test_no_rocks_bbox_and_centre_clear() {
    for (let seed = 0; seed < 12; seed++) {
      const p = Flora.floraPlan(seed, 350, 250);
      for (const piece of p.pieces) {
        compare(piece.kind !== "rock", true);
        compare(piece.scale <= 1.6 + 1e-9, true);
        compare(0.55 * piece.scale / 2 <= 0.45 + 1e-9, true);
        const rad = Math.sqrt(piece.x * piece.x + piece.z * piece.z);
        compare(rad >= 0.25 * 350, true);
      }
    }
  }

  function test_sway_envelopes_per_kind() {
    const p = Flora.floraPlan(7, 350, 250);
    for (const piece of p.pieces) {
      const s = piece.sway;
      if (piece.kind === "grass") {
        compare(s.amp >= 0.06 && s.amp <= 0.14, true);
        compare(s.freq >= 0.35 && s.freq <= 0.70, true);
      } else if (piece.kind === "bush") {
        compare(s.amp >= 0.03 && s.amp <= 0.08, true);
      } else if (piece.kind === "flower") {
        compare(s.amp >= 0.05 && s.amp <= 0.12, true);
      } else if (piece.kind === "rock") {
        compare(s.amp, 0);
      } else if (piece.kind === "coral") {
        compare(s.amp >= 0 && s.amp <= 0.03, true);
      }
    }
  }

  function test_plan_inside_footprint() {
    const p = Flora.floraPlan(3, 350, 250);
    const walls = {
      sides: 6,
      apothem: 350,
      azimuth0: 0
    };
    for (const piece of p.pieces) {
      compare(Geo.insideWalls(piece.x, piece.z, walls, 0), true);
    }
  }

  // Grass spread: groups at walls/medium, none central; positions cover the
  // substrate (std dev vs the apothem).
  function test_grass_spread() {
    for (let seed = 0; seed < 10; seed++) {
      const p = Flora.floraPlan(seed, 350, 250);
      const grass = p.pieces.filter(function (x) {
        return x.kind === "grass";
      });
      compare(grass.length >= 6, true);
      let sx = 0, sz = 0;
      for (const g of grass) {
        sx += g.x;
        sz += g.z;
      }
      const mx = sx / grass.length, mz = sz / grass.length;
      let vx = 0, vz = 0;
      for (const g of grass) {
        vx += (g.x - mx) * (g.x - mx);
        vz += (g.z - mz) * (g.z - mz);
      }
      const std = Math.sqrt((vx + vz) / (2 * grass.length));
      compare(std >= 0.25 * 350, true);
      const groups = {};
      for (const g of grass) {
        groups[g.cluster] = true;
      }
      for (const k of Object.keys(groups)) {
        const members = grass.filter(function (x) {
          return x.cluster === parseInt(k, 10);
        });
        let cx = 0, cz = 0;
        for (const m of members) {
          cx += m.x;
          cz += m.z;
        }
        const rad = Math.sqrt(cx * cx + cz * cz) / members.length;
        compare(rad >= 0.40 * 350, true);
      }
    }
  }

  // Per-leaf sway: deterministic, distinct phases, bounded amp/freq.
  function test_leaf_sway_params() {
    const a = Flora.leafSwayParams(42, 5);
    const b = Flora.leafSwayParams(42, 5);
    compare(a.length, 5);
    for (let i = 0; i < 5; i++) {
      compare(a[i].phase, b[i].phase);
      compare(a[i].amp >= 0.06 && a[i].amp <= 0.14, true);
      compare(a[i].freq >= 0.35 && a[i].freq <= 0.70, true);
    }
    compare(a[0].phase !== a[1].phase, true);
    compare(Flora.leafSwayParams(7, 0).length, 0);
  }

  function test_tints_submarine() {
    const p = Flora.floraPlan(5, 350, 250);
    const g = p.tints.grass;
    const r = parseInt(g.substr(1, 2), 16);
    compare(r >= 0x3F && r <= 0x6F, true);
    compare(["#c2497f", "#d97b3f", "#e06a5a"].indexOf(p.tints.flower) >= 0, true);
    compare(p.tints.coral, "#ffffff");
  }

  function test_paths_all_in_pool() {
    const p = Flora.floraPlan(11, 350, 250);
    for (const piece of p.pieces) {
      compare(Flora.FLORA_PATHS.indexOf(piece.path) >= 0, true);
    }
  }
}
