#!/usr/bin/env python3
"""Download the bundled front-end libraries into app/static/vendor.

The image serves them itself (no CDN), so the app works on workstations without internet access.
To upgrade, change the versions below, run `python3 scripts/update_vendor.py` and commit the result.
"""

import io
import shutil
import tarfile
import urllib.request
from pathlib import Path

BOOTSTRAP = "5.3.0"
BOOTSTRAP_ICONS = "1.11.3"

VENDOR = Path(__file__).resolve().parent.parent / "app" / "static" / "vendor"


def npm_package(name: str, version: str) -> tarfile.TarFile:
    url = f"https://registry.npmjs.org/{name}/-/{name}-{version}.tgz"
    print(f"Downloading {url}")
    with urllib.request.urlopen(url) as response:
        return tarfile.open(fileobj=io.BytesIO(response.read()), mode="r:gz")


def extract(package: tarfile.TarFile, member: str, destination: Path) -> None:
    data = package.extractfile(f"package/{member}").read()
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(data)


def main() -> None:
    shutil.rmtree(VENDOR, ignore_errors=True)

    bootstrap = npm_package("bootstrap", BOOTSTRAP)
    for member in ("dist/css/bootstrap.min.css", "dist/js/bootstrap.bundle.min.js", "LICENSE"):
        extract(bootstrap, member, VENDOR / "bootstrap" / Path(member).name)

    # bootstrap-icons.min.css loads its fonts from ./fonts/, relative to the CSS file
    icons = npm_package("bootstrap-icons", BOOTSTRAP_ICONS)
    for member in ("font/bootstrap-icons.min.css", "font/fonts/bootstrap-icons.woff2",
                   "font/fonts/bootstrap-icons.woff", "LICENSE"):
        extract(icons, member, VENDOR / "bootstrap-icons" / member.removeprefix("font/"))

    (VENDOR / "VERSIONS").write_text(f"bootstrap {BOOTSTRAP}\nbootstrap-icons {BOOTSTRAP_ICONS}\n")
    print("Done")


if __name__ == "__main__":
    main()
