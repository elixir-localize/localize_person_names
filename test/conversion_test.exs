defmodule Localize.PersonName.ConversionTest do
  use ExUnit.Case, async: true

  alias Localize.PersonName.Test.{BehaviourStruct, ProtocolStruct}

  setup do
    {:ok, tag} = Localize.validate_locale("en-AU")
    {:ok, locale: tag}
  end

  @format_options [format: :long, usage: :referring, formality: :formal]

  describe "Convertible protocol" do
    test "formats a struct via the protocol implementation", %{locale: locale} do
      struct = struct!(ProtocolStruct, first: "Alice", last: "Smith", locale: locale)
      assert {:ok, "Alice Smith"} = Localize.PersonName.to_string(struct, @format_options)
    end

    test "identity impl for Localize.PersonName", %{locale: locale} do
      {:ok, name} =
        Localize.PersonName.new(given_name: "Carol", surname: "Lee", locale: locale)

      assert ^name = Localize.PersonName.Convertible.to_person_name(name)
    end
  end

  describe "Behaviour fallback" do
    test "formats a struct via the behaviour callbacks", %{locale: locale} do
      struct = struct!(BehaviourStruct, given: "Bob", family: "Jones", lang: locale)
      assert {:ok, "Bob Jones"} = Localize.PersonName.to_string(struct, @format_options)
    end
  end
end
