# munch-group-tool

The munch-group Copier template for gwf analysis modules. Everything under
`project/` is the template; `copier.yml`, `README.md` and `tools/` at the top
level are for the template itself. README.md explains the design (generic
`analyses.yml` interface, reproducibility measures), updating, testing
(`tools/render-test.sh`) and releasing (`tools/release.sh`). It is modelled
on munch-group-library, whose release and template-update machinery it
reuses.

Never `git push` branches or tags, and never create releases: Kasper does
that. Give the commands instead.

## Facts about gwf 2.1.1 the design rests on

Checked in the gwf source, December 2026:

- The local backend ignores executors; only Slurm applies them. Hence
  `Module.run`, a `pixi run --frozen ...` prefix in the spec itself.
- Spec hashes (rerun when a spec changes) are off unless `use_spec_hashes`
  is true in `.gwfconf.json`; the hash covers only the spec text.
- `AnonymousTarget(working_dir=".")` is the default and wins over the
  Workflow's `working_dir` in `target_from_template`, so templates must pass
  `working_dir=m.workdir`.
- The local backend's settings are `backend.local.port` and
  `backend.local.host` (its docstring says `local.port`, which is ignored).
  `gwf workers` takes `-p`/`-h` itself. `localhost` may not resolve in a
  sandbox: use 127.0.0.1.

## Moving the existing modules onto the template

Notes from the review on 2026-12-19:

- itrails (munch-group/itrails): done on 2026-12-20, branch
  `template-migration` (commit 573e91d; worktree ../itrails-template).
  Kasper's uncommitted baboons analysis stayed in his checkout. Lessons:
  a module whose example is slow needs a small smoke configuration
  (`tools/smoke-run.sh <timeout> <config>`, added for it); don't stamp files
  an upstream target may produce; gwf refuses to define a workflow whose
  input files are missing, so committed analyses.yml must only use data in
  the repository; scripts imported at definition time need stdlib-only
  module-level imports.
- relate1Kgenomes: module-level code reads config.yaml and builds the
  workflow on import; templates read a global `config`; Relate runs from an
  absolute path under /faststorage/project/xy-brain (package it for the
  munch-group conda channel, or download it in a checked target); inputs are
  plain-http URLs without checksums; analysis notebooks are mixed in with the
  module. Needs restructuring, not just rendering.
- rfmix (munch-group/rfmix): done on 2026-12-20, branch
  `template-migration` (commit 56326cf; worktree ../rfmix-template). It
  had no example data, so data/example/ holds a small msprime simulation
  (make_example.py) that the committed analyses.yml and the smoke run use;
  the smoke run takes 2 minutes. The old `workflow.py` module file became
  `rfmix_workflow.py`, so old parents must change their import; the old
  interface is kept as `rfmix_workflow()`. The old pixi.toml's notebook
  packages went to a `notebook` environment (no-default-feature, with its
  own Python, because sgkit's bed-reader has no build for the template's
  Python 3.13).
