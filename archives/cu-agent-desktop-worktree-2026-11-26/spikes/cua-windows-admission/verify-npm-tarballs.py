"""只读核对锁定 npm tarball 与当前安装文件；输出不含 URL 或本机路径。"""

from __future__ import annotations

import base64
import hashlib
import io
import json
import tarfile
import urllib.request
from pathlib import Path, PurePosixPath


ROOT = Path(__file__).resolve().parents[2] / "apps" / "desktop" / "cua"
PACKAGES = (
    "@trycua/cua-driver",
    "@trycua/cua-driver-win32-x64-msvc",
    "@ubjs/core",
    "@ubjs/node",
    "@ubjs/node-win32-x64-msvc",
)
MAX_TARBALL_BYTES = 64 * 1024 * 1024
MAX_MEMBER_BYTES = 32 * 1024 * 1024


def verify_package(name: str, lock: dict) -> dict:
    key = "node_modules/" + name
    record = lock["packages"][key]
    url = record["resolved"]
    expected = record["integrity"]
    if not url.startswith("https://registry.npmjs.org/") or not expected.startswith("sha512-"):
        raise ValueError("lock_source_invalid")
    with urllib.request.urlopen(url, timeout=60) as response:
        data = response.read(MAX_TARBALL_BYTES + 1)
    if len(data) > MAX_TARBALL_BYTES:
        raise ValueError("tarball_too_large")
    actual = "sha512-" + base64.b64encode(hashlib.sha512(data).digest()).decode("ascii")
    integrity_match = actual == expected
    if not integrity_match:
        return {"package": name, "integrity_match": False, "installed_files_match": False}

    installed = ROOT / "node_modules" / name
    archived: set[str] = set()
    mismatches = 0
    unsafe_members = 0
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as archive:
        for member in archive:
            parts = PurePosixPath(member.name).parts
            if len(parts) < 2 or parts[0] != "package" or any(part in ("", ".", "..") for part in parts):
                unsafe_members += 1
                continue
            if member.isdir():
                continue
            if not member.isfile() or member.size > MAX_MEMBER_BYTES:
                unsafe_members += 1
                continue
            relative = PurePosixPath(*parts[1:]).as_posix()
            if relative in archived:
                unsafe_members += 1
                continue
            archived.add(relative)
            source = archive.extractfile(member)
            if source is None:
                mismatches += 1
                continue
            packaged_hash = hashlib.sha256(source.read()).digest()
            target = installed / relative
            if not target.is_file() or hashlib.sha256(target.read_bytes()).digest() != packaged_hash:
                mismatches += 1
    extra = {
        path.relative_to(installed).as_posix()
        for path in installed.rglob("*")
        if path.is_file() and "node_modules" not in path.relative_to(installed).parts
    } - archived
    return {
        "package": name,
        "integrity_match": True,
        "archive_regular_files": len(archived),
        "installed_file_mismatches": mismatches,
        "installed_extra_files": len(extra),
        "unsafe_archive_members": unsafe_members,
        "installed_files_match": bool(archived) and mismatches == 0 and not extra and unsafe_members == 0,
    }


def main() -> None:
    lock = json.loads((ROOT / "package-lock.json").read_text(encoding="utf-8"))
    results = []
    for package in PACKAGES:
        try:
            results.append(verify_package(package, lock))
        except Exception as error:
            results.append({"package": package, "verified": False, "reason": type(error).__name__})
    complete = all(item.get("integrity_match") and item.get("installed_files_match") for item in results)
    print(json.dumps({
        "schema_version": "yonder-windows-cua-npm-tarball-verification/v1",
        "packages": results,
        "locked_package_files_verified": complete,
        "windows_product_bundle_verified": False,
        "distribution_ready": False,
        "admission_ready": False,
    }, ensure_ascii=False, separators=(",", ":")))


if __name__ == "__main__":
    main()
