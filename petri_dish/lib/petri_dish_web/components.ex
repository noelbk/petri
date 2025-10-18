defmodule PetriDishWeb.Components do
  @moduledoc """
  Provides core UI components for the PetriDish application.
  """
  use Phoenix.Component

  @doc """
  Renders a button.
  """
  attr :type, :string, default: "button"
  attr :class, :string, default: nil
  attr :rest, :global, include: ~w(disabled form name value)
  slot :inner_block, required: true

  def button(assigns) do
    ~H"""
    <button
      type={@type}
      class={[
        "px-4 py-2 rounded-md font-semibold text-sm",
        "bg-blue-500 text-white hover:bg-blue-600 active:bg-blue-700",
        @class
      ]}
      {@rest}
    >
      <%= render_slot(@inner_block) %>
    </button>
    """
  end

  @doc """
  Renders a game stat display.
  """
  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :class, :string, default: nil

  def game_stat(assigns) do
    ~H"""
    <div class={["flex items-center justify-between p-2", @class]}>
      <span class="font-medium text-gray-700"><%= @label %></span>
      <span class="font-bold text-gray-900"><%= @value %></span>
    </div>
    """
  end

  @doc """
  Renders a section title.
  """
  attr :class, :string, default: nil
  slot :inner_block, required: true

  def section_title(assigns) do
    ~H"""
    <h2 class={["text-xl font-bold mb-4", @class]}>
      <%= render_slot(@inner_block) %>
    </h2>
    """
  end

  @doc """
  Renders a card container.
  """
  attr :class, :string, default: nil
  slot :inner_block, required: true

  def card(assigns) do
    ~H"""
    <div class={["bg-white rounded-lg shadow-md p-6", @class]}>
      <%= render_slot(@inner_block) %>
    </div>
    """
  end

  @doc """
  Renders a game instruction.
  """
  attr :icon, :string, default: nil
  attr :class, :string, default: nil
  slot :inner_block, required: true

  def instruction(assigns) do
    ~H"""
    <div class={["flex items-start mb-2", @class]}>
      <%= if @icon do %>
        <span class="mr-2 text-gray-500"><%= @icon %></span>
      <% end %>
      <p class="text-sm text-gray-600"><%= render_slot(@inner_block) %></p>
    </div>
    """
  end
end
