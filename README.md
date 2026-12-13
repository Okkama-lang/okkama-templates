# templates

Templates for Okkama in the style of [Template Toolkit 2](https://template-toolkit.org/docs/manual/Directives.html):
HTML pages, email and reports, compiled once and rendered with read-only JSON data. Pure Okkama (0.7.5 or later).
It borrows Template Toolkit's syntax and composition (`INCLUDE`, `WRAPPER`, `FOREACH`), not its semantics: it is not
a drop-in replacement, and the differences are listed below.

```typescript
let pages = TemplateLibrary(
    sources: [
        "layout": "<main>[% content %]</main>",
        "order": "<li>[% order.number %]: [% order.customer %]</li>",
        "orders": "[% WRAPPER layout %][% FOREACH order IN orders %][% INCLUDE order %][% END %][% END %]"
    ],
    mode: TemplateMode.html
).compiled();
pages.render(name: "orders", data: ParsedJson(text).root());
```

## Installation

```toml
[dependencies]
templates = { path = "../okkama-templates", version = "0.1.0" }
```

with this repository checked out beside your project; `blade sync` installs it into `pkg/templates`.

## Using it

- `TemplateLibrary(sources:, mode:, limits:)` holds named sources. They are the only templates an `INCLUDE` or
  `WRAPPER` can reach: no file system, network, application objects, plugins or code. To keep templates in files,
  read them yourself (from a directory you choose) and pass the text.
- `compiled()` lexes and parses every template once. A syntax error, an `INCLUDE` of an unknown name and a value in an
  unsafe HTML position all fail here, before any render.
- `render(name:, data:)` renders one template of the compiled library over a `Json` value; the compiled library is
  immutable and renders any number of data sets.
- `TemplateMode.html` escapes values for HTML; `TemplateMode.text` writes them as they are, for email and reports.

Failures are `TemplateFailure`: `syntax`, `missing`, `wrong_kind`, `include`, `unsafe` and `limit`, each with the
template's name, line and column (`orders:3:5`) and, while rendering, the include trace (`orders > order`).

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

`TemplateLimits(source:, nesting:, includes:, iterations:, output:)`: characters of one template's source (1 MiB),
nesting of blocks in one template (32), depth of `INCLUDE`/`WRAPPER` (16), loop iterations of one render (100 000) and
output characters of one render (4 MiB). Exceeding one is `TemplateFailure.limit`. An `INCLUDE` cycle is
`TemplateFailure.include` naming the cycle.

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

## Example

`examples/orders.ok` renders an order list inside a shared page layout, with an empty state and an item partial, from
one compiled library over two data sets, then a plain-text receipt email; `examples/orders.out` is its output.

## Tests

```sh
scripts/okkama-tests.sh    # clean Blade project, blade build and run of the example (output compared), unit tests
```

The unit tests cover parsing, nesting, local scopes, missing data, escaping, every directive and filter, refused HTML
positions, unknown directives and includes, cycles and every bound.

## License

Licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or <https://www.apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <https://opensource.org/licenses/MIT>)

at your option.

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in this package by you,
as defined in the Apache-2.0 license, shall be dual licensed as above, without any additional terms or conditions.
