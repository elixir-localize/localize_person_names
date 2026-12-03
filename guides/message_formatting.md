# Using Localize.PersonName with Localize.Message

This guide shows how to integrate person name formatting into [Localize.Message](https://hexdocs.pm/localize/Localize.Message.html) (ICU MessageFormat 2 / MF2) templates. Names carry formality, ordering, and locale-specific rules that the message formatter doesn't know about on its own, so the integration is done by registering the library's `Localize.PersonName.MF2` function, which delegates to `Localize.PersonName.to_string/2`.

To bring existing domain structs (e.g., `%User{}` or `%Customer{}`) into the formatter so they can be passed directly to message templates, see the [integrating existing name structs guide](integrating_existing_structs.md).

## Setting up the MF2 person name function

The library ships the function as `Localize.PersonName.MF2`, which implements `Localize.Message.Function`. It accepts a `Localize.PersonName` struct, any value with a `Localize.PersonName.Convertible` implementation, or any struct whose module implements the `Localize.PersonName` behaviour, and it returns an error rather than raising for anything else.

Register it application-wide in `config/config.exs`:

```elixir
config :localize, :mf2_functions, %{
  "personName" => Localize.PersonName.MF2
}
```

Or pass it on a single call with the `:functions` option:

```elixir
Localize.Message.format(
  "{{Hello {$name :personName format=long}}}",
  %{"name" => person_name},
  locale: :en,
  functions: %{"personName" => Localize.PersonName.MF2}
)
```

From this point on, any MF2 template can use `{$someName :personName ...}` and the bound `someName` value will be formatted as a person name. The MF2 options `format`, `usage`, `formality` and `order` map to the options of the same names on `Localize.PersonName.to_string/2`; the locale comes from the message's own `:locale`.

## Example 1 — Formal tax letter

This example shows a formal letter addressed to a taxpayer and signed by the Tax Commissioner. Both names are formatted as `long`, `formal` — the full names with titles — with different `usage` values to distinguish the salutation from the signature.

```elixir
iex> {:ok, taxpayer} =
...>   Localize.PersonName.new(
...>     title: "Dr.",
...>     given_name: "Josephine",
...>     surname: "Nguyen",
...>     locale: "en-AU"
...>   )
iex> {:ok, commissioner} =
...>   Localize.PersonName.new(
...>     title: "Mr.",
...>     given_name: "Christopher",
...>     surname: "Jordan",
...>     credentials: "AO",
...>     locale: "en-AU"
...>   )
iex> message = """
...>   {{Dear {$taxpayer :personName format=long usage=addressing formality=formal},
...>
...>   Our records show that you have an outstanding amount of
...>   {$amount :currency currency=AUD} owing to the
...>   Australian Taxation Office. Please arrange payment within 21 days
...>   to avoid further action.
...>
...>   Yours sincerely,
...>
...>   {$commissioner :personName format=long usage=referring formality=formal}
...>   Commissioner of Taxation}}
...>   """
iex> {:ok, letter} =
...>   Localize.Message.format(
...>     message,
...>     %{
...>       "taxpayer" => taxpayer,
...>       "commissioner" => commissioner,
...>       "amount" => Decimal.new("1547.85")
...>     },
...>     locale: "en-AU",
...>     trim: true
...>   )
iex> IO.puts(letter)
Dear Dr. Nguyen,

Our records show that you have an outstanding amount of
$1,547.85 owing to the
Australian Taxation Office. Please arrange payment within 21 days
to avoid further action.

Yours sincerely,

Mr. Christopher Jordan AO
Commissioner of Taxation
:ok
```

Notice how the two `:personName` invocations produce different forms of the name depending on `usage`: `addressing` uses the short "Dr. Nguyen" form appropriate for a salutation, while `referring` uses the full "Mr. Christopher Jordan AO" form for the signature block.

Each formatted name is wrapped in Unicode bidi isolates (U+2068 and U+2069): Localize follows the MF2 default bidi strategy, which isolates a placeholder whose direction is not known in advance, so a right-to-left name cannot reorder the text around it. The isolates are invisible in the printed letter, but they are in the string (`"Dear \u2068Dr. Nguyen\u2069,…"`).

## Example 2 — Informal birthday email

This example sends a casual happy-birthday email signed with a nickname. The date is formatted as day-and-month only (no year) using the `:date` function's `fields` option.

```elixir
iex> {:ok, recipient} =
...>   Localize.PersonName.new(
...>     given_name: "Jonathan",
...>     informal_given_name: "Jono",
...>     surname: "Martinez",
...>     locale: "en-AU"
...>   )
iex> {:ok, sender} =
...>   Localize.PersonName.new(
...>     given_name: "Alexandra",
...>     informal_given_name: "Alex",
...>     surname: "Kim",
...>     locale: "en-AU"
...>   )
iex> message = """
...>   {{Hey {$recipient :personName format=short usage=addressing formality=informal},
...>
...>   Happy birthday! Hope you have a brilliant day on
...>   {$birthday :date fields=month-day length=long}.
...>
...>   Cheers,
...>   {$sender :personName format=short usage=addressing formality=informal}}}
...>   """
iex> {:ok, email} =
...>   Localize.Message.format(
...>     message,
...>     %{
...>       "recipient" => recipient,
...>       "sender" => sender,
...>       "birthday" => ~D[2026-06-14]
...>     },
...>     locale: "en-AU",
...>     trim: true
...>   )
iex> IO.puts(email)
Hey Jono,

Happy birthday! Hope you have a brilliant day on
14 June.

Cheers,
Alex
:ok
```

The `informal_given_name` field of each person name is used because `formality=informal` was requested. The `:date` function's `fields=month-day` option gives the day and month with no year, and `length=long` spells the month out, in the locale's preferred order: `14 June` for `en-AU`, `June 14` for `en-US`.

## Passing domain structs directly

The MF2 function accepts anything `Localize.PersonName.to_string/2` accepts. That includes domain structs with a `Localize.PersonName.Convertible` implementation or the `Localize.PersonName` behaviour. No change to the function, configuration, or template is required — the binding just has to resolve to a convertible value. With `customer` the `MyApp.Customer` struct from the [integrating existing name structs guide](integrating_existing_structs.md):

```elixir
iex> Localize.Message.format(
...>   "{{Welcome {$customer :personName formality=informal usage=addressing}}}",
...>   %{"customer" => customer},
...>   locale: "en-AU"
...> )
{:ok, "Welcome \u2068Josephine\u2069"}
```
