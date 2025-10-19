defmodule PetriDishWeb.MetricsControllerTest do
  use PetriDishWeb.ConnCase, async: false
  alias PetriDish.Game.Arena

  describe "GET /metrics" do
    test "returns metrics in Prometheus format", %{conn: conn} do
      # Create a mock game state with analytics data
      mock_game_state = %{
        arena_radius: 2000,
        blobs: %{
          1 => %{id: 1, color: "#FF0000", radius: 20, food_eaten: 5, blobs_eaten: 2, turns_alive: 100},
          2 => %{id: 2, color: "#00FF00", radius: 15, food_eaten: 3, blobs_eaten: 0, turns_alive: 50}
        },
        food: %{
          1 => %{id: 1, x: 100, y: 100, color: "#00FF00", radius: 10},
          2 => %{id: 2, x: 200, y: 200, color: "#00FF00", radius: 10}
        },
        analytics: %{
          blob_count: 2,
          food_count: 2,
          consumption: %{
            total_food_eaten: 8,
            total_blobs_eaten: 2
          },
          blob_sizes: %{
            15 => 1,
            20 => 1
          },
          blob_ages: %{
            50 => 1,
            100 => 1
          }
        }
      }

      # Mock the Arena.get_state function to return our mock game state
      expect_get_state(mock_game_state)

      # Make the request to the metrics endpoint with the correct accept header
      conn = conn
             |> put_req_header("accept", "text/plain")
             |> get("/metrics")

      # Verify the response
      assert response = response(conn, 200)

      # Check for Prometheus format metrics
      assert response =~ "# HELP petri_dish_arena_blob_count_count Number of blobs in the arena"
      assert response =~ "# TYPE petri_dish_arena_blob_count_count gauge"
      assert response =~ "petri_dish_arena_blob_count_count{arena=\"default\"} 2"

      assert response =~ "# HELP petri_dish_arena_food_count_count Number of food items in the arena"
      assert response =~ "# TYPE petri_dish_arena_food_count_count gauge"
      assert response =~ "petri_dish_arena_food_count_count{arena=\"default\"} 2"

      assert response =~ "# HELP petri_dish_arena_consumption_food_eaten Total number of food items eaten"
      assert response =~ "# TYPE petri_dish_arena_consumption_food_eaten gauge"
      assert response =~ "petri_dish_arena_consumption_food_eaten{arena=\"default\"} 8"

      assert response =~ "# HELP petri_dish_arena_consumption_blobs_eaten Total number of blobs eaten"
      assert response =~ "# TYPE petri_dish_arena_consumption_blobs_eaten gauge"
      assert response =~ "petri_dish_arena_consumption_blobs_eaten{arena=\"default\"} 2"

      # Check for per-blob metrics
      assert response =~ "# HELP petri_dish_blob_food_eaten Food eaten by individual blob"
      assert response =~ "# TYPE petri_dish_blob_food_eaten gauge"
      assert response =~ "petri_dish_blob_food_eaten{blob_id=\"1\", color=\"#FF0000\"} 5"
      assert response =~ "petri_dish_blob_food_eaten{blob_id=\"2\", color=\"#00FF00\"} 3"

      assert response =~ "# HELP petri_dish_blob_blobs_eaten Blobs eaten by individual blob"
      assert response =~ "# TYPE petri_dish_blob_blobs_eaten gauge"
      assert response =~ "petri_dish_blob_blobs_eaten{blob_id=\"1\", color=\"#FF0000\"} 2"
      assert response =~ "petri_dish_blob_blobs_eaten{blob_id=\"2\", color=\"#00FF00\"} 0"

      assert response =~ "# HELP petri_dish_blob_age Age of individual blob in turns"
      assert response =~ "# TYPE petri_dish_blob_age gauge"
      assert response =~ "petri_dish_blob_age{blob_id=\"1\", color=\"#FF0000\"} 100"
      assert response =~ "petri_dish_blob_age{blob_id=\"2\", color=\"#00FF00\"} 50"

      assert response =~ "# HELP petri_dish_blob_size Size (radius) of individual blob"
      assert response =~ "# TYPE petri_dish_blob_size gauge"
      assert response =~ "petri_dish_blob_size{blob_id=\"1\", color=\"#FF0000\"} 20"
      assert response =~ "petri_dish_blob_size{blob_id=\"2\", color=\"#00FF00\"} 15"
    end

    test "handles missing analytics data gracefully", %{conn: conn} do
      # Create a mock game state without analytics data
      mock_game_state = %{
        arena_radius: 2000,
        blobs: %{},
        food: %{}
      }

      # Mock the Arena.get_state function to return our mock game state
      expect_get_state(mock_game_state)

      # Make the request to the metrics endpoint with the correct accept header
      conn = conn
             |> put_req_header("accept", "text/plain")
             |> get("/metrics")

      # Verify the response
      assert response = response(conn, 200)

      # Check for default values when analytics data is missing
      assert response =~ "petri_dish_arena_blob_count_count{arena=\"default\"} 0"
      assert response =~ "petri_dish_arena_food_count_count{arena=\"default\"} 0"
      assert response =~ "petri_dish_arena_consumption_food_eaten{arena=\"default\"} 0"
      assert response =~ "petri_dish_arena_consumption_blobs_eaten{arena=\"default\"} 0"
    end
  end

  # Helper function to mock Arena.get_state
  defp expect_get_state(mock_game_state) do
    # First, make sure any previous mocks are unloaded
    try do
      :meck.unload(Arena)
    catch
      :error, {:not_mocked, _} -> :ok
    end

    # Mock the function
    :meck.new(Arena, [:passthrough])
    :meck.expect(Arena, :get_state, fn -> mock_game_state end)

    # Add cleanup to restore the original function
    on_exit(fn ->
      try do
        :meck.unload(Arena)
      catch
        :error, {:not_mocked, _} -> :ok
      end
    end)
  end
end
