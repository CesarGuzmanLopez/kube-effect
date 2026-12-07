import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisBehavior.js" as Behavior
import "../package/contents/ui/atlantisSwim.js" as Swim
import "../package/contents/ui/atlantisConstants.js" as Atlantis
import "../package/contents/ui/atlantisWater.js" as Water

// Fast-spin disturbance gate, random surge schedule and the rest hardening
// (sand-spot spacing, wake on shake/push). Pure JS, no QML timers.
TestCase {
  name: "AtlantisDisturbance"

  function test_spin_speed_from_quaternions() {
    const identity = Qt.quaternion(1, 0, 0, 0);
    // 180 deg about Y: scalar 0, y 1.
    const turn180 = Qt.quaternion(0, 0, 1, 0);
    compare(Atlantis.spinSpeedDeg(identity, identity, 200), 0);
    // 180 deg in 200 ms is 900 deg/s.
    verify(Math.abs(Atlantis.spinSpeedDeg(identity, turn180, 200) - 900) < 1e-6);
    // Non-finite / zero / sub-millisecond intervals measure nothing.
    compare(Atlantis.spinSpeedDeg(identity, turn180, 0), 0);
    // The SCREENVIEW path passes component objects, not quaternion objects:
    // a QML value-type property can alias the live rotation, and the previous
    // sample then tracked the current one (every delta 0, the whole
    // disturbance feature dead). Plain arrays are the same contract.
    compare(Atlantis.spinSpeedDeg({
      scalar: 1,
      x: 0,
      y: 0,
      z: 0
    }, {
      scalar: 1,
      x: 0,
      y: 0,
      z: 0
    }, 16), 0);
    verify(Math.abs(Atlantis.spinSpeedDeg([1, 0, 0, 0], [0, 1, 0, 0], 200) - 900) < 1e-6);
    compare(Atlantis.spinSpeedDeg([1, 0, 0, 0], [0, 1, 0, 0], 0), 0);
    compare(Atlantis.spinSpeedDeg({}, {}, 200), 0);
    compare(Atlantis.spinSpeedDeg(identity, turn180, 0.5), 0);
    compare(Atlantis.spinSpeedDeg(identity, turn180, NaN), 0);
    compare(Atlantis.spinSpeedDeg(null, turn180, 200), 0);
  }

  function test_swell_amp_buckets() {
    const base = 10;
    const usable = 1000;
    // The knob alone at rest and on the falling edge (bucket 0).
    compare(Water.swellAmp(base, usable, 0), base);
    compare(Water.swellAmp(base, usable, 0.39), base);
    compare(Water.swellAmp(base, usable, 0.4), base);
    // 25 / 50 / 100 % of 1 % of the water column.
    compare(Water.swellAmp(base, usable, 0.41), base + 2.5);
    compare(Water.swellAmp(base, usable, 0.61), base + 5);
    compare(Water.swellAmp(base, usable, 0.86), base + 10);
    compare(Water.swellAmp(base, usable, 1.0), base + 10);
    verify(Water.swellAmp(base, usable, 1.0) > Water.swellAmp(base, usable, 0.41));
  }

  function test_spin_gate() {
    // Below the threshold the tank is untouched; the mapping is monotone and
    // saturates at 1.
    compare(Atlantis.spinDisturbance(0), 0);
    compare(Atlantis.spinDisturbance(Atlantis.SPIN_THRESHOLD_DEG - 10), 0);
    compare(Atlantis.spinDisturbance(Atlantis.SPIN_THRESHOLD_DEG), 0);
    verify(Atlantis.spinDisturbance(Atlantis.SPIN_THRESHOLD_DEG + 1) > 0);
    compare(Atlantis.spinDisturbance(Atlantis.SPIN_FULL_DEG), 1);
    compare(Atlantis.spinDisturbance(Atlantis.SPIN_FULL_DEG * 2), 1);
    compare(Atlantis.spinDisturbance(null), 0);
    let prev = 0;
    for (let v = 0; v <= 400; v += 5) {
      const d = Atlantis.spinDisturbance(v);
      verify(d >= prev);
      prev = d;
    }
  }

  function test_surge_bounds_and_periodicity() {
    for (let i = 0; i < 20; i++) {
      const st = Behavior.init(i, i * 3, ["swim"], 0);
      const s = st.surge;
      verify(s.next >= Behavior.SURGE_GAP_MIN && s.next <= Behavior.SURGE_GAP_MAX);
      verify(s.hold >= Behavior.SURGE_HOLD_MIN && s.hold <= Behavior.SURGE_HOLD_MAX);
      verify(s.mult >= Behavior.SURGE_SPEED_MIN && s.mult <= Behavior.SURGE_SPEED_MAX);
      // Not due before the seeded instant, due exactly there.
      const armedAt = s.next;
      compare(Behavior.surgeDue(st, armedAt - 0.01), false);
      compare(Behavior.surgeDue(st, armedAt), true);
      Behavior.surgeArmed(st, armedAt, st.rng);
      // s aliases state.surge: compare against the saved instant.
      verify(st.surge.next > armedAt);
      verify(st.surge.next <= armedAt + Behavior.SURGE_GAP_MAX);
      verify(st.surge.hold >= Behavior.SURGE_HOLD_MIN && st.surge.hold <= Behavior.SURGE_HOLD_MAX);
      verify(st.surge.mult >= Behavior.SURGE_SPEED_MIN && st.surge.mult <= Behavior.SURGE_SPEED_MAX);
    }
    compare(Behavior.surgeDue(null, 100), false);
    compare(Behavior.surgeDue({}, 100), false);
  }

  function test_surge_never_touches_the_heading() {
    const st = Behavior.init(7, 2, ["swim", "swim_fast"], 0);
    const f = new Swim.Fish(2, 7, 100, 100, 0, 60);
    const yaw = f.yaw;
    const vx = f.velocity.x;
    const vy = f.velocity.y;
    const vz = f.velocity.z;
    const px = f.position.x;
    const py = f.position.y;
    const pz = f.position.z;
    for (let i = 0; i < 5; i++) {
      Behavior.surgeArmed(st, i, st.rng);
    }
    compare(f.yaw, yaw);
    compare(f.velocity.x, vx);
    compare(f.velocity.y, vy);
    compare(f.velocity.z, vz);
    compare(f.position.x, px);
    compare(f.position.y, py);
    compare(f.position.z, pz);
  }

  function test_rest_gate_and_wake() {
    compare(Swim.restAllowed(0), true);
    compare(Swim.restAllowed(Swim.REST_START_MAX_DISTURBANCE), true);
    compare(Swim.restAllowed(Swim.REST_START_MAX_DISTURBANCE + 0.1), false);
    compare(Swim.restAllowed(null), true);
    compare(Swim.restDisturbed(0), false);
    compare(Swim.restDisturbed(Swim.REST_WAKE_DISTURBANCE), false);
    compare(Swim.restDisturbed(Swim.REST_WAKE_DISTURBANCE + 0.1), true);
    compare(Swim.restDisturbed(null), false);
    const rest = {
      x: 0,
      y: 0,
      z: 0,
      phase: "hold"
    };
    compare(Swim.restPushed(Qt.vector3d(0, 0, 0), rest, Swim.REST_PUSH_LIMIT), false);
    compare(Swim.restPushed(Qt.vector3d(Swim.REST_PUSH_LIMIT - 1, 0, 0), rest, Swim.REST_PUSH_LIMIT), false);
    compare(Swim.restPushed(Qt.vector3d(0, Swim.REST_PUSH_LIMIT + 1, 0), rest, Swim.REST_PUSH_LIMIT), true);
    // The descent is a deliberate travel, never a push.
    compare(Swim.restPushed(Qt.vector3d(0, 50, 0), {
      x: 0,
      y: 0,
      z: 0,
      phase: "descend"
    }, Swim.REST_PUSH_LIMIT), false);
  }

  function test_pick_eligible() {
    let seed = 5;

    function draw() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x80000000;
    }
    // Not due yet: the timer keeps running and nothing is picked.
    const st = {
      in: 1
    };
    compare(Behavior.pickEligible(st, [2, 4], 50, 0.5, draw), -1);
    verify(st.in > 0);
    // Due: only an eligible index, and the timer re-arms exactly once.
    const pick = Behavior.pickEligible(st, [2, 4], 50, 0.6, draw);
    verify(pick === 2 || pick === 4);
    verify(st.in >= 20 && st.in <= 40);
    // A second call in the same step sees the re-armed timer: it cannot pick
    // again (the dead retry loop used to burn attempts 2-4 here).
    compare(Behavior.pickEligible(st, [2, 4], 50, 0, draw), -1);
    // No eligible fish: -1 and the timer still re-arms (no queued event).
    const empty = {
      in: 0
    };
    compare(Behavior.pickEligible(empty, [], 50, 0, draw), -1);
    verify(empty.in >= 20 && empty.in <= 40);
    // Seeded determinism: same state + same draw sequence, same pick.
    let a = 9;
    let b = 9;

    function drawA() {
      a = (a * 1103515245 + 12345) & 0x7fffffff;
      return a / 0x80000000;
    }

    function drawB() {
      b = (b * 1103515245 + 12345) & 0x7fffffff;
      return b / 0x80000000;
    }
    const pa = Behavior.pickEligible({
      in: 0
    }, [1, 3, 5], 70, 0, drawA);
    const pb = Behavior.pickEligible({
      in: 0
    }, [1, 3, 5], 70, 0, drawB);
    compare(pa, pb);
  }

  function test_rest_push_uses_the_settled_spot() {
    // A blocked descent settles away from the requested target: the hold must
    // compare against sx/sy/sz or every tick would wake the fish.
    const rest = {
      x: 0,
      y: 0,
      z: 0,
      sx: 30,
      sy: -5,
      sz: 10,
      phase: "hold"
    };
    compare(Swim.restPushed(Qt.vector3d(30, -5, 10), rest, Swim.REST_PUSH_LIMIT), false);
    compare(Swim.restPushed(Qt.vector3d(30, -5, 23), rest, Swim.REST_PUSH_LIMIT), true);
    // Older rest objects without sx keep the requested field.
    compare(Swim.restPushed(Qt.vector3d(0, 0, 0), {
      x: 0,
      y: 0,
      z: 0,
      phase: "hold"
    }, Swim.REST_PUSH_LIMIT), false);
  }

  function test_splash_jet_survives_at_least_one_tick() {
    const surfaceTop = 48;
    const state = {
      y: 50,
      speed: 12,
      jet: true,
      top: 70
    };
    // The jet owns its ceiling above the surface...
    compare(Swim.bubbleTop(state, surfaceTop), 70);
    // ...so one aquarium tick keeps it visible instead of respawning.
    state.y += state.speed * 0.016;
    verify(state.y < Swim.bubbleTop(state, surfaceTop));
    // A normal bubble stops at the water surface.
    compare(Swim.bubbleTop({
      y: 50,
      jet: false
    }, surfaceTop), surfaceTop);
    // A respawn clears the jet and the state falls back to the surface.
    state.jet = false;
    state.top = 0;
    compare(Swim.bubbleTop(state, surfaceTop), surfaceTop);
  }

  function test_rest_spot_rejects_a_close_rest() {
    const pool = [{
      rest: {
        x: 0,
        y: 0,
        z: 0
      }
    }, {
      rest: null
    }];
    compare(Swim.restSpotFree(0, 0, pool, 50, 1), false);
    compare(Swim.restSpotFree(0, 30, pool, 50, 1), false);
    compare(Swim.restSpotFree(0, 60, pool, 50, 1), true);
    // The asking fish's own (stale) entry never blocks its own spot.
    compare(Swim.restSpotFree(0, 0, pool, 50, 0), true);
    compare(Swim.restSpotFree(10, 10, null, 50, 0), true);
  }
}
