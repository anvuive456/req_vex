"""Stage the standalone capture engine on the build machine."""
import hashlib
from pathlib import Path
import shutil
import sys
import subprocess
import tempfile
import urllib.request
import zipfile

VERSION = "12.3.1"
HASHES = {
    "windows-x86_64.zip": "336c03e7215876af329f57c44b1b738cfb22cd29dc7cd4c0714f15c7648af829",
    "macos-arm64.tar.gz": "9b7f7a8e3fd1b1544089c937c579ef1f0f503f0ea598c25bda9eab077c735b93",
    "macos-x86_64.tar.gz": "f4cf5e563e7068af297a27be97686f58917760d3c0dcc6a997ca83f6f5ffb3db",
}

def stage(target, destination, cache):
    archive = cache / ("mitmproxy-" + VERSION + "-" + target)
    cache.mkdir(parents=True, exist_ok=True)
    if not archive.exists() or hashlib.sha256(archive.read_bytes()).hexdigest() != HASHES[target]:
        with tempfile.NamedTemporaryFile(dir=cache, delete=False) as tmp:
            with urllib.request.urlopen("https://downloads.mitmproxy.org/" + VERSION + "/" + archive.name, timeout=120) as response:
                shutil.copyfileobj(response, tmp)
        download = Path(tmp.name)
        if hashlib.sha256(download.read_bytes()).hexdigest() != HASHES[target]:
            download.unlink()
            raise ValueError("Capture engine checksum mismatch")
        download.replace(archive)
    destination.mkdir(parents=True, exist_ok=True)
    binary = "mitmdump.exe" if target.startswith("windows") else "mitmdump"
    if target.endswith(".zip"):
        with zipfile.ZipFile(archive) as bundle:
            entry = next(name for name in bundle.namelist() if Path(name).name == binary)
            with bundle.open(entry) as src, (destination / binary).open("wb") as dst:
                shutil.copyfileobj(src, dst)
    else:
        # Preserve the upstream signed bundle, frameworks, symlinks and helper.
        subprocess.run(["/usr/bin/tar", "-xzf", str(archive), "-C", str(destination)], check=True)
    shutil.copyfile(Path(__file__).with_name("MITMPROXY-LICENSE"), destination / "MITMPROXY-LICENSE")
    shutil.copyfile(Path(__file__).resolve().parents[1] / "assets/traffic/capture.py", destination / "capture.py")

if __name__ == "__main__":
    stage(sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]))
