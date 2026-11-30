defmodule Colony.MixProject do
  use Mix.Project

  # The one version of the game is in priv/static/js/version.js: the page and the apps
  # read it too.
  @version ~r/VERSION = "([^"]+)"/
           |> Regex.run(File.read!(Path.expand("priv/static/js/version.js", __DIR__)))
           |> List.last()

  def project do
    [
      app: :colony,
      version: @version,
      elixir: "~> 1.20",
      elixirc_paths: if(Mix.env() == :test, do: ["lib", "test/support"], else: ["lib"]),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      releases: releases()
    ]
  end

  # The release of the server (docs/deploy.md). It has no runtime of Erlang: beam.com, one
  # file with Erlang/OTP and Elixir, runs it as `erl`. All the settings come from the
  # environment (config/runtime.exs).
  defp releases do
    [
      colony: [
        include_erts: false,
        include_executables_for: [:unix],
        applications: [runtime_tools: :permanent]
      ]
    ]
  end

  def application do
    [
      mod: {Colony.Application, []},
      extra_applications: [:logger]
    ]
  end

  # The server uses only Erlang and Elixir. Do not add a package that has a NIF or a port.
  defp deps do
    [
      {:phoenix, "~> 1.8"},
      {:bandit, "~> 1.15"},
      # The workers that flock (`worker_move: :boids` in config/game.exs). The library is
      # Erlang code only.
      {:boids, github: "sntran/boids", ref: "f9cabbc5774f6e04d472a498b4fea6ee684aa935"},
      # The TLA+ contracts of the game. The checker is Elixir only. It is not in the server
      # that runs: the tests and `mix accord.check` use it.
      {:accord, github: "sntran/accord", branch: "feat/native-tla-checker", only: [:dev, :test]}
    ]
  end
end
