defmodule Colony.Version do
  @moduledoc """
  The name of the game, the version of the game and the version of the protocol, from
  `priv/static/js/version.js`: the one place of the version for the server, the page and
  the two apps.
  """

  @path Path.expand("../../priv/static/js/version.js", __DIR__)
  @external_resource @path
  @text File.read!(@path)
  @name Regex.run(~r/NAME = "([^"]+)"/, @text) |> List.last()
  @version Regex.run(~r/VERSION = "([^"]+)"/, @text) |> List.last()
  @protocol Regex.run(~r/PROTOCOL = (\d+)/, @text) |> List.last() |> String.to_integer()

  @doc "The name of the game: the one place of the name."
  def name, do: @name

  @doc "The version of the game, for example \"0.1.0\"."
  def version, do: @version

  @doc "The version of the protocol. A join with another version gets \"update\"."
  def protocol, do: @protocol
end
