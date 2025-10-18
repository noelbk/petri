defmodule PetriDish.JasonEncoders do
  @moduledoc """
  Custom Jason encoders for types that don't have built-in JSON encoding.
  """

  # Implement Jason.Encoder protocol for tuples
  defimpl Jason.Encoder, for: Tuple do
    def encode(tuple, opts) do
      tuple
      |> Tuple.to_list()
      |> Jason.Encoder.encode(opts)
    end
  end
end
