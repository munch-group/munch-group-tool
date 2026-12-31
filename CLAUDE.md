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

## Releases

Versions are git tags (vX.Y.Z), and only CI makes them, on GitHub. What is
released is the version committed in the repository: `VERSION` here, the
first `version` line of `pixi.toml` in a module.

- `tools/release.sh <major|minor|patch|X.Y.Z> [--pre]` here, and
  `pixi run release ...` in a module (project/tools/release.sh, which runs
  `release-check` first), commit the new version as "Release vX.Y.Z". They
  need no network. Claude may run them when Kasper asks: they only commit.
- Pushing main (`walls push main`, Kasper's) is the release. The release job
  that follows the tests (Template CI here, the Tests workflow in modules)
  runs project/tools/publish-release.sh, shared by both: it tags HEAD and
  creates the GitHub release when the version is newer than every tag, and
  does nothing otherwise (so it runs on every push to main).
- Never edit `VERSION` or a module's version line by hand, and never make
  release tags locally. Local checkouts get the tags only with `walls
  fetch`, so release.sh takes the current version from the committed one
  (or a newer local tag). New modules start at 0.0.0, which is never
  released.
- After a release candidate of V, a bump V already makes gives V (after
  1.3.0rc1: minor and patch give 1.3.0, minor --pre gives 1.3.0rc2).
- `copier update` in a walls box cannot reach GitHub: point the template URL
  at this checkout (README.md, "Updating modules"), and when updating to a
  release commit not yet tagged, set `_commit: vX.Y.Z` in
  `.copier-answers.yml` by hand.

## Shared with the other munch-group templates

munch-group-tool, munch-group-library and munch-group-project share task
names (`test`, `lint`, `format`, `docs`, `notebooks`, `commit`,
`release-check`, `release`: same name, same meaning; ruff with the same
rules, in `ruff.toml` or the library's `pyproject.toml`) and these files, kept identical in each
template: `project/tools/release.sh`, `project/tools/release-check.sh`,
`project/tools/publish-release.sh`, `project/tools/git-commit.sh` and
`project/.github/workflows/template-update.yml` (template-neutral: it reads
the template from `.copier-answers.yml`)
(munch-group-library's CI checks that its copies match this template's).
munch-group-tool and munch-group-project also share `workflow.py`,
`_gwfmodule.py`, `.gwfconf.json`, `project/tools/run_notebook.py` and
`project/tools/gwf2dot.py`. Their sites, and the modules', are Quarto books with
the same `custom.scss`.
They work in all three kinds of repository: release.sh keeps the version in
pyproject.toml when that has one (a library) and in pixi.toml otherwise,
accepts release candidates written rcN or .rcN (libraries use .rcN), and
runs `pixi run release-check`, whose task list each template sets
(`tools/release-check.sh test smoke` here, the default). Docs
deploy to GitHub Pages from Actions artifacts (no gh-pages branch). Change a
shared file in all three templates at once.

## Facts about gwf 2.1.1 the design rests on

Checked in the gwf source, December 2026:

- The local backend ignores executors; only Slurm applies them. Hence
  `Module.run`, a `pixi run --frozen ...` prefix in the spec itself.
- The targets are fixed when the workflow is defined, so a file that decides
  which there are takes two runs when a target makes it. `Module.table`
  (helper 1.2) is the one way to read such a file; `workflow_from_yaml`
  passes the waiting on to `@` references. The state is kept on its own
  Workflow subclass (gwf's has slots), as every module has its own copy of
  the helpers.
- gwf keeps tracking submitted jobs by target name while the target is not in
  the workflow, but deletes its logs (`clean_logs`).
- Spec hashes (rerun when a spec changes) are off unless `use_spec_hashes`
  is true in `.gwfconf.json`; the hash covers only the spec text.
- `AnonymousTarget(working_dir=".")` is the default and wins over the
  Workflow's `working_dir` in `target_from_template`, so templates must pass
  `working_dir=m.workdir`.
- The local backend's settings are `backend.local.port` and
  `backend.local.host` (its docstring says `local.port`, which is ignored).
  `gwf workers` takes `-p`/`-h` itself. `localhost` may not resolve in a
  sandbox: use 127.0.0.1.

## Notebooks run by the workflow (helper 1.3)

- A project's notebook runs in place, so it is neither input nor output of
  its target: the spec holds a hash of its code, and the output is a marker
  in steps/notebooks/. `git_state` ignores notebooks in which only outputs
  changed. Every module checks the project with its own copy of the helpers,
  so modules with helpers before 1.3 refuse such a project
  (`workflow_from_yaml` warns).
- `m.notebooks` notes what each standard notebook reads on the Workflow
  (`gwf.notebooks`, plain data as `gwf.waiting` is), for `like`.
- A module's notebooks have a pixi.toml of their own: `m.stamp` hashes the
  module's pixi.lock, so in there a plotting package would rerun everything.
  notebooks/pixi.toml also tells a module's folder from a project's.
- Every module has nb01_summary.ipynb, whose `metadata` cell gives what the
  project provides standard names (samples, populations, sexes, chromosomes,
  regions, parameters). The cell is the module's own, so the notebook is in
  `_skip_if_exists`. The table of names is in its first cell: keep that and
  the `sample_table` cell the same in all modules (updates do not change them).
- A project's `sample_table` reaches notebooks as `inputs["sample_table"]` and
  `sample_columns`; the notebooks do the joining, `_gwfmodule.py` never reads it.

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
- relate1Kgenomes: done on 2026-12-20 as a new repository, relate
  (munch-group/relate, commit 78a9d95), holding only a generic
  Relate module; relate1Kgenomes keeps its notebooks and results and its
  1000 Genomes specifics (downloads, poplabels from the sequence indexes,
  deCODE map), and can become a parent project. Lessons: software that is
  not on conda gets an `install` target that unpacks the release archive
  after a sha256 check, from a git-ignored downloads/ copy when present
  (so the committed analyses.yml works without the file); release archives
  made on macOS carry `._*` files, so unpack without them; Relate reads
  the poplabels sex column as ploidy (1 = haploid); check what a tool's
  scripts call (PrepareInputFiles.sh needs `file`). Relate's download
  needs a licence box ticked, so curl cannot fetch it: the archive must be
  in downloads/, the module answers `smoke_in_ci: false` (question added
  for it) and its smoke run happens in `pixi run release-check`.
- relate1Kgenomes as a parent of relate: done on 2026-12-20, branch
  `parent-project` (commit 7430455; worktree ../relate1Kgenomes-parent).
  A parent can be a module itself: its project-specific targets live in a
  `<name>_workflow.py` at its root, listed with `path: .` (the root
  workflow.py does not match `*_workflow.py`), with a `tool` environment in
  the parent's pixi.toml. Modules taking per-chromosome `{chrom}` paths
  connect by file paths rather than `@` references. Choosing the module's
  `output_dir` and analysis name can keep a project's earlier result paths.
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
- recalling (new, from https://github.com/Bjarke-M/Primate-Recalling, the primate diversity
  panel's GATK pipeline): made on 2026-12-20 (commit f0939ab, not yet on
  GitHub). Lessons: gwf reruns a target whose output is missing, so a
  module cannot delete large intermediates; recalling empties them keeping
  their mtimes (`touch -r`) once used, and readers refuse empty files with
  a message. Fan-out that the original decided from job outputs
  (`os.path.isfile`) must be decided from configuration (sizes, committed
  tables). Specs run under /bin/sh with `set -u`, so `$SLURM_JOB_ID` must be
  guarded. Java (log4j) prints to stdout when the host name does not
  resolve, as in a walls box: never pipe a Java tool's stdout as data; give
  it /dev/fd/3 with `3>&1 1>&2`. A smoke run of many Java targets is slow
  (52 targets, 20 minutes): give the smoke task a timeout.
