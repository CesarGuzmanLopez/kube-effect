import QtQuick
import QtTest 1.0
import "../package/contents/ui/domain/aquarium/atlantisWater.js" as W
import "../package/contents/ui/domain/aquarium/atlantisSubstrate.js" as Sub

// Atlantis water dynamics: GPU swell uniforms (two long directional sines plus
// one detail sine), wall attenuation and amplitude cap. Pure JS,
// deterministic, offscreen (no KWin, no scene).
TestCase {
  name: "AtlantisWater"

  function test_amplitude_budget() {
    compare(Math.abs(W.waveAmplitudeTotal(200, 8) - 1.92) < 1e-9, true);
    compare(W.waveAmplitudeTotal(200, 30), 2); // hard cap 1 % of the column
    compare(W.waveAmplitudeTotal(200, 0), 0);
    compare(W.waveAmplitudeBound(16), 14.4);
  }

  function test_wave_uniforms_frequencies_and_bound() {
    const u = W.waveUniforms(1000, 16, 1);
    const k0 = 2 * Math.PI / 400;
    const k1 = 2 * Math.PI / 300;
    const k2 = 2 * Math.PI / 140;
    verify(Math.abs(u.k.x - k0) < 1e-5);
    verify(Math.abs(u.k.y - k1) < 1e-5);
    verify(Math.abs(u.k.z - k2) < 1e-5);
    verify(u.k.z > u.k.x && u.k.z > u.k.y);
    verify(Math.abs(u.a.x + u.a.y + u.a.z - 14.4) < 1e-5);
    verify(Math.abs(u.a.x - 7.2) < 1e-5);
    compare(u.bound, 14.4);
    verify(Math.abs(u.omega.x - k0 * 60) < 1e-5);
    verify(Math.abs(u.omega.y - k1 * 60) < 1e-5);
    verify(Math.abs(u.omega.z - k2 * 60) < 1e-5);
    verify(Math.abs(u.phase.x - 0) < 1e-5);
    verify(Math.abs(u.phase.y - 1.7) < 1e-5);
    verify(Math.abs(u.phase.z - 3.9) < 1e-5);
    for (const i of ["x", "y", "z"]) {
      verify(Math.abs(u.dirX[i] * u.dirX[i] + u.dirZ[i] * u.dirZ[i] - 1) < 1e-5);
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
    verify(Math.abs(fallback.k.x - 2 * Math.PI / 40) < 1e-5);
    const negative = W.waveUniforms(1000, -4, 1);
    compare(negative.a.x, 0);
    compare(negative.a.y, 0);
    compare(negative.a.z, 0);
    compare(negative.bound, 0);
    const nan = W.waveUniforms(1000, NaN, 1);
    compare(nan.a.x, 0);
    compare(nan.bound, 0);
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
