defmodule Localize.PersonName.LikelyLocaleTest do
  # A name with no locale takes the likely locale of its script, by TR35's
  # Add Likely Subtags on `und-<script>`. It was read from Localize's internal
  # likely-subtags table by string keys, which localize 1.6.1 replaced with
  # tuples, so every such name failed with "No locale resolved for script".
  #
  # A script that is only a component of a writing system (`Hani`, `Hira`,
  # `Hang`) maximizes to a locale CLDR has no data for, such as `zh-Hani-CN`,
  # which resolves to the root from Localize 1.12. The name takes its
  # language's likely script instead, the one its script is a component of.
  use ExUnit.Case, async: true

  alias Localize.PersonName
  alias Localize.PersonName.Formatter

  @names [
    {"Ada", "Lovelace", "en"},
    {"Иван", "Петров", "ru"},
    {"Νίκος", "Παπαδόπουλος", "el"},
    {"太郎", "山田", "zh-CN"},
    {"たろう", "やまだ", "ja"},
    {"민수", "김", "ko"}
  ]

  @names_with_locales [
    {"太郎", "山田", "ja", "kanji"},
    {"民秀", "金", "ko", "Hanja"},
    {"美玲", "陳", "zh-TW", "Han characters"}
  ]

  setup_all do
    {:ok, english} = Localize.validate_locale(:en)
    %{english: english}
  end

  describe "a name without a locale" do
    for {given_name, surname, expected} <- @names do
      @given_name given_name
      @surname surname
      @expected expected

      test "#{@given_name} #{@surname} takes the likely locale of its script", %{english: english} do
        {:ok, expected} = Localize.validate_locale(@expected)
        {:ok, name} = PersonName.new(given_name: @given_name, surname: @surname)

        assert {:ok, name_locale} = Formatter.derive_name_locale(name, english)
        assert name_locale.matched_locale_id == expected.matched_locale_id
        refute name_locale.matched_locale_id == :und
      end
    end

    test "formats in a formatting locale of another script" do
      {:ok, latin} = PersonName.new(given_name: "Ada", surname: "Lovelace")
      {:ok, cyrillic} = PersonName.new(given_name: "Иван", surname: "Петров")

      assert PersonName.to_string(latin, locale: :en) == {:ok, "Ada"}
      assert PersonName.to_string(cyrillic, locale: :en) == {:ok, "Иван"}
    end
  end

  # A validated root reads `{:en, :Latn, :US}`, so a name whose locale is
  # `und` was derived as English in its own script rather than as a name with
  # no known locale.
  describe "a name whose locale is the root" do
    for {given_name, surname, expected} <- @names, locale <- ["und", :und] do
      @given_name given_name
      @surname surname
      @expected expected
      @locale locale

      test "#{@given_name} #{@surname} with locale #{inspect(@locale)} takes the likely locale of its script",
           %{english: english} do
        {:ok, expected} = Localize.validate_locale(@expected)
        {:ok, name} = PersonName.new(given_name: @given_name, surname: @surname, locale: @locale)

        assert {:ok, name_locale} = Formatter.derive_name_locale(name, english)
        assert name_locale.matched_locale_id == expected.matched_locale_id
      end
    end

    test "formats as a name with no locale" do
      for {given_name, surname, _expected} <- @names do
        {:ok, without_locale} = PersonName.new(given_name: given_name, surname: surname)
        {:ok, root} = PersonName.new(given_name: given_name, surname: surname, locale: "und")

        for locale <- [:en, :ja, :ru], format <- [:long, :short] do
          options = [locale: locale, format: format, locale_switching: true]

          assert PersonName.to_string(root, options) ==
                   PersonName.to_string(without_locale, options)
        end
      end
    end

    test "a root locale with a territory is that territory's likely locale", %{english: english} do
      {:ok, expected} = Localize.validate_locale("en-US")
      {:ok, name} = PersonName.new(given_name: "Ada", surname: "Lovelace", locale: "und-US")

      assert {:ok, name_locale} = Formatter.derive_name_locale(name, english)
      assert name_locale.matched_locale_id == expected.matched_locale_id
    end
  end

  describe "a name in a script its locale's script is made of" do
    for {given_name, surname, locale, script} <- @names_with_locales do
      @given_name given_name
      @surname surname
      @locale locale

      test "a #{@locale} name in #{script} keeps its locale", %{english: english} do
        {:ok, expected} = Localize.validate_locale(@locale)
        {:ok, name} = PersonName.new(given_name: @given_name, surname: @surname, locale: @locale)

        assert {:ok, name_locale} = Formatter.derive_name_locale(name, english)
        assert name_locale.matched_locale_id == expected.matched_locale_id
      end

      test "a #{@locale} name in #{script} formats with its own locale's data" do
        {:ok, name} = PersonName.new(given_name: @given_name, surname: @surname, locale: @locale)

        assert {:ok, switched} =
                 PersonName.to_string(name, locale: :en, locale_switching: true, format: :long)

        assert {:ok, native} = PersonName.to_string(name, locale: @locale, format: :long)
        assert switched == native
      end
    end
  end

  # Localize keyed these scripts wrongly in its Unicode-to-CLDR script map
  # before 1.12, so deriving the script of a name written in them raised.
  # Proto-Cuneiform (`Pcun`) was mis-keyed too, but the `unicode` library has
  # no characters for it yet.
  describe "a name in a script whose CLDR subtag Localize once mis-keyed" do
    for {text, script} <- [
          {"\u{1D800}\u{1D801}", :Sgnw},
          {"\u{18B00}\u{18B01}", :Kits},
          {"\u{11380}\u{11381}", :Tutg}
        ] do
      @text text
      @script script

      test "derives a locale and formats a name in #{@script}", %{english: english} do
        {:ok, name} = PersonName.new(given_name: @text, surname: @text)

        assert {:ok, %Localize.LanguageTag{}} = Formatter.derive_name_locale(name, english)
        assert {:ok, _formatted} = PersonName.to_string(name, locale: :en)
        assert {:ok, _formatted} = PersonName.to_string(name, locale: :en, locale_switching: true)
      end
    end
  end
end
