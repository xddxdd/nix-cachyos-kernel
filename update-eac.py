import base64
import hashlib
import io
import json
import re
import subprocess
import tarfile
from pathlib import Path

import requests

DB_URL = "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos.db"
DB_MIRROR = "https://nl.mirror.cx/cachyos/repo/x86_64/cachyos/cachyos.db"
REPO_URL = "https://mirror.cachyos.org/repo/x86_64/cachyos"
# Removed package versions, needed when the newest EAC kernel is ahead of nixpkgs
ARCHIVE_URL = "https://archive.cachyos.org/archive/cachyos"
HEADERS = {"User-Agent": "https://github.com/xddxdd/nix-cachyos-kernel updater"}
KERNEL_PACKAGE = "linux-cachyos-eac"
OTHER_PACKAGES = ["cachyos-eac-signing-key", "systemd-boot-cachyos-signed"]
NVIDIA_USERSPACE = {
    "linux-cachyos-eac-nvidia-open": "nvidia-utils",
    "linux-cachyos-eac-nvidia-580xx": "nvidia-580xx-utils",
}


def download(url: str, headers: dict[str, str] | None = None) -> bytes:
    response = requests.get(url, headers=HEADERS | (headers or {}), timeout=300)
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


def read_depends(url: str) -> list[str]:
    # .PKGINFO is the third member of the package tar, so a 1 MiB prefix of the
    # zstd frame already contains it; zstd fails on the truncated frame by design.
    tar_bytes = subprocess.run(
        ["zstd", "-dc"],
        input=download(url, {"Range": "bytes=0-1048575"}),
        capture_output=True,
    ).stdout
    with tarfile.open(fileobj=io.BytesIO(tar_bytes)) as tar:
        try:
            for member in tar:
                if member.name != ".PKGINFO":
                    continue
                info = tar.extractfile(member)
                if info is None:
                    break
                return [
                    line.split(" = ", 1)[1]
                    for line in info.read().decode().splitlines()
                    if line.startswith("depend = ")
                ]
        except tarfile.ReadError:
            pass
    raise RuntimeError(f"No .PKGINFO in the first MiB of {url}")


def driver_versions(repo_root: Path) -> set[str]:
    output = subprocess.run(
        [
            "nix",
            "eval",
            "--impure",
            "--json",
            "--expr",
            f"""let
              flake = builtins.getFlake "{repo_root}";
              drivers = flake.inputs.nixpkgs.legacyPackages.x86_64-linux.linuxPackages.nvidiaPackages;
            in builtins.mapAttrs (_: driver: driver.version or null) drivers""",
        ],
        capture_output=True,
        check=True,
        text=True,
    ).stdout
    # Non-driver attributes such as extend and override map to null
    return {version for version in json.loads(output).values() if version}


def kernel_driver_versions(release: dict[str, dict[str, str | list[str]]]) -> dict[str, str]:
    drivers = {}
    for name, dependency in NVIDIA_USERSPACE.items():
        depends = release[name].get("depends") or read_depends(release[name]["url"])
        [drivers[name]] = [dep.split("=", 1)[1] for dep in depends if dep.startswith(f"{dependency}=")]
    return drivers


def latest_release(
    kernel_packages: list[str],
    packages: dict[str, dict[str, str | list[str]]],
    available_drivers: set[str],
) -> tuple[str, dict[str, dict[str, str | list[str]]], dict[str, str]] | None:
    latest = packages[KERNEL_PACKAGE]["version"]
    release: dict[str, dict[str, str | list[str]]] = {}
    for name in kernel_packages:
        info = packages[name]
        if info["version"] != latest:
            raise RuntimeError(f"{name} does not match the EAC kernel release")
        release[name] = {
            "version": latest,
            "url": f"{REPO_URL}/{info['filename']}",
            "hash": sha256_to_sri(info["sha256"]),
            "depends": info["depends"],
        }
        print(f"{name}: {latest} {REPO_URL}/{info['filename']}")
    drivers = kernel_driver_versions(release)
    if not all(version in available_drivers for version in drivers.values()):
        print(f"{latest}: NVIDIA {drivers} missing in nixpkgs")
        return None
    print(f"{latest}: NVIDIA {drivers} available")
    return latest, release, drivers


def archived_release(
    kernel_packages: list[str],
    latest: str,
    previous: dict[str, dict[str, str]],
    available_drivers: set[str],
) -> tuple[str, dict[str, dict[str, str | list[str]]], dict[str, str]] | None:
    releases = {}
    for filename, name, version in re.findall(
        r'href="((linux-cachyos-eac(?:-[a-z0-9]+)*)-(\d+(?:\.\d+)+-\d+)-x86_64\.pkg\.tar\.zst)"',
        download(f"{ARCHIVE_URL}/").decode(),
    ):
        if version != latest and name in kernel_packages:
            releases.setdefault(version, {})[name] = {"version": version, "url": f"{ARCHIVE_URL}/{filename}"}

    for version in sorted(
        (version for version, release in releases.items() if all(name in release for name in kernel_packages)),
        key=version_key,
        reverse=True,
    ):
        release = releases[version]
        drivers = kernel_driver_versions(release)
        if not all(driver_version in available_drivers for driver_version in drivers.values()):
            print(f"{version}: NVIDIA {drivers} missing in nixpkgs")
            continue
        print(f"{version}: NVIDIA {drivers} available")
        for name, info in release.items():
            if previous.get(name, {}).get("url") == info["url"]:
                # Archived files are immutable, so a pinned checksum stays valid
                info["hash"] = previous[name]["hash"]
            else:
                print(f"Downloading {info['url']} for its checksum")
                info["hash"] = remote_hash(info["url"])
        return version, release, drivers
    return None


def remote_hash(url: str) -> str:
    digest = hashlib.sha256()
    with requests.get(url, headers=HEADERS, timeout=300, stream=True) as response:
        response.raise_for_status()
        for chunk in response.iter_content(1 << 20):
            digest.update(chunk)
    return sha256_to_sri(digest.hexdigest())


def sha256_to_sri(sha256: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(sha256)).decode()


def version_key(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in re.split(r"[.-]", version))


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

    available_drivers = driver_versions(current)
    kernel_packages = sorted(
        name for name, info in packages.items() if info["base"] == packages[KERNEL_PACKAGE]["base"]
    )
    previous = json.loads(output_file.read_text()) if output_file.exists() else {}

    matched = latest_release(kernel_packages, packages, available_drivers)
    if matched is None:
        matched = archived_release(
            kernel_packages,
            packages[KERNEL_PACKAGE]["version"],
            previous,
            available_drivers,
        )
    if matched is None:
        raise RuntimeError(
            f"No EAC kernel release matches the nixpkgs NVIDIA drivers {sorted(available_drivers)}"
        )
    _, release, driver_versions_by_package = matched

    versions = {}
    for name, info in release.items():
        versions[name] = {"version": info["version"], "url": info["url"], "hash": info["hash"]}
        if name in NVIDIA_USERSPACE:
            versions[name]["userspaceDependency"] = NVIDIA_USERSPACE[name]
            versions[name]["driverVersion"] = driver_versions_by_package[name]

    for name in OTHER_PACKAGES:
        info = packages[name]
        print(f"{name}: {info['version']} {REPO_URL}/{info['filename']}")
        versions[name] = {
            "version": info["version"],
            "url": f"{REPO_URL}/{info['filename']}",
            "hash": sha256_to_sri(info["sha256"]),
        }

    print(output_file)
    with open(output_file, "w", encoding="utf-8") as f:
        json.dump(versions, f, indent=2, sort_keys=True)
        f.write("\n")
