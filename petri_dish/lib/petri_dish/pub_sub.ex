defmodule PetriDish.PubSub do
  @moduledoc """
  PubSub module for broadcasting game state updates.
  """

  @doc """
  Broadcasts a message to all subscribers of a topic.
  """
  def broadcast(topic, message) do
    Phoenix.PubSub.broadcast(PetriDish.PubSub, topic, message)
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
