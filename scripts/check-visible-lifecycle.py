#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Guard the SceneEffect visibility lifecycle in main.qml.

Pixel-verified failure modes that must not come back:

1. visible=true inside Component.onCompleted (previsible at load): KWin
   builds every SceneView synchronously on the compositor main thread
   during startup/replace (+516..1018 ms even with an empty nested
   desktop; the host journal recorded a main-thread hang and a black
   session right after a replace with this package). Building must stay
   on the first activation (showTimer), as shipping versions did.
2. Keeping the effect visible between openings (warm persistence): the
   QQuick window stays on screen as an opaque black overlay once closed.
   Host screenshots: with the effect visible and closed the screen is
   all black (mean 0.0); after unload the desktop returns (mean 0.26).
   Closing must keep setting visible=false in deactivateTimer, which
   destroys the SceneViews and stops the effect window painting.
3. Binding the ScreenView ROOT visible to sceneShown (persistence v1)
   was the same black overlay with a hidden root.

Usage: scripts/check-visible-lifecycle.py [DIR]   (default package/)
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import pathlib
import re
import sys


def strip_line_comments(text):
    # The lifecycle rationale itself names the assignments in prose.
    return "\n".join(
        line.split("//", 1)[0] if "://" not in line else line
        for line in text.splitlines()
    )


def main(argv):
    root = pathlib.Path(argv[1] if len(argv) > 1 else "package/contents/ui")
    main_qml = root / "main.qml"
    try:
        text = strip_line_comments(main_qml.read_text(encoding="utf-8"))
    except OSError as exc:
        print(
            f"check-visible-lifecycle: cannot read {main_qml}: {exc}", file=sys.stderr
        )
        return 2
    findings = []
    on_completed = re.search(r"Component\.onCompleted\s*:\s*\{(.*?)\n  \}", text, re.S)
    if on_completed and re.search(r"visible\s*=\s*true", on_completed.group(1)):
        findings.append(
            "main.qml: Component.onCompleted sets visible=true (previsible at load hangs the compositor main thread)"
        )
    timer_block = re.search(r"id:\s*deactivateTimer\b.*?\n  \}", text, re.S)
    if not timer_block or not re.search(r"visible\s*=\s*false", timer_block.group(0)):
        findings.append(
            "main.qml: deactivateTimer must set visible=false (keeping the effect visible leaves an opaque black window over the desktop)"
        )
    view_qml = root / "scene" / "camera" / "ScreenView.qml"
    try:
        view_text = strip_line_comments(view_qml.read_text(encoding="utf-8"))
    except OSError as exc:
        print(
            f"check-visible-lifecycle: cannot read {view_qml}: {exc}", file=sys.stderr
        )
        return 2
    if re.search(r"visible:\s*effect\.sceneShown", view_text):
        findings.append(
            "ScreenView.qml: root visible must not bind to sceneShown (persistence v1 left the desktop black)"
        )
    scene_qml = root / "scene" / "camera" / "ScreenScene.qml"
    try:
        scene_text = view_qml.parent.joinpath("ScreenScene.qml").read_text(
            encoding="utf-8"
        )
    except OSError as exc:
        print(
            f"check-visible-lifecycle: cannot read {scene_qml}: {exc}", file=sys.stderr
        )
        return 2
    if not re.search(
        r"visible:\s*scene\.drawOnThisScreen\s*&&\s*effect\.sceneShown", scene_text
    ):
        findings.append(
            "ScreenScene.qml: View3D visible must also gate on effect.sceneShown"
        )
    for line in findings:
        print(f"check-visible-lifecycle: {line}")
    if findings:
        return 1
    print("check-visible-lifecycle: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
