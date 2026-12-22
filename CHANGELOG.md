# Changelog

## Unreleased — 0.2.0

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
- Update Blade examples to named apps. CI uses Okkama 0.12.1 plus the pinned
  companion std commit until a release containing representation is available.
