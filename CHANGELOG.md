# Changelog

All notable changes to this project will be documented in this file. This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [v1.3.0] — 2026-12-07

### Added

* `config :localize_person_names, cache_formats: false` turns off the `:persistent_term` cache of parsed person name patterns, which is on by default.

* `Localize.PersonName.from_struct/1` builds a validated name from a struct implementing the `Localize.PersonName` behaviour, returning `{:ok, name}` or `{:error, exception}` rather than raising.

### Changed

* Requires Localize 1.12 and `unicode_string` 2.4.3, reading a locale's data by `matched_locale_id` and its identity by `resolved_locale_id`. A `:locale` tag given to `Localize.PersonName.new/1` is now validated, so a tag from `Localize.LanguageTag.new/1` formats.

### Deprecated

* `Localize.PersonName.cast_to_person_name/1`, which raises for a struct without the behaviour callbacks; use `from_struct/1`. It will be removed in 2.0.

### Fixed

* The package no longer lists `ex_doc` as an optional dependency, so it no longer constrains an application's own `ex_doc` version.

* A name with no preferred order takes its locale's CLDR name order again, so `ja`, `ko`, `vi`, `zh` and `hu` names are surname-first. The walk matched locale strings built from `Localize.Locale.parent/1`, whose subtags Localize 1.12 maximizes.

* A name in Han, kana or Hangul derives its language's locale (`zh-Hans`, `ja`, `ko`) by TR35's script match, where `Jpan`, `Kore`, `Hans` and `Hant` contain `Hani`. Localize 1.12 resolves `zh-Hani-CN` and `ja-Hani-JP` to the root.

* A name whose locale is the root (`und`) takes the likely locale of its script, as a name with no locale does. It was derived as English in its own script, because a validated root reads `en-Latn-US`.

* A name's script is mapped to its CLDR subtag by `Localize.Script.from_unicode_script/1`, so a script Localize cannot map is an error, not a raise. Names in SignWriting, Khitan Small Script and Tulu-Tigalari, which raised, now format.

* Turkic and Greek casing, and Greek monograms, follow the formatting locale's language, so `tr-CY` upcases `i` to `İ` and `el-CY` drops the accent from a monogram. They were applied only when the locale id was the bare language, such as `tr` or `el`.

* A struct whose module exports only some of the behaviour callbacks returns `{:error, reason}` from the formatter. It raised `UndefinedFunctionError` when `given_name/1` was among them.

## [v1.2.0] — 2026-11-26

### Fixed

* A name without a locale takes the likely locale of its script through Localize's public likely-subtags API. It read Localize's internal table, whose keys changed in localize 1.6.1, so every such name failed with "No locale resolved for script".

## [v1.1.0] — 2026-10-28

### Added

* `usage-rules.md` ships in the package with the rules an LLM coding agent needs to use the library correctly.

### Changed

* Formats with CLDR 49 locale data, so it requires Localize 1.4 or later.

* Conformance test data is CLDR 49 and mirrors `common/testData/personNameTest` exactly: sixteen regional files CLDR retired in CLDR 45 are removed and `br` is added. Only `my` is excluded now, for one word-break failure.

* `Localize.PersonName.new/1` accepts a map of attributes as well as a keyword list.

### Fixed

* `to_string/2`, `to_iodata/2` and `new/1` return `{:error, reason}` for values, options and hand-built structs they cannot format, where they raised. A struct with neither a `Localize.PersonName.Convertible` implementation nor the behaviour is an error, not a `Protocol.UndefinedError`.

* Structs resolve through the `Localize.PersonName.Convertible` protocol before the behaviour, as the docs describe. `String.Chars` renders an unformattable name as `""`, and `Localize.Chars` returns an exception struct as its error.

* `to_string!/2` and `to_iodata!/2` raise the exception when the reason is one, such as `Localize.InvalidLocaleError`, where they raised a `FunctionClauseError`.

* Locale switching no longer treats a locale with no person-name data as having its own name order, which sent switching down the wrong branch for unknown locales.

* Initial generation takes a word's initial whenever its first code point is a letter, as CLDR's reference formatter does. Sinhala words with a zero-width joiner and Malayalam words containing a digit were dropped, which is why `si`, `km` and `ml` were excluded.

* Dead documentation links: the README and the cultural naming conventions guide pointed at a `v0.1.0` tag that was never published and at `specification_deviances.md`, which became `guides/conformance.md`. Closes [#1](https://github.com/elixir-localize/localize_person_names/issues/1).

## [v1.0.0] — 2026-07-31

### Added

* `Localize.PersonName.Ecto.Map.Type` stores a name as `jsonb`, keeping its parts separate so a stored name still renders per locale, format and order rather than being frozen as one string.

* The stored form converts the two non-string parts: `:preferred_order` as its string form, and `:locale` as its canonical language tag, loaded back through `Localize.validate_locale/1`. Neither conversion interns an atom, so form input cannot grow the atom table.

### Changed

* `ecto` is an optional dependency; the Ecto type compiles only when it is present.

* The `:personName` MF2 function reports a failure as `{:formatter_failed, message}`, following the Localize 1.0 message interpreter. Code matching on the previous bare string needs updating.

### Fixed

* Formatting no longer calls `Localize.Locale.to_locale_id/1`, which Localize 1.0 removed.

## [v0.1.0] — 2026-04-15

### Highlights

Initial release of `localize_person_names`, providing localized name formatting following the CLDR Person Names specification.

See the [README](https://hexdocs.pm/localize_person_names/readme.html) for full documentation and usage examples.
