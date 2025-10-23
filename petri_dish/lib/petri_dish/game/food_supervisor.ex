defmodule PetriDish.Game.FoodSupervisor do
  @moduledoc """
  Dynamic supervisor for food processes in the Petri Dish game.
  Each arena has its own FoodSupervisor to manage its food items.
  """
  use DynamicSupervisor

  @doc """
  Starts a food supervisor for a specific arena.

  ## Options

  * `:arena_id` - ID of the parent arena
  """
  def start_link(opts) do
    arena_id = Keyword.fetch!(opts, :arena_id)
    name = via_tuple(arena_id)
    DynamicSupervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a new food process.

  ## Parameters

  * `arena_id` - ID of the parent arena
  * `food_id` - Unique ID for the food
  * `food_args` - Arguments for the food (position, size, etc.)
  """
  def start_food(arena_id, food_id, food_args) do
    supervisor = via_tuple(arena_id)

    child_spec = %{
      id: {:food, food_id},
      start: {PetriDish.Game.FoodServer, :start_link, [food_args]},
      restart: :temporary
    }

    DynamicSupervisor.start_child(supervisor, child_spec)
  end

  @doc """
  Terminates a food process.

  ## Parameters

  * `arena_id` - ID of the parent arena
  * `food_pid` - PID of the food to terminate
  """
  def terminate_food(arena_id, food_pid) do
    supervisor = via_tuple(arena_id)
    DynamicSupervisor.terminate_child(supervisor, food_pid)
  end

  @doc """
  Lists all food processes for a specific arena.

  ## Parameters

  * `arena_id` - ID of the parent arena
  """
  def list_food(arena_id) do
    supervisor = via_tuple(arena_id)
    children = DynamicSupervisor.which_children(supervisor)
    Enum.map(children, fn {_, pid, _, _} -> pid end)
  end

  @doc """
  Returns the number of food processes for a specific arena.

  ## Parameters

  * `arena_id` - ID of the parent arena
  """
  def count_food(arena_id) do
    supervisor = via_tuple(arena_id)
    {count, _} = DynamicSupervisor.count_children(supervisor)
    count
  end

  @impl true
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  # Private helpers

  defp via_tuple(arena_id) do
    {:via, Registry, {PetriDish.Registry, {__MODULE__, arena_id}}}
  end
end
