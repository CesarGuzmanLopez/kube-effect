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


  function test_amplitude_budget_and_clamp() {
    compare(Math.abs(W.waveAmplitudeTotal(200, 8) - 1.92) < 1e-9, true);
    compare(W.waveAmplitudeTotal(200, 30), 2); // hard cap 1 % of the column
    compare(W.waveAmplitudeTotal(200, 0), 0);
    compare(W.waveAmplitudeBound(16), 14.4);
    compare(W.clampWaveY(50, -200, 0, 14), 0 - 14);
    compare(W.clampWaveY(-500, -200, 0, 14), -200 + 14);
    compare(W.clampWaveY(-50, -200, 0, 14), -50);
  }

}
