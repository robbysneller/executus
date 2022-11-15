defmodule Executus.Worker do
  use GenServer

  @type ospid() :: integer()
  @type osgid() :: integer()

  defmodule State do
    @moduledoc false
    defstruct [
      caller_pid: nil,
      caller_pid_ref: nil,
      cmd: nil,
      cmd_opts: [],
      debug: false,
      erlexec_ref: nil,
      ospid: nil,
      redirect: false,
      halt: false,
    ]
  end

  ##############################
  # API
  ##############################

  def start_link(opts), do: GenServer.start_link(__MODULE__, opts)

  def send(exec_pid, data), do: GenServer.cast(exec_pid, {:send, data})

  def stop(exec_pid, sync) do
    if sync do
      GenServer.call(exec_pid, :stop_and_wait)
    else
      GenServer.call(exec_pid, :stop)
    end
  end

  def signal(exec_pid, signal), do: GenServer.call(exec_pid, {:signal, signal})

  ##############################
  # GenServer Callbacks
  ##############################

  def init(opts) do
    caller_pid = opts[:caller_pid]
    caller_pid_ref = Process.monitor(caller_pid)
    cmd = opts[:cmd]
    cmd_opts = opts[:cmd_opts]
    debug = opts[:debug]
    redirect = opts[:redirect]
    {:ok, erlexec_pid, ospid} = :exec.run(cmd, [:stdin, :stdout, :stderr, :monitor, :kill_group, group: 0] ++ cmd_opts)
    erlexec_ref = Process.monitor(erlexec_pid)
    state = %State{caller_pid: caller_pid, caller_pid_ref: caller_pid_ref, cmd: cmd, cmd_opts: cmd_opts, erlexec_ref: erlexec_ref, debug: debug, ospid: ospid, redirect: redirect}
    {:ok, state}
  end

  def handle_call(:stop, _from, %State{debug: debug, ospid: ospid} = state) do
    if debug, do: IO.puts "EXECUTUS KILLING OSPID " <> Integer.to_string(ospid)
    # Reply to caller with stop status.  This worker will stop on monitor
    # notification of OS process dying.  This will allow us to respond to
    # caller with an Executus.Result struct
    {:reply, :exec.stop(ospid), %{state|halt: true}}
  end

  def handle_call(:stop_and_wait, _from, %State{debug: debug, ospid: ospid} = state) do
    if debug, do: IO.puts "EXECUTUS WILL KILL OSPID " <> Integer.to_string(ospid) <> " AND WAIT 5 SECONDS"
    # Reply to caller with stop status.  This worker will stop on monitor
    # notification of OS process dying.  This will allow us to respond to
    # caller with an Executus.Result struct
    {:reply, :normal, :exec.stop_and_wait(ospid, 5000), %{state|halt: true}}
  end

  def handle_call({:signal, signal}, _from, %State{ ospid: ospid} = state) do
    {:reply, :exec.kill(ospid, get_signal(signal)), state}
  end

  def handle_cast({:send, data}, %State{debug: debug, ospid: ospid} = state) do
    :exec.send(ospid, data)
    if debug, do: IO.puts "EXECUTUS HAS ISSUED " <> data <> " TO OSPID " <> Integer.to_string(ospid)
    {:noreply, state}
  end

  def handle_info({:stderr, _ospid, data}, %State{caller_pid: caller_pid, redirect: redirect} = state) do
    if redirect do
      Process.send(caller_pid, {self(), :data, :out, data}, [])
    else
      Process.send(caller_pid, {self(), :data, :err, data}, [])
    end
    {:noreply, state}
  end
  def handle_info({:stdout, _ospid, data}, %State{caller_pid: caller_pid} = state) do
    Process.send(caller_pid, {self(), :data, :out, data}, [])
    {:noreply, state}
  end

  # Down message from monitor on caller process
  def handle_info({:DOWN, caller_pid_ref, :process, _pid, _reason}, %State{caller_pid_ref: caller_pid_ref, ospid: ospid} = state) do
    # Stop os process
    :exec.stop(ospid)
    # Stop this worker since there is no longer any caller to reply to
    {:stop, :normal, state}
  end
  # Down messages from erlexec monitor on external process
  def handle_info({:DOWN, _ref, :process, _pid, :normal}, %State{caller_pid: caller_pid, ospid: ospid, halt: halt} = state) do
    status =
      case halt do
        true -> :halt
           _ -> 0
      end
    Process.send(caller_pid, {self(), :result, %Executus.Result{status: status}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, {:exit_status, exec_status}}, %State{caller_pid: caller_pid, ospid: ospid} = state) do
    status =
      case :exec.status(exec_status) do
        {:status, status} -> status
        {:signal, status, _boolean} -> status
      end
    Process.send(caller_pid, {self(), :result, %Executus.Result{status: status}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, %State{caller_pid: caller_pid, ospid: ospid} = state) do
    Process.send(caller_pid, {self(), :result, %Executus.Result{status: :erlexec_process_crashed}}, [])
    :exec.stop(ospid)
    {:stop, :normal, state}
  end

  ##############################
  # Internal Calls
  ##############################

  defp get_signal(:HUP),    do: 1
  defp get_signal(:INT),    do: 2
  defp get_signal(:QUIT),   do: 3
  defp get_signal(:ILL),    do: 4
  defp get_signal(:TRAP),   do: 5
  defp get_signal(:ABRT),   do: 6
  defp get_signal(:BUS),    do: 7
  defp get_signal(:FPE),    do: 8
  defp get_signal(:KILL),   do: 9
  defp get_signal(:USR1),   do: 10
  defp get_signal(:SEGV),   do: 11
  defp get_signal(:USR2),   do: 12
  defp get_signal(:PIPE),   do: 13
  defp get_signal(:ALRM),   do: 14
  defp get_signal(:TERM),   do: 15
  defp get_signal(:STKFLT), do: 16
  defp get_signal(:CHLD),   do: 17
  defp get_signal(:CONT),   do: 18
  defp get_signal(:STOP),   do: 19
  defp get_signal(:TSTP),   do: 20
  defp get_signal(:TTIN),   do: 21
  defp get_signal(:TTOU),   do: 22
  defp get_signal(:URG),    do: 23
  defp get_signal(:XCPU),   do: 24
  defp get_signal(:XFSZ),   do: 25
  defp get_signal(:VTALRM), do: 26
  defp get_signal(:PROF),   do: 27
  defp get_signal(:WINCH),  do: 28
  defp get_signal(:POLL),   do: 29
  defp get_signal(:PWR),    do: 30
  defp get_signal(:SYS),    do: 31
  defp get_signal(signal),  do: signal

end
