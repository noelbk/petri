defmodule PetriDish.TelemetryTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureIO

  alias PetriDish.Telemetry

  describe "attach_handlers/0" do
    test "attaches telemetry handlers" do
      # Ensure handlers are attached
      Telemetry.attach_handlers()

      # Verify handlers are attached by checking if they're in the list of handlers
      handlers = :telemetry.list_handlers([])

      assert Enum.any?(handlers, fn %{id: id} -> id == "arena-blob-count-handler" end)
      assert Enum.any?(handlers, fn %{id: id} -> id == "arena-food-count-handler" end)
      assert Enum.any?(handlers, fn %{id: id} -> id == "arena-consumption-handler" end)
    end
  end

  describe "metrics/0" do
    test "returns a list of metrics" do
      metrics = Telemetry.metrics()

      # Check that we have the expected metrics
      assert Enum.any?(metrics, fn metric ->
        metric.name == [:petri_dish, :arena, :blob_count, :count]
      end)

      assert Enum.any?(metrics, fn metric ->
        metric.name == [:petri_dish, :arena, :food_count, :count]
      end)

      assert Enum.any?(metrics, fn metric ->
        metric.name == [:petri_dish, :arena, :consumption, :food_eaten]
      end)

      assert Enum.any?(metrics, fn metric ->
        metric.name == [:petri_dish, :arena, :consumption, :blobs_eaten]
      end)
    end
  end

  describe "telemetry event handlers" do
    test "handle_arena_blob_count only logs when count changes" do
      # Reset the process dictionary
      Process.put(:blob_count_cache, nil)

      # First call should log because there's no previous value
      output1 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :blob_count],
          %{count: 10},
          %{arena_id: "test_arena"}
        )
      end)

      assert output1 =~ "Arena blob count: 10"

      # Second call with same value should not log
      output2 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :blob_count],
          %{count: 10},
          %{arena_id: "test_arena"}
        )
      end)

      assert output2 == ""

      # Third call with different value should log
      output3 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :blob_count],
          %{count: 15},
          %{arena_id: "test_arena"}
        )
      end)

      assert output3 =~ "Arena blob count: 15"
    end

    test "handle_arena_food_count only logs when count changes" do
      # Reset the process dictionary
      Process.put(:food_count_cache, nil)

      # First call should log because there's no previous value
      output1 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :food_count],
          %{count: 50},
          %{arena_id: "test_arena"}
        )
      end)

      assert output1 =~ "Arena food count: 50"

      # Second call with same value should not log
      output2 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :food_count],
          %{count: 50},
          %{arena_id: "test_arena"}
        )
      end)

      assert output2 == ""

      # Third call with different value should log
      output3 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :food_count],
          %{count: 45},
          %{arena_id: "test_arena"}
        )
      end)

      assert output3 =~ "Arena food count: 45"
    end

    test "handle_arena_consumption only logs when values change" do
      # Reset the process dictionary
      Process.put(:food_eaten_cache, nil)
      Process.put(:blobs_eaten_cache, nil)

      # First call should log because there's no previous value
      output1 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :consumption],
          %{food_eaten: 20, blobs_eaten: 5},
          %{arena_id: "test_arena"}
        )
      end)

      assert output1 =~ "Arena consumption - Food eaten: 20, Blobs eaten: 5"

      # Second call with same values should not log
      output2 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :consumption],
          %{food_eaten: 20, blobs_eaten: 5},
          %{arena_id: "test_arena"}
        )
      end)

      assert output2 == ""

      # Third call with different food_eaten should log
      output3 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :consumption],
          %{food_eaten: 25, blobs_eaten: 5},
          %{arena_id: "test_arena"}
        )
      end)

      assert output3 =~ "Arena consumption - Food eaten: 25, Blobs eaten: 5"

      # Fourth call with different blobs_eaten should log
      output4 = capture_io(fn ->
        :telemetry.execute(
          [:petri_dish, :arena, :consumption],
          %{food_eaten: 25, blobs_eaten: 7},
          %{arena_id: "test_arena"}
        )
      end)

      assert output4 =~ "Arena consumption - Food eaten: 25, Blobs eaten: 7"
    end
  end

  describe "measure_vm_stats/0" do
    test "executes telemetry events for VM stats" do
      # We can't easily test the actual values, but we can ensure it doesn't crash
      assert capture_io(fn -> Telemetry.measure_vm_stats() end) == ""
    end
  end
end
