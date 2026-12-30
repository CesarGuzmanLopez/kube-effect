#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the SceneEffect visibility lifecycle invariants.

1. main.qml keeps the effect hidden at component load: Component.onCompleted
   does not set visible=true, so the SceneViews build on the first showTimer
   tick (activation), not while the compositor starts.
2. deactivateTimer sets visible=false on close: closing stops the effect
   window painting and destroys the SceneViews.
3. The ScreenView root stays visible and the View3D gates paint on
   effect.sceneShown; the ScreenView root never binds visible to sceneShown.

Usage: scripts/check-visible-lifecycle.py [DIR]   (default package/)
Exit: 0 clean, 1 findings, 2 usage/IO error.
"""

import pathlib
import re
import sys


def strip_line_comments(text):
    # Comments name the assignments in prose; only code counts.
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
    on_completed = re.search(
        r"Component\.onCompleted\s*:\s*\{(.*?)\n {2}\}", text, re.DOTALL
    )
    if on_completed and re.search(r"visible\s*=\s*true", on_completed.group(1)):
        findings.append(
            "main.qml: Component.onCompleted must not set visible=true (the SceneViews build on the first showTimer tick)"
        )
    timer_block = re.search(r"id:\s*deactivateTimer\b.*?\n {2}\}", text, re.DOTALL)
    if not timer_block or not re.search(r"visible\s*=\s*false", timer_block.group(0)):
        findings.append(
            "main.qml: deactivateTimer must set visible=false (closing stops the effect window painting)"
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
            "ScreenView.qml: root visible must not bind to sceneShown (the View3D gates paint on sceneShown)"
        )
    scene_qml = root / "scene" / "camera" / "ScreenScene.qml"
    try:
        scene_text = scene_qml.read_text(encoding="utf-8")
    except OSError as exc:
        print(
            f"check-visible-lifecycle: cannot read {scene_qml}: {exc}", file=sys.stderr
        )
        return 2
    if not re.search(
        r"visible:\s*scene\.drawOnThisScreen\s*&&\s*effect\.sceneShown", scene_text
    ):
        findings.append(
            "ScreenScene.qml: View3D visible must gate on effect.sceneShown"
        )
    for line in findings:
        print(f"check-visible-lifecycle: {line}")
    if findings:
        return 1
    print("check-visible-lifecycle: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
