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

  # Implement Jason.Encoder protocol for PIDs
  # Convert PIDs to strings for JSON encoding
  defimpl Jason.Encoder, for: PID do
    def encode(pid, opts) do
      pid
      |> :erlang.pid_to_list()
      |> to_string()
      |> Jason.Encoder.encode(opts)
    end
  end
end
