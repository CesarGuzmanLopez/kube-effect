import QtTest 1.3
import "../package/contents/ui/waterPhysics.js" as P

TestCase {
    name: "WaterPhysics"
    function test_clamp_tilt_and_dt() {
        compare(P.clampTilt(20), 8)
        compare(P.clampTilt(-20), -8)
        compare(P.clampTilt(3), 3)
        compare(P.clampTilt(null), 0)
        compare(P.clampDt(10), 0.05)
        compare(P.clampDt(-1), 0)
        compare(P.clampDt(null), 0)
        compare(P.clampDt(0.03), 0.03)
    }
    function test_angle_delta_wraps() {
        compare(P.angleDelta(350, 10), -20)
        compare(P.angleDelta(10, 350), 20)
        compare(P.angleDelta(0, 0), 0)
        compare(P.angleDelta(180, 0), 180)
        compare(P.angleDelta(null, 10), 0)
    }
    function test_spring_converges_to_rest() {
        var tilt = 8, vel = 0
        for (var i = 0; i < 200; ++i) {
            var s = P.springStep(tilt, vel, 0, 0.033)
            tilt = s.tilt; vel = s.vel
        }
        verify(Math.abs(tilt) < 0.05)
        verify(Math.abs(vel) < 0.5)
    }
    function test_spring_never_explodes_with_large_dt() {
        var tilt = 8, vel = 0
        for (var i = 0; i < 300; ++i) {
            var target = (i % 2 === 0) ? 8 : -8
            var s = P.springStep(tilt, vel, target, 10)
            tilt = s.tilt; vel = s.vel
            verify(isFinite(tilt) && isFinite(vel))
            verify(Math.abs(tilt) <= 8 + 1e-9)
        }
    }
    function test_slosh_zero_is_rigid() {
        compare(P.sloshTarget(500, 0), 0)
        compare(P.sloshTarget(-500, 0), 0)
        var s = P.springStep(0, 0, P.sloshTarget(500, 0), 0.033)
        compare(s.tilt, 0); compare(s.vel, 0)
        verify(P.sloshTarget(500, 1) > 0)
        compare(P.sloshTarget(100000, 1), 8)
        compare(P.sloshTarget(-100000, 1), -8)
    }
    function test_fill_easing_monotonic() {
        compare(P.fillEase(0), 0)
        compare(P.fillEase(1), 1)
        var prev = -1
        for (var i = 0; i <= 20; ++i) {
            var v = P.fillEase(i / 20)
            verify(v >= prev)
            prev = v
        }
        compare(P.fillEase(0.5), 0.875)
    }
    function test_fill_step_and_level() {
        compare(P.fillStep(0, 0.033, 0), 1)
        verify(P.fillStep(0, 0.033, 1.5) > 0)
        var p = 0
        for (var i = 0; i < 100; ++i) p = P.fillStep(p, 0.033, 1.5)
        compare(p, 1)
        compare(P.fillLevel(0.5, 0, true), 0)
        compare(P.fillLevel(0.5, 1, true), 0.5)
        compare(P.fillLevel(0.5, 0, false), 0.5)
    }
    function test_approach_converges_monotonic() {
        var v = 0
        var prev = -1
        for (var i = 0; i < 100; ++i) {
            v = P.approach(v, 1, 0.033, 0.15)
            verify(v >= prev)
            prev = v
        }
        verify(Math.abs(v - 1) < 0.01)
        compare(P.approach(0, 1, 0.033, 0), 1)
    }
    function test_agitation_spikes_and_decays() {
        var a = P.agitationStep(0, 100, 0.033)
        verify(a > 0)
        var decayed = P.agitationStep(a, 0, 0.033)
        verify(decayed < a)
        var settled = a
        for (var i = 0; i < 200; ++i) settled = P.agitationStep(settled, 0, 0.033)
        verify(settled < 0.01)
        verify(P.agitationStep(0, 100000, 0.033) <= 1.5)
    }
    function test_fall_alpha_bounded() {
        compare(P.fallAlpha(0, 0), 0)
        compare(P.fallAlpha(1, -1), 0)
        for (var i = 0; i < 60; ++i) {
            var a = P.fallAlpha(i * 0.2, 0.5)
            verify(a >= 0.2 - 1e-9 && a <= 0.5 + 1e-9)
        }
    }
    function test_advance_phase_monotonic_clamped() {
        compare(P.advancePhase(0, 10), 0.05)
        compare(P.advancePhase(1, 0.033), 1.033)
        var p = 0
        var prev = -1
        for (var i = 0; i < 50; ++i) {
            p = P.advancePhase(p, 0.033)
            verify(p > prev)
            prev = p
        }
        compare(P.advancePhase(5, null), 5)
    }
}
