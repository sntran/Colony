import Config

# The tests run the world with no server process and no browser.
config :colony, ColonyWeb.Endpoint, http: [ip: {127, 0, 0, 1}, port: 4002], server: false
config :colony, start_world: false
# All the test clients come from one address. The test of the limits sets its own numbers.
config :colony, :game, joins_per_minute: 100_000, max_players: 1000
config :logger, level: :warning
