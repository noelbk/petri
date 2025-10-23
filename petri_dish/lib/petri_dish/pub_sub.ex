defmodule PetriDish.PubSub do
  @moduledoc """
  PubSub module for broadcasting game state updates.

  Supports arena-specific channels for the distributed architecture.
  Each arena has its own topic for updates, allowing players to subscribe
  only to the arena they're currently playing in.
  """

  @doc """
  Broadcasts a message to all subscribers of a topic.
  """
  def broadcast(topic, message) do
    Phoenix.PubSub.broadcast(PetriDish.PubSub, topic, message)
  end

  @doc """
  Broadcasts an arena update to all subscribers of that arena's topic.

  ## Parameters

  * `arena_id` - The ID of the arena
  * `game_state` - The current game state to broadcast
  """
  def broadcast_arena_update(arena_id, game_state) do
    Phoenix.PubSub.broadcast(
      PetriDish.PubSub,
      "arena:#{arena_id}",
      {:arena_update, game_state}
    )
  end

  @doc """
  Broadcasts an update to the arena registry.

  ## Parameters

  * `arenas` - Map of arena_id => arena_info
  """
  def broadcast_registry_update(arenas) do
    Phoenix.PubSub.broadcast(
      PetriDish.PubSub,
      "arena_registry",
      {:arena_registry_update, arenas}
    )
  end

  @doc """
  Subscribes the current process to a topic.
  """
  def subscribe(topic) do
    Phoenix.PubSub.subscribe(PetriDish.PubSub, topic)
  end

  @doc """
  Unsubscribes the current process from a topic.
  """
  def unsubscribe(topic) do
    Phoenix.PubSub.unsubscribe(PetriDish.PubSub, topic)
  end
end
