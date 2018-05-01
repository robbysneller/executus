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
      debug: false,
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
    cmd_opts = opts[:cmd_opts]
    debug = opts[:debug]
    redirect = opts[:redirect]
    {:ok, erlexec_pid, ospid} = :exec.run(cmd, [:stdin, :stdout, :stderr] ++ cmd_opts)
    erlexec_ref = Process.monitor(erlexec_pid)
    state = ~M{%State caller_pid, caller_pid_ref, cmd, cmd_opts, erlexec_ref, debug, ospid, redirect}
    {:ok, state}
  end

  def handle_call(:stop, _from, ~M{%State cmd, debug, ospid} = state) do
    if debug, do: IO.puts "EXECUTUS KILLING OSPID " <> Integer.to_string(ospid)
    kill_children(cmd, debug, ospid)
    {:stop, :normal, :exec.stop(ospid), state}
  end

  def handle_call(:stop_and_wait, _from, ~M{%State cmd, debug, ospid} = state) do
    if debug, do: IO.puts "EXECUTUS WILL KILL OSPID " <> Integer.to_string(ospid) <> " AND WAIT 5 SECONDS"
    kill_children(cmd, debug, ospid)
    {:stop, :normal, :exec.stop_and_wait(ospid, 5000), state}
  end

  def handle_cast({:send, data}, ~M{%State debug, ospid} = state) do
    :exec.send(ospid, data)
    if debug, do: IO.puts "EXECUTUS HAS ISSUED " <> data <> " TO OSPID " <> Integer.to_string(ospid)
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

  def handle_info({:DOWN, caller_pid_ref, :process, _pid, _reason}, ~M{%State caller_pid_ref, cmd, debug, ospid} = state) do
    kill_children(cmd, debug, ospid)
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, :normal}, ~M{%State caller_pid, cmd, debug, ospid} = state) do
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status: 0}}, [])
    kill_children(cmd, debug, ospid)
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, :port_closed}, ~M{%State caller_pid, cmd, debug, ospid} = state) do
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status: :erlexec_process_crashed}}, [])
    kill_children(cmd, debug, ospid)
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, :killed}, ~M{%State caller_pid, cmd, debug, ospid} = state) do
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status: :erlexec_process_crashed}}, [])
    kill_children(cmd, debug, ospid)
    :exec.stop(ospid)
    {:stop, :normal, state}
  end
  def handle_info({:DOWN, _ref, :process, _pid, {:exit_status, exec_status}}, ~M{%State caller_pid, cmd, debug, ospid} = state) do
    status =
      case :exec.status(exec_status) do
        {:status, status} -> status
        {:signal, status, _boolean} -> status
      end
    Process.send(caller_pid, {self(), :result, ~M{%Executus.Result status}}, [])
    kill_children(cmd, debug, ospid)
    :exec.stop(ospid)
    {:stop, :normal, state}
  end

  ##############################
  # Internal Calls
  ##############################

  def kill_children(cmd, debug, ospid) do
    cmd = List.to_string(cmd)
    if debug, do: IO.puts "EXECUTUS WILL CHECK FOR CHILDREN ABANDONED BY " <> cmd
    ~M{%Executus.Result out} = Executus.execute("pstree -p " <> Integer.to_string(ospid))
    if out != nil do
      out = Enum.at(out, 0)
      if out != nil do
        out = Regex.scan(~r/(?<=\()(.*?)(?=\))/, out)
        if out != [] do
          out = Enum.map(out, fn regex_pair -> Enum.at(regex_pair, 1) end)
                |> Enum.map(fn ospids -> String.to_integer(ospids) end)
          if debug, do: IO.puts "EXECUTUS FOUND THESE CHILDREN ABANDONED BY " <> cmd <> ": "
          if debug, do: IO.inspect out
          Enum.each(out, fn ospids -> if ospid != ospids do
              :exec.manage(ospids, [])
              :exec.stop(ospids)
            end
          end)
          if debug, do: IO.puts "EXECUTUS FINISHED KILLING CHILDREN ABANDONED BY " <> cmd
        end
      end
    else
      if debug, do: IO.puts "EXECUTUS FOUND NO CHILDREN BELONGING TO " <> cmd
    end
  end

end
