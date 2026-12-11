import QtQuick
import QtTest 1.0
import "../package/contents/ui/domain/aquarium/atlantisWater.js" as W
import "../package/contents/ui/domain/aquarium/atlantisSubstrate.js" as Sub
import "../package/contents/ui/domain/aquarium/atlantisGeometry.js" as Geo

// Atlantis water dynamics: traveling swell (CPU sines, wall-attenuated). Pure JS,
// deterministic, offscreen (no KWin, no scene).
TestCase {
  name: "AtlantisWater"

  // Three long directional sines (no Gerstner): shares sum 0.9, wavelengths
  // 25-50 % of the visible width (no short-wave aliasing).


  function test_amplitude_budget_and_clamp() {
    compare(Math.abs(W.waveAmplitudeTotal(200, 8) - 1.92) < 1e-9, true);
    compare(W.waveAmplitudeTotal(200, 30), 2); // hard cap 1 % of the column
    compare(W.waveAmplitudeTotal(200, 0), 0);
    compare(W.waveAmplitudeBound(16), 14.4);
    compare(W.clampWaveY(50, -200, 0, 14), 0 - 14);
    compare(W.clampWaveY(-500, -200, 0, 14), -200 + 14);
    compare(W.clampWaveY(-50, -200, 0, 14), -50);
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
