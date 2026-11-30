defmodule Colony.StoresTest do
  @moduledoc """
  The server for the stores: plan 0007, automatic tests 3 to 7 of section 5.1. The
  version of the protocol, a full world, the join limit, "Forget me", and the copies.
  """

  use ExUnit.Case, async: false

  import Phoenix.ChannelTest

  alias Colony.{Clock, Copies, Store, Version, World}

  @endpoint ColonyWeb.Endpoint

  setup context do
    dir = Path.join(System.tmp_dir!(), "colony-stores-#{System.unique_integer([:positive])}")
    game = Application.fetch_env!(:colony, :game)

    changes =
      [
        save_file: Path.join(dir, "world.bin"),
        copy_dir: Path.join(dir, "copies"),
        seed: 1,
        carriers: 4,
        spare: 10
      ] ++ Map.get(context, :game, [])

    Application.put_env(:colony, :game, Keyword.merge(game, changes))
    Clock.reset()

    on_exit(fn ->
      Application.put_env(:colony, :game, game)
      Clock.reset()
      # A save of the server in an other process can still write: no error here.
      File.rm_rf(dir)
    end)

    start_supervised!(Colony.Server)
    %{dir: dir}
  end

  defp enter(params, address \\ "10.0.0.1") do
    socket(ColonyWeb.UserSocket, nil, %{address: address})
    |> subscribe_and_join("world", Map.put_new(params, "version", Version.protocol()))
  end

  defp secret(n), do: "storetestsecret#{String.pad_leading(Integer.to_string(n), 4, "0")}"

  test "3. a join with an old version of the protocol gets update" do
    assert {:error, %{reason: "update"}} = enter(%{"version" => Version.protocol() - 1})
    assert {:error, %{reason: "update"}} = enter(%{"look" => true, "version" => nil})
    assert {:ok, _reply, _socket} = enter(%{"secret" => secret(1)})
  end

  @tag game: [max_players: 20, joins_per_minute: 1000]
  test "4. a full world: person 21 gets full; a page that only looks still gets in" do
    for n <- 1..20, do: assert({:ok, _, _} = enter(%{"secret" => secret(n)}))
    Process.sleep(100)
    assert Colony.Server.persons() == 20
    assert {:error, %{reason: "full"}} = enter(%{"secret" => secret(21)})
    assert {:ok, _, _} = enter(%{"look" => true})
  end

  @tag game: [joins_per_minute: 10]
  test "6. join 11 of one minute from one address is refused" do
    for n <- 1..10, do: assert({:ok, _, _} = enter(%{"secret" => secret(n)}, "203.0.113.7"))
    assert {:error, %{reason: "limit"}} = enter(%{"secret" => secret(11)}, "203.0.113.7")
    # An other address can join.
    assert {:ok, _, _} = enter(%{"secret" => secret(12)}, "203.0.113.8")
    # After a minute the address can join again.
    assert Colony.Joins.allow?("203.0.113.7", 10, System.monotonic_time(:millisecond) + 60_001)
  end

  test "5. after Forget me and a save, no file of the server has the old name or the secret number, except the copies made before",
       %{dir: dir} do
    {:ok, _reply, socket} = enter(%{"secret" => secret(1)})
    assert_push("s", _snapshot)
    world = :sys.get_state(Colony.Server).world
    [{_id, player}] = Enum.to_list(world.players)
    old = player.name
    hash = :crypto.hash(:sha256, secret(1))

    # The first copy: before "Forget me".
    wait_for(fn -> Path.wildcard(Path.join(dir, "copies/hours/*.bin")) != [] end)
    [before] = Path.wildcard(Path.join(dir, "copies/hours/*.bin"))
    assert contains?(before, old) and contains?(before, hash)

    ref = push(socket, "forget", %{"secret" => secret(1)})
    assert_reply(ref, :ok, %{})
    world = :sys.get_state(Colony.Server).world
    refute Enum.any?(world.players, fn {_id, p} -> p.name == old end)
    refute is_map_key(world.secrets, hash)

    # The save file has no old name and no secret number at once. A new copy has none.
    save = Path.join(dir, "world.bin")
    refute contains?(save, old) or contains?(save, hash) or contains?(save, secret(1))
    Clock.forward(3600)
    wait_for(fn -> length(Path.wildcard(Path.join(dir, "copies/hours/*.bin"))) == 2 end)
    [_, after_copy] = dir |> Path.join("copies/hours/*.bin") |> Path.wildcard() |> Enum.sort()
    refute contains?(after_copy, old) or contains?(after_copy, hash)
    refute contains?(String.replace(after_copy, ".bin", ".json"), old)
    # The copy that the server made before stays as it was.
    assert contains?(before, old)

    # The same secret number again is a new person, with a new name.
    {:ok, _reply, _socket} = enter(%{"secret" => secret(1)})
    Process.sleep(100)
    names = for {_id, p} <- :sys.get_state(Colony.Server).world.players, do: p.name
    refute old in names
  end

  test "7. the copies: one after an hour, the old copies go after their days, and a server starts from a copy",
       %{dir: dir} do
    copies = Path.join(dir, "copies")
    # The server makes the copies also with no person in the world.
    wait_for(fn -> Path.wildcard(Path.join(copies, "hours/*.bin")) != [] end)
    first = Path.wildcard(Path.join(copies, "hours/*.bin"))
    assert length(first) == 1
    assert [_] = Path.wildcard(Path.join(copies, "days/*.bin"))
    assert [_] = Path.wildcard(Path.join(copies, "hours/*.json"))

    # One hour of the fast clock: a second copy.
    Clock.forward(3600)
    wait_for(fn -> length(Path.wildcard(Path.join(copies, "hours/*.bin"))) == 2 end)
    health = Colony.Server.health()
    assert health.last_copy != nil

    # Copies of many hours and days: the copies of the hours stay 7 days, of the days 90.
    cfg = Application.fetch_env!(:colony, :game)
    save = Path.join(dir, "world.bin")
    start = ~U[2026-01-01 00:00:00Z]

    for hours <- 0..(100 * 24)//6 do
      Copies.make(
        Path.join(dir, "many"),
        save,
        "{}",
        DateTime.add(start, hours * 3600, :second),
        cfg
      )
    end

    now = DateTime.add(start, 100 * 24 * 3600, :second)
    hours = Path.wildcard(Path.join(dir, "many/hours/*.bin"))
    days = Path.wildcard(Path.join(dir, "many/days/*.bin"))
    oldest_hour = hours |> Enum.map(&Path.basename(&1, ".bin")) |> Enum.min()
    oldest_day = days |> Enum.map(&Path.basename(&1, ".bin")) |> Enum.min()
    assert oldest_hour >= Calendar.strftime(DateTime.add(now, -7 * 86_400, :second), "%Y-%m-%dT%H")
    assert oldest_day >= Calendar.strftime(DateTime.add(now, -90 * 86_400, :second), "%Y-%m-%d")
    assert length(days) in 90..92
    assert length(hours) in 28..30

    # A server starts from a copy: the world of the copy.
    [copy | _] = Enum.sort(Path.wildcard(Path.join(copies, "hours/*.bin")))
    {:ok, saved} = Store.load(copy, World.save_version())
    world = World.new(Keyword.merge(cfg, helpers: 0), saved)
    assert world.seed == 1
    assert world.people == saved.people

    stop_supervised!(Colony.Server)
    File.cp!(copy, save)
    start_supervised!(Colony.Server)
    assert :sys.get_state(Colony.Server).world.seed == 1
    assert File.read!(Path.join(dir, "world.bin")) |> byte_size() > 0
  end

  # True if the file (a save, maybe compressed) has the text or the bytes.
  defp contains?(path, bytes) do
    data = File.read!(path)

    plain =
      try do
        data |> :erlang.binary_to_term() |> :erlang.term_to_binary()
      rescue
        _ -> data
      end

    String.contains?(plain, bytes)
  end

  defp wait_for(done?, tries \\ 100) do
    cond do
      done?.() -> :ok
      tries == 0 -> flunk("the copy did not come")
      true -> Process.sleep(50) && wait_for(done?, tries - 1)
    end
  end
end
