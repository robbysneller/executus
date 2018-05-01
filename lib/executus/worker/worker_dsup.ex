defmodule Executus.Worker.DynamicSupervisor do
  use DynamicSupervisor

  #############
  # API
  #############

  def start_link(_opts) do
    DynamicSupervisor.start_link(__MODULE__, [], [name: __MODULE__])
  end

  def start_child(caller_pid, cmd, redirect, debug, cmd_opts) do
    spec = Supervisor.Spec.worker(
      Executus.Worker,
      [[{:caller_pid, caller_pid}, {:cmd, cmd}, {:redirect, redirect}, {:debug, debug}, {:cmd_opts, cmd_opts}]],
      restart: :temporary
    )
    {:ok, _pid} = DynamicSupervisor.start_child(__MODULE__, spec)
  end

  ##############################
  # GenServer Callbacks
  ##############################

  def init([]) do
    DynamicSupervisor.init(
      strategy: :one_for_one,
      name: Executus.Worker.DynamicSupervisor
    )
  end

  ##############################
  # Internal
  ##############################

end
