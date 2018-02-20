defmodule Executus do

  import ShorterMaps

  @moduledoc """
  A Majordomo for your OS!
  """

  ##############################
  # API
  ##############################

  @type cmd_opt ::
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
      err: nil,
      out: nil,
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
    {:ok, pid()} | {:ok, [String.t, ...]} | {:error, any()}
  def execute(cmd, cmd_opts \\ []) do
    {sync, cmd_opts} =
      case Keyword.has_key?(cmd_opts, :sync) do
        true -> Keyword.pop(cmd_opts, :sync)
        false -> {true, cmd_opts}
      end
    {redirect, cmd_opts} =
      case Keyword.has_key?(cmd_opts, :redirect) do
        true -> Keyword.pop(cmd_opts, :redirect)
        false -> {false, cmd_opts}
      end
    cmd = String.to_charlist(cmd)
    cmd_opts = Enum.map(cmd_opts, fn {key, value} ->
      if is_binary(value) do
        {key, String.to_charlist(value)}
      else
        {key, value}
      end
    end)
    if sync do
      {_, output} = :exec.run(cmd, [:sync, :stdin, :stdout, :stderr] ++ cmd_opts)
      status =
        case Keyword.get(output, :exit_status) do
          nil -> 0
          num -> num
        end
      {:status, status} = :exec.status(status)
      ~M{%Result err: Keyword.get(output, :stderr), out: Keyword.get(output, :stdout), status}
    else
      {:ok, _worker_pid} = Executus.Worker.DynamicSupervisor.start_child(self(), cmd, redirect, cmd_opts)
    end
  end

  @doc """
  Command Executus to link you to your task.
  """
  @spec shackle(pid()) :: :ok | {:error, any()}
  def shackle(worker_pid) do
    if Process.link(worker_pid) do
      :ok
    else
      {:error, :failed_to_shackle_to_task}
    end
  end

  @doc """
  Command Executus to issue a decree to your task.
  """
  @spec issue(pid(), String.t) :: :ok
  def issue(exec_pid, data) do
    Executus.Worker.send(exec_pid, data)
  end

  @doc """
  Command Executus to abandon your task.

  Executus returns the tasks final words.
  """
  @spec halt(pid()) :: :ok | {pid(), :result, Map.t} | {:error, any()}
  def halt(exec_pid, sync \\ true) do
    Executus.Worker.stop(exec_pid, sync)
  end

end
