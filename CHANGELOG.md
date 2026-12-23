# Changelog

## Unreleased — 0.2.0

- Refuse SVG and MathML roots at compile time, including through INCLUDE/WRAPPER,
  with `TemplateFailure.unsafe`: `SVG and MathML are not checked by this engine`.
  Foreign content awaits namespace-aware context tracking.
- Refuse interpolation in `imagesrcset` and all `<meta content>` values, including
  refresh navigation, regardless of `http-equiv` or attribute order. Static meta
  content and content attributes on other tags remain supported.
- Preserve definite between-attribute states at branch joins: completed quoted
  values can be followed by another attribute without requiring an extra separator.
  Pending conditional boolean names retain their ambiguity guards.
- Retain provider strings natively and check their length against remaining output
  before emission, avoiding Json conversion and full-size copies before refusal.
- Require absolute installer prefixes after checking allowed characters, to keep
  generated uninstaller paths independent of the working directory. Avoid Python
  3.9-only prefix/suffix APIs; document Python 3.8+ as the installer prerequisite.

- Accept std `Representation` and inline `Field` contexts in compiled templates;
  preserve `render(name:, data: Json)` without stringify/parse conversion.
- Add `Views.render` for completed HTML/text/JSON HTTP responses and
  `render_to_string` for the same output as strings. HTML is the default;
  JSON has no template. Keep data/indexes local to each render.
- Index only entered records and sequences, with bounded immediate references.
  Repeated scalar reads remain behavioral. Document resource-owner lifetimes,
  sequence buffering, stable element references and application consistency.
- Preserve Template Toolkit-style syntax, INCLUDE/WRAPPER, strict expressions,
  HTML context validation and escaping. Refuse equality of records/lists instead
  of incorrectly treating two containers of the same kind as equal.
- Move internal diagnostics from `src/value` to `src/failure`; code directly
  importing TemplateFailure/TemplateLocation must update that import.
- Add an end-to-end controller example with orders, profile and campaign data,
  two requests, and no mandatory page/presentation classes.
- Require Okkama 0.14.0 or a 0.13 nightly with std representation; CI installs
  a checksum-verified nightly without a cross-repository std override.
- Migration: `TemplateValueKind.json` is now `TemplateValueKind.data`.
  Direct users of `TemplateScope(Json(...))` must wrap the Json in
  `TemplateData(json: ...)` from `src/data`; public compiled render calls keep
  their Json overload. `TemplateValue.json()` preserves Json containers and
  refuses behavioral containers with `TemplateFailure.wrong_kind`.
- Container `==` and `!=` now both refuse with `TemplateFailure.wrong_kind`;
  scalar/null equality remains supported.
- Data limits count provider describe calls and retained child references only;
  cached containers cost nothing. Direct Json input and generated values are
  exempt, preserving existing JSON render limits. Depth bounds apply to providers.
  Wrapper captures have independent output bounds, avoiding double counting.
- HTML checking newly refuses divergent branch contexts, loop bodies that change
  context, interpolation in srcdoc/codebase/manifest/ping, and templates (including
  partials/layouts) ending outside text. Conditional safe boolean attributes remain
  supported. INCLUDE/WRAPPER must start and finish in text.
- Fix missing root synthetic names, filtered argument observations, and direct
  JSON size access. Narrow diagnostic guarantees to the locations/traces delivered.
- Resolve relative test directories before changing directory.

- Preserve pending boolean attribute names at HTML branch joins; reject ambiguous
  `=`/name continuations while accepting optional flags with either whitespace placement.
  Permit equivalent static script branches by retaining only end-tag prefixes.
- Track self-closing script/style syntax as raw text and textarea/title as RCDATA;
  escape interpolations in RCDATA and refuse engine markup there. Refuse unsupported
  special elements, script escaped states, and nonplain raw-text end tags with an
  explicit unsafe diagnostic. Restrict declarations/comments, processing instructions
  and malformed end-tag openers as documented in README.
- Refuse FOREACH inside tags to prevent generated duplicate attributes. Static
  duplicates retain browser first-value semantics. Report unterminated attributes
  at source EOF with a complete reason; missing entry templates carry name/location/trace.
- Walk JSON FOREACH by index after each iteration check, avoiding eager wrappers.
  Observe the selected `default` fallback once when passing include/wrapper arguments.
  Check input and escaped lengths before constructing HTML escape output.
- `TemplateValue.json()` now returns null for missing values and the actual markup
  string for engine markup; both previously returned an empty JSON string.
- Harden installer selection against shuffled/draft/malformed releases, ambiguous
  or absent archives/checksums, and wrong download origins. Require exact GitHub
  HTTPS release URLs, supported platform names, numeric stable versions and safe
  prefixes (ASCII letters/digits plus `/._+~-`, no spaces or shell metacharacters).
- Expand regressions for HTML joins/raw text/RCDATA, checked malformed providers,
  explicit JsonRepresentation bounds, wrapper capture/emission and installer failures.
