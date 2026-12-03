defmodule Localize.PersonName do
  @moduledoc """
  Locale-aware person name formatting built on the Unicode CLDR
  person names specification.

  A person name is represented as a `t:Localize.PersonName.t/0`
  struct containing name parts (title, given name, surname, etc.)
  plus optional locale and ordering preferences.

  Formatting is driven by the locale's CLDR person name patterns,
  which vary by length (`:short`, `:medium`, `:long`), usage
  (`:addressing`, `:referring`, `:monogram`), formality (`:formal`,
  `:informal`), and name order (`:given_first`, `:surname_first`,
  `:sorting`).

  ## Primary API

  * `new/1` — creates a validated `Localize.PersonName` struct.

  * `to_string/2` — formats a person name as a string.

  * `to_string!/2` — formats a person name, raising on error.

  * `to_iodata/2` — formats a person name as iodata.

  * `to_iodata!/2` — formats a person name as iodata, raising on error.

  * `from_struct/1` — builds a validated `Localize.PersonName` struct from
    a struct whose module implements the `Localize.PersonName` behaviour.

  ## Integrating existing structs

  Any struct can participate in person name formatting in two ways:

  * Implement the `Localize.PersonName.Convertible` protocol —
    a single function that returns a `Localize.PersonName` struct.
    Recommended for most cases, including third-party structs.

  * Implement the `Localize.PersonName` behaviour — eleven
    callbacks on the struct's module, each returning one name
    field. Use this when the struct's module is under your control
    and you want individual name fields exposed as module functions.

  When the formatter receives a struct, it first looks for a
  `Convertible` protocol implementation; if none is found, it falls
  back to the behaviour callbacks via `from_struct/1`.

  ## Caching and processes

  The library starts no processes and has no OTP application of its
  own. The first time a locale's person name data is used, its parsed
  patterns are stored in `:persistent_term` under the key
  `{Localize.PersonName.FormatParser, matched_locale_id}`, written once
  per locale and read on every later call. Locale data itself is loaded
  by Localize, which must be started (it is, as a dependency) before a
  name is formatted.

  A host turns the cache off in its configuration:

      config :localize_person_names, cache_formats: false

  With the cache off, each call parses the locale's patterns again and
  nothing is written to `:persistent_term`. Only `false` turns the cache
  off; the default is `true`. The setting is read on every call, so set
  it before names are formatted: patterns cached before it was set stay
  cached, and can be removed with `:persistent_term.erase/1`.

  """

  import Kernel, except: [to_string: 1]
  alias Localize.PersonName.Formatter

  @typedoc "Valid `:format` option."
  @type format :: :short | :medium | :long

  @typedoc "Valid `:order` option."
  @type name_order :: :given_first | :surname_first | :sorting

  @typedoc "Valid `:usage` option."
  @type usage :: :addressing | :referring | :monogram

  @typedoc "Valid `:formality` option."
  @type formality :: :formal | :informal

  @typedoc "An option to `to_string/2` and `to_iodata/2`."
  @type format_option ::
          {:format, format()}
          | {:order, name_order()}
          | {:usage, usage()}
          | {:formality, formality()}
          | {:locale, Localize.LanguageTag.t() | atom() | String.t()}
          | {:locale_switching, boolean()}

  @typedoc "A keyword list of options for `to_string/2` and `to_iodata/2`."
  @type format_options :: [format_option()]

  @doc "Return the title as a `t:String.t/0` or `nil` for the given struct."
  @callback title(name :: struct()) :: String.t() | nil

  @doc "Return the given name as a `t:String.t/0` or `nil` for the given struct."
  @callback given_name(name :: struct()) :: String.t() | nil

  @doc "Return the informal given name as a `t:String.t/0` or `nil` for the given struct."
  @callback informal_given_name(name :: struct()) :: String.t() | nil

  @doc "Return the other given names as a `t:String.t/0` or `nil` for the given struct."
  @callback other_given_names(name :: struct()) :: String.t() | nil

  @doc "Return the surname prefix as a `t:String.t/0` or `nil` for the given struct."
  @callback surname_prefix(name :: struct()) :: String.t() | nil

  @doc "Return the surname as a `t:String.t/0` or `nil` for the given struct."
  @callback surname(name :: struct()) :: String.t() | nil

  @doc "Return the other surnames as a `t:String.t/0` or `nil` for the given struct."
  @callback other_surnames(name :: struct()) :: String.t() | nil

  @doc "Return the generation as a `t:String.t/0` or `nil` for the given struct."
  @callback generation(name :: struct()) :: String.t() | nil

  @doc "Return the credentials as a `t:String.t/0` or `nil` for the given struct."
  @callback credentials(name :: struct()) :: String.t() | nil

  @doc "Return the locale or nil for the given struct."
  @callback locale(name :: struct()) :: Localize.LanguageTag.t() | nil

  @doc "Return the preferred name order for the given struct."
  @callback preferred_order(name :: struct()) :: name_order()

  @person_name [
    title: nil,
    given_name: nil,
    other_given_names: nil,
    informal_given_name: nil,
    surname_prefix: nil,
    surname: nil,
    other_surnames: nil,
    generation: nil,
    credentials: nil,
    preferred_order: nil,
    locale: nil
  ]

  # A name needs only a given name to be minimally viable.
  @non_string_attributes [:locale, :preferred_order]
  @string_attributes Keyword.keys(@person_name) -- @non_string_attributes
  @all_attributes @string_attributes ++ @non_string_attributes

  # Every behaviour callback is named for a field and takes the struct.
  @callback_functions Keyword.keys(@person_name)
  @valid_name_order Formatter.valid_name_order()

  defstruct @person_name

  @typedoc """
  A PersonName struct containing the fields supported
  for person name formatting.

  """
  @type t :: %__MODULE__{
          title: String.t() | nil,
          given_name: String.t() | nil,
          other_given_names: String.t() | nil,
          informal_given_name: String.t() | nil,
          surname_prefix: String.t() | nil,
          surname: String.t() | nil,
          other_surnames: String.t() | nil,
          generation: String.t() | nil,
          credentials: String.t() | nil,
          preferred_order: name_order() | nil,
          locale: Localize.LanguageTag.t() | nil
        }

  @typedoc "Standard error response."
  @type error_message() :: String.t() | Exception.t() | {module(), String.t()}

  @doc """
  Returns a `t:Localize.PersonName.t/0` struct crafted
  from a keyword list of attributes.

  ### Arguments

  * `attributes` is a keyword list or map of person name
    attributes that is used to construct a `t:Localize.PersonName.t/0`.
    Any other value returns an error.

  ### Options

  * `:given_name` is a person's given name. This is a required
    attribute. The value is any `t:String.t/0`.

  * `:title` is a person's title such as "Mr." or "Dr.".

  * `:other_given_names` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:informal_given_name` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:surname_prefix` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:surname` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:other_surnames` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:generation` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:credentials` is any `t:String.t/0` or `nil`. The
    default is `nil`.

  * `:locale` is a locale identifier or `t:Localize.LanguageTag.t/0`
    or `nil`. The default is `nil`.

  * `:preferred_order` is one of `:given_first`, `:surname_first`
    or `:sorting`. The default is `nil`, meaning that the name order
    is derived from the name's locale and the formatting locale.

  ### Returns

  * `{:ok, person_name_struct}` or

  * `{:error, reason}`.

  ### Examples

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> {jose.title, jose.given_name, jose.surname, jose.credentials}
      {"Mr.", "José", "Valim", "Ph.D."}
      iex> jose.locale.matched_locale_id
      :pt

      iex> Localize.PersonName.new(surname: "Valim")
      {:error, "Person Name requires at least a :given_name"}

  """
  @spec new(attributes :: Keyword.t() | map()) :: {:ok, t()} | {:error, error_message()}
  def new(attributes \\ [])

  def new(attributes) when is_list(attributes) do
    validate_name(attributes)
  end

  def new(%{} = attributes) do
    attributes
    |> Map.delete(:__struct__)
    |> Map.to_list()
    |> validate_name()
  end

  def new(other) do
    {:error, "Person name attributes must be a keyword list or a map. Found #{inspect(other)}"}
  end

  @doc """
  Returns a formatted person name as a string.

  ### Arguments

  * `person_name` is a `t:Localize.PersonName.t/0` struct, or any
    struct with a `Localize.PersonName.Convertible` implementation
    or whose module implements the `Localize.PersonName` behaviour.
    Any other value returns an error.

  * `options` is a keyword list of options.

  ### Options

  * `:format` is the relative length of a formatted name.
    The valid values are `:short`, `:medium` and `:long`.
    The default is derived from the formatting locale's
    preferences.

  * `:usage` indicates how the formatted name is used.
    The valid values are `:addressing`, `:referring` or
    `:monogram`. The default is `:addressing`.

  * `:formality` indicates the formality of usage.
    The valid values are `:formal` and `:informal`.
    The default is derived from the formatting locale's
    preferences.

  * `:order` expresses preference for name part order.
    The valid values are `:given_first`, `:surname_first`
    and `:sorting`. The default is based on the person
    name struct and the formatting locale.

  * `:locale` is a locale identifier or
    `t:Localize.LanguageTag.t/0`. The default is
    `Localize.get_locale()`.

  * `:locale_switching` when `true`, switches the formatting
    locale to match the name's script when they differ. For
    example, a Latin-script name formatted in a Japanese locale
    will use Latin-based formatting patterns. The default is
    `false` for compatibility with the CLDR test data.

  ### Returns

  * `{:ok, formatted_name}` or

  * `{:error, reason}`.

  ### Examples

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_string(jose)
      {:ok, "José"}

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_string(jose, format: :long, formality: :formal, usage: :referring)
      {:ok, "Mr. José Valim Ph.D."}

  """
  @spec to_string(name :: term(), options :: format_options()) ::
          {:ok, String.t()} | {:error, error_message()}
  def to_string(name, options \\ []) do
    with {:ok, iodata} <- to_iodata(name, options) do
      {:ok, :erlang.iolist_to_binary(iodata)}
    end
  end

  @doc """
  Returns a formatted person name as a string, raising on error.

  ### Arguments

  * `person_name` is a `t:Localize.PersonName.t/0` struct, or any
    struct with a `Localize.PersonName.Convertible` implementation
    or whose module implements the `Localize.PersonName` behaviour.

  * `options` is a keyword list of options.

  ### Options

  * The options are those of `to_string/2`.

  ### Returns

  * `formatted_name` or

  * raises an exception: the reason itself when it is an exception,
    otherwise a `Localize.PersonNameError`.

  ### Examples

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_string!(jose)
      "José"

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_string!(jose, format: :long, formality: :formal, usage: :referring)
      "Mr. José Valim Ph.D."

  """
  @spec to_string!(name :: term(), options :: format_options()) ::
          String.t() | no_return()
  def to_string!(name, options \\ []) do
    case to_string(name, options) do
      {:ok, formatted_name} -> formatted_name
      {:error, reason} -> raise_error(reason)
    end
  end

  @doc """
  Returns a formatted person name as iodata.

  ### Arguments

  * `person_name` is a `t:Localize.PersonName.t/0` struct, or any
    struct with a `Localize.PersonName.Convertible` implementation
    or whose module implements the `Localize.PersonName` behaviour.
    Any other value returns an error.

  * `options` is a keyword list of options.

  ### Options

  * The options are those of `to_string/2`.

  ### Returns

  * `{:ok, iodata}` or

  * `{:error, reason}`.

  ### Examples

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_iodata(jose)
      {:ok, ["José"]}

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_iodata(jose, format: :long, formality: :formal)
      {:ok, ["Mr.", " ", "Valim"]}

  """
  @spec to_iodata(person_name :: term(), options :: format_options()) ::
          {:ok, :erlang.iodata()} | {:error, error_message()}
  def to_iodata(person_name, options \\ []) do
    with :ok <- validate_options_list(options),
         {:ok, person_name} <- maybe_cast_name(person_name),
         locale = Keyword.get(options, :locale, Localize.get_locale()),
         {:ok, formatting_locale} <- Localize.validate_locale(locale) do
      Formatter.to_iodata(person_name, formatting_locale, options)
    end
  end

  @doc """
  Returns a formatted person name as iodata, raising on error.

  ### Arguments

  * `person_name` is a `t:Localize.PersonName.t/0` struct, or any
    struct with a `Localize.PersonName.Convertible` implementation
    or whose module implements the `Localize.PersonName` behaviour.

  * `options` is a keyword list of options.

  ### Options

  * The options are those of `to_string/2`.

  ### Returns

  * `iodata` or

  * raises an exception: the reason itself when it is an exception,
    otherwise a `Localize.PersonNameError`.

  ### Examples

      iex> {:ok, jose} = Localize.PersonName.new(title: "Mr.", given_name: "José", surname: "Valim", credentials: "Ph.D.", locale: "pt")
      iex> Localize.PersonName.to_iodata!(jose)
      ["José"]

  """
  @spec to_iodata!(person_name :: term(), options :: format_options()) ::
          :erlang.iodata() | no_return()
  def to_iodata!(person_name, options \\ []) do
    case to_iodata(person_name, options) do
      {:ok, iodata} -> iodata
      {:error, reason} -> raise_error(reason)
    end
  end

  @doc """
  Returns a `t:Localize.PersonName.t/0` struct built from a struct
  whose module implements the `Localize.PersonName` behaviour.

  Each behaviour callback is called once, and the result is validated
  as `new/1` validates its attributes.

  ### Arguments

  * `struct` is a struct whose module implements every callback of the
    `Localize.PersonName` behaviour. Any other value returns an error.

  ### Returns

  * `{:ok, person_name}` or

  * `{:error, exception}` where `exception` is a
    `Localize.PersonNameError`, or the exception the locale validation
    returned, such as a `Localize.InvalidLocaleError`.

  ### Examples

      iex> {:ok, jose} = Localize.PersonName.new(given_name: "José", surname: "Valim")
      iex> Localize.PersonName.from_struct(jose) == {:ok, jose}
      true

      iex> {:error, %Localize.PersonNameError{message: message}} =
      ...>   Localize.PersonName.from_struct(%{given_name: "José"})
      iex> message
      "Expected a struct that implements the Localize.PersonName behaviour. Found %{given_name: \\"José\\"}"

  """
  @doc since: "1.3.0"
  @spec from_struct(term()) :: {:ok, t()} | {:error, Exception.t()}
  def from_struct(%module{} = struct) do
    if implements_behaviour?(module) do
      struct
      |> build_from_callbacks()
      |> validate_person_name()
      |> exception_error()
    else
      message = "#{inspect(module)} does not implement the Localize.PersonName behaviour"
      {:error, Localize.PersonNameError.exception(message)}
    end
  end

  def from_struct(other) do
    message =
      "Expected a struct that implements the Localize.PersonName behaviour. Found #{inspect(other)}"

    {:error, Localize.PersonNameError.exception(message)}
  end

  @doc """
  Casts any struct that implements the `Localize.PersonName`
  behaviour into a `t:Localize.PersonName.t/0` struct.

  Deprecated: it raises for a struct whose module does not implement
  the behaviour. Use `from_struct/1`, which returns an error tuple.

  ### Arguments

  * `struct` is any struct that implements the
    `Localize.PersonName` behaviour.

  ### Returns

  * A `t:Localize.PersonName.t/0` struct.

  """
  @deprecated "Use Localize.PersonName.from_struct/1 instead. cast_to_person_name/1 will be removed in 2.0"
  @spec cast_to_person_name(struct()) :: t()
  def cast_to_person_name(%_module{} = name) do
    build_from_callbacks(name)
  end

  defp build_from_callbacks(%module{} = name) do
    struct!(__MODULE__,
      title: module.title(name),
      given_name: module.given_name(name),
      other_given_names: module.other_given_names(name),
      informal_given_name: module.informal_given_name(name),
      surname_prefix: module.surname_prefix(name),
      surname: module.surname(name),
      other_surnames: module.other_surnames(name),
      generation: module.generation(name),
      credentials: module.credentials(name),
      preferred_order: module.preferred_order(name),
      locale: module.locale(name)
    )
  end

  @behaviour __MODULE__

  @impl Localize.PersonName
  @doc false
  def title(%__MODULE__{title: title}) do
    title
  end

  @impl Localize.PersonName
  @doc false
  def given_name(%__MODULE__{given_name: given_name}) do
    given_name
  end

  @impl Localize.PersonName
  @doc false
  def other_given_names(%__MODULE__{other_given_names: other_given_names}) do
    other_given_names
  end

  @impl Localize.PersonName
  @doc false
  def informal_given_name(%__MODULE__{informal_given_name: informal_given_name}) do
    informal_given_name
  end

  @impl Localize.PersonName
  @doc false
  def surname_prefix(%__MODULE__{surname_prefix: surname_prefix}) do
    surname_prefix
  end

  @impl Localize.PersonName
  @doc false
  def surname(%__MODULE__{surname: surname}) do
    surname
  end

  @impl Localize.PersonName
  @doc false
  def other_surnames(%__MODULE__{other_surnames: other_surnames}) do
    other_surnames
  end

  @impl Localize.PersonName
  @doc false
  def generation(%__MODULE__{generation: generation}) do
    generation
  end

  @impl Localize.PersonName
  @doc false
  def credentials(%__MODULE__{credentials: credentials}) do
    credentials
  end

  @impl Localize.PersonName
  @doc false
  def locale(%__MODULE__{locale: locale}) do
    locale
  end

  @impl Localize.PersonName
  @doc false
  def preferred_order(%__MODULE__{preferred_order: preferred_order}) do
    preferred_order
  end

  # Resolves any accepted input to a validated person name struct. The
  # Convertible protocol is consulted before the behaviour, as the
  # moduledoc describes. Every result is validated like `new/1` input,
  # because structs can be built directly or returned by user code.
  defp maybe_cast_name(%__MODULE__{} = name) do
    validate_person_name(name)
  end

  defp maybe_cast_name(%module{} = name) do
    cond do
      # apply/3 keeps the type checker from treating user implementations as
      # unreachable: at compile time the consolidated protocol knows only the
      # Localize.PersonName implementation.
      implementation = Localize.PersonName.Convertible.impl_for(name) ->
        # credo:disable-for-next-line Credo.Check.Refactor.Apply
        converted_name = apply(implementation, :to_person_name, [name])
        validate_converted_name(converted_name, module)

      implements_behaviour?(module) ->
        from_struct(name)

      true ->
        {:error,
         "#{inspect(module)} has no Localize.PersonName.Convertible implementation " <>
           "and does not implement the Localize.PersonName behaviour"}
    end
  end

  defp maybe_cast_name(other) do
    {:error,
     "Expected a Localize.PersonName struct or a struct that can be converted to one. " <>
       "Found #{inspect(other)}"}
  end

  # A module implements the behaviour when it exports every callback, each
  # of which takes the struct. Checking them all means a module with only
  # some of them is refused rather than raising `UndefinedFunctionError`.
  defp implements_behaviour?(module) do
    Code.ensure_loaded?(module) and
      Enum.all?(@callback_functions, &function_exported?(module, &1, 1))
  end

  defp exception_error({:error, reason}) when is_binary(reason) do
    {:error, Localize.PersonNameError.exception(reason)}
  end

  defp exception_error(result) do
    result
  end

  defp validate_converted_name(%__MODULE__{} = name, _module) do
    validate_person_name(name)
  end

  defp validate_converted_name(other, module) do
    {:error,
     "The Localize.PersonName.Convertible implementation for #{inspect(module)} " <>
       "must return a Localize.PersonName struct. Found #{inspect(other)}"}
  end

  defp validate_person_name(%__MODULE__{} = name) do
    name
    |> Map.from_struct()
    |> Map.to_list()
    |> validate_name()
  end

  defp validate_options_list(options) do
    if Keyword.keyword?(options) do
      :ok
    else
      {:error, "Options must be a keyword list. Found #{inspect(options)}"}
    end
  end

  defp validate_name(attributes) when is_list(attributes) do
    validated =
      Enum.reduce_while(attributes, struct(__MODULE__), fn
        {attribute, value}, acc when attribute in @string_attributes and is_binary(value) ->
          {:cont, Map.put(acc, attribute, value)}

        {attribute, nil}, acc when attribute in @all_attributes ->
          {:cont, Map.put(acc, attribute, nil)}

        # A tag is validated too: one made with `Localize.LanguageTag.new/1`
        # has no `:matched_locale_id`, which the formatting data is found by.
        # A tag that has one is returned unchanged.
        {:locale, locale_reference}, acc ->
          case Localize.validate_locale(locale_reference) do
            {:ok, locale} -> {:cont, Map.put(acc, :locale, locale)}
            other -> {:halt, other}
          end

        {:preferred_order, preferred_order}, acc when preferred_order in @valid_name_order ->
          {:cont, Map.put(acc, :preferred_order, preferred_order)}

        {attribute, _value}, _acc when attribute not in @all_attributes ->
          {:halt,
           {:error,
            "Invalid attribute found: #{inspect(attribute)}. Valid attributes are #{inspect(@all_attributes)}"}}

        {attribute, value}, _acc ->
          {:halt,
           {:error,
            "Invalid attribute value found for #{inspect(attribute)}. Found #{inspect(value)}"}}

        other, _acc ->
          {:halt, {:error, "Invalid attribute found: #{inspect(other)}"}}
      end)

    case validated do
      {:error, reason} ->
        {:error, reason}

      %__MODULE__{} = person_name ->
        validate_given_name_presence(person_name)
    end
  end

  defp validate_given_name_presence(%{} = person_name) do
    if person_name.given_name do
      {:ok, person_name}
    else
      {:error, "Person Name requires at least a :given_name"}
    end
  end

  @spec raise_error(error_message()) :: no_return()
  defp raise_error(reason) when is_binary(reason) do
    raise Localize.PersonNameError, reason
  end

  defp raise_error(%{__exception__: true} = exception) do
    raise exception
  end

  defp raise_error({exception, message}) do
    raise exception, message
  end
end
