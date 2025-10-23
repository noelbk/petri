defmodule PetriDish.Game.FoodServer do
  @moduledoc """
  GenServer representing an individual food item in the Petri Dish game.
  Each food item is a separate process, allowing for distributed operation.
  """
  use GenServer

  # Client API

  @doc """
  Starts a new food process.

  ## Options

  * `:id` - The food's unique identifier
  * `:x` - X position (random if not provided)
  * `:y` - Y position (random if not provided)
  * `:radius` - Radius (defaults to 10)
  * `:color` - Color (defaults to green)
  * `:arena_pid` - PID of the parent arena
  * `:arena_radius` - Radius of the arena (for boundary calculations)
  """
  def start_link(args) do
    GenServer.start_link(__MODULE__, args)
  end

  @doc """
  Gets the current state of the food.
  """
  def get_state(pid) do
    GenServer.call(pid, :get_state)
  end

  # Server Callbacks

  @impl true
  def init(args) do
    arena_radius = Keyword.get(args, :arena_radius, 2000)

    # Generate random position within circular arena boundary
    {x, y} = if Keyword.has_key?(args, :x) && Keyword.has_key?(args, :y) do
      {Keyword.get(args, :x), Keyword.get(args, :y)}
    else
      random_position_in_circle(arena_radius)
    end

    # Initialize food state
    food = %{
      id: Keyword.get(args, :id),
      x: x,
      y: y,
      radius: Keyword.get(args, :radius, 10),
      color: Keyword.get(args, :color, "#00FF00"), # Green
      arena_pid: Keyword.get(args, :arena_pid)
    }

    {:ok, food}
  end

  @impl true
  def handle_call(:get_state, _from, food) do
    {:reply, food, food}
  end

  @impl true
  def handle_call({:update_position, x, y}, _from, food) do
    updated_food = %{food | x: x, y: y}
    {:reply, updated_food, updated_food}
  end

  # Private functions

  # Generate a random position within a circular arena
  defp random_position_in_circle(radius) do
    # Use rejection sampling to get uniform distribution in circle
    # Generate random angle and distance
    angle = :rand.uniform() * 2 * :math.pi()
    # Use sqrt for uniform distribution (otherwise points cluster at center)
    distance = :math.sqrt(:rand.uniform()) * radius

    x = distance * :math.cos(angle)
    y = distance * :math.sin(angle)

    {x, y}
  end
end
