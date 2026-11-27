#!/usr/bin/env python3
"""只读核对 CU-S7 固定未修改来源与已知交付/输入缺口；绝不准入动作。"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
SAMPLES = HERE.parent.parent / "openspec/changes/cu-s7-agent-desktop-trusted-delivery-spike/sample-definitions-v3.json"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


def read(root: Path, relative: str) -> str:
    return (root / relative).read_text(encoding="utf-8")


def source_files_with(root: Path, needle: str, prefix: str) -> list[str]:
    paths = git(root, "ls-files", prefix).splitlines()
    return sorted(
        path for path in paths
        if path.endswith(".rs")
        and not path.endswith("tests.rs")
        and needle in read(root, path)
    )


def run(root: Path) -> dict[str, object]:
    if not root.is_dir() or not (root / ".git").exists():
        raise ValueError("source must be an absolute Git checkout")
    manifest = json.loads((HERE / "source-manifest.json").read_text(encoding="utf-8"))
    head = git(root, "rev-parse", "HEAD")
    tree = git(root, "rev-parse", "HEAD^{tree}")
    dirty = bool(git(root, "status", "--porcelain"))
    provenance = (
        head == manifest["source_revision"]
        and tree == manifest["source_git_tree_oid"]
        and not dirty
        and digest(root / "Cargo.lock") == manifest["upstream_cargo_lock_sha256"]
        and digest(SAMPLES) == manifest["sample_definitions_sha256"]
        and manifest["patches"] == []
    )
    if not provenance:
        raise ValueError("source, lock or sample provenance mismatch")

    core_ref = read(root, "crates/core/src/ref_action/mod.rs")
    core_wait = read(root, "crates/core/src/ref_action/ref_action_wait.rs")
    core_single = read(root, "crates/core/src/ref_action/ref_action_single.rs")
    win_dispatch = read(root, "crates/windows/src/actions/dispatch.rs")
    win_keyboard = read(root, "crates/windows/src/actions/physical_keyboard.rs")
    mac_dispatch = read(root, "crates/macos/src/actions/dispatch.rs")
    mac_type = read(root, "crates/macos/src/actions/type_text.rs")
    windows_senders = source_files_with(root, "SendInput(", "crates/windows/src")
    mac_hid_senders = source_files_with(root, ".post(CGEventTapLocation::HID)", "crates/macos/src")
    mac_pid_senders = source_files_with(root, ".post_to_pid(", "crates/macos/src")
    checks = {
        "action_re_resolves_saved_ref": "resolve_saved_ref(target.adapter, target.entry" in core_ref,
        "action_auto_wait_can_retry": "resolves_again(&error, deadline)" in core_wait,
        "single_dispatch_discards_landing_handle": ".map(|(result, _)| result)" in core_single,
        "windows_type_text_uses_physical_keyboard": "Action::TypeText(text)" in win_dispatch and "type_text_steps(element, text" in win_dispatch and "synthesize_text(text" in win_keyboard,
        "windows_global_key_fallback": "Action::PressKey(combo) => press_key_global(combo" in win_dispatch,
        "macos_headed_type_text_uses_physical_keyboard": "Action::TypeText(text)" in mac_dispatch and "physical_keyboard::type_text(element" in mac_type,
        "macos_press_key_uses_physical_keyboard": "physical_keyboard::press(el" in mac_dispatch,
        "windows_known_senders_untagged": all("dwExtraInfo: 0" in read(root, path) for path in windows_senders),
        "macos_known_send_files_unattributed": all("EventSourceUserData" not in read(root, path) for path in mac_hid_senders + mac_pid_senders),
    }
    return {
        "schema_version": "yonder-agent-desktop-trusted-delivery-source-gate/v1",
        "platform_scope": ["windows", "macos"],
        "source_revision": head,
        "source_git_tree_oid": tree,
        "upstream_cargo_lock_sha256": digest(root / "Cargo.lock"),
        "sample_definitions_sha256": digest(SAMPLES),
        "source_provenance_verified": True,
        "inspection_scope": "known_call_sites_only",
        "synthesis_seams": {
            "windows_sendinput": windows_senders,
            "macos_hid_post": mac_hid_senders,
            "macos_pid_post": mac_pid_senders,
        },
        "checks": checks,
        "delivery_mechanism_proven": False,
        "input_attribution_proven": False,
        "native_dispatch_admitted": False,
        "decision": "unmodified_upstream_not_admitted",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="absolute checkout of fixed upstream source")
    parser.add_argument("--check", action="store_true", help="return 2 while native dispatch is not admitted")
    args = parser.parse_args()
    if not args.source.is_absolute():
        parser.error("source path must be absolute")
    result = run(args.source)
    print(json.dumps(result, ensure_ascii=False, sort_keys=True, indent=2))
    if args.check and not result["native_dispatch_admitted"]:
        raise SystemExit(2)
