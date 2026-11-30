import Config

if config_env() != :test do
  port = String.to_integer(System.get_env("PORT") || "4000")

  # This prototype has no accounts and signs nothing that must stay after a restart.
  # Thus a new random key at each start is sufficient.
  secret =
    System.get_env("SECRET_KEY_BASE") || Base.encode64(:crypto.strong_rand_bytes(48))

  config :colony, ColonyWeb.Endpoint,
    http: [ip: {0, 0, 0, 0}, port: port],
    secret_key_base: secret

  # The release starts the web server: `mix phx.server` does it in development. The host
  # is the name of the server in the addresses that Phoenix makes.
  if System.get_env("RELEASE_NAME") do
    config :colony, ColonyWeb.Endpoint,
      server: true,
      url: [host: System.get_env("COLONY_HOST") || "localhost"]
  end
end

# Optional values from the environment. They change the game config for one run.
overrides =
  [
    carriers: System.get_env("COLONY_CARRIERS"),
    spare: System.get_env("COLONY_SPARE"),
    helpers: System.get_env("COLONY_HELPERS"),
    seed: System.get_env("COLONY_SEED"),
    max_players: System.get_env("COLONY_MAX_PLAYERS"),
    joins_per_minute: System.get_env("COLONY_JOINS_PER_MINUTE")
  ]
  |> Enum.reject(fn {_key, value} -> value in [nil, ""] end)
  |> Enum.map(fn {key, value} -> {key, String.to_integer(value)} end)

overrides =
  case System.get_env("COLONY_WORKER_MOVE") do
    "boids" -> [{:worker_move, :boids} | overrides]
    "cells" -> [{:worker_move, :cells} | overrides]
    _ -> overrides
  end

overrides =
  case System.get_env("COLONY_COPY_DIR") do
    value when value in [nil, ""] -> overrides
    value -> [{:copy_dir, value} | overrides]
  end

overrides =
  case System.get_env("COLONY_SAVE_FILE") do
    value when value in [nil, ""] -> overrides
    value -> [{:save_file, value} | overrides]
  end

if overrides != [] do
  config :colony, :game, Keyword.merge(Application.get_env(:colony, :game, []), overrides)
end
