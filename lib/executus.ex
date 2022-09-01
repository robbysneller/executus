defmodule Executus do

  @moduledoc """
  A Majordomo for your OS!
  """

  ##############################
  # API
  ##############################

  @type cmd_opt ::
    {:debug, boolean} |
    {:sync, boolean} |
    {:cd, Path.t} |
    {:user, String.t} |
    {:stdout, :stderr} |
    {:stderr, :stdout} |
    {:redirect, boolean}

  @type cmd_opts :: [cmd_opt]

  defmodule Result do
    @moduledoc """
    A struct containing the result of running a program after it has
    terminated.
    """
    defstruct [
      err: "",
      out: "",
      status: nil,
    ]
    @type t :: %__MODULE__{}
  end

  @doc """
  Call on Majordomo Executus to run a command.

  If async returns a PID that can be used to command Executus.
  If sync blocks until Executus returns the result of the command.
  """
  @spec execute(String.t, cmd_opts) ::
    {:ok, pid()} | %Result{err: String.t, out: String.t, status: integer()} | {:error, any()}
  def execute(cmd, cmd_opts \\ []) do
    {debug, cmd_opts} =
      case Keyword.has_key?(cmd_opts, :debug) do
        true -> Keyword.pop(cmd_opts, :debug)
        false -> {false, cmd_opts}
      end
    {sync, cmd_opts} =
      case Keyword.has_key?(cmd_opts, :sync) do
        true -> Keyword.pop(cmd_opts, :sync)
        false -> {true, cmd_opts}
      end
    if debug do
      if sync do
        IO.puts "EXECUTUS SHALL SUPERVISE " <> cmd <> " AS IT COMPLETES ITS TASK"
      else
        IO.puts "EXECUTUS HAS COMMANDED " <> cmd <> " TO RUN WITH SUPERVISION"
      end
    end
    {redirect, cmd_opts} =
      case Keyword.has_key?(cmd_opts, :redirect) do
        true -> Keyword.pop(cmd_opts, :redirect)
        false -> {false, cmd_opts}
      end
    cmd_opts = Enum.map(cmd_opts, fn {key, value} ->
      if is_binary(value) do
        {key, String.to_charlist(value)}
      else
        {key, value}
      end
    end)
    if debug, do: IO.puts "EXECUTUS WILL NOW ISSUE " <> cmd
    if sync do
      case :exec.run(String.to_charlist(cmd), [:sync, :stdin, :stdout, :stderr, :kill_group, group: 0] ++ cmd_opts) do
        {:ok, output} ->
          status =
            case Keyword.get(output, :exit_status) do
              nil -> 0
              num -> num
            end
          stderr =
            case Keyword.get(output, :stderr) do
              nil -> ""
              stderr -> Enum.join(stderr, "")
            end
          stdout =
            case Keyword.get(output, :stdout) do
              nil -> ""
              stdout -> Enum.join(stdout, "")
            end
          {:status, status} = :exec.status(status)
          if debug, do: IO.puts "THE COMMAND " <> cmd <> " HAS FINISHED ITS EXECUTION"
          %Result{err: stderr, out: stdout, status: status}
        {:error, output} ->
          if debug, do: IO.puts "THE COMMAND " <> cmd <> " HAS FINISHED ITS EXECUTION"
          %Result{err: inspect(output), out: "", status: 1}
      end
    else
      {:ok, _worker_pid} = Executus.Worker.DynamicSupervisor.start_child(self(), String.to_charlist(cmd), redirect, debug, cmd_opts)
    end
  end

  @doc """
  Command Executus to issue a decree to your task.
  """
  @spec issue(pid(), String.t) :: :ok
  def issue(exec_pid, data), do: Executus.Worker.send(exec_pid, data)

  @doc """
  Command Executus to abandon your task.

  Executus returns the tasks final words.
  """
  @spec halt(pid()) :: :ok | {pid(), :result, Map.t} | {:error, any()}
  def halt(exec_pid), do: Executus.Worker.stop(exec_pid, false)

  @doc """
  Send signal to OS process

  Returns :ok
  """
  @spec signal(pid(), atom()) :: :ok | {:error, any()}
  def signal(exec_pid, signal), do: Executus.Worker.signal(exec_pid, signal)

end
