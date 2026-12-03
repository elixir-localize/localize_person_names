defmodule Localize.PersonName.FormatParser do
  @moduledoc false

  # Loads person name format data from locale ETF files,
  # parses format strings into internal representations,
  # and caches the result in :persistent_term unless the host turns the
  # cache off.

  alias Localize.Substitution

  @doc false
  @spec formats_for(atom() | Localize.LanguageTag.t()) :: {:ok, map()} | {:error, term()}
  def formats_for(%Localize.LanguageTag{matched_locale_id: locale_id}) do
    formats_for(locale_id)
  end

  def formats_for(locale_id) when is_atom(locale_id) do
    if cache_formats?() do
      cached_formats(locale_id)
    else
      load_and_parse(locale_id)
    end
  end

  @doc false
  @spec cache_key(atom()) :: {module(), atom()}
  def cache_key(locale_id) do
    {__MODULE__, locale_id}
  end

  # A host turns the cache off with
  # `config :localize_person_names, cache_formats: false`; only `false`
  # turns it off.
  defp cache_formats? do
    Application.get_env(:localize_person_names, :cache_formats, true) != false
  end

  defp cached_formats(locale_id) do
    cache_key = cache_key(locale_id)

    case :persistent_term.get(cache_key, :not_found) do
      :not_found -> load_and_cache(cache_key, locale_id)
      formats -> {:ok, formats}
    end
  end

  defp load_and_cache(cache_key, locale_id) do
    with {:ok, formats} <- load_and_parse(locale_id) do
      :persistent_term.put(cache_key, formats)
      {:ok, formats}
    end
  end

  @doc """
  Returns whether a locale has person name formatting data that
  differs from the root locale.

  Per the CLDR spec, a locale "has name formatting data" when its
  `nameOrderLocales` lists (`given_first` or `surname_first`) differ
  from root. This is used to decide whether the formatting locale
  should be switched to the name locale when scripts differ.

  """
  @spec has_formatting_data?(atom() | Localize.LanguageTag.t()) :: boolean()
  def has_formatting_data?(%Localize.LanguageTag{matched_locale_id: locale_id}) do
    has_formatting_data?(locale_id)
  end

  def has_formatting_data?(locale_id) when is_atom(locale_id) and not is_nil(locale_id) do
    locale_data = Localize.Locale.get(locale_id, [:person_names])
    root_data = Localize.Locale.get(:und, [:person_names])

    case {locale_data, root_data} do
      {{:ok, locale_data}, {:ok, root_data}} when is_map(locale_data) and is_map(root_data) ->
        name_order_differs?(locale_data, root_data)

      _other ->
        false
    end
  end

  def has_formatting_data?(_) do
    false
  end

  defp name_order_differs?(locale_data, root_data) do
    Map.get(locale_data, :given_first, []) != Map.get(root_data, :given_first, []) or
      Map.get(locale_data, :surname_first, []) != Map.get(root_data, :surname_first, [])
  end

  defp load_and_parse(locale_id) do
    case Localize.Locale.get(locale_id, [:person_names]) do
      {:ok, locale_data} when is_map(locale_data) ->
        {:ok, parse_locale_data(locale_data)}

      {:ok, nil} ->
        {:error, "No person name data found for #{inspect(locale_id)}"}

      {:error, _} = error ->
        error
    end
  end

  defp parse_locale_data(locale_data) do
    initial = Substitution.parse(Map.get(locale_data, :initial, "{0}."))
    initial_sequence = Substitution.parse(Map.get(locale_data, :initial_sequence, "{0} {1}"))

    length = atomize_string(Map.get(locale_data, :length, "medium"))
    formality = atomize_string(Map.get(locale_data, :formality, "informal"))

    foreign_space_replacement = Map.get(locale_data, :foreign_space_replacement, " ")
    native_space_replacement = Map.get(locale_data, :native_space_replacement, " ")

    person_name =
      locale_data
      |> Map.get(:person_name, %{})
      |> parse_person_name_formats()

    locale_order =
      Map.new(
        name_order_entries(locale_data, :given_first) ++
          name_order_entries(locale_data, :surname_first)
      )

    %{
      initial: initial,
      initial_sequence: initial_sequence,
      length: length,
      formality: formality,
      foreign_space_replacement: foreign_space_replacement,
      native_space_replacement: native_space_replacement,
      person_name: person_name,
      locale_order: locale_order
    }
  end

  # Each `nameOrderLocales` entry is keyed by its subtags as written,
  # `{language, script, territory}` (`"und-JP"` is `{:und, nil, :JP}`), so
  # the name locale's candidates are matched subtag against subtag rather
  # than as text. `Localize.LanguageTag.parse/1` keeps the subtags it is
  # given, where `new/1` and `validate_locale/1` maximize them.
  defp name_order_entries(locale_data, order) do
    locale_data
    |> Map.get(order, [])
    |> Enum.flat_map(&name_order_entry(&1, order))
  end

  defp name_order_entry(locale_id, order) when is_binary(locale_id) do
    case Localize.LanguageTag.parse(locale_id) do
      {:ok, tag} -> [{{tag.language, tag.script, tag.territory}, order}]
      {:error, _reason} -> []
    end
  end

  defp name_order_entry(_locale_id, _order) do
    []
  end

  # Parse the nested person_name format structure:
  # order -> length -> usage -> formality -> [format_strings]
  defp parse_person_name_formats(person_name) do
    Map.new(person_name, fn {order, lengths} -> {order, parse_lengths(lengths)} end)
  end

  # The format data nests four levels deep — order, length, usage,
  # formality — with the formats themselves at the leaves. One function
  # per level keeps each one readable.
  defp parse_lengths(lengths) do
    Map.new(lengths, fn {length, usages} -> {length, parse_usages(usages)} end)
  end

  defp parse_usages(usages) do
    Map.new(usages, fn {usage, formalities} -> {usage, parse_formalities(formalities)} end)
  end

  defp parse_formalities(formalities) do
    Map.new(formalities, fn {formality_key, format_strings} ->
      {formality_key, parse_formats(format_strings)}
    end)
  end

  defp parse_formats(format_strings) do
    format_strings
    |> Enum.sort()
    |> Enum.map(&parse_format_string/1)
    |> Enum.with_index()
    |> Enum.map(fn {format, index} -> {index, format} end)
  end

  defp parse_format_string(format) when is_binary(format) do
    Regex.split(~r/{.*}/uU, format, trim: true, include_captures: true)
    |> Enum.map(fn
      "{" <> field ->
        field
        |> String.trim_trailing("}")
        |> String.split("-")
        |> Enum.map(&underscore/1)
        |> Enum.map(&String.to_atom/1)

      literal ->
        literal
    end)
  end

  defp atomize_string(value) when is_binary(value) do
    String.to_atom(value)
  end

  defp atomize_string(value) when is_atom(value) do
    value
  end

  # Convert camelCase to snake_case for field names.
  defp underscore(<<h, t::binary>>) when h >= ?A and h <= ?Z do
    <<h + 32>> <> do_underscore(t, h)
  end

  defp underscore(<<h, t::binary>>) do
    <<h>> <> do_underscore(t, h)
  end

  defp underscore("") do
    ""
  end

  defp do_underscore(<<h, t::binary>>, _prev) when h >= ?A and h <= ?Z do
    <<?_, h + 32>> <> do_underscore(t, h)
  end

  defp do_underscore(<<h, t::binary>>, _prev) do
    <<h>> <> do_underscore(t, h)
  end

  defp do_underscore(<<>>, _prev) do
    <<>>
  end
end
