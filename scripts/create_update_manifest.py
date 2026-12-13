#!/usr/bin/env python3
"""Create the public update.json asset from a signed APK and its metadata."""

import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path


PACKAGE_NAME = "com.waitylyou.keep_accounts_app"


def read_apk_metadata(apk_path: Path, aapt_path: str) -> tuple[str, int]:
    result = subprocess.run(
        [aapt_path, "dump", "badging", str(apk_path)],
        check=True,
        capture_output=True,
        text=True,
    )
    first_line = result.stdout.splitlines()[0]
    values = dict(re.findall(r"([A-Za-z]+)='([^']*)'", first_line))
    if values.get("name") != PACKAGE_NAME:
        raise ValueError("APK package name does not match this application")
    return values["versionName"], int(values["versionCode"])


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path, help="Signed APK to attach to the GitHub Release")
    parser.add_argument("--aapt", required=True, help="Path to Android build-tools aapt")
    parser.add_argument("--output", type=Path, default=Path("update.json"))
    parser.add_argument("--apk-name", default="keep-accounts.apk")
    arguments = parser.parse_args()

    apk = arguments.apk.resolve(strict=True)
    version_name, version_code = read_apk_metadata(apk, arguments.aapt)
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    manifest = {
        "schemaVersion": 1,
        "packageName": PACKAGE_NAME,
        "versionName": version_name,
        "versionCode": version_code,
        "apkName": arguments.apk_name,
        "sizeBytes": apk.stat().st_size,
        "sha256": digest,
    }
    arguments.output.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {arguments.output} for {version_name} ({version_code})")


if __name__ == "__main__":
    main()
