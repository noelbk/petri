defmodule PetriDish.Game.ArenaSupervisor do
  @moduledoc """
  Dynamic supervisor for arena processes in the Petri Dish game.
  Allows for dynamic creation and termination of arenas.
  """
  use DynamicSupervisor

  @doc """
  Starts the arena supervisor.
  """
  def start_link(init_arg \\ []) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Starts a new arena with the given ID and options.

  ## Options

  * `:display_name` - Human-readable name for the arena
  * `:arena_radius` - Size of the arena (default: 2000)
  * `:update_interval` - Time between game updates in ms (default: 50)
  * `:max_players` - Maximum number of players allowed (default: 20)
  """
  def start_arena(arena_id, opts \\ []) do
    # Create child spec with the arena ID
    child_spec = %{
      id: {PetriDish.Game.Arena, arena_id},
      start: {PetriDish.Game.Arena, :start_link, [[name: arena_id] ++ opts]},
      restart: :transient
    }

    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  @doc """
  Terminates an arena with the given ID.
  """
  def terminate_arena(arena_id) do
    # Look up the arena PID
    case PetriDish.Game.ArenaRegistry.lookup_arena(arena_id) do
      {:ok, pid} ->
        # Terminate the child
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all active arenas managed by this supervisor.
  """
  def list_arenas do
    # Get all children
    children = DynamicSupervisor.which_children(__MODULE__)

    # Extract arena PIDs
    Enum.map(children, fn {_, pid, _, _} -> pid end)
  end

  @doc """
  Returns the number of active arenas.
  """
  def count_arenas do
    {count, _} = DynamicSupervisor.count_children(__MODULE__)
    count
  end

  @impl true
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end
end
