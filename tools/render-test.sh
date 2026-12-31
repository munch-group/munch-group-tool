#!/usr/bin/env bash
# Render a module from the template's working tree (uncommitted changes
# included) and test it: unit tests, the example workflow with the local
# backend, and a parent project that uses the module as a git submodule,
# with the check for uncommitted changes switched on.
#
# usage: tools/render-test.sh [output-folder]   (default _render)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
template=$(pwd)
out=$(realpath -m "${1:-_render}")
copier=${COPIER:-copier>=9.4,<10}
git_() { git -c user.name=ci -c user.email=ci@example.com -c protocol.file.allow=always "$@"; }

# gwf's local backend needs running workers even for `gwf status` (and gwf
# picks it when there is no Slurm to guess, as in CI). Run gwf in the current
# project with a worker pool on a free port, restoring .gwfconf.json after.
gwf_local() {
  local gwf conf port workers rc=0
  gwf=$(pixi run python -c 'import os, sys; print(os.path.join(sys.prefix, "bin", "gwf"))')
  conf=$(mktemp); cp .gwfconf.json "$conf"
  port=$(pixi run python -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
  "$gwf" config set backend local >/dev/null
  "$gwf" config set backend.local.port "$port" >/dev/null
  "$gwf" config set backend.local.host 127.0.0.1 >/dev/null
  "$gwf" workers -n 1 -p "$port" -h 127.0.0.1 >/dev/null 2>&1 &
  workers=$!
  sleep 3
  "$gwf" "$@" || rc=$?
  kill "$workers" 2>/dev/null || true; wait "$workers" 2>/dev/null || true
  cp "$conf" .gwfconf.json; rm -f "$conf"
  return $rc
}

rm -rf "$out"
mkdir -p "$out"
pixi exec --spec "$copier" copier copy --defaults --vcs-ref HEAD \
  --data author_name="Test Author" --data author_email=test@example.com \
  --data description="Test module" "$template" "$out/demo-module"

echo "== module"
cd "$out/demo-module"
git_ init -q -b main
pixi install --all & default=$!
pixi install --manifest-path notebooks/pixi.toml
wait "$default"
git_ add -A && git_ commit -qm "Create from template"
pixi run test
pixi run smoke
test -z "$(git status --porcelain)" || { git status; echo "running made the module dirty" >&2; exit 1; }
grep -q "pixi run smoke" .github/workflows/test.yml || { echo "CI does not run the smoke run" >&2; exit 1; }
grep -q "chromosomes: [0-9]*: seq1" steps/demo_module/notebooks/example/nb01_summary.ipynb \
  || { echo "the summary notebook does not show the analysis" >&2; exit 1; }
pixi run release-check
bash tools/release.sh --help | grep -q "usage: tools/release.sh"
# A new module is at version 0.0.0, which CI's release job does not release.
published=$(bash tools/publish-release.sh "$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' pixi.toml | head -1)" --dry-run)
[[ "$published" == *"not released yet"* ]] || { echo "publish-release.sh would release a new module: $published" >&2; exit 1; }
grep -q "publish-release.sh" .github/workflows/test.yml || { echo "CI has no release job" >&2; exit 1; }
grep -q "actions/deploy-pages" .github/workflows/quarto-publish.yml || { echo "docs are not deployed from Actions" >&2; exit 1; }
pixi run python -c "import yaml; m = yaml.safe_load(open('module.yml')); assert {'summary', 'tasks', 'status', 'inputs', 'outputs', 'settings', 'notes'} <= set(m), m"
pixi run lint
bash -n tools/git-commit.sh
pixi run -e docs docs
for f in index configuration outputs submodule reproducibility developing; do
  [ -f "docs/_build/$f.html" ] || { echo "docs/$f was not rendered" >&2; exit 1; }
done
grep -q "<title>demo_module/gc</title>" docs/_build/index.html || { echo "the docs do not show the workflow's graph" >&2; exit 1; }
test -z "$(git status --porcelain)" || { git status; echo "the docs made the module dirty" >&2; exit 1; }

echo "== a module with smoke_in_ci: false"
pixi exec --spec "$copier" copier copy --defaults --vcs-ref HEAD \
  --data author_name="Test Author" --data author_email=test@example.com \
  --data smoke_in_ci=false "$template" "$out/no-smoke" >/dev/null
grep -v "^#" "$out/no-smoke/.github/workflows/test.yml" | grep -q "pixi run smoke" \
  && { echo "CI runs the smoke run despite smoke_in_ci: false" >&2; exit 1; }
for f in "$out/no-smoke/.github/workflows/test.yml" "$out/demo-module/.github/workflows/test.yml"; do
  pixi exec --spec pyyaml python -c "import sys, yaml; yaml.safe_load(open(sys.argv[1]))" "$f"
done

echo "== parent project with the module as a submodule"
mkdir "$out/parent" && cd "$out/parent"
git_ init -q -b main
git_ submodule add -q ../demo-module modules/demo-module
cp modules/demo-module/{workflow.py,_gwfmodule.py,.gitignore,.gwfconf.json} .
cp -r modules/demo-module/tools .
mkdir data && cp modules/demo-module/data/example.fa data/
cat > analyses.yml <<'YAML'
modules:
  gc:
    path: modules/demo-module
    analyses:
      - {name: genome, fasta: data/example.fa}
  chained:
    path: modules/demo-module
    analyses:
      - {name: from_gc, fasta: "@gc:summary/genome:summary"}
YAML
cat > pixi.toml <<'TOML'
[workspace]
name = "parent"
channels = ["conda-forge", "gwforg"]
platforms = ["linux-64", "osx-arm64"]
[dependencies]
python = "3.13.*"
gwf = ">=2.1.1,<3"
pyyaml = ">=6"
TOML
pixi install
git_ add -A && git_ commit -qm "Parent project"
pixi run bash tools/smoke-run.sh   # without GWF_ALLOW_DIRTY
pixi run python tools/gwf2dot.py > .gwf/workflow.dot
grep -q 'subgraph "cluster_chained"' .gwf/workflow.dot && grep -q '"gc/summary" -> "chained/gc"' .gwf/workflow.dot \
  || { cat .gwf/workflow.dot; echo "the graph does not show how the modules connect" >&2; exit 1; }
test -z "$(git status --porcelain)" || { git status; echo "running made the parent dirty" >&2; exit 1; }

echo "== a copy of the project elsewhere reruns nothing"
cp -a "$out/parent" "$out/parent-moved" && cd "$out/parent-moved"
# pixi environments cannot move (newer pixi refuses them): recreate them, as
# anyone who moves or copies a project does.
find . -name .pixi -type d -prune -exec rm -rf {} +
pixi install --frozen
pixi run python _gwfmodule.py install-envs
shouldrun=$(gwf_local status -s shouldrun)   # fails the test if gwf fails
if [ -n "$shouldrun" ]; then
  gwf_local status; echo "the moved project wants to rerun targets" >&2; exit 1
fi

echo "== editing a module script reruns its step and what depends on it"
echo "# edited" >> modules/demo-module/scripts/summarize.py
rerun=$(GWF_ALLOW_DIRTY=1 gwf_local status -s shouldrun 2>/dev/null | grep -c . || true)
# summary, the gc and summary that read it, and the notebooks of both
[ "$rerun" -eq 5 ] || { GWF_ALLOW_DIRTY=1 gwf_local status; echo "expected 5 targets to rerun, got $rerun" >&2; exit 1; }
if gwf_local status >/dev/null 2>&1; then
  echo "the edited (dirty) module was not refused" >&2; exit 1
fi

echo "render-test: all checks passed"
