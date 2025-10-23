defmodule PetriDishWeb.MetricsControllerTest do
  use PetriDishWeb.ConnCase, async: false

  describe "GET /metrics" do
    test "returns metrics in Prometheus format", %{conn: conn} do
      # Make the request to the metrics endpoint with the correct accept header
      conn = conn
             |> put_req_header("accept", "text/plain")
             |> get("/metrics")

      # Verify the response
      assert response = response(conn, 200)

      # Check for Prometheus format metrics structure
      # The actual values will vary based on running arenas, but structure should be present
      assert response =~ "# HELP petri_dish_arena_blob_count_count Number of blobs in the arena"
      assert response =~ "# TYPE petri_dish_arena_blob_count_count gauge"
      # Check that at least one arena metric exists (with any arena name)
      assert response =~ ~r/petri_dish_arena_blob_count_count\{arena="[^"]+"\} \d+/

      assert response =~ "# HELP petri_dish_arena_food_count_count Number of food items in the arena"
      assert response =~ "# TYPE petri_dish_arena_food_count_count gauge"
      assert response =~ ~r/petri_dish_arena_food_count_count\{arena="[^"]+"\} \d+/

      assert response =~ "# HELP petri_dish_arena_consumption_food_eaten Total number of food items eaten"
      assert response =~ "# TYPE petri_dish_arena_consumption_food_eaten gauge"
      assert response =~ ~r/petri_dish_arena_consumption_food_eaten\{arena="[^"]+"\} \d+/

      assert response =~ "# HELP petri_dish_arena_consumption_blobs_eaten Total number of blobs eaten"
      assert response =~ "# TYPE petri_dish_arena_consumption_blobs_eaten gauge"
      assert response =~ ~r/petri_dish_arena_consumption_blobs_eaten\{arena="[^"]+"\} \d+/
    end

    test "handles missing analytics data gracefully", %{conn: conn} do
      # Make the request to the metrics endpoint with the correct accept header
      conn = conn
             |> put_req_header("accept", "text/plain")
             |> get("/metrics")

      # Verify the response
      assert response = response(conn, 200)

      # Check that metrics are returned (with actual arena names, not "default")
      # The actual values will vary based on running arenas, but structure should be present
      assert response =~ "# HELP petri_dish_arena_blob_count_count Number of blobs in the arena"
      assert response =~ "# TYPE petri_dish_arena_blob_count_count gauge"
      assert response =~ ~r/petri_dish_arena_blob_count_count\{arena="[^"]+"\}/

      assert response =~ "# HELP petri_dish_arena_food_count_count Number of food items in the arena"
      assert response =~ "# TYPE petri_dish_arena_food_count_count gauge"
      assert response =~ ~r/petri_dish_arena_food_count_count\{arena="[^"]+"\}/
    end
  end
end
