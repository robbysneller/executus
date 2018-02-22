defmodule Executus.Worker do
  use GenServer

  import ShorterMaps

  @type ospid() :: integer()
  @type osgid() :: integer()

  defmodule State do
    @moduledoc false
    defstruct [
      caller_pid: nil,
      caller_pid_ref: nil,
      cmd: nil,
      cmd_opts: [],
      erlexec_ref: nil,
      ospid: nil,
      redirect: false,
    ]
  end

  ##############################
  # API
  ##############################

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  def send(exec_pid, data) do
    GenServer.cast(exec_pid, {:send, data})
  end

  def stop(exec_pid, sync) do
    if sync do
      GenServer.call(exec_pid, :stop_and_wait)
    else
      GenServer.call(exec_pid, :stop)
    end
  end

  ##############################
  # GenServer Callbacks
  ##############################

  def init(opts) do
    caller_pid = opts[:caller_pid]
    caller_pid_ref = Process.monitor(caller_pid)
    cmd = opts[:cmd]
    redirect = opts[:redirect]
    cmd_opts = opts[:cmd_opts]
    {:ok, erlexec_pid, ospid} = :exec.run(cmd, [:stdin, :stdout, :stderr] ++ cmd_opts)
    erlexec_ref = Process.monitor(erlexec_pid)
    state = ~M{%State caller_pid, caller_pid_ref, cmd, cmd_opts, erlexec_ref, ospid, redirect}
    {:ok, state}
  end

  def handle_call(:stop, _from, ~M{%State ospid} = state) do
    {:stop, :normal, :exec.stop(ospid), state}
  end

  def handle_call(:stop_and_wait, _from, ~M{%State ospid} = state) do
    {:stop, :normal, :exec.stop_and_wait(ospid, 5000), state}
  end

  def handle_cast({:send, data}, ~M{%State ospid} = state) do
    :exec.send(ospid, data)
    {:noreply, state}
  end

  def handle_info({:stderr, _ospid, data}, ~M{%State caller_pid, redirect} = state) do
    if redirect do
      Process.send(caller_pid, {self(), :data, :out, data}, [])
    else
      Process.send(caller_pid, {self(), :data, :err, data}, [])
    end
    {:noreply, state}
  end
  def handle_info({:stdout, _ospid, data}, ~M{%State caller_pid} = state) do
    Process.send(caller_pid, {self(), :data, :out, data}, [])
    {:noreply, state}
  end

  def handle_info({:DOWN, caller_pid_ref, :process, _pid, _reason}, ~M{%State caller_pid_ref, ospid} = state) do
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, :normal}, ~M{%State caller_pid, ospid} = state) do
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status: 0}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, :port_closed}, ~M{%State caller_pid, ospid} = state) do
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status: :erlexec_process_crashed}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, :killed}, ~M{%State caller_pid, ospid} = state) do
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status: :erlexec_process_crashed}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, {:exit_status, exec_status}}, ~M{%State caller_pid, ospid} = state) do
    status =
      case :exec.status(exec_status) do
        {:status, status} -> status
        {:signal, status, _boolean} -> status
      end
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end

end
