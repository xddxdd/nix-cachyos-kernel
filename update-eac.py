import base64
import io
import json
import subprocess
import tarfile
from pathlib import Path

import requests

DB_URL = "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos.db"
DB_MIRROR = "https://nl.mirror.cx/cachyos/repo/x86_64/cachyos/cachyos.db"
REPO_URL = "https://mirror.cachyos.org/repo/x86_64/cachyos"
KERNEL_PACKAGE = "linux-cachyos-eac"
OTHER_PACKAGES = ["cachyos-eac-signing-key", "systemd-boot-cachyos-signed"]
NVIDIA_USERSPACE = {
    "linux-cachyos-eac-nvidia-open": "nvidia-utils",
    "linux-cachyos-eac-nvidia-580xx": "nvidia-580xx-utils",
}


def download(url: str) -> bytes:
    response = requests.get(
        url,
        headers={"User-Agent": "https://github.com/xddxdd/nix-cachyos-kernel updater"},
        timeout=300,
    )
    response.raise_for_status()
    return response.content


def parse_desc(text: str) -> dict[str, list[str]]:
    fields: dict[str, list[str]] = {}
    key = None
    for line in text.splitlines():
        if line.startswith("%") and line.endswith("%"):
            key = line.strip("%")
            fields[key] = []
        elif not line:
            key = None
        elif key is not None:
            fields[key].append(line)
    return fields


def read_packages(db: bytes) -> dict[str, dict[str, str | list[str]]]:
    tar_bytes = subprocess.run(["zstd", "-dc"], input=db, capture_output=True, check=True).stdout
    packages = {}
    with tarfile.open(fileobj=io.BytesIO(tar_bytes)) as tar:
        for member in tar.getmembers():
            if not member.name.endswith("/desc"):
                continue
            file = tar.extractfile(member)
            if file is None:
                continue
            fields = parse_desc(file.read().decode())
            packages[fields["NAME"][0]] = {
                "base": fields["BASE"][0],
                "version": fields["VERSION"][0],
                "filename": fields["FILENAME"][0],
                "sha256": fields["SHA256SUM"][0],
                "depends": fields.get("DEPENDS", []),
            }
    return packages


def sha256_to_sri(sha256: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(sha256)).decode()


if __name__ == "__main__":
    try:
        packages = read_packages(download(DB_URL))
    except (requests.RequestException, subprocess.CalledProcessError):
        packages = read_packages(download(DB_MIRROR))

    current = Path.cwd()
    while not (current / "flake.lock").exists():
        if current == current.parent:
            raise RuntimeError("Could not find flake.lock in any parent directory, exiting")
        current = current.parent
    output_file = current / "eac" / "version.json"

    versions = {}

    for name, info in packages.items():
        if name.startswith(KERNEL_PACKAGE) or name in OTHER_PACKAGES:
            pass
        else:
            continue

        info = packages[name]
        url = f"{REPO_URL}/{info['filename']}"
        print(f"{name}: {info['version']} {url}")
        versions[name] = {
            "version": info["version"],
            "url": url,
            "hash": sha256_to_sri(info["sha256"]),
        }
        if name in NVIDIA_USERSPACE:
            dependency = NVIDIA_USERSPACE[name]
            versions[name]["userspaceDependency"] = dependency
            [versions[name]["driverVersion"]] = [
                dep.split("=", 1)[1] for dep in info["depends"] if dep.startswith(f"{dependency}=")
            ]

    for suffix in ["headers", "nvidia-open", "nvidia-580xx", "r8125", "zfs"]:
        name = f"{KERNEL_PACKAGE}-{suffix}"
        if versions[name]["version"] != versions[KERNEL_PACKAGE]["version"]:
            raise RuntimeError(f"{name} does not match the EAC kernel release")
    print(output_file)
    with open(output_file, "w", encoding="utf-8") as f:
        json.dump(versions, f, indent=2, sort_keys=True)
