defmodule Localize.PersonName.FormatCacheTest do
  # The cache setting is application environment, which every test reads,
  # so this module runs alone.
  use ExUnit.Case, async: false

  alias Localize.PersonName.FormatParser

  # A locale no other test formats in, so nothing else caches it.
  @locale "fr-CA"

  setup do
    {:ok, tag} = Localize.validate_locale(@locale)
    cache_key = FormatParser.cache_key(tag.matched_locale_id)
    :persistent_term.erase(cache_key)

    {:ok, name} =
      Localize.PersonName.new(given_name: "Jeanne", surname: "Tremblay", locale: @locale)

    on_exit(fn ->
      Application.delete_env(:localize_person_names, :cache_formats)
      :persistent_term.erase(cache_key)
    end)

    %{name: name, cache_key: cache_key}
  end

  test "parsed patterns are cached by default", %{name: name, cache_key: cache_key} do
    Application.delete_env(:localize_person_names, :cache_formats)

    assert {:ok, "Jeanne Tremblay"} =
             Localize.PersonName.to_string(name,
               locale: @locale,
               format: :long,
               usage: :referring
             )

    assert %{person_name: _patterns} = :persistent_term.get(cache_key, :not_found)
  end

  test "cache_formats: true caches the parsed patterns", %{name: name, cache_key: cache_key} do
    Application.put_env(:localize_person_names, :cache_formats, true)

    assert {:ok, "Jeanne Tremblay"} =
             Localize.PersonName.to_string(name,
               locale: @locale,
               format: :long,
               usage: :referring
             )

    assert %{person_name: _patterns} = :persistent_term.get(cache_key, :not_found)
  end

  test "cache_formats: false formats without caching", %{name: name, cache_key: cache_key} do
    Application.put_env(:localize_person_names, :cache_formats, false)

    assert {:ok, "Jeanne Tremblay"} =
             Localize.PersonName.to_string(name,
               locale: @locale,
               format: :long,
               usage: :referring
             )

    assert {:ok, "Jeanne Tremblay"} =
             Localize.PersonName.to_string(name,
               locale: @locale,
               format: :long,
               usage: :referring
             )

    assert :not_found = :persistent_term.get(cache_key, :not_found)
  end
end
