defmodule PetriDishWeb.MetricsController do
  @moduledoc """
  Controller for exposing metrics to Prometheus.
  """
  use PetriDishWeb, :controller

  @doc """
  Exposes metrics in Prometheus format.
  """
  def index(conn, _params) do
    # For now, we'll just return a simple text response
    # In a real implementation, this would format metrics in Prometheus format
    metrics = collect_metrics()

    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, metrics)
  end

  # Collect metrics from the telemetry system
  defp collect_metrics do
    # Get the game state
    game_state = if Process.whereis(PetriDish.Game.Arena) do
      PetriDish.Game.Arena.get_state()
    else
      %{blobs: %{}, food: %{}, analytics: %{consumption: %{total_food_eaten: 0, total_blobs_eaten: 0}}}
    end

    # Format metrics in Prometheus format
    # Each metric has a HELP line, a TYPE line, and one or more value lines
    """
    # HELP petri_dish_arena_blob_count_count Number of blobs in the arena
    # TYPE petri_dish_arena_blob_count_count gauge
    petri_dish_arena_blob_count_count{arena="default"} #{map_size(game_state.blobs)}

    # HELP petri_dish_arena_food_count_count Number of food items in the arena
    # TYPE petri_dish_arena_food_count_count gauge
    petri_dish_arena_food_count_count{arena="default"} #{map_size(game_state.food)}

    # HELP petri_dish_arena_consumption_food_eaten Total number of food items eaten
    # TYPE petri_dish_arena_consumption_food_eaten gauge
    petri_dish_arena_consumption_food_eaten{arena="default"} #{
      if Map.has_key?(game_state, :analytics), do: game_state.analytics.consumption.total_food_eaten, else: 0
    }

    # HELP petri_dish_arena_consumption_blobs_eaten Total number of blobs eaten
    # TYPE petri_dish_arena_consumption_blobs_eaten gauge
    petri_dish_arena_consumption_blobs_eaten{arena="default"} #{
      if Map.has_key?(game_state, :analytics), do: game_state.analytics.consumption.total_blobs_eaten, else: 0
    }

    # Per-blob metrics
    #{per_blob_metrics(game_state)}
    """
  end

  # Generate metrics for each individual blob
  defp per_blob_metrics(game_state) do
    if Map.has_key?(game_state, :blobs) do
      Enum.map(game_state.blobs, fn {blob_id, blob} ->
        """
        # HELP petri_dish_blob_food_eaten Food eaten by individual blob
        # TYPE petri_dish_blob_food_eaten gauge
        petri_dish_blob_food_eaten{blob_id="#{blob_id}", color="#{blob.color}"} #{blob.food_eaten}

        # HELP petri_dish_blob_blobs_eaten Blobs eaten by individual blob
        # TYPE petri_dish_blob_blobs_eaten gauge
        petri_dish_blob_blobs_eaten{blob_id="#{blob_id}", color="#{blob.color}"} #{blob.blobs_eaten}

        # HELP petri_dish_blob_age Age of individual blob in turns
        # TYPE petri_dish_blob_age gauge
        petri_dish_blob_age{blob_id="#{blob_id}", color="#{blob.color}"} #{blob.turns_alive}

        # HELP petri_dish_blob_size Size (radius) of individual blob
        # TYPE petri_dish_blob_size gauge
        petri_dish_blob_size{blob_id="#{blob_id}", color="#{blob.color}"} #{blob_size(blob)}
        """
      end)
      |> Enum.join("\n")
    else
      ""
    end
  end

  # Get the actual metrics from the Arena GenServer
  defp blob_count do
    if Process.whereis(PetriDish.Game.Arena) do
      game_state = PetriDish.Game.Arena.get_state()
      map_size(game_state.blobs)
    else
      0
    end
  end

  defp food_count do
    if Process.whereis(PetriDish.Game.Arena) do
      game_state = PetriDish.Game.Arena.get_state()
      map_size(game_state.food)
    else
      0
    end
  end

  defp food_eaten do
    if Process.whereis(PetriDish.Game.Arena) do
      game_state = PetriDish.Game.Arena.get_state()

      if Map.has_key?(game_state, :analytics) do
        game_state.analytics.consumption.total_food_eaten
      else
        0
      end
    else
      0
    end
  end

  defp blobs_eaten do
    if Process.whereis(PetriDish.Game.Arena) do
      game_state = PetriDish.Game.Arena.get_state()

      if Map.has_key?(game_state, :analytics) do
        game_state.analytics.consumption.total_blobs_eaten
      else
        0
      end
    else
      0
    end
  end

  # Helper function to get blob size
  defp blob_size(blob) do
    Map.get(blob, :size, 0)  # Default to 0 if :size key doesn't exist
  end
end
