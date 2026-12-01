defmodule Localize.PersonName.NameOrderTest do
  # A name with no preferred order takes its order from CLDR's
  # `nameOrderLocales`, found by walking the maximized name locale's lookup
  # chain (TR35, Derive the name order). The walk compared locale strings
  # built from `Localize.Locale.parent/1`'s tags, whose subtags Localize 1.12
  # maximizes, so no candidate matched and every name was given-first. The
  # CLDR conformance tests pass the order explicitly and do not catch this.
  use ExUnit.Case, async: true

  alias Localize.PersonName
  alias Localize.PersonName.Formatter

  @names [
    {"太郎", "山田", "ja", :surname_first},
    {"민수", "김", "ko", :surname_first},
    {"Minh", "Nguyen", "vi", :surname_first},
    {"美玲", "陳", "zh-TW", :surname_first},
    {"Zoltán", "Kovács", "hu", :surname_first},
    {"Ada", "Lovelace", "en", :given_first},
    {"Hans", "Müller", "de-CH", :given_first}
  ]

  for {given_name, surname, locale, expected_order} <- @names do
    @given_name given_name
    @surname surname
    @locale locale
    @expected_order expected_order

    test "a #{@locale} name is #{@expected_order} by default" do
      {:ok, name_locale} = Localize.validate_locale(@locale)
      {:ok, name} = PersonName.new(given_name: @given_name, surname: @surname, locale: @locale)

      assert {:ok, options} = Formatter.determine_name_order(name, name_locale, [])
      assert options[:order] == @expected_order

      options = [locale: @locale, format: :long, formality: :formal]

      assert PersonName.to_string(name, options) ==
               PersonName.to_string(name, Keyword.put(options, :order, @expected_order))
    end
  end

  test "a preferred order wins over the locale's order" do
    {:ok, name_locale} = Localize.validate_locale(:ja)

    {:ok, name} =
      PersonName.new(given_name: "太郎", surname: "山田", locale: "ja", preferred_order: :given_first)

    assert {:ok, options} = Formatter.determine_name_order(name, name_locale, [])
    assert options[:order] == :given_first
  end
end
