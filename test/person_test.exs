defmodule Colony.PersonTest do
  @moduledoc """
  A player is the same person for always: plan 0004, section 4.11, automatic tests 9 and
  10. The server makes all the names: plan 0005, section 3.2, automatic tests 4, 5 and 6.
  """

  use ExUnit.Case, async: true

  alias Colony.{Names, Sim, Store, World}

  @secret "a1b2c3d4e5f6a7b8c9d0a1b2c3d4e5f6"

  defp world(changes \\ []) do
    World.new(Sim.cfg(Keyword.merge([spare: 40, rivers: [{5, 5}, {6, 6}]], changes)))
  end

  # The player locks `count` bodies into open cells.
  defp locks(world, id, count) do
    Enum.reduce(1..count//1, world, fn _, world -> Sim.lock!(world, id, hd(Sim.open(world))) end)
  end

  describe "a new name (plan 0004, test 9; plan 0005, tests 4 and 5)" do
    test "a new name from the lists changes all the bodies of the player, the records and the story" do
      {world, ann} = World.join(world(), @secret)
      {world, bob} = World.join(world)
      world = Sim.cross!(world, ann, 1)
      world = locks(world, bob, 1)
      world = locks(world, ann, 2)
      person = world.players[ann].person
      old = world.players[ann].name
      bob_name = world.players[bob].name
      bodies = for {_cell, %{owner: ^person}} <- world.locked, do: 1

      assert {:ok, world, name} = World.new_name(world, ann)
      assert Names.valid?(name)
      assert name not in [old, bob_name]
      {world, events} = World.tick(world)
      # The changed records go to the clients one time each second.
      {world, later} =
        Enum.reduce(1..10, {world, []}, fn _, {world, records} ->
          {world, events} = World.tick(world)
          {world, records ++ events.records}
        end)

      assert for({_cell, %{owner: ^person, name: name}} <- world.locked, do: name) ==
               List.duplicate(name, length(bodies))

      assert world.people[person].name == name
      assert world.players[ann].name == name
      # The bodies of Bob keep the name of Bob.
      assert Enum.any?(world.locked, fn {_cell, body} -> body.name == bob_name end)
      # The clients get the new name of the person and the record again.
      assert {person, name} in events.people
      assert [%{id: 1, names: names}] = events.records ++ later
      assert %{name: ^name, owner: ^person} = Enum.find(names, &(&1.owner == person))
      assert Enum.any?(World.story(world).names, &(&1.name == name))
      refute Enum.any?(World.story(world).names, &(&1.name == old))
    end

    test "a person gets one new name each 2 seconds at the most" do
      {world, ann} = World.join(world(), @secret)
      assert {:ok, world, first} = World.new_name(world, ann)
      # Less than 1 second later: no new name.
      world = Sim.run(world, 9)
      assert {:error, world} = World.new_name(world, ann)
      assert world.players[ann].name == first
      # 2 seconds after the first: a new name.
      world = Sim.run(world, 11)
      assert {:ok, world, second} = World.new_name(world, ann)
      assert second != first
      assert world.players[ann].name == second
    end

    test "a helper keeps its name" do
      world = World.set_helpers(world(), 1)
      [{id, %{name: "Helper 1"}}] = Map.to_list(world.players)
      assert {:error, world} = World.new_name(world, id)
      assert world.players[id].name == "Helper 1"
    end

    test "a second join with the same secret number is the same person, with the same name" do
      {world, ann} = World.join(world(), @secret)
      world = Sim.cross!(world, ann, 1)
      person = world.players[ann].person
      name = world.players[ann].name
      before = World.person_numbers(world, person)
      assert before.bodies > 0
      assert Names.valid?(name)
      world = World.leave(world, ann)

      {world, again} = World.join(world, @secret)
      assert world.players[again].person == person
      assert world.players[again].name == name
      assert World.person_numbers(world, person) == before
      assert Enum.all?(world.locked, fn {_cell, body} -> body.name == name end)

      # Another secret number, or no secret number: a new person with another name.
      {world, other} = World.join(world, String.reverse(@secret))
      {world, none} = World.join(world)
      people = [person, world.players[other].person, world.players[none].person]
      assert length(Enum.uniq(people)) == 3
      assert length(Enum.uniq(for id <- [again, other, none], do: world.players[id].name)) == 3
      assert World.person_numbers(world, world.players[none].person).bodies == 0
    end

    test "1,000 new persons get 1,000 different names from the lists (automatic test 5)" do
      world =
        Enum.reduce(1..1000, world(), fn n, world ->
          {world, id} = World.join(world, "person#{n}secretnumber")
          World.leave(world, id)
        end)

      names = for {_number, entry} <- world.people, do: entry.name
      assert length(names) == 1000
      assert length(Enum.uniq(names)) == 1000
      assert Enum.all?(names, &Names.valid?/1)
    end

    test "the server keeps only the SHA-256 of the secret number" do
      {world, ann} = World.join(world(), @secret)
      entry = world.people[world.players[ann].person]
      assert entry.secret == :crypto.hash(:sha256, @secret)
      refute inspect(World.to_save(world)) =~ @secret
    end

    test "the lists make the names, and only these names" do
      assert Names.count() == 24 * 20 * 90
      assert Names.valid?("Brisk Fern 12")
      assert Names.valid?("Wise Twig 99")

      for name <- [
            "Brisk Fern 9",
            "Brisk Fern 100",
            "Brisk Fern 012",
            "brisk Fern 12",
            "Brisk Fern",
            "I TYPED THIS 123",
            "Brisk  Fern 12",
            "Brisk Fern 12 ",
            "Helper 1",
            "",
            nil
          ] do
        refute Names.valid?(name), inspect(name)
      end
    end
  end

  describe "a save with a name that the lists cannot make (plan 0005, test 6)" do
    @tag :tmp_dir
    test "after the load, the person has a name from the lists, and the bodies have it", %{
      tmp_dir: dir
    } do
      cfg = Sim.cfg(spare: 40, rivers: [{5, 5}, {6, 6}])
      {world, ann} = World.join(World.new(cfg), @secret)
      world = Sim.cross!(world, ann, 1)
      person = world.players[ann].person
      # An old save file, or a changed file: a name of the person's own words.
      world = World.leave(world, ann)
      bad = "I TYPED THIS 123"
      saved = World.to_save(world)

      saved = %{
        saved
        | people: Map.update!(saved.people, person, &%{&1 | name: bad}),
          locked: for({cell, _name, h, o, t, n, c} <- saved.locked, do: {cell, bad, h, o, t, n, c}),
          records: for(r <- saved.records, do: %{r | names: Enum.map(r.names, &%{&1 | name: bad})})
      }

      path = Path.join(dir, "world.bin")
      :ok = Store.save(path, saved)
      {:ok, loaded} = Store.load(path, World.save_version())
      again = World.new(cfg, loaded)

      name = again.people[person].name
      assert Names.valid?(name)
      assert Enum.all?(again.locked, fn {_cell, body} -> body.name == name end)
      assert Enum.all?(hd(again.records).names, &(&1.name == name))
      refute inspect(World.story(again)) =~ bad

      # The person comes back with the secret number and has the new name.
      {again, id} = World.join(again, @secret)
      assert again.players[id].name == name
    end
  end

  describe "automatic test 10" do
    @tag :tmp_dir
    test "save and load keep the nest, the old nests, the two kinds of workers, the players and their numbers",
         %{tmp_dir: dir} do
      cfg = Sim.cfg(spare: 40, carriers: 12, rivers: [{5, 5}, {6, 6}])
      {world, ann} = World.join(World.new(cfg), @secret)
      world = Sim.cross!(world, ann, 1)
      world = Sim.carry!(world, ann, 1)
      world = Sim.cross!(world, ann, 2)
      # Workers walk on the bodies.
      world = Sim.run(world, 300)
      person = world.players[ann].person
      numbers = World.person_numbers(world, person)
      assert numbers.food == 10 and numbers.walks > 0

      path = Path.join(dir, "world.bin")
      :ok = Store.save(path, World.to_save(world))
      {:ok, saved} = Store.load(path, World.save_version())
      again = World.new(cfg, saved)

      assert again.nest == world.nest
      assert again.old_nests == world.old_nests
      assert length(again.old_nests) == 2
      assert World.carriers(again) == World.carriers(world)
      assert World.spare(again) == World.spare(world)
      assert again.people == world.people
      assert World.person_numbers(again, person) == numbers

      # On a later day, the page joins with the same secret number: the same numbers.
      {again, id} = World.join(again, @secret)
      assert again.players[id].person == person
      assert World.person_numbers(again, person) == numbers
    end
  end
end
