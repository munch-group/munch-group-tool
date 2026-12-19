"""
Standalone entry point: `gwf run` in this folder builds the workflow from
analyses.yml. A parent project can use this same file (with its own
_gwfmodule.py beside it) as its workflow.py: its analyses.yml then lists
each submodule under `modules`.

This file belongs to the munch-group-tool template: edit analyses.yml, not
this file.
"""

import hashlib
import importlib.util
import sys
from pathlib import Path

HERE = Path(__file__).parent.resolve()


def _helpers():
    path = HERE / "_gwfmodule.py"
    name = "_gwfmodule_" + hashlib.sha256(str(path).encode()).hexdigest()[:12]
    if name not in sys.modules:
        spec = importlib.util.spec_from_file_location(name, path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        sys.modules[name] = module
    return sys.modules[name]


gwf, targets = _helpers().workflow_from_yaml(HERE / "analyses.yml")
