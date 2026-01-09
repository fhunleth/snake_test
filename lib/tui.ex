defmodule TUI do
  @doc """
  Call :io.setopts to appropriately set options for `loop/1`

  The current opts are returned so that they can be restored
  when done.

  ```
     :io.setopts(original_opts)
  ```
  """
  def setopts() do
    original_opts = :io.getopts() |> Keyword.take([:echo, :binary])
    :ok = :io.setopts(echo: false, binary: false)
    original_opts
  end

  def start_link(options) do
    receiver = Keyword.get(options, :receiver, self())
    pid = Process.spawn(fn -> run(receiver) end, [:link])
    {:ok, pid}
  end

  def stop(pid) do
    Process.exit(pid, :stop)
  end

  @doc """
  Start the TUI up and send key presses to the specified pid
  """
  def run(receiver) do
    loop(System.monotonic_time(:millisecond), [], receiver)
  end

  defp loop(last_press, buffer, pid) do
    receive do
      :stop -> :ok
    after
      0 ->
        case :io.get_chars("", 1) do
          :eof ->
            :ok

          chars ->
            now = System.monotonic_time(:millisecond)
            # IO.puts("\n\n\nGot #{inspect(chars)} in #{inspect(now - last_press)}")
            {new_buffer, to_report1} = timeout(buffer, chars, now - last_press)
            {remainder, to_report2} = process(new_buffer)

            to_report = to_report1 ++ to_report2

            # Enum.each(to_report, fn x -> IO.puts("Reporting #{inspect(x)}") end)
            Enum.each(to_report, &send(pid, &1))
            loop(now, remainder, pid)
        end
    end
  end

  # Handle timeouts
  # Since we can't specify a timeout to `:io.get_chars/3` (at least not nicely),
  # it's not possible to handle the user typing the Escape key due to it also
  # being used for all of the escape sequences. If they type Escape twice,
  # the Escape will be reported. This is not ideal, but probably most people
  # will do this when they don't see anything happen with the first press.
  defp timeout(buffer, data, dt) when dt < 100, do: {buffer ++ data, []}
  defp timeout(~c"\e", ~c"\e", _dt), do: {~c"\e", [:escape]}
  defp timeout(_buffer, data, _dt), do: {data, []}

  # Start of escape sequence, wait for more input
  defp process([?\e] = p), do: {p, []}

  # CSI start ([) — wait for rest
  defp process([?\e, ?[] = p), do: {p, []}

  # Common arrow keys
  defp process(~c"\e[A"), do: {[], [:up]}
  defp process(~c"\e[B"), do: {[], [:down]}
  defp process(~c"\e[C"), do: {[], [:right]}
  defp process(~c"\e[D"), do: {[], [:left]}

  # Home/End (some terminals send ~ after the code)
  defp process(~c"\e[H"), do: {[], [:home]}
  defp process(~c"\e[F"), do: {[], [:end]}
  defp process(~c"\e[1~"), do: {[], [:home]}
  defp process(~c"\e[4~"), do: {[], [:end]}

  # Page Up / Page Down
  defp process(~c"\e[5~"), do: {[], [:page_up]}
  defp process(~c"\e[6~"), do: {[], [:page_down]}

  # Insert / Delete
  defp process(~c"\e[2~"), do: {[], [:insert]}
  defp process(~c"\e[3~"), do: {[], [:delete]}

  # Function keys F1-F4 (common sequences)
  defp process(~c"\eOP"), do: {[], [:f1]}
  defp process(~c"\eOQ"), do: {[], [:f2]}
  defp process(~c"\eOR"), do: {[], [:f3]}
  defp process(~c"\eOS"), do: {[], [:f4]}

  # F5-F12 often use \e[15~ .. \e[24~
  defp process(~c"\e[15~"), do: {[], [:f5]}
  defp process(~c"\e[17~"), do: {[], [:f6]}
  defp process(~c"\e[18~"), do: {[], [:f7]}
  defp process(~c"\e[19~"), do: {[], [:f8]}
  defp process(~c"\e[20~"), do: {[], [:f9]}
  defp process(~c"\e[21~"), do: {[], [:f10]}
  defp process(~c"\e[23~"), do: {[], [:f11]}
  defp process(~c"\e[24~"), do: {[], [:f12]}

  # Other CSI sequences we haven't explicitly handled yet: drop them
  defp process([?\e, ?[, _rest]), do: {[], []}

  # Any other escape sequence: drop
  defp process([?\e, _]), do: {[], []}

  # Single-byte keys: return the byte as an atom for printable/control handling
  defp process([?\r]), do: {[], [:enter]}
  defp process([?\n]), do: {[], [:enter]}
  defp process([?\b]), do: {[], [:backspace]}
  # Some terminals send DEL (127) for Backspace/Delete
  defp process([127]), do: {[], [:backspace]}
  defp process([?\t]), do: {[], [:tab]}
  defp process([c]) when c >= 32 and c <= 126, do: {[], [c]}
  defp process([_] = p), do: {[], p}
end
