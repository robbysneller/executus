defmodule ExecutusTest do
  use ExUnit.Case
  doctest Executus

  import ShorterMaps

  @path "/home/tech/git/executus/test/testing_scripts/"
  @while_script "./executus_while_script.sh"
  @sleep_script "./executus_sleep_script.sh"
  @echo_script "./executus_echo_script.sh"

  def receive_data(worker_pid) do
    receive do
      {^worker_pid, :data, :out, data} ->
        IO.inspect data, label: "test data"
        receive_data(worker_pid)
      %Executus.Result{err: err, out: out, status: status} ->
        IO.inspect err, label: "test err"
        IO.inspect out, label: "test out"
        IO.inspect status, label: "test status"
        receive_data(worker_pid)
    after
      1_000 -> nil
    end
  end

  test "async Executus call" do
    :exec.debug(0)
    {:ok, worker_pid} = Executus.execute(@while_script, [sync: false, cd: @path])
    assert_receive {^worker_pid, :data, :out, _data}
  end

  test "sync Executus call" do
    :exec.debug(0)
    assert %Executus.Result{err: nil, out: ["tech\n"], status: 0} = Executus.execute("whoami", [user: "tech"])#, sync: true)
  end

  test "kill os process" do
    :exec.debug(0)
    Executus.execute("sudo pkill -f " <> @while_script)
    {:ok, worker_pid} = Executus.execute(@while_script, [sync: false, cd: @path])
    Executus.execute("pkill -f " <> @while_script)
    assert_receive {^worker_pid, :data, :out, _data}
    assert_receive {_pid, :result, %Executus.Result{err: nil, out: nil, status: :sigterm}}
  end

  test "kill erlexec process" do
    :exec.debug(0)
    Executus.execute("sudo pkill -f " <> @while_script)
    {:ok, _worker_pid} = Executus.execute(@while_script, [sync: false, cd: @path])
    ~M{%Executus.Result out} = Executus.execute("pgrep -f " <> @while_script)
    Enum.each(String.split(List.first(out)),
      fn ospid ->
        Process.exit(:exec.pid(String.to_integer(ospid)), :kill)
      end
    )
    assert_receive {_pid, :result, %Executus.Result{err: nil, out: nil, status: :erlexec_process_crashed}}
  end

  test "pass Executus bad command" do
    :exec.debug(0)
    assert %Executus.Result{err: _result, out: nil, status: 127} = Executus.execute("sfdgsdgfkaf")
    assert {:ok, worker_pid} = Executus.execute("sfdgsdgfkaf", [sync: false])
    assert_receive {^worker_pid, :data, :err, _data}
  end

  test "send message to process" do
    :exec.debug(0)
    {:ok, worker_pid} = Executus.execute(@echo_script, [sync: false, cd: @path])
    :ok = Executus.issue(worker_pid, "These mortal infidels, my lord! They have invaded your sanctum and seek to steal your secrets!\n")
    assert_receive {^worker_pid, :data, :out, _data}
  end

  test "stop process" do
    :exec.debug(0)
    assert {:ok, worker_pid} = Executus.execute(@while_script, [sync: false, cd: @path])
    assert :ok = Executus.halt(worker_pid, false)
  end

  test "stop and wait for process" do
    :exec.debug(0)
    assert {:ok, worker_pid} = Executus.execute(@sleep_script, [sync: false, cd: @path])
    assert :normal = Executus.halt(worker_pid, true)
  end

  test "redirect" do
    :exec.debug(0)
    assert {:ok, worker_pid} = Executus.execute("sfdgsdgfkaf", [sync: false, redirect: true])
    assert_receive {^worker_pid, :data, :out, _data}
  end

  test "sudo" do
    :exec.debug(0)
    assert {:ok, _worker_pid} = Executus.execute("sudo " <> @while_script, [sync: false, cd: @path])
  end

  test "shackle to task" do
    :exec.debug(0)
    assert {:ok, worker_pid} = Executus.execute(@while_script, [sync: false, cd: @path])
    assert :ok = Executus.shackle(worker_pid)
  end

end
