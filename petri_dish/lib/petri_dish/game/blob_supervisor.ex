defmodule PetriDish.Game.BlobSupervisor do
  @moduledoc """
  Dynamic supervisor for blob processes in the Petri Dish game.
  Each arena has its own BlobSupervisor to manage its blobs.
  """
  use DynamicSupervisor

  @doc """
  Starts a blob supervisor for a specific arena.

  ## Options

  * `:arena_id` - ID of the parent arena
  """
  def start_link(opts) do
    arena_id = Keyword.fetch!(opts, :arena_id)
    name = via_tuple(arena_id)
    DynamicSupervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Starts a new blob process.

  ## Parameters

  * `arena_id` - ID of the parent arena
  * `blob_id` - Unique ID for the blob
  * `blob_args` - Arguments for the blob (see BlobServer.start_link/1)
  """
  def start_blob(arena_id, blob_id, blob_args) do
    supervisor = via_tuple(arena_id)

    child_spec = %{
      id: {PetriDish.Game.BlobServer, blob_id},
      start: {PetriDish.Game.BlobServer, :start_link, [blob_args]},
      restart: :temporary
    }

    DynamicSupervisor.start_child(supervisor, child_spec)
  end

  @doc """
  Terminates a blob process.

  ## Parameters

  * `arena_id` - ID of the parent arena
  * `blob_pid` - PID of the blob to terminate
  """
  def terminate_blob(arena_id, blob_pid) do
    supervisor = via_tuple(arena_id)
    DynamicSupervisor.terminate_child(supervisor, blob_pid)
  end

  @doc """
  Lists all blob processes for a specific arena.

  ## Parameters

  * `arena_id` - ID of the parent arena
  """
  def list_blobs(arena_id) do
    supervisor = via_tuple(arena_id)
    children = DynamicSupervisor.which_children(supervisor)
    Enum.map(children, fn {_, pid, _, _} -> pid end)
  end

  @doc """
  Returns the number of blob processes for a specific arena.

  ## Parameters

  * `arena_id` - ID of the parent arena
  """
  def count_blobs(arena_id) do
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
