defmodule ExecutusTest do
  use ExUnit.Case
  doctest Executus

  @path "#{:code.priv_dir(:executus)}/testing_scripts/"
  @while_script "./executus_while_script.sh"
  @echo_script "./executus_echo_script.sh"
  @spawn_script "./executus_spawn_child_script.sh"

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
    # :exec.debug(0)
    {:ok, worker_pid} = Executus.execute(@while_script, [debug: false, sync: false, cd: @path])
    IO.puts(@path)
    assert_receive {^worker_pid, :data, :out, _data}
  end

  test "sync Executus call" do
    # :exec.debug(0)
    IO.puts(@path)
    user = Application.get_env(:erlexec, :user) |> String.Chars.to_string()
    user_match = "#{user}\n"
    assert %Executus.Result{err: "", out: ^user_match, status: 0} = Executus.execute("whoami", [debug: false, user: user])
  end

  test "kill os process" do
    # :exec.debug(0)
    Executus.execute("sudo pkill -f " <> @while_script, [debug: false])
    {:ok, worker_pid} = Executus.execute(@while_script, [debug: false, sync: false, cd: @path])
    Executus.execute("pkill -f " <> @while_script, [debug: false])
    IO.puts(@path)
    assert_receive {^worker_pid, :data, :out, _data}
    assert_receive {_pid, :result, %Executus.Result{err: "", out: "", status: :sigterm}}
  end

  test "kill erlexec process" do
    # :exec.debug(0)
    Executus.execute("sudo pkill -f " <> @while_script, [debug: false])
    {:ok, _worker_pid} = Executus.execute(@while_script, [debug: false, sync: false, cd: @path])
    %Executus.Result{out: out} = Executus.execute("pgrep -f " <> @while_script, [debug: false])
    Enum.each(String.split(out),
    IO.puts(@path)
      fn ospid ->
        Process.exit(:exec.pid(String.to_integer(ospid)), :kill)
      end
    )
    assert_receive {_pid, :result, %Executus.Result{err: "", out: "", status: :erlexec_process_crashed}}
  end

  test "pass Executus bad command" do
    # :exec.debug(0)
    assert %Executus.Result{err: _result, out: "", status: 1} = Executus.execute("sfdgsdgfkaf", [debug: false])
    assert {:ok, worker_pid} = Executus.execute("sfdgsdgfkaf", [debug: false, sync: false])
    assert_receive {^worker_pid, :data, :err, _data}
  end

  test "send message to process" do
    # :exec.debug(0)
    {:ok, worker_pid} = Executus.execute(@echo_script, [debug: false, sync: false, cd: @path])
    :ok = Executus.issue(worker_pid, "These mortal infidels, my lord! They have invaded your sanctum and seek to steal your secrets!\n")
    assert_receive {^worker_pid, :data, :out, _data}
  end

  test "stop process" do
    # :exec.debug(0)
    assert {:ok, worker_pid} = Executus.execute(@while_script, [debug: false, sync: false, cd: @path])
    assert :ok = Executus.halt(worker_pid)
  end

  test "redirect" do
    # :exec.debug(0)
    assert {:ok, worker_pid} = Executus.execute("sfdgsdgfkaf", [debug: false, sync: false, redirect: true])
    assert_receive {^worker_pid, :data, :out, _data}
  end

  test "sudo" do
    # :exec.debug(0)
    assert {:ok, _worker_pid} = Executus.execute("sudo " <> @while_script, [debug: false, sync: false, cd: @path])
  end

  test "children get murdered" do
    # :exec.debug(0)
    Executus.execute("sudo pkill -f " <> @while_script, [debug: false])
    Executus.execute("sudo pkill -f " <> @spawn_script, [debug: false])
    {:ok, worker_pid} = Executus.execute(@spawn_script, [debug: false, sync: false, cd: @path])
    Process.sleep(10)
    Executus.halt(worker_pid)
    Process.sleep(10)
    %Executus.Result{out: out} = Executus.execute("pgrep -f " <> @while_script, [debug: false])
    assert out == ""
    %Executus.Result{out: out} = Executus.execute("pgrep -f " <> @spawn_script, [debug: false])
    assert out == ""
  end

  test "process receives correct signal" do
    {:ok, worker_pid} = Executus.execute(@spawn_script, [debug: false, sync: false, cd: @path])
    Process.sleep(10)
    Executus.signal(worker_pid, :INT)
    Process.sleep(10)

    case System.shell("uname -s")
         |> Tuple.to_list()
         |> List.first()
         |> String.trim()
         |> String.downcase() do
      "darwin" ->
        assert_receive {_pid, :result, %Executus.Result{status: 129}}

      _ ->
        assert_receive {_pid, :result, %Executus.Result{status: :sigint}}
    end

    {:ok, worker_pid} = Executus.execute(@spawn_script, [debug: false, sync: false, cd: @path])
    Process.sleep(10)
    Executus.signal(worker_pid, :TERM)
    Process.sleep(10)
    assert_receive {_pid, :result, %Executus.Result{status: :sigterm}}
  end

end
