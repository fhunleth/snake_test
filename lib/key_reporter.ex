defmodule KeyReporter do
  use GenServer

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    init_opts = Keyword.put_new_lazy(opts, :receiver, &self/0)
    GenServer.start_link(__MODULE__, init_opts, name: __MODULE__)
  end

  @spec stop() :: :ok
  def stop() do
    GenServer.stop(__MODULE__)
  end

  @impl GenServer
  def init(init_opts) do
    receiver = Keyword.get(init_opts, :receiver)

    io_opts = TUI.setopts()

    Process.flag(:trap_exit, true)
    pid = Process.spawn(TUI, :run, [receiver], [:link])

    {:ok, %{pid: pid, io_opts: io_opts}}
  end

  @impl GenServer
  def handle_info({:EXIT, _pid, reason}, state) do
    {:stop, reason, state}
  end

  def handle_info(_message, state) do
    {:noreply, state}
  end

  @impl GenServer
  def terminate(_reason, state) do
    :io.setopts(state.io_opts)
    Process.exit(state.pid, :stop)
    %{}
  end
end
