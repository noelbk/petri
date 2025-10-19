defmodule PetriDishWeb.Router do
  use PetriDishWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PetriDishWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # Metrics pipeline - no CSRF protection or browser headers
  pipeline :metrics do
    plug :accepts, ["text"]
  end

  scope "/", PetriDishWeb do
    pipe_through :browser

    live "/", GameLive
  end

  # Metrics endpoint for Prometheus
  scope "/", PetriDishWeb do
    pipe_through :metrics

    get "/metrics", MetricsController, :index
  end

  # Other scopes may use custom stacks.
  # scope "/api", PetriDishWeb do
  #   pipe_through :api
  # end
end
