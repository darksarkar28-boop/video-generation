#!/usr/bin/env python3
"""Fetch or verify the pinned MiniMax H3 weights for the Linux CPU runner."""

import argparse
import fcntl
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path
from urllib.request import Request, urlopen


def verify(path, model):
    if path.stat().st_size != model["size"]:
        raise ValueError(f"{path}: expected {model['size']} bytes, found {path.stat().st_size}")
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(4 * 1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != model["sha256"]:
        raise ValueError(f"SHA-256 mismatch for {path}. Move it aside before retrying.")


def fetch(cache, model):
    final = cache / Path(model["path"]).name
    if final.exists():
        verify(final, model)
        print(f"Verified cached {final.name}", flush=True)
        return

    partial = final.with_name(final.name + ".part")
    offset = partial.stat().st_size if partial.exists() else 0
    size = model["size"]
    if offset < size:
        url = f"https://huggingface.co/{model['repo']}/resolve/{model['revision']}/{model['path']}"
        headers = {"Range": f"bytes={offset}-"} if offset else {}
        print(f"Downloading {final.name} ({offset}/{size} bytes on disk)", flush=True)
        with urlopen(Request(url, headers=headers), timeout=120) as response:
            if response.status == 206:
                if response.headers.get("Content-Range") != f"bytes {offset}-{size - 1}/{size}":
                    raise ValueError(f"Unexpected byte range for {final.name}")
                mode = "ab"
            elif response.status == 200:
                mode = "wb"  # A server may respond to a range request with the full file.
            else:
                raise ValueError(f"Unexpected HTTP {response.status} for {final.name}")
            with partial.open(mode) as stream:
                shutil.copyfileobj(response, stream, 1024 * 1024)
    verify(partial, model)
    partial.replace(final)
    print(f"Verified downloaded {final.name}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    root = Path("/workspace/scratch") if Path("/workspace/scratch").is_dir() else Path.home() / ".cache"
    runtime = Path(os.environ.get("H3_HOME", root / "minimax-h3"))
    parser.add_argument("--cache-dir", type=Path,
                        default=os.environ.get("H3_MODEL_DIR", runtime / "models"),
                        help="Weight directory (overrides H3_MODEL_DIR).")
    cache = parser.parse_args().cache_dir.expanduser()
    cache.mkdir(parents=True, exist_ok=True)
    models = json.loads(Path(__file__).with_name("models.json").read_text())
    with (cache / ".fetch.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        for model in models:
            fetch(cache, model)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        sys.exit(str(error))
