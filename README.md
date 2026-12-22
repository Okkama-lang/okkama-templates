# templates

Templates for Okkama in the style of [Template Toolkit 2](https://template-toolkit.org/docs/manual/Directives.html):
HTML pages, email, reports and JSON responses over the standard-library behavioral
`Representation` protocol. Existing `Json` inputs remain supported by the compiled-template API.
It borrows Template Toolkit's syntax and composition (`INCLUDE`, `WRAPPER`, `FOREACH`), not its semantics: it is not
a drop-in replacement, and the differences are listed below.

```typescript
import "pkg/templates/src/views" take Views, Format;
import "representation" take Field, Record, Rows;

// Configure once; sources may be read from application-chosen files at startup.
let views = Views(html: [
    "orders": "<h1>[% profile.name %]</h1>[% FOREACH order IN orders %]<p>#[% order.number %]</p>[% END %]"
]);

// In the handler, after authorized application-service reads:
views.render("orders",
    Field("orders", Rows(orders, (order is Order) is @Field {
        [Field("number", order::Details::number)];
    })),
    Field("profile", Record(Field("name", profile::Public::name))),
    Field("campaign_id", campaign_id)
);
```

`render` returns a normal `Responding` with a complete UTF-8 body. Domain classes
need no template-specific methods or page wrapper; only the fields explicitly
passed are visible. The runnable [page example](examples/page.ok) includes the
controller, three service fixtures, routing, and two requests without a network.

```typescript
views.render("orders", Field("name", "Ada"));              // HTML response
views.render("receipt", Format.text, Field("name", "Ada")); // text response
views.render(Format.json, Field("name", "Ada"));             // JSON, no template
views.render_to_string("orders", Field("name", "Ada"));    // completed HTML string
```

These calls illustrate format selection; configure the corresponding named
sources (`html:` and `text:`) and pass the fields each template uses. Both
operations also accept a `Representation`, for example a domain object's
`order::Presentation::value`. A string is a return type, not a fourth format.
JSON uses the std serializer directly; it never renders then parses a template.

## Installation

```toml
[dependencies]
templates = { path = "../okkama-templates", version = "0.2.0" }
```

with this repository checked out beside your project; `blade sync` installs it into `pkg/templates`.

This change requires the companion `Okkama-lang/okkama` representation library.
Until its release, use the official **0.12.1** compiler with
`OKKAMA_STDLIB_DIR=/absolute/path/to/okkama/std` at commit
`cd969a84bb56cf44cfe1f7f99f280f4525fa6320`. CI pins that same commit; stock 0.12.1 alone does not
contain the new modules. No compiler changes are required.

## Using it

- `TemplateLibrary(sources:, mode:, limits:)` holds named sources. They are the only templates an `INCLUDE` or
  `WRAPPER` can reach: no file system, network, arbitrary method dispatch, plugins or code. To keep templates in files,
  read them yourself (from a directory you choose) and pass the text.
- `compiled()` lexes and parses every template once. A syntax error, an `INCLUDE` of an unknown name and a value in an
  unsafe HTML position all fail here, before any render.
- `CompiledTemplates.render(name:, data:)` accepts a `Representation` or an existing `Json` and returns a string.
  `compiled.render("name", Field(...), ...)` composes a record inline. Existing JSON calls keep their behavior.
- `Views(html:, text:, limits:)` caches the compiled libraries on first use, independently for each format.
  Only compiled templates are shared. Every render has separate data indexes, bounds and output.
  Concurrent first use can compile the same library more than once; no request data enters that cache.
- `TemplateMode.html` escapes values for HTML; `TemplateMode.text` writes them as they are, for email and reports.

Template failures are `TemplateFailure` (from `pkg/templates/src/failure`): `syntax`, `missing`, `wrong_kind`, `include`, `unsafe` and `limit`, each with the
template's name, line and column (`orders:3:5`) and, while rendering, the include trace (`orders > order`).
Data-budget and unsupported-byte errors currently have no template location. A broken provider contract raises
std `InvalidRepresentation`; provider errors propagate. JSON format may raise `RepresentationJsonError` or `JsonError`.

## Syntax

| Construct | Example | Notes |
|---|---|---|
| show a value | `[% order.customer.name %]`, `[% GET total %]` | dotted names into objects; `.size` of a list, object or string |
| literals | `'text'`, `"text"`, `42`, `1.5`, `true`, `false`, `null` | `\n`, `\t`, `\\` and the quote escape in strings |
| comparisons | `==`, `!=`, `<`, `<=`, `>`, `>=` | numbers with numbers, strings with strings (code points), booleans and nulls for `==`/`!=` |
| logic | `AND`, `OR`, `NOT`, `( … )` | also `and`, `or`, `not` and `!` |
| conditions | `[% IF a %]…[% ELSIF b %]…[% ELSE %]…[% END %]` | a condition must be `true` or `false` |
| loops | `[% FOREACH item IN list %]…[% END %]` | `loop.index` (from 0), `loop.count` (from 1), `loop.first`, `loop.last`, `loop.size` |
| includes | `[% INCLUDE item label=x, n=loop.count %]` | named arguments; the included template sees the caller's names and its arguments |
| layouts | `[% WRAPPER layout title='Orders' %]…[% END %]` | the body is `content` inside the wrapper |
| filters | `[% name \| trim \| upper %]`, `[% nick \| default('anonymous') %]` | `upper`, `lower`, `trim`, `default(value)` |
| comments | `[%# a note %]` | |
| whitespace | `[%- … -%]` | removes spaces and one line break before or after |

Values, `missing` and `null`:

- A name that is not in the data is a `missing` failure when it is shown, compared or looped over; `| default(…)`
  replaces a missing, `null` or empty value (empty string, list or object). There is no silent empty string.
- `null` cannot be shown (`| default` it). Lists and objects cannot be shown.
- Loop, include and wrapper names are local: a binding inside never changes the caller's names, and an inner
  `FOREACH x` shadows an outer `x` only inside it.

## HTML

In `TemplateMode.html` every value is escaped (`& < > " '`) and may stand only in text or in a quoted value (`"…"` or
`'…'`) of an ordinary attribute. The position is decided at compile time from the template's own text, read in source
order, the text of every branch included. A value anywhere else is refused with `TemplateFailure.unsafe`:

- inside a tag or an attribute name, in an unquoted attribute value, in a comment;
- in `<script>` or `<style>`;
- in an event attribute (`on…`), in `style`, and in attributes that take a URL (`href`, `src`, `action`,
  `formaction`, `srcset`, `poster`, `cite`, `data`, `background`, `xlink:href`): build such attributes in code,
  where you can check them.

An `INCLUDE` and a `WRAPPER` must stand in text. The HTML they render is a markup value that only the engine makes:
`content` inside a wrapper is not escaped a second time, but it too may stand only in text, and a value called
`content` in the data is just a string, escaped like any other. There is no raw filter and no way to mark data as
trusted markup.

## Bounds

`TemplateLimits(source:, nesting:, includes:, iterations:, output:, data:, depth:)`: characters of one template's source (1 MiB),
nesting of blocks in one template (32), depth of `INCLUDE`/`WRAPPER` (16), loop iterations of one render (100 000) and
output characters of one render (4 MiB). Exceeding one is `TemplateFailure.limit`. An `INCLUDE` cycle is
`TemplateFailure.include` naming the cycle. `data` bounds the total number of observations plus indexed child
references (100 000); `depth` bounds entered representation levels (64, reported as `InvalidRepresentation`).
The same depth and output bound apply to JSON; its member bound applies per container. Limits do not bound arbitrary
code inside a provider. Templates and providers are application code, not a general-purpose sandbox.

## Observation and lifetime rules

A record is enumerated once when first entered. Only its immediate child references
are indexed; unused children are never described. Nested indexes are created on
demand and discarded with the render. Scalars are read again on repeated template
lookups; each expression uses one observation for its type check and operation.
Membership is fixed after successful indexing, so use stable service results when
a consistent view matters. There is no implicit transaction or scalar snapshot.

A sequence is enumerated once when entered, retaining its immediate child references
so `size`, `loop.last`, `loop.size` and repeated loops work without a second pass.
This is **not an unbuffered stream**: sequence references occupy O(n) space, within
`data`. Element descriptions remain deferred. `Rows<T>` also defers its projection
until the individual row's fields are needed. A sequence must deliver independent,
stable element references, not a single mutable cursor reused for every position.

Keep owners of resource-backed representations alive until render returns. An
`Atomic` index retains references but does not extend resource lifetime. Resources
created only inside a `field` or `item` callback and destroyed on its return are
not valid deferred input. Returning an ordinary owning graph to the handler works
with existing Okkama rules. The renderer returns a completed string/response before
that handler scope ends; it does not require a separate application render session.

Resolve authorization, tenant identity, cross-service version/snapshot policies and
SQL reads in application services. Rendering does not establish consistency across
three data sources. Repeated behavioral reads can cause repeated SQL; prefetch or
batch them, and keep SQL values in the database's parameter-binding API.

## Differences from Template Toolkit

Not supported, and refused by name: `SET`, `CALL`, `DEFAULT`, `INSERT`, `PROCESS`, `BLOCK`, `MACRO`, `FILTER`, `USE`,
`PERL`, `RAWPERL`, `EVAL`, `TRY`/`CATCH`/`FINAL`/`THROW`, `WHILE`, `SWITCH`/`CASE`, `NEXT`, `LAST`, `RETURN`, `STOP`,
`CLEAR`, `META`, `TAGS`, `UNLESS`, `VIEW`, `DEBUG`. Also absent: variable assignment, method calls on data, virtual
methods other than `.size`, string concatenation (`_`), arithmetic, `INCLUDE` of files, plugins and Perl.

Deliberately different:

- Conditions are strict booleans; Template Toolkit treats `0`, `''` and undefined as false. Compare explicitly
  (`list.size > 0`, `name != ''`).
- A missing name is an error, not an empty string.
- Keywords are upper case only (`ANYCASE` off); lower-case `if` is a name.
- Comparisons do not convert between numbers and strings.
- HTML escaping is automatic in HTML mode; there is no `html` filter to forget.

## Examples

`examples/orders.ok` renders an order list inside a shared page layout, with an empty state and an item partial, from
one compiled library over two JSON data sets, then a plain-text receipt email; `examples/orders.out` is its output.
`examples/page.ok` uses `Views`, domain results and `Rows` for two HTTP requests; `examples/page.out` is its output.

## Tests

```sh
scripts/okkama-tests.sh    # clean Blade project, blade build and run of both examples (outputs compared), unit tests
```

The unit tests cover parsing, nesting, local scopes, missing data, escaping, every directive and filter, refused HTML
positions, unknown directives and includes, cycles, bounds, deferred projections, index reuse, fresh scalar reads,
exact numbers, representation validation, format selection and resource lifetime after completed rendering.

## License

Licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or <https://www.apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <https://opensource.org/licenses/MIT>)

at your option.

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in this package by you,
as defined in the Apache-2.0 license, shall be dual licensed as above, without any additional terms or conditions.
