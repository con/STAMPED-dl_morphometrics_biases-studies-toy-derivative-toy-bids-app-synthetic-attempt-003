#!/usr/bin/env python3
"""Finalize the toy archive into this same BIDS derivative dataset root."""

from __future__ import annotations

import json
import sys
import zipfile
from pathlib import Path


EXPECTED = {
    "toy-bids-app/dataset_description.json",
    "toy-bids-app/toy-bids-app.txt",
}


def main() -> int:
    root = Path.cwd()
    archive = root / sys.argv[1]
    with zipfile.ZipFile(archive) as bundle:
        files = {name for name in bundle.namelist() if not name.endswith("/")}
        if files != EXPECTED:
            raise RuntimeError(f"unexpected archive members: {sorted(files)}")
        completion = bundle.read("toy-bids-app/toy-bids-app.txt")

    (root / "toy-bids-app.txt").write_bytes(completion)
    description = {
        "Name": "STAMPED Toy BIDS App Synthetic Derivative",
        "BIDSVersion": "1.11.1",
        "DatasetType": "derivative",
        "GeneratedBy": [
            {
                "Name": "toy-bids-app",
                "Version": "0.1.0",
                "Container": {
                    "Type": "singularity",
                    "Tag": "sha256:04dd9db59be1363229f1f26f4088065fc2c0d208ef3c21cbe7d46c0148ce0d59",
                },
            }
        ],
        "SourceDatasets": [
            {
                "URL": "https://github.com/STAMPED-dl-morphometrics-biases/STAMPED-dl_morphometrics_biases-studies-toy-sourcedata-raw",
                "Version": "97ed4a843219fd8c30ec149b8c43fc13ec0c23da",
            }
        ],
    }
    (root / "dataset_description.json").write_text(
        json.dumps(description, indent=2) + "\n", encoding="utf-8"
    )
    legacy_readme = root / "README"
    if legacy_readme.exists() or legacy_readme.is_symlink():
        legacy_readme.unlink()
    (root / "README.md").write_text(
        "STAMPED synthetic toy BABS derivative\n\n"
        "This public pilot output contains no human data. The scientific payload is "
        "toy-bids-app.txt; BABS code, archive, logs, container registration, and hidden "
        "RIA stores are retained as operational evidence in this same DataLad dataset.\n",
        encoding="utf-8",
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
