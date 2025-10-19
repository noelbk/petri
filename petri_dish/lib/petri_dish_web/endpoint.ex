defmodule PetriDishWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :petri_dish

  # Set a hardcoded secret_key_base for tests
  # This is only used in test mode and is overridden by the config in other environments
  @secret_key_base_for_tests "Yx9Hl5TzXYZ1234567890abcdefghijklmnopqrstuvwxyz1234567890TESTKEY1234567890abcdefghijklmnopqrstuvwxyz"

  # The session will be stored in the cookie and signed,
  # this means its contents can be read but not tampered with.
  # Set :encryption_salt if you would also like to encrypt it.
  @session_options [
    store: :cookie,
    key: "_petri_dish_key",
    signing_salt: "Yx9Hl5Tz",
    same_site: "Lax"
  ]

  socket "/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session_options]]

  # Serve at "/" the static files from "priv/static" directory.
  #
  # You should set gzip to true if you are running phx.digest
  # when deploying your static files in production.
  plug Plug.Static,
    at: "/",
    from: :petri_dish,
    gzip: false,
    only: PetriDishWeb.static_paths()

  # Code reloading can be explicitly enabled under the
  # :code_reloader configuration of your endpoint.
  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  # Use a hardcoded secret_key_base in test mode
  def init(_key, config) do
    if config[:secret_key_base] && String.length(config[:secret_key_base]) >= 64 do
      {:ok, config}
    else
      if Mix.env() == :test do
        {:ok, Keyword.put(config, :secret_key_base, @secret_key_base_for_tests)}
      else
        {:ok, config}
      end
    end
  end

  plug Plug.Session, @session_options
  plug PetriDishWeb.Router
end
