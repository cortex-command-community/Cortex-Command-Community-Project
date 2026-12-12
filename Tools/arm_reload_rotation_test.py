#!/usr/bin/env python3
"""Regression check for issue #196 (unstable aim bug).

When an Arm has hand targets (e.g. flailing while unstable), UpdateHandCurrentOffset
skips the reload angle logic. A reload that finishes in that state must still clear
the HeldDevice's inherited rotation offset, otherwise the firearm stays rotated.

This is a source-level check: it verifies the hand-targets branch of
Arm::UpdateHandCurrentOffset resets the offset once the firearm is done reloading.
"""
import pathlib
import unittest

ARM_CPP = pathlib.Path(__file__).resolve().parent.parent / "Source" / "Entities" / "Arm.cpp"


def hand_targets_branch(source: str) -> str:
    func_start = source.index("void Arm::UpdateHandCurrentOffset(")
    target_line = source.index("const HandTarget& nextHandTarget = m_HandTargets.front();", func_start)
    branch_start = source.rindex("} else {", func_start, target_line)
    return source[branch_start:target_line]


class ArmHandTargetsReloadRotationTest(unittest.TestCase):
    def test_hand_targets_branch_resets_finished_reload_rotation(self):
        source = ARM_CPP.read_text(encoding="utf-8")
        branch = hand_targets_branch(source)
        self.assertIn(
            "heldFirearm->DoneReloading()",
            branch,
            "hand-targets branch must check DoneReloading() before resetting the firearm rotation",
        )
        self.assertIn(
            "heldFirearm->SetInheritedRotAngleOffset(0)",
            branch,
            "hand-targets branch must reset the firearm inherited rotation after a finished reload",
        )


if __name__ == "__main__":
    unittest.main()
