# Configure ExUnit
# Note: Integration tests are no longer excluded by default
# They will run with `mix test` unless explicitly excluded
ExUnit.start()

# Add HTTPoison for integration tests
Application.ensure_all_started(:httpoison)
