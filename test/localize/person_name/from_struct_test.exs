defmodule Localize.PersonName.FromStructTest do
  use ExUnit.Case, async: true

  alias Localize.PersonName

  alias Localize.PersonName.Test.{
    BehaviourStruct,
    PartialBehaviourStruct,
    ProtocolStruct,
    UnconvertibleStruct
  }

  describe "a struct that implements the behaviour" do
    test "returns a validated person name" do
      struct = struct!(BehaviourStruct, given: "Bob", family: "Jones", lang: "en-AU")

      assert {:ok, %PersonName{given_name: "Bob", surname: "Jones", locale: locale}} =
               PersonName.from_struct(struct)

      assert locale.matched_locale_id == :"en-AU"
    end

    test "returns an error when the name has no given name" do
      struct = struct!(BehaviourStruct, given: nil, family: "Jones", lang: nil)

      assert {:error, %Localize.PersonNameError{}} = PersonName.from_struct(struct)
    end

    test "returns the locale's error when the locale is invalid" do
      struct = struct!(BehaviourStruct, given: "Bob", family: "Jones", lang: "zz-!!")

      assert {:error, exception} = PersonName.from_struct(struct)
      assert is_exception(exception)
    end
  end

  describe "a struct without the behaviour" do
    for {description, struct} <- [
          {"a struct with no callbacks", struct!(UnconvertibleStruct, value: 1)},
          {"a struct with only a protocol implementation",
           struct!(ProtocolStruct, first: "Alice", last: "Smith")},
          {"a struct with only some callbacks", struct!(PartialBehaviourStruct, given: "Bob")}
        ] do
      test "returns an error for #{description}" do
        assert {:error, %Localize.PersonNameError{}} =
                 PersonName.from_struct(unquote(Macro.escape(struct)))
      end
    end

    test "formatting a struct with only some callbacks returns an error, not a raise" do
      struct = struct!(PartialBehaviourStruct, given: "Bob")

      assert {:error, _reason} = PersonName.to_string(struct)
    end
  end

  describe "a value that is not a struct" do
    for {description, value} <- [
          {"nil", nil},
          {"an empty string", ""},
          {"the empty atom", :""},
          {"an integer", 42},
          {"a map", %{given_name: "José"}},
          {"a string-keyed map", %{"given_name" => "José"}},
          {"a keyword list", [given_name: "José"]},
          {"a list", ["José"]}
        ] do
      test "returns an error for #{description}" do
        assert {:error, %Localize.PersonNameError{}} =
                 PersonName.from_struct(unquote(Macro.escape(value)))
      end
    end
  end
end
