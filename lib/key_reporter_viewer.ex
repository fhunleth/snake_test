defmodule KeyReporterViewer do
  def run() do
    IO.puts("Type q to quit")

    {:ok, _} = KeyReporter.start_link()

    loop()

    KeyReporter.stop()
  end

  defp loop() do
    receive do
      ?q ->
        :ok

      x ->
        IO.puts("Received #{inspect(x)}")
        loop()
    end
  end
end
