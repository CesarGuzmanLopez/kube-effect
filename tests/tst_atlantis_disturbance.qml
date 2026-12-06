import QtQuick
import QtTest 1.0
import "../package/contents/ui/atlantisBehavior.js" as Behavior
import "../package/contents/ui/atlantisSwim.js" as Swim
import "../package/contents/ui/atlantisConstants.js" as Atlantis

// Fast-spin disturbance gate, random surge schedule and the rest hardening
// (sand-spot spacing, wake on shake/push). Pure JS, no QML timers.
TestCase {
  name: "AtlantisDisturbance"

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
