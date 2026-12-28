# munch-group gwf module template

A [Copier](https://copier.readthedocs.io) template for munch-group gwf
analysis modules: repositories that each wrap one analysis as part of a
[gwf](https://gwf.app/) workflow, and that projects combine by adding them as
git submodules. A new module gets:

- a generic interface: the module's configuration is a section of an
  `analyses.yml`, checked against a schema, and `build()` adds its targets to
  any gwf workflow. The same `workflow.py` runs one module standalone or many
  modules in a parent project, with references between their outputs
  (`"@module:step/analysis:output"`);
- reproducible results: committed `pixi.lock`, jobs in a frozen pixi `tool`
  environment, specs stamped with the hashes of the lock file and scripts (so
  targets rerun when they change, and not when the project moves), refusal to
  run with uncommitted changes, and a `provenance.json` per module use;
- standard notebooks (`notebooks/nb01_*.ipynb`, ...), which the workflow runs
  for every analysis in name order, and which a project can copy, edit and
  have run in place (`docs/submodule.qmd`, "Notebooks");
- unit tests and a smoke run of the whole example workflow (local backend),
  run by CI; a module whose example needs software or data CI cannot fetch
  (a licence to accept, restricted data) answers `smoke_in_ci: false`, and
  CI runs only its unit tests;
- `pixi run release <major|minor|patch>`, which runs `pixi run
  release-check` (clean tree, current lock file, unit tests and smoke run,
  in a fresh clone) and commits the new version in `pixi.toml`; pushing
  `main` is then all it takes: CI's release job tags it and makes the
  GitHub release once the tests pass;
- a Quarto documentation site, deployed to GitHub Pages from Actions;
- the same pixi tasks as the other munch-group templates (`test`, `lint`,
  `format`, `docs`, `commit`, `release-check`, `release`), plus `smoke` and
  `install-envs`;
- a weekly workflow that opens a pull request when the template has a new
  release.

The project files are in [`project/`](project/); `copier.yml` holds the
questions. Everything else in this repository is about the template itself.

## Create a module

```bash
pixi exec copier copy gh:munch-group/munch-group-tool my-module
cd my-module
git init -b main
pixi install --all          # creates pixi.lock, which must be committed
pixi install --manifest-path notebooks/pixi.toml   # and notebooks/pixi.lock
pixi run test
pixi run smoke
git add -A && git commit -m "Create my-module from template"
gh repo create munch-group/my-module --public --source . --push
```

In a walls box, where git cannot reach GitHub, create the repository with
`gh repo create munch-group/my-module --public` outside the box and push
through walls; `tools/release.sh` reads the repository from `origin`, which
walls does not add:

```bash
git remote add origin https://github.com/munch-group/my-module.git
walls push --setup https://github.com/munch-group/my-module.git
walls push main
```

Then replace the example analysis (GC content in windows) with your own:
`SCHEMA` and `build()` in `<package>_workflow.py`, the scripts in
`scripts/`, the software in `[feature.tool.dependencies]` of `pixi.toml`, the
example in `analyses.yml` and `data/`, the tests, and the docs pages
`configuration.qmd` and `outputs.qmd`, and fill in `module.yml` (what the
module does, for the module catalogue). The module's `CLAUDE.md` and
`docs/developing.qmd` list the rules `build()` must follow.

Once, on GitHub: set Settings → Pages → Source to "GitHub Actions" (or
`gh api -X POST repos/munch-group/my-module/pages -f build_type=workflow`):
"Render and Publish" deploys the docs from a workflow artifact, with no
`gh-pages` branch. The `TEMPLATE_UPDATE_TOKEN` org secret must be available
for template updates (see munch-group-library's README: the same token
serves all templates).

## How modules fit together

```
parent-project/
  analyses.yml          modules: {itrails: {path: modules/itrails, ...}, ...}
  workflow.py           from the template (the same file as in every module)
  _gwfmodule.py         from the template
  .gwfconf.json         {"use_spec_hashes": true}
  pixi.toml / .lock     default env with gwf and pyyaml
  modules/itrails/      git submodule, at a release tag
  modules/relate/       git submodule
```

`workflow.py` reads `analyses.yml`, loads each module's `*_workflow.py` by
path under a unique name (no `sys.path` changes, so modules cannot shadow
each other or the tools they wrap), resolves references to earlier modules'
outputs, and calls `build(gwf, section, prefix=key, output_dir=...)`. Each
module loads its own copy of `_gwfmodule.py`, so modules made from different
template versions work side by side.

Until there is a project template, make a parent project by copying
`workflow.py`, `_gwfmodule.py`, `.gwfconf.json` and `.gitignore` from any
module; `tools/render-test.sh` builds one.

## Updating modules

The template is versioned with git tags (`v1.0.0`, ...). Each module records
the version it was made from or last updated to in `.copier-answers.yml`,
and its "Template update" workflow opens a pull request every Monday when
there is a newer release. By hand:

```bash
pixi exec copier update     # needs a clean working tree
pixi install --all && pixi run test && pixi run smoke
git commit -am "Update from template"
```

In a walls box copier cannot fetch the template from GitHub. Point it at a
local checkout of this repository instead (the URL must include `.git`):

```bash
export GIT_CONFIG_COUNT=1 \
  GIT_CONFIG_KEY_0=url.$HOME/path/to/munch-group-tool/.git.insteadOf \
  GIT_CONFIG_VALUE_0=https://github.com/munch-group/munch-group-tool.git
pixi exec copier update --vcs-ref vX.Y.Z
```

## Changing the template

- Edit files under `project/`. Files ending in `.jinja` are rendered, with
  the suffix removed; all other files are copied as they are. File names
  are rendered too (`[[ package_name ]]_workflow.py`).
- Template variables use square brackets, `[[ project_name ]]` and
  `[% if ... %]`, because the project files use `{{ }}` themselves.
- `_gwfmodule.py`, `workflow.py`, `tools/` and the CI workflows
  are owned by the template: projects do not edit them, so updates to them
  merge without conflicts. Bump `HELPER_VERSION` in `_gwfmodule.py` when it
  changes, and keep it backward compatible within a major template version:
  parents run it alongside modules' older copies.
- Keep changes to the files projects edit (`pixi.toml`, `analyses.yml`, the
  example module, README) small: every such change is a likely conflict in
  every module.
- Do not add generated files (`pixi.lock`).

Render the working tree, uncommitted changes included, and test it, as
"Template CI" does on every pull request and every Monday:

```bash
tools/render-test.sh        # renders into _render/
```

It runs the module's unit tests and smoke run, then builds a parent project
with the module as a submodule and checks that the parent runs with the
uncommitted-changes check on, that a copy of the project elsewhere reruns
nothing, and that editing a module script reruns exactly the targets that
depend on it.

## Releasing the template

In your checkout of `main`, with everything committed:

```bash
tools/release.sh minor --dry-run
tools/release.sh minor      # or major, patch, an exact version; --pre for an rc
walls push main             # git push, if no walls box ever ran in this folder
```

`tools/release.sh` needs no network: it writes the new version to
`VERSION` and commits it as "Release vX.Y.Z". When that commit reaches
GitHub, Template CI's release job (`project/tools/publish-release.sh`)
waits for the render test to pass and creates the tag and the GitHub
release. It runs on every push to `main` and does nothing unless `VERSION`
is newer than every release, so a failed test just delays the release to
the next push that passes. Releasing a module works the same way, with the
version in its `pixi.toml` (`pixi run release minor` in the module; it runs
`release-check` first).

Use a major version when modules need manual work beyond resolving
conflicts (say what in the release notes).

## Moving existing modules onto the template

There is no automatic migration: the existing modules differ too much. For
each, render the template into the repository on a new branch
(`copier copy --overwrite gh:munch-group/munch-group-tool .`, answering with
the repository's names), then move the analysis into `SCHEMA` and `build()`.
See CLAUDE.md for notes on itrails, relate1Kgenomes and rfmix.
