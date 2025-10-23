defmodule PetriDish.Game.ArenaRegistry do
  @moduledoc """
  Registry for tracking multiple arenas in the Petri Dish game.
  Provides functions for registering, unregistering, and looking up arenas.
  """
  use GenServer

  # Client API

  @doc """
  Starts the arena registry.
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers an arena with the registry.

  ## Parameters

  * `arena_id` - Unique identifier for the arena
  * `arena_pid` - PID of the arena process
  * `metadata` - Map of metadata about the arena (size, name, etc.)
  """
  def register_arena(arena_id, arena_pid, metadata) do
    GenServer.call(__MODULE__, {:register, arena_id, arena_pid, metadata})
  end

  @doc """
  Unregisters an arena from the registry.
  """
  def unregister_arena(arena_id) do
    GenServer.call(__MODULE__, {:unregister, arena_id})
  end

  @doc """
  Looks up an arena by ID.
  Returns `{:ok, pid}` if found, `{:error, :not_found}` otherwise.
  """
  def lookup_arena(arena_id) do
    GenServer.call(__MODULE__, {:lookup, arena_id})
  end

  @doc """
  Lists all registered arenas with their metadata.
  """
  def list_arenas do
    GenServer.call(__MODULE__, :list)
  end

  @doc """
  Gets the metadata for a specific arena.
  """
  def get_arena_metadata(arena_id) do
    GenServer.call(__MODULE__, {:get_metadata, arena_id})
  end

  @doc """
  Updates the metadata for a specific arena.
  """
  def update_arena_metadata(arena_id, metadata) do
    GenServer.call(__MODULE__, {:update_metadata, arena_id, metadata})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Initialize registry state
    {:ok, %{arenas: %{}}}
  end

  @impl true
  def handle_call({:register, arena_id, arena_pid, metadata}, _from, state) do
    # Monitor the arena process
    ref = Process.monitor(arena_pid)

    # Add to registry with metadata
    updated_arenas = Map.put(state.arenas, arena_id, {arena_pid, ref, metadata})

    {:reply, :ok, %{state | arenas: updated_arenas}}
  end

  @impl true
  def handle_call({:unregister, arena_id}, _from, state) do
    case Map.get(state.arenas, arena_id) do
      {_pid, ref, _metadata} ->
        # Demonitor the process
        Process.demonitor(ref)

        # Remove from registry
        updated_arenas = Map.delete(state.arenas, arena_id)
        {:reply, :ok, %{state | arenas: updated_arenas}}

      nil ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:lookup, arena_id}, _from, state) do
    result = case Map.get(state.arenas, arena_id) do
      nil -> {:error, :not_found}
      {pid, _ref, _metadata} -> {:ok, pid}
    end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:list, _from, state) do
    # Format arenas for client consumption
    arenas_list = Enum.map(state.arenas, fn {id, {_pid, _ref, metadata}} ->
      Map.put(metadata, :id, id)
    end)

    {:reply, arenas_list, state}
  end

  @impl true
  def handle_call({:get_metadata, arena_id}, _from, state) do
    result = case Map.get(state.arenas, arena_id) do
      nil -> {:error, :not_found}
      {_pid, _ref, metadata} -> {:ok, metadata}
    end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:update_metadata, arena_id, new_metadata}, _from, state) do
    case Map.get(state.arenas, arena_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      {pid, ref, metadata} ->
        # Merge new metadata with existing
        updated_metadata = Map.merge(metadata, new_metadata)
        updated_arenas = Map.put(state.arenas, arena_id, {pid, ref, updated_metadata})

        {:reply, :ok, %{state | arenas: updated_arenas}}
    end
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, _reason}, state) do
    # Find and remove any arenas associated with the down process
    {arena_id, _arena_data} = Enum.find(state.arenas, fn {_id, {_pid, arena_ref, _metadata}} ->
      arena_ref == ref
    end) || {nil, nil}

    if arena_id do
      updated_arenas = Map.delete(state.arenas, arena_id)
      # Could broadcast arena down event here
      {:noreply, %{state | arenas: updated_arenas}}
    else
      {:noreply, state}
    end
  end
end
