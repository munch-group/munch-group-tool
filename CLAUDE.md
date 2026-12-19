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

Not started. Notes from the review on 2026-12-19:

- itrails (munch-group/itrails): closest to the template already
  (`itrails_workflow.py` factory, `COMPONENT_DIR`, isolated `itrails-tool`
  env, `run_prefix`). To do: rename the factory to `build()` with `SCHEMA`
  (keep `itrails_workflow()` as a wrapper for existing parents); the env
  feature becomes `tool`; stop ignoring pixi.lock in .gitignore and commit
  it; `--frozen` in the run prefix; stamp specs; `working_dir` on targets;
  resources per step under `resources:`; replace the `Params` loader
  (`yaml.Loader`) with the template's workflow.py; move the analysis keys
  from `analyses.yml` under `modules: {itrails: ...}`. Its working tree has
  uncommitted changes and untracked data (data/hcg.maf,
  data/papio_anubis_ancestor_20.fa): ask Kasper what to keep. Windowing
  reads the MAF at definition time; that stays.
- relate1Kgenomes: module-level code reads config.yaml and builds the
  workflow on import; templates read a global `config`; Relate runs from an
  absolute path under /faststorage/project/xy-brain (package it for the
  munch-group conda channel, or download it in a checked target); inputs are
  plain-http URLs without checksums; analysis notebooks are mixed in with the
  module. Needs restructuring, not just rendering.
- rfmix: runs in a named conda env (`rfmix-workflow`) from
  binder/environment.yml, and rfmix is not in pixi.toml (move it to the
  `tool` feature); `gwf=Workflow(...)` default argument is created at
  import; the module file is `workflow.py`; the config key is `analyzes`;
  `output_dir + name` lacks a separator.
