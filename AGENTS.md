# Agent Context

**This repo:** `ffreis-platform-project-template` — public-safe website project
template with site-data contract validation, quality checks, and GitHub Actions OIDC
deployment workflows. Starting point for new website projects.

**Standards:** `renovate.json` extends `github>FelipeFuhr/ffreis-platform-standards:renovate/terraform`.
Fleet-wide policy (schedule, automerge, limits) is controlled in `platform/ffreis-platform-standards`.

## Non-obvious facts

- **Compiler is configured via env/secrets, not hardcoded.** `WEBSITE_COMPILER`,
  `WEBSITE_COMPILER_CLI`, `WEBSITE_COMPILER_REPO` control which compiler is used.
  This keeps the template generic while remaining compatible with the fleet compiler.

- **`src/data/site.contract.yaml` is the schema source of truth** for this template.
  Content repos validate against it. Do not remove or rename it.

- **The compiler executes a template literally named `layout`.**
  `ffreis-website-compiler` does
  `template.New("layout").Funcs(...).ParseFiles(layout/base.gohtml, partials/*.gohtml, <page>.gohtml)`
  (internal/sitegen/sitegen.go), so `src/templates/layout/base.gohtml` MUST wrap
  its markup in `{{ define "layout" }}…{{ end }}`. A bare HTML file there makes
  `"layout"` a name with no parse tree and every build dies with
  `html/template: "layout" is an incomplete template`. Pages must NOT invoke the
  layout themselves -- `ParseFiles` keys templates by base filename, so
  `{{ template "layout/base.gohtml" . }}` names nothing at all.

- **Assets are referenced relative to the assets dir, not the site root.**
  Write `href="css/common.css"` / `src="js/site.js"`, never
  `/assets/css/common.css`. The asset-usage validator keys files as
  `css/common.css` while an HTML ref normalises to `assets/css/common.css`, so
  an `/assets/`-prefixed path reports the file as BOTH "missing local asset
  reference" and "unused local css asset" at once.

- **Every `required:` path in `site.contract.yaml` must be consumed by a
  template.** The compiler fails with `required contract path not used by
  templates: <path>`. `site.domain` is consumed by the canonical link in
  `partials/head.gohtml`; delete that and site-data validation breaks.

- **`sitemap.yaml` has its own hand-rolled parser**
  (internal/sitemap/sitemap.go), not generic YAML. Top-level keys are exactly
  `base_url`, `default_lastmod`, `urls`; per-url keys exactly `path`,
  `lastmod`, `lastmod_from`, `changefreq`, `priority`. Anything else is
  `unsupported key`. The 404/500 pages are deliberately absent -- listing an
  error page in a sitemap asks search engines to index it, and nothing
  cross-validates sitemap entries against rendered pages.

- **Non-index pages compile to `<page>/index.html`, not `<page>.html`.**
  `make template-compile-check` therefore counts both depth-1 `*.html` and
  depth-2 `*/index.html`; a `-maxdepth 1` scan alone sees only `index` and
  diffs against all three page templates.

- **OIDC for credentials** — no static AWS keys in secrets. Temporary credentials
  only.

- **`src/data/` structure:**
  - `site.yaml` — stable site-wide config
  - `site.contract.yaml` — JSON Schema for data validation
  - `site.d/` — per-section overlays

## Structure

```
src/
  assets/        ← CSS, JS, images, fonts
  data/          ← site.yaml, site.contract.yaml, site.d/
  templates/     ← layout/, partials/, pages/
sanity/          ← optional sanity-check fixtures
.github/workflows/
```

## Build/test

```bash
make check       # full local quality bundle
```

## Keeping this file current

- **If you discover a fact not reflected here:** add it before finishing your task.
- **If something here is wrong or outdated:** correct it in the same commit as the code change.
- **If you rename a file, command, or concept referenced here:** update the reference.
