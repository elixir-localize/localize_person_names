defmodule Localize.PersonName.Test.ProtocolStruct do
  @moduledoc false
  defstruct [:first, :last, :locale]
end

defimpl Localize.PersonName.Convertible, for: Localize.PersonName.Test.ProtocolStruct do
  alias Localize.PersonName.Test.ProtocolStruct

  def to_person_name(%ProtocolStruct{first: first, last: last, locale: locale}) do
    struct!(Localize.PersonName, given_name: first, surname: last, locale: locale)
  end
end

defmodule Localize.PersonName.Test.BehaviourStruct do
  @moduledoc false
  @behaviour Localize.PersonName
  defstruct [:given, :family, :lang]

  @impl true
  def title(_) do
    nil
  end

  @impl true
  def given_name(%__MODULE__{given: given}) do
    given
  end

  @impl true
  def informal_given_name(_) do
    nil
  end

  @impl true
  def other_given_names(_) do
    nil
  end

  @impl true
  def surname_prefix(_) do
    nil
  end

  @impl true
  def surname(%__MODULE__{family: family}) do
    family
  end

  @impl true
  def other_surnames(_) do
    nil
  end

  @impl true
  def generation(_) do
    nil
  end

  @impl true
  def credentials(_) do
    nil
  end

  @impl true
  def locale(%__MODULE__{lang: lang}) do
    lang
  end

  @impl true
  def preferred_order(_) do
    nil
  end
end

defmodule Localize.PersonName.Test.UnconvertibleStruct do
  @moduledoc false
  defstruct [:value]
end

defmodule Localize.PersonName.Test.GarbageConversionStruct do
  @moduledoc false
  defstruct [:value]
end

defimpl Localize.PersonName.Convertible, for: Localize.PersonName.Test.GarbageConversionStruct do
  def to_person_name(_value) do
    :not_a_person_name
  end
end

defmodule Localize.PersonName.Test.PartialBehaviourStruct do
  @moduledoc false
  defstruct [:given]

  # Exports only one of the behaviour's callbacks.
  def given_name(%__MODULE__{given: given}) do
    given
  end
end
