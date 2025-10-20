# Configure ExUnit
# Note: Integration tests are excluded by default
# They will only run with `mix test --include integration`
ExUnit.start(exclude: [:integration])

# Add HTTPoison for integration tests
Application.ensure_all_started(:httpoison)
