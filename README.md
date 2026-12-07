# Localize Person Names

Locale-aware person name formatting built on the Unicode CLDR [Person Names](https://www.unicode.org/reports/tr35/tr35-personNames.html) specification and the [Localize](https://hexdocs.pm/localize/) library.

## Features

* **CLDR person-name formatting** — order, length, usage and formality resolved from CLDR data for every Localize locale, and tested against CLDR's own conformance suite.

* **Script-aware initials** — initials use UAX #29 extended grapheme clusters from `unicode_string`, which Brahmic scripts need.

* **Existing structs** — the `Localize.PersonName.Convertible` protocol or the `Localize.PersonName` behaviour lets domain structs such as `%User{}` format directly.

* **MF2 messages** — `Localize.PersonName.MF2` provides a `:personName` function for `Localize.Message` templates.

* **Ecto storage** — the optional `Localize.PersonName.Ecto.Map.Type` stores a name as `jsonb` with its parts intact.

* **String conversion** — `String.Chars` and `Localize.Chars` implementations format a name with the current locale's defaults.

* **Formatting locale switching** — the opt-in `:locale_switching` option formats a name in its own script's conventions.

## Supported Elixir and OTP versions

Requires **Elixir 1.17** or later on **OTP 26** or later.

## Installation

```elixir
def deps do
  [
    {:localize_person_names, "~> 1.3"}
  ]
end
```

Initials are taken from the words of a name, which `unicode_string` finds by word-break segmentation. For names written in Chinese, Japanese, Thai, Lao, Khmer or Burmese that needs its dictionaries, which are not part of its Hex package. Download them after `mix deps.get`:

```bash
mix unicode.string.download.dictionaries
```

Without them, a name in one of those scripts can give an initial for each piece of a word: the Khmer given name សុខា gives `សុ. ខា.` rather than `សុ.`. Names in other scripts are unaffected. The [unicode_string Dictionaries guide](https://hexdocs.pm/unicode_string/dictionaries.html) covers releases, CI and Docker.

## Quick start

Create a person name, then format it with the defaults (a length, formality and addressing usage that come from the formatting locale), with explicit options, or in another locale. Japanese joins foreign name parts with `・` and places the title after the name; names are never transliterated.

```elixir
iex> {:ok, name} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
iex> Localize.PersonName.to_string(name)
{:ok, "José"}
iex> Localize.PersonName.to_string(name, format: :long, formality: :formal, usage: :referring)
{:ok, "Mr. José Valim Ph.D."}
iex> Localize.PersonName.to_string(name, locale: :ja)
{:ok, "José・ValimMr."}
```

### Options

* `:format` — `:short`, `:medium`, or `:long`. Controls how many name parts appear. Default is derived from the formatting locale.

* `:usage` — `:addressing` (speaking to someone), `:referring` (speaking about someone), or `:monogram` (abbreviated, e.g., initials). Default is `:addressing`.

* `:formality` — `:formal` or `:informal`. Controls whether titles, credentials, and full names are used versus nicknames and abbreviated forms. Default is derived from the formatting locale.

* `:order` — `:given_first`, `:surname_first`, or `:sorting`. Default is derived from the person name's locale and the formatting locale.

* `:locale` — The formatting locale. Default is `Localize.get_locale()`.

### Person name fields

| Field | Description | Example |
|-------|-------------|---------|
| `given_name` | Primary given name (required) | "José" |
| `surname` | Family name | "Valim" |
| `title` | Honorific | "Mr.", "Dr." |
| `other_given_names` | Middle name(s) or patronymic | "Carlos" |
| `informal_given_name` | Nickname or casual form | "Zé" |
| `surname_prefix` | Tussenvoegsel / particle | "von", "de" |
| `other_surnames` | Secondary/maternal surname | "González" |
| `generation` | Generation marker | "Jr.", "III" |
| `credentials` | Accreditation | "Ph.D.", "MD" |
| `preferred_order` | Explicit ordering preference | `:given_first`, `:surname_first` |
| `locale` | Locale of the name data | `"pt"`, `Localize.LanguageTag.t()` |

## Integrating existing structs

Any struct can participate in person name formatting, either through the `Localize.PersonName.Convertible` protocol or through the `Localize.PersonName` behaviour. See [Integrating existing name structs](https://hexdocs.pm/localize_person_names/integrating_existing_structs.html) for the full comparison and recommendations.

## MF2 message formatting

A `:personName` MF2 function is provided as `Localize.PersonName.MF2` for use with [Localize.Message](https://hexdocs.pm/localize/Localize.Message.html). See [Using Localize.PersonName with Localize.Message](https://hexdocs.pm/localize_person_names/message_formatting.html) for formal and informal worked examples.

## Conformance

### Test coverage

36,960 tests across 110 CLDR locales, 0 failures. Test data is from the CLDR person name test suite, which provides format conformance tests for each locale covering all combinations of order, length, usage, and formality.

### Locale coverage

The test data mirrors CLDR's `common/testData/personNameTest` directory exactly: 111 locale files as of CLDR 49. 110 pass all tests. The one excluded locale is documented in the [CLDR specification conformance](https://hexdocs.pm/localize_person_names/conformance.html) guide and summarised below:

| Locale | Failures | Cause |
|--------|----------|-------|
| my | 1 | Word-break segmentation keeps the transliterated syllables `ဘရူ` of a Myanmar surname as one word where CLDR expects two, so one initial is missing. |

### Specification deviances

See [CLDR specification conformance](https://hexdocs.pm/localize_person_names/conformance.html) for detailed analysis of these issues:

1. **Empty field removal with grouping punctuation** (cs, sk) — Fixed in this implementation by detecting parentheses/brackets during literal coalescing.

2. **Initial derivation requires UAX #29 grapheme clusters** — Spec says "first grapheme cluster" without specifying UAX #29. This implementation uses UAX #29 extended grapheme clusters via `unicode_string`, which is required for correct initials in Brahmic scripts.

3. **Malayalam sample names contain a digit homoglyph** (ml) — CLDR 49 spells a sample name with U+0D6A digit four where the chillu U+0D7C is meant. Harmless here since initials follow the reference formatter's rule, but worth an upstream fix.

4. **Format selection tiebreaker** and **yo_BJ test data mismatch** — Historical. Both concerned regional test files CLDR retired in CLDR 45; the analysis is kept in the guide.

## Known limitations

See [TODO.md](https://github.com/elixir-localize/localize_person_names/blob/v1.3.0/TODO.md) for tracked implementation gaps.

## Documentation

* [Integrating existing name structs](https://hexdocs.pm/localize_person_names/integrating_existing_structs.html) — two ways to wire existing domain structs (`%User{}`, `%Customer{}`, etc.) into the formatter: the `Localize.PersonName.Convertible` protocol (recommended) and the `Localize.PersonName` behaviour.

* [Using Localize.PersonName with Localize.Message](https://hexdocs.pm/localize_person_names/message_formatting.html) — integrating person name formatting into MF2 message templates via a custom function, with formal and informal worked examples.

* [Cultural naming conventions](https://hexdocs.pm/localize_person_names/cultural_naming_conventions.html) — a field guide to how naming differs across cultures, the risks of getting it wrong, and how this library addresses them.

* [CLDR specification conformance](https://hexdocs.pm/localize_person_names/conformance.html) — where CLDR's test data and the specification text disagree, and how this implementation resolves each case.

Full API documentation is on [HexDocs](https://hexdocs.pm/localize_person_names).

## License

Apache License 2.0. See [LICENSE.md](https://github.com/elixir-localize/localize_person_names/blob/v1.3.0/LICENSE.md).
