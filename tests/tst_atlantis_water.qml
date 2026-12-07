import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisWater.js" as W
import "../package/contents/ui/atlantisSubstrate.js" as Sub
import "../package/contents/ui/atlantisGeometry.js" as Geo

// Atlantis water dynamics: traveling swell + slosh spring-damper. Pure JS,
// deterministic, offscreen (no KWin, no scene).
TestCase {
  name: "AtlantisWater"

  // Three long directional sines (no Gerstner): shares sum 0.9, wavelengths
  // 25-50 % of the visible width (no short-wave aliasing).
  function test_wave_components_long() {
    const comp = W.waveComponents(700, 40, 0.5);
    compare(comp.length, 3);
    let sumA = 0;
    for (const c of comp) {
      sumA += c.A;
      const L = 2 * Math.PI / c.k;
      compare(L >= 0.25 * 700 && L <= 0.5 * 700, true);
    }
    compare(Math.abs(sumA - 40 * 0.9) < 1e-9, true);
  }

  function test_wave_height_bounds_and_determinism() {
    const comp = W.waveComponents(700, 40, 0.5);
    const dots = [120, -80, 40];
    compare(W.waveHeight(dots, 1.5, comp), W.waveHeight(dots, 1.5, comp));
    for (let t = 0; t < 8; t += 0.9) {
      compare(Math.abs(W.waveHeight(dots, t, comp)) <= 40 * 0.9 + 1e-9, true);
    }
  }

  function test_amplitude_budget_and_clamp() {
    compare(Math.abs(W.waveAmplitudeTotal(200, 8) - 1.92) < 1e-9, true);
    compare(W.waveAmplitudeTotal(200, 30), 2); // hard cap 1 % of the column
    compare(W.waveAmplitudeTotal(200, 0), 0);
    compare(W.waveAmplitudeBound(16), 14.4);
    compare(W.clampWaveY(50, -200, 0, 14), 0 - 14);
    compare(W.clampWaveY(-500, -200, 0, 14), -200 + 14);
    compare(W.clampWaveY(-50, -200, 0, 14), -50);
  }

  function test_wall_attenuation_smoothstep() {
    const walls = {
      sides: 4,
      apothem: 350,
      azimuth0: 0
    };
    compare(W.wallAttenuation(350, 0, walls, 28), 0);
    compare(W.wallAttenuation(0, 0, walls, 28), 1);
    const mid = W.wallAttenuation(350 - 14, 0, walls, 28);
    compare(mid > 0.4 && mid < 0.6, true);
    compare(W.wallAttenuation(0, 557, {
      cylinder: true,
      radius: 557
    }, 40), 0);
  }

  function test_fish_ceiling() {
    const c = W.fishCeiling(50, 300, 14.4, 6);
    compare(Math.abs(c - (50 - 18 - 14.4)) < 1e-9, true);
    compare(W.fishCeiling(50, 300, 0, 6) < 50, true);
  }

  // LOD hysteresis: up needs +15 %, down needs -15 %; never mid-animation.
  function test_lod_hysteresis() {
    compare(W.lodLevel(230, 1), 1); // 230 > 250*0.85: hold the level
    compare(W.lodLevel(210, 1), 0); // 210 <= 212.5: drop
    compare(W.lodLevel(280, 0), 0); // 280 < 250*1.15: hold the level
    compare(W.lodLevel(290, 0), 1); // 290 >= 287.5
    compare(W.lodLevel(800, 1), 1); // 800 < 700*1.15
    compare(W.lodLevel(810, 1), 2);
    compare(W.lodLevel(600, 2), 2); // 600 > 700*0.85
    compare(W.lodLevel(590, 2), 1);
    compare(W.lodMesh(0).rings, 4);
    compare(W.lodMesh(0).segments, 8);
    compare(W.lodMesh(1).rings, 6);
    compare(W.lodMesh(1).segments, 12);
    compare(W.lodMesh(2).rings, 8);
    compare(W.lodMesh(2).segments, 16);
  }

  // The sheet must reach the POLYGON CORNERS: an angular grid that misses them
  // (e.g. 12 samples around a square) cuts the tips with chords.
  function test_grid_reaches_polygon_corners() {
    for (const sides of [3, 4, 5, 6, 8]) {
      const apothem = 100;
      const g = W.waterGridGeometry(sides, apothem, 0, false, 4, 12);
      let maxR = 0;
      for (const p of g.positions) {
        maxR = Math.max(maxR, Math.sqrt(p.x * p.x + p.z * p.z));
      }
      const corner = apothem / Math.cos(Math.PI / sides);
      compare(Math.abs(maxR - corner) < 1e-3, true);
    }
  }

  // Static relief: seeded, edge-smoothed, bounded; mesh built once.
  function test_substrate_height_and_mesh() {
    const a = Sub.heightAt(40, -30, 350, 250, 7);
    const b = Sub.heightAt(40, -30, 350, 250, 7);
    compare(a, b);
    compare(Math.abs(a) <= 0.04 * 250 * 2, true);
    compare(Math.abs(Sub.heightAt(350, 0, 350, 250, 7)) < 1e-6, true);
    const g = Sub.substrateGeometry(350, 24, 250, 7, 4, 0);
    // Cylinder: the sand fills a DISC (radial clamp). Without the flag the
    // polygon branch leaves an inscribed triangle/square inside the drum,
    // which is exactly what looked wrong under a circular solid.
    const disc = Sub.substrateGeometry(350, 12, 250, 7, 3, 0, true);
    let maxR = 0;
    for (const p of disc.positions) {
      maxR = Math.max(maxR, Math.sqrt(p.x * p.x + p.z * p.z));
    }
    verify(maxR <= 350 + 1e-3);
    verify(maxR > 340);
    compare(g.positions.length, 25 * 25);
    compare(g.indexes.length, 24 * 24 * 6);
    for (const n of g.normals) {
      const len = Math.sqrt(n.x * n.x + n.y * n.y + n.z * n.z);
      compare(Math.abs(len - 1) < 1e-6, true);
    }
  }
}
