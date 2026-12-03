defmodule Localize.PersonName.CasingTest do
  use ExUnit.Case, async: true

  # Unicode's language-sensitive case mappings (SpecialCasing.txt) apply to
  # a language, whatever its territory or script: Turkish and Azerbaijani
  # upcase `i` to `İ` (U+0130), and Greek drops the accent in capitals. The
  # monogram patterns of `tr` and `el` upcase and take initials, so a
  # regional locale of either language must give the same result as the
  # language's own locale.

  describe "Turkic casing follows the language" do
    # The number of initials is the locale's own short formal monogram
    # pattern (`az` has the surname initial alone); the letter is
    # SpecialCasing's Turkic `İ`, never `I`.
    for {locale, expected} <- [{"tr", "İİ"}, {"tr-CY", "İİ"}, {"az", "İ"}, {"az-Cyrl", "İİ"}] do
      test "an initial i upcases to İ in #{locale}" do
        {:ok, name} =
          Localize.PersonName.new(given_name: "iffet", surname: "işık", locale: unquote(locale))

        assert {:ok, unquote(expected)} ==
                 Localize.PersonName.to_string(name,
                   locale: unquote(locale),
                   format: :short,
                   usage: :monogram,
                   formality: :formal
                 )
      end
    end
  end

  describe "Greek monograms follow the language" do
    for locale <- ["el", "el-CY"] do
      test "an accented initial loses its accent in #{locale}" do
        {:ok, name} =
          Localize.PersonName.new(
            given_name: "Άλκηστις",
            surname: "Ζωγράφου",
            locale: unquote(locale)
          )

        assert {:ok, "ΑΖ"} =
                 Localize.PersonName.to_string(name,
                   locale: unquote(locale),
                   format: :long,
                   usage: :monogram
                 )
      end
    end
  end
end
