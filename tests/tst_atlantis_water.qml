import QtQuick
import QtTest 1.0
import "../package/contents/ui/domain/aquarium/atlantisWater.js" as W
import "../package/contents/ui/domain/aquarium/atlantisSubstrate.js" as Sub

// Atlantis water dynamics: GPU swell uniforms (one large directional swell plus
// a medium and a short detail sine), wall attenuation and the column/headroom
// amplitude cap. Pure JS, deterministic, offscreen (no KWin, no scene).
TestCase {
  name: "AtlantisWater"

  function test_amplitude_budget() {
    // Raw gain: usableHeight 200, headroom 100, ampPct 8 -> 200 * 0.08 * 0.30.
    fuzzyCompare(W.waveAmplitudeTotal(200, 8, 100), 4.8, 1e-9);
    // ampPct 30: raw 18, capped by the 16 px column budget.
    fuzzyCompare(W.waveAmplitudeTotal(200, 30, 100), 16, 1e-9);
    fuzzyCompare(W.waveAmplitudeTotal(200, 30, 1000), 16, 1e-9);
    // Headroom cap: 20 % of a 40 px gap = 8 px.
    fuzzyCompare(W.waveAmplitudeTotal(200, 30, 40), 8, 1e-9);
    fuzzyCompare(W.waveAmplitudeTotal(200, 30, 10), 2, 1e-9);
    // Large usableHeight: 8 % of 1000 = 80 px, raw 90.
    fuzzyCompare(W.waveAmplitudeTotal(1000, 30, 10000), 80, 1e-9);
    // Small water column caps at 8 % of the column even with huge headroom.
    fuzzyCompare(W.waveAmplitudeTotal(50, 30, 10000), 4, 1e-9);
    // Edges: zero/negative usable height, zero/negative/garbage headroom,
    // zero/garbage ampPct.
    compare(W.waveAmplitudeTotal(0, 30, 100), 0);
    compare(W.waveAmplitudeTotal(-200, 30, 100), 0);
    compare(W.waveAmplitudeTotal(200, 30, 0), 0);
    compare(W.waveAmplitudeTotal(200, 30, -50), 0);
    compare(W.waveAmplitudeTotal(200, 30, NaN), 0);
    compare(W.waveAmplitudeTotal(200, 0, 100), 0);
    compare(W.waveAmplitudeTotal(200, NaN, 100), 0);
    compare(W.waveAmplitudeTotal(NaN, 12, 100), 0);
    // Bound: shares sum 0.98, so the hard bound is the budget itself.
    compare(W.waveAmplitudeBound(16), 16);
    compare(W.waveAmplitudeBound(-4), 0);
    compare(W.waveAmplitudeBound(NaN), 0);
  }

  function test_swell_shake_stays_inside_budget() {
    const base = W.waveAmplitudeTotal(240, 12, 160);
    fuzzyCompare(base, 8.64, 1e-9);
    // Full shake adds 1 % of the column while the budget still has room.
    fuzzyCompare(W.swellAmp(base, 240, 1, 160), 11.04, 1e-9);
    // A base already on the budget cap clamps the shake instead of growing.
    const capped = W.waveAmplitudeTotal(240, 30, 160);
    fuzzyCompare(capped, 19.2, 1e-9);
    fuzzyCompare(W.swellAmp(capped, 240, 1, 160), 19.2, 1e-9);
    // Low headroom clamps the shake to the 20 % headroom budget.
    const tight = W.waveAmplitudeTotal(240, 30, 10);
    fuzzyCompare(tight, 2, 1e-9);
    fuzzyCompare(W.swellAmp(tight, 240, 1, 10), 2, 1e-9);
    compare(W.swellAmp(W.waveAmplitudeTotal(240, 30, 0), 240, 1, 0), 0);
    // Without a headroom argument the knob + shake sum is preserved.
    fuzzyCompare(W.swellAmp(14.4, 240, 1), 16.8, 1e-9);
  }

  function test_wave_uniforms_frequencies_and_bound() {
    const u = W.waveUniforms(1000, 16, 1);
    const k0 = 2 * Math.PI / 240;
    const k1 = 2 * Math.PI / 120;
    const k2 = 2 * Math.PI / 60;
    verify(Math.abs(u.k.x - k0) < 1e-5);
    verify(Math.abs(u.k.y - k1) < 1e-5);
    verify(Math.abs(u.k.z - k2) < 1e-5);
    verify(u.k.z > u.k.x && u.k.z > u.k.y);
    verify(Math.abs(u.a.x - 8) < 1e-5);
    verify(Math.abs(u.a.y - 4.8) < 1e-5);
    verify(Math.abs(u.a.z - 2.88) < 1e-5);
    // The three amplitudes always stay within the hard bound.
    verify(u.a.x + u.a.y + u.a.z <= u.bound + 1e-9);
    fuzzyCompare(u.a.x + u.a.y + u.a.z, 15.68, 1e-5);
    compare(u.bound, 16);
    verify(Math.abs(u.omega.x - k0 * 60) < 1e-5);
    verify(Math.abs(u.omega.y - k1 * 60) < 1e-5);
    verify(Math.abs(u.omega.z - k2 * 60) < 1e-5);
    verify(Math.abs(u.phase.x - 0) < 1e-5);
    verify(Math.abs(u.phase.y - 1.7) < 1e-5);
    verify(Math.abs(u.phase.z - 3.9) < 1e-5);
    for (const i of ["x", "y", "z"]) {
      verify(Math.abs(u.dirX[i] * u.dirX[i] + u.dirZ[i] * u.dirZ[i] - 1) < 1e-5);
    }
    // For several budgets the amplitude sum never exceeds the bound.
    for (const amp of [0, 0.5, 6, 16, 32]) {
      const v = W.waveUniforms(800, amp, 1);
      verify(v.a.x + v.a.y + v.a.z <= v.bound + 1e-9);
      fuzzyCompare(v.bound, amp, 1e-9);
    }
  }

  function test_wave_uniforms_edges() {
    const zero = W.waveUniforms(1000, 16, 0);
    compare(zero.omega.x, 0);
    compare(zero.omega.z, 0);
    const fast = W.waveUniforms(1000, 16, 2);
    const clamped = W.waveUniforms(1000, 16, 9);
    verify(Math.abs(fast.omega.x - clamped.omega.x) < 1e-5);
    const slow = W.waveUniforms(1000, 16, NaN);
    verify(Math.abs(slow.omega.x - W.waveUniforms(1000, 16, 0.5).omega.x) < 1e-5);
    const fallback = W.waveUniforms(0, 16, 1);
    verify(Math.abs(fallback.k.x - 2 * Math.PI / 24) < 1e-5);
    const negative = W.waveUniforms(1000, -4, 1);
    compare(negative.a.x, 0);
    compare(negative.a.y, 0);
    compare(negative.a.z, 0);
    compare(negative.bound, 0);
    const nan = W.waveUniforms(1000, NaN, 1);
    compare(nan.a.x, 0);
    compare(nan.bound, 0);
  }

  function test_mesh_lod_fine_resolves_detail() {
    const low = W.lodMesh(0);
    const mid = W.lodMesh(1);
    const fine = W.lodMesh(2);
    compare(low.rings, 6);
    compare(low.segments, 16);
    compare(mid.rings, 12);
    compare(mid.segments, 64);
    compare(fine.rings, 20);
    compare(fine.segments, 128);
    // Hysteresis keeps the current level inside the band.
    compare(W.lodLevel(700, 2), 2);
    compare(W.lodLevel(600, 2), 2);
    compare(W.lodLevel(590, 2), 1);
    compare(W.lodLevel(200, 1), 0);
  }

  function test_wall_attenuation_edges() {
    const disc = {
      cylinder: true,
      radius: 100
    };
    compare(W.wallAttenuation(0, 0, disc, 10), 1);
    verify(Math.abs(W.wallAttenuation(95, 0, disc, 10) - 0.5) < 1e-9);
    compare(W.wallAttenuation(90, 0, disc, 10), 1);
    compare(W.wallAttenuation(100, 0, disc, 10), 0);
    compare(W.wallAttenuation(120, 0, disc, 10), 0);
    verify(Math.abs(W.wallAttenuation(99.5, 0, disc, 0) - 0.5) < 1e-9);
    const square = {
      sides: 4,
      apothem: 100,
      azimuth0: 0
    };
    compare(W.wallAttenuation(0, 0, square, 10), 1);
    verify(Math.abs(W.wallAttenuation(0, 95, square, 10) - 0.5) < 1e-9);
    compare(W.wallAttenuation(0, 100, square, 10), 0);
    compare(W.wallAttenuation(0, 0, null, 10), 0);
  }

  function test_substrate_geometry() {
    const g = Sub.substrateGeometry(200, 4, 100, 1, 4, 0, true);
    compare(g.positions.length, 25);
    compare(g.normals.length, 25);
    compare(g.uvs.length, 25);
    compare(g.indexes.length, 96);
    for (let i = 0; i < g.positions.length; i++)
      verify(Number.isFinite(g.positions[i].x) && Number.isFinite(g.positions[i].y) && Number.isFinite(g.positions[i].z));
    const flat = Sub.substrateGeometry(0, NaN, 0, 0, 0, 0, false);
    verify(flat.positions.length > 0);
  }
}
