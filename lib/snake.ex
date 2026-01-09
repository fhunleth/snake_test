defmodule Snake do
  @moduledoc """
  A simple snake game

  ## Usage

      iex> Snake.start()

  Use arrow keys to control the snake. The game runs continuously until you lose.
  Call `Snake.start()` again to play a new game.
  """

  @board_width 20
  @board_height 15
  # Head at front
  @initial_snake [{10, 7}, {9, 7}, {8, 7}]
  @initial_direction :right
  # milliseconds between moves
  @tick_interval 200

  defmodule State do
    @moduledoc false
    defstruct [
      :snake,
      :direction,
      :food,
      :score,
      :game_over
    ]
  end

  @doc """
  Start a new game. The game runs automatically until game over.
  """
  @spec start() :: :ok
  def start() do
    # Use alternate screen and hide cursor
    IO.write("\e[?1049h")
    IO.write("\e[?25l")

    {:ok, _} = KeyReporter.start_link()

    try do
      # Show start screen
      show_start_screen()

      # Wait for any key
      flush()
      _ = getch()

      state = %State{
        snake: @initial_snake,
        direction: @initial_direction,
        food: spawn_food(@initial_snake),
        score: 0,
        game_over: false
      }

      # Draw initial board
      render_initial(state)

      # Start game loop
      game_loop(state)
    after
      KeyReporter.stop()

      # Restore cursor and screen
      IO.write("\e[?25h")
      IO.write("\e[?1049l")
    end

    :ok
  end

  # Show the start screen
  defp show_start_screen() do
    IO.write("\e[2J\e[H")

    IO.puts("\n\n")
    IO.puts("\e[1;36m        ╔═════════════════════════════════════╗\e[0m")
    IO.puts("\e[1;36m        ║                                     ║\e[0m")
    IO.puts("\e[1;36m        ║          \e[1;33m🐍  S N A K E  🐍\e[1;36m          ║\e[0m")
    IO.puts("\e[1;36m        ║                                     ║\e[0m")
    IO.puts("\e[1;36m        ╚═════════════════════════════════════╝\e[0m")
    IO.puts("")
    IO.puts("\e[32m                   How to Play:\e[0m")
    IO.puts("")
    IO.puts("               ⬆️  ⬇️  ⬅️  ➡️   Arrow keys to move")
    IO.puts("")
    IO.puts("               🟨  Snake head")
    IO.puts("               🟩  Snake body")
    IO.puts("               🍎  Food")
    IO.puts("")
    IO.puts("\e[33m             Eat food to grow and score!")
    IO.puts("             Don't hit walls or yourself!\e[0m")
    IO.puts("")
    IO.puts("")
    IO.puts("\e[1;35m           Press any key to start...\e[0m")
  end

  # Main game loop
  defp game_loop(state) do
    # Render current state
    render(state)

    if state.game_over do
      IO.puts("\n\e[31m💀 Game Over! Final Score: #{state.score}\e[0m")
      IO.puts("\e[33mPress any key to exit...\e[0m")

      # Wait for any key press before exiting
      flush()
      _ = getch()
      :ok
    else
      # Wait for tick interval, checking for input
      Process.sleep(@tick_interval)
      key_presses = all_keys()
      direction = List.last(key_presses)

      new_state =
        if direction in [:up, :down, :left, :right] and
             valid_direction_change?(state.direction, direction) do
          %{state | direction: direction}
        else
          state
        end

      # Move snake
      new_state = move_snake(new_state)

      # Check collisions and food
      new_state = check_game_state(new_state)

      # Continue loop
      game_loop(new_state)
    end
  end

  defp flush() do
    receive do
      _ -> flush()
    after
      0 -> :ok
    end
  end

  defp all_keys(buffer \\ []) do
    receive do
      x -> all_keys([x | buffer])
    after
      0 -> Enum.reverse(buffer)
    end
  end

  defp getch() do
    receive do
      key -> key
    end
  end

  # Can't reverse direction
  defp valid_direction_change?(:up, :down), do: false
  defp valid_direction_change?(:down, :up), do: false
  defp valid_direction_change?(:left, :right), do: false
  defp valid_direction_change?(:right, :left), do: false
  defp valid_direction_change?(_, _), do: true

  # Move snake one step
  defp move_snake(state) do
    [{head_x, head_y} | _tail] = state.snake

    new_head =
      case state.direction do
        :up -> {head_x, head_y - 1}
        :down -> {head_x, head_y + 1}
        :left -> {head_x - 1, head_y}
        :right -> {head_x + 1, head_y}
      end

    %{state | snake: [new_head | Enum.take(state.snake, length(state.snake) - 1)]}
  end

  # Check for collisions and food
  defp check_game_state(state) do
    [head | body] = state.snake
    {head_x, head_y} = head

    cond do
      # Hit wall
      head_x < 0 or head_x >= @board_width or head_y < 0 or head_y >= @board_height ->
        %{state | game_over: true}

      # Hit self
      head in body ->
        %{state | game_over: true}

      # Ate food
      head == state.food ->
        new_snake = state.snake ++ [List.last(state.snake)]
        new_food = spawn_food(new_snake)
        %{state | snake: new_snake, food: new_food, score: state.score + 1}

      # Continue
      true ->
        state
    end
  end

  # Spawn food at random empty position
  defp spawn_food(snake) do
    all_positions =
      for x <- 0..(@board_width - 1),
          y <- 0..(@board_height - 1),
          do: {x, y}

    empty_positions = all_positions -- snake

    if empty_positions == [] do
      # Fallback (shouldn't happen in normal game)
      {0, 0}
    else
      Enum.random(empty_positions)
    end
  end

  # Render initial board (full draw with borders)
  defp render_initial(state) do
    # Clear screen and move to home
    IO.write("\e[2J\e[H")

    IO.puts("\n\e[1;36m🐍 SNAKE 🐍\e[0m")
    IO.puts("\e[1;35m╔" <> String.duplicate("═", @board_width * 2) <> "╗\e[0m")

    for y <- 0..(@board_height - 1) do
      IO.write("\e[1;35m║\e[0m")

      for x <- 0..(@board_width - 1) do
        cell =
          cond do
            # Head (yellow)
            {x, y} == hd(state.snake) -> "\e[33m🟨\e[0m"
            # Body (green)
            {x, y} in state.snake -> "\e[32m🟩\e[0m"
            # Food (red)
            {x, y} == state.food -> "\e[31m🍎\e[0m"
            # Empty
            true -> "  "
          end

        IO.write(cell)
      end

      IO.puts("\e[1;35m║\e[0m")
    end

    IO.puts("\e[1;35m╚" <> String.duplicate("═", @board_width * 2) <> "╝\e[0m")

    IO.write(
      "\e[32m📊 Score: #{state.score} | Direction: #{format_direction(state.direction)}\e[0m"
    )
  end

  # Render the game board (updates only, no clear)
  defp render(state) do
    # Move cursor to start of board content (line 4, after title and top border)
    IO.write("\e[4;1H")

    for y <- 0..(@board_height - 1) do
      IO.write("\e[1;35m║\e[0m")

      for x <- 0..(@board_width - 1) do
        cell =
          cond do
            # Head (yellow)
            {x, y} == hd(state.snake) -> "\e[33m🟨\e[0m"
            # Body (green)
            {x, y} in state.snake -> "\e[32m🟩\e[0m"
            # Food (red)
            {x, y} == state.food -> "\e[31m🍎\e[0m"
            # Empty
            true -> "  "
          end

        IO.write(cell)
      end

      IO.puts("\e[1;35m║\e[0m")
    end

    # Update score line (skip bottom border)
    IO.write("\e[#{4 + @board_height + 1};1H")

    IO.write(
      "\e[32m📊 Score: #{state.score} | Direction: #{format_direction(state.direction)}\e[0m\e[K"
    )
  end

  # Format direction for display
  defp format_direction(:up), do: "⬆️  Up"
  defp format_direction(:down), do: "⬇️  Down"
  defp format_direction(:left), do: "⬅️  Left"
  defp format_direction(:right), do: "➡️  Right"
end
