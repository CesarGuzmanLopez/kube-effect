"""State of the optional Kube Effect Plus KCM (ADR-012/ADR-018).

Called by make native-status (also invoked from the native KCM). Exit 1 when
the stamp is missing, the built Plasma/Qt no longer match the installed one,
or the plugin is not installed.
"""

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path


def field(stamp, key):
  try:
    return str(json.loads(stamp.read_text()).get(key, ""))
  except (OSError, ValueError):
    return ""


def run(argv):
  try:
    return subprocess.run(
      argv, check=False, capture_output=True, text=True, timeout=5
    ).stdout
  except (OSError, subprocess.SubprocessError):
    return ""


def system_versions():
  match = re.search(r"\d+\.\d+\.\d+", run(["kwin_wayland", "--version"]))
  plasma = match.group(0) if match else ""
  qt = ""
  if shutil.which("qmake6"):
    qt = run(["qmake6", "-query", "QT_VERSION"]).strip()
  if not qt:
    qt = run(["pkg-config", "--modversion", "Qt6Core"]).strip()
  return plasma, qt


def find_plugin(data, prefix):
  prefix_sh = data / "prefix.sh"
  if prefix_sh.is_file():
    match = re.search(
      r"^export QT_PLUGIN_PATH=([^:]*)", prefix_sh.read_text(), re.MULTILINE
    )
    if match:
      candidate = (
        Path(match.group(1)) / "plasma/kcms/systemsettings/kcm_kube_effect_plus.so"
      )
      if candidate.is_file():
        return str(candidate)
  for root in ("lib/plugins", "lib/qt6/plugins", "lib64/plugins", "lib64/qt6/plugins"):
    candidate = (
      Path(prefix) / root / "plasma/kcms/systemsettings/kcm_kube_effect_plus.so"
    )
    if candidate.is_file():
      return str(candidate)
  return ""


def main():
  data = (
    Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share")))
    / "kube-effect"
  )
  stamp = data / "native-stamp.json"
  plasma, qt = system_versions()
  print(f"system: Plasma/KWin {plasma or 'unknown'} - Qt {qt or 'unknown'}")
  if not stamp.is_file():
    print(f"stamp:  missing ({stamp})")
    print("RESULT: Kube Effect Plus not built - run: make native")
    return 1
  b_plasma, b_qt = field(stamp, "plasma"), field(stamp, "qt")
  prefix = field(stamp, "prefix")
  print(f"stamp:  Plasma {b_plasma} - Qt {b_qt} - package {field(stamp, 'pkg')}")
  print(f"        built {field(stamp, 'built')} into {prefix}")
  status = 0
  for label, built, current in (("Plasma", b_plasma, plasma), ("Qt", b_qt, qt)):
    if built != current:
      print(
        f"STALE:  {label} compiled={built} current={current or '?'} - run: make native"
      )
      status = 1
  plugin = find_plugin(data, prefix)
  if plugin:
    print(f"plugin: {plugin}")
  else:
    print(f"plugin: Kube Effect Plus not found under {prefix} (reinstall: make native)")
    status = 1
  print(
    "RESULT: Kube Effect Plus up to date."
    if status == 0
    else "RESULT: rebuild needed - make native"
  )
  return status


if __name__ == "__main__":
  sys.exit(main())
