# PDFA collection and site rendering configuration

`rendering.yml` is the static, data-only rendering configuration for the PDF
Association documentation collection and site. It follows the
`Metanorma::Document::Collection::RenderingConfiguration` model shape from
`metanorma-document`: named sources, collection/edition/query selection,
named graph views, output layouts, profiles, outputs and site settings.

There is no custom build script in this repository and no navigation or
document-order list. Navigation, routes, search entries, redirects, metadata
and cross-document links are derived from the collection graph and the PDFA
taste site profile by the model pipeline.

## Configuration contents

### Sources

Two source repositories are declared with the `manifest` adapter:

* `spec-pdf-core` — the PDF Reference spine
  (`metanorma/pdfa-spec-pdf-core`, the private metanorma fork of
  `pdf-association/spec-pdf-core`; manifest `metanorma-pdfa.yml`,
  `options.role: spine`). It is a private repository, so the source declares
  a symbolic `credentials_ref` (`pdfa-spec-pdf-core`); the source adapter
  resolves the credential. No credential value is stored here.
* `pdfa-documents` — the PDF Association documents
  (`metanorma/mn-samples-pdfa`, manifest `metanorma.yml`,
  `options.role: members`).

Each repository owns its own document list in its manifest; this repository
does not duplicate that list. Sources are addressed by repository URL and a
branch ref (`main`), never by a hardcoded commit SHA. The source adapter
resolves `credentials_ref` symbolically; in the workflow the credential is
supplied to the `spec-pdf-core` checkout step from the shared metanorma org
secret `METANORMA_CI_PAT_TOKEN` (org-level, visibility all; no new per-repo
secret is needed). That token has read access to the four private metanorma
forks (`metanorma/pdfa-spec-pdf-core`, `metanorma/pdfa-pdf-core-art`,
`metanorma/pdfa-pdf-core-examples`, `metanorma/pdfa-publication-info`);
because the fork's `.gitmodules` still points at the `pdf-association`
submodule URLs, the workflow rewrites them to the metanorma/pdfa-* forks with
a `git config url...insteadOf` rule before the recursive checkout.

Local checkouts are supplied as pipeline source root overrides (repeatable
`--source-root NAME=DIR`, or the `source_roots` option of
`Collection::Pipeline.load`); the configuration itself contains no machine
paths. A source declared by URL with no override, and no local `root`, is
reported as `source_root_missing` rather than silently read from the
configuration directory.

The spine source's `options.aliases` declares published citation aliases for
its document (for example `ISO 32000-2`). Bibliography entries in other
documents that identify the spine by that designation resolve to the spine's
route instead of a local bibliography anchor; bibliography entries whose
title or identifiers match another collection document resolve the same way
in the reverse direction.

### Collection, edition and query

`collection: pdfa`, `edition: current` and a `query` selecting `publication`
nodes identify the collection scope. `parameters` declares the `locale` and
`edition` values a consumer may bind.

### Views

Views are declarative graph queries that yield entries with derived context
(title, address, anchor, ancestors, outgoing links). They never slice or
duplicate content:

* `site-pages` — routable site entries at publication, edition, spine part,
  section, annex and document grains.
* `document-pages` — document-view entries at publication and document grains.
* `spine-sections` — edition, part, section and annex entries of the
  `spec-pdf-core` spine.

### Output layouts

Layouts map view entries to output envelopes:

* `site-routes` — `one-entry-per-route`, path template
  `{ancestor_path}/{slug}.html`.
* `site-static-files` — `one-entry-per-file`, the same path template for
  multipage static files.
* `whole-publication` — `single-publication`, path template `{root}.pdf`.

Paths are deterministic expansions of node identity and traversal context.
There are no section-splitting settings; output boundaries are layout data.

### Profiles

Profiles reference the data-only PDFA taste package through the profile
resolver's taste-package source (`metanorma-taste`) by taste and
package-relative file; the PDFA taste data itself is owned by the
`metanorma-pdfa` gem at `data/pdfa/`:

* `pdfa-site` — `data/pdfa/site.yaml` (kind `site`).
* `pdfa-theme` — `data/pdfa/theme.yaml` (kind `theme`).
* `pdfa-pdf` — `data/pdfa/pdfa.xsl` (kind `pdf`).

`site.metadata.site_profile` binds the `pdfa-site` profile to the site
settings, whose metadata, search and routing defaults mirror that profile.
The `metanorma-pdfa` package remains the owner of brand, palette, typography,
labels and profile assets; nothing from it is duplicated here.

### Outputs

* `site_spa` — kind `site-spa`, view `site-pages`, layout `site-routes`,
  profile `pdfa-site`, destination `_site`.
* `site_static` — kind `site-static`, view `site-pages`, layout
  `site-static-files`, profile `pdfa-site`, destination `_site-static`.
* `pdf` — kind `pdf`, view `site-pages`, layout `whole-publication`,
  profile `pdfa-pdf`, destination `build/pdf`.

The two site outputs share the same view and path template, so they serialize
the same routes and content from the same site model; only the output kind
and destination differ. The `pdf` output is declared with the
`single-publication` layout and the `pdfa-pdf` profile; the collection
pipeline currently supports the `site-spa` and `site-static` serializers and
reports `pdf` as `skipped` with an `unsupported_output_kind` warning, so the
declared output is never silently dropped.

### Site settings

`site` declares the base URL, routing policy, metadata (with the
`site_profile` reference), and search defaults. Navigation overrides,
navigation lists, document-order lists and executable configuration are not
present.

## How metanorma-document consumes the configuration

The `metanorma-document` collection pipeline runs the configuration end to
end from one command:

```sh
bundle exec metanorma-document collection validate \
  --config rendering.yml \
  --source-root pdfa-documents=/path/to/mn-samples-pdfa \
  --source-root spec-pdf-core=/path/to/spec-pdf-core

bundle exec metanorma-document collection build \
  --config rendering.yml \
  --source-root pdfa-documents=/path/to/mn-samples-pdfa \
  --source-root spec-pdf-core=/path/to/spec-pdf-core \
  --compile --compile-dir build/compiled --destination-root .
```

The `plan` action resolves views, layouts, profiles, destinations and routes
without writing files; `build` emits the declared outputs. With `--compile`,
the pipeline's source compiler compiles each document node's AsciiDoc source
(first bound from the manifest adapter) to presentation XML using the
document's `:mn-document-class:` flavor, stages its referenced images and
attachments, and parses the presentation XML into the payload model that the
`SiteModel` serializers render. The compilation cache directory is reused
unless `--force-compile` or `--no-compile-cache` is given.

Internally the same steps are available as a library:

1. Load the file through the typed model:
   `Metanorma::Document::Collection::RenderingConfiguration.from_yaml(...)`
   (`ConfigurationLoader.load_file`).
2. Materialize each `sources` entry with its registered source adapter
   (`SourceAdapter.for(source.adapter)`) using the source root overrides,
   and merge the resulting graphs.
3. Compile source documents when requested
   (`Metanorma::Document::Collection::SourceCompiler`) and supply the
   payload models and roots to the pipeline.
4. Select entries through the named `views` and resolve each output's
   `layout` and `profile`.
5. Build the site model with `Metanorma::Document::SiteModel.build`; both
   site serializers (`SpaSerializer` and `StaticSerializer`) consume the same
   model, including the taste site/theme profile data, routes, navigation,
   search, redirects, sitemap, robots and 404.
6. Emit each output to its declared `destination` (resolved under
   `--destination-root` when given) and report the machine-readable summary
   (`--report FILE`).

The configuration is plain YAML data and can also be serialized to JSON by
the same model; it contains no templates, scripts or expressions.

`scripts/build-graph` is a legacy/local helper retained for inspection only:
it writes a deterministic collection graph YAML/JSON from local checkouts. The
collection pipeline build above does not use it (sources are materialized
through the source adapters), so it is not needed for builds.

## Validation

`scripts/validate-config` is a standard-library Ruby validator with no
dependency on unreleased gems or the network:

```sh
ruby scripts/validate-config validate
ruby scripts/validate-config validate --taste-dir /path/to/metanorma-pdfa
ruby scripts/validate-config selftest
```

`validate` checks:

* the configuration shape, allowed keys and value types against the
  collection rendering model;
* reference integrity (view/layout/profile names, output kinds, duplicate
  names, destination collisions);
* path safety for source paths and manifests, profile files, layout path
  templates, output destinations, site routes and redirects (no absolute
  paths, backslash escapes, null bytes or relative traversal);
* the data-only contract: no scripts, code keys/tags, templates, navigation
  or document-order keys, section-splitting fields, inline credentials or
  hardcoded commit SHAs;
* required PDFA outputs (`site-spa`, `site-static`, `pdf`), shared site view
  and path template, the `pdfa-site` profile reference, and consistency with
  the PDFA taste site profile when a `metanorma-pdfa` checkout is available
  (`--taste-dir`, `PDFA_TASTE_DIR`, or a sibling `../metanorma-pdfa`
  checkout). In that case the profile file must exist inside the taste
  package (no symlink escape), declare `id: pdfa` with both site outputs,
  resolve all of its file references, and agree with the site metadata and
  search settings here.

`selftest` applies negative mutations (navigation list, split field, missing
references, unsafe paths, hardcoded SHA, executable content, traversal in
layout/profile paths, credential value, unknown predicate, missing site
profile reference, non-https URL) and verifies that each is reported as an
error.
