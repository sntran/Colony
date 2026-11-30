defmodule Colony.Flock do
  @moduledoc """
  The workers that flock: `worker_move: :boids` in config/game.exs. A trial of plan 0006.

  Each worker is a boid of the library `boids`. The rules of the workers stay (see
  `Colony.Workers`): what a carrier does with food, with eggs and at the nest, what a
  spare body does, and when a lock uses a spare body. Only the move changes: a worker has
  a position, and it moves on the field of its goal. The cell of a worker is the cell of
  its position.

  - **The grid.** The grid of the boids has a window of the rows of the world: from an
    even row R0, 8 rows or more below the nest, the piles that the carriers use and the
    old nest, to 6 rows above the north bank of the river that the colony builds across.
    The cell `{C, R - R0}` of the grid is the cell of the world in the column C and the
    row R, with the same center. A cell is open when it is land or a locked body.
  - **The fields.** One field for each goal: the nest, each pile with food that a body
    can walk to, the crossing place and the old nest. The goal of a field is its cell
    and the open cells beside it. The goal of the crossing place is the cells where a
    body can stand and lock.
  - **A change.** A lock changes one cell of the grid and the field of the crossing
    place. A crossing changes the window, and all the fields are new. A boid keeps its
    position.
  - **The step.** The boids move only in a tick of the world: one step of 1 / rate
    seconds. The seed of each boid comes from the seed of the world and the number of
    the worker. The same seed and the same moves of the players give the same world.
  - **The goal.** A worker gets to its goal when its position is in a cell of the goal,
    or `boids_arrive` cells or less from the center of the goal.

  The boids are processes of the library. Thus a world with a flock is not a value that
  a test can copy and run two times: only the last copy is correct.
  """

  alias Colony.{Grid, Workers, World}

  @sqrt3 :math.sqrt(3)
  # The window has this many rows below the lowest goal, and above the north bank.
  @below 8
  @above 6
  # A position in a message is 2 bytes with the step 1/500: 131 cells. The window has
  # this many rows at the most.
  @most_rows 148
  # A worker moves less than this in a tick: it stands still.
  @still 0.02
  # The margin of the fields: the cost of a cell beside a cell where a body cannot be is
  # multiplied by 2.
  @margin [2]

  @doc "True when the config tells that the workers flock."
  def on?(cfg), do: Keyword.get(cfg, :worker_move, :cells) == :boids

  @doc """
  Starts the boids world of a world, and a boid for each worker. A worker with no
  position gets a place near the center of its cell.
  """
  def start(%World{} = world) do
    {:ok, pid} =
      :boids.start_world(%{
        cell_size: world.p.boids_perception,
        defaults: %{walkable: {:named, :land}}
      })

    workers = Map.new(world.workers, fn {id, worker} -> {id, place(world, id, worker)} end)

    flock = %{
      pid: pid,
      window: nil,
      grid: nil,
      locked: MapSet.new(),
      lock_key: nil,
      # The fields that the boids world has: key => the goal cells of the world, as a
      # MapSet.
      fields: %{},
      # The goal of each boid, and the group of the carriers that come in the other
      # direction: id => {goal, others}.
      goals: %{},
      ids: MapSet.new(),
      # The locked cells that are the only locked cell in their row of their bridge.
      narrow: MapSet.new(),
      # The numbers for the tests and the log of the server.
      stats: new_stats()
    }

    sync(%{world | workers: workers, flock: flock})
  end

  @doc "Stops the boids world."
  def stop(%World{flock: nil}), do: :ok
  def stop(%World{flock: flock}), do: :boids.stop_world(flock.pid)

  @doc "A worker with no position gets one: near the center of its cell."
  def place(world, id, worker) do
    if Map.has_key?(worker, :x) do
      worker
    else
      {x, z} = Grid.center(world.grid, worker.cell)
      # A small place for each worker: two workers of one cell do not have one position.
      angle = :erlang.phash2({world.seed, id, :angle}, 3600) / 3600 * 2 * :math.pi()
      radius = 0.05 + :erlang.phash2({world.seed, id, :radius}, 100) / 100 * 0.2
      Map.merge(worker, %{x: x + radius * :math.cos(angle), z: z + radius * :math.sin(angle)})
    end
  end

  @doc """
  One tick of the workers: the grid, the fields and the boids get the changes of the
  world, the boids make one step, and each worker does what its rules tell at its new
  position.
  """
  def step(%World{} = world) do
    world = sync(world)
    :ok = :boids.step(world.flock.pid, 1 / world.p.rate)

    world
    |> read()
    |> decide()
  end

  @doc """
  The spare body nearest to a cell by its position: `{worker id, cell, {x, z}}`. The
  position has the step of the messages.
  """
  def nearest_spare(world, cell) do
    {cx, cz} = Grid.center(world.grid, cell)

    {id, worker} =
      world.workers
      |> Enum.filter(fn {_id, worker} -> worker.kind == :spare end)
      |> Enum.min_by(fn {id, worker} -> {(worker.x - cx) ** 2 + (worker.z - cz) ** 2, id} end)

    {x, z} = message_place(world, worker)
    {id, Grid.cell_at(world.grid, x, z), {x, z}}
  end

  # The position of a worker with the step 1/500 of the messages. The page and the server
  # then find the same cell. If that point is not on a cell where a body can be, the
  # center of the cell of the worker.
  defp message_place(world, worker) do
    x = round(worker.x * 500) / 500
    z = round(worker.z * 500) / 500
    cell = Grid.cell_at(world.grid, x, z)

    if cell != nil and World.walkable?(world, cell),
      do: {x, z},
      else: Grid.center(world.grid, worker.cell)
  end

  @doc """
  The numbers of the flock for the log of the server, and resets them: the positions in
  a cell where a body cannot be, the longest time that a carrier with a goal stood
  still, and the moves of the carriers along a bridge where it is one body wide.
  """
  def take_stats(%World{flock: nil} = world), do: {nil, world}

  def take_stats(%World{flock: flock} = world) do
    stats = flock.stats
    {stats, %{world | flock: %{flock | stats: %{new_stats() | still: stats.still}}}}
  end

  defp new_stats do
    %{wet: 0, steps: 0, longest_still: 0, still_id: nil, still: %{}, north: 0, south: 0}
  end

  @doc "The first row of the window of the grid of the boids."
  def first_row(%World{flock: %{window: {r0, _}}}), do: r0
  def first_row(_world), do: 0

  # ---------------------------------------------------------------------------
  # The grid, the fields and the boids get the changes of the world

  defp sync(world) do
    world
    |> sync_grid()
    |> sync_fields()
    |> sync_boids()
  end

  defp sync_grid(world) do
    flock = world.flock
    window = window(world)
    lock_key = {world.lock_count, map_size(world.locked)}

    cond do
      window != flock.window ->
        {r0, r1} = window
        grid = make_grid(world, r0, r1)
        :ok = :boids.set_grid(flock.pid, :land, grid)
        locked = locked_in(world, window)

        flock = %{
          flock
          | window: window,
            grid: grid,
            locked: locked,
            lock_key: lock_key,
            fields: %{},
            narrow: narrow(world, locked)
        }

        # The fields of the old window go: sync_fields/1 makes the new ones.
        for key <- Map.keys(world.flock.fields), do: :ok = :boids.remove_field(flock.pid, key)
        %{world | flock: flock, events: %{world.events | window: r0}}

      lock_key != flock.lock_key ->
        {r0, _} = window
        locked = locked_in(world, window)
        added = MapSet.difference(locked, flock.locked)
        gone = MapSet.difference(flock.locked, locked)

        grid =
          flock.grid
          |> :boids_grid.set_cost(Enum.map(added, &grid_cell(world, r0, &1)), 1)
          |> :boids_grid.set_cost(Enum.map(gone, &grid_cell(world, r0, &1)), :blocked)

        :ok = :boids.set_grid(flock.pid, :land, grid)
        # A lock changes the way to the crossing place. The ways to the other goals stay:
        # until the crossing, a new body of the bridge is on no way between two places
        # of the land.
        fields = Map.delete(flock.fields, :front)

        %{
          world
          | flock: %{
              flock
              | grid: grid,
                locked: locked,
                lock_key: lock_key,
                fields: fields,
                narrow: narrow(world, locked)
            }
        }

      true ->
        world
    end
  end

  # The rows of the window: {first row, the row after the last}. The first row is even.
  defp window(world) do
    grid = world.grid
    k = world.stage

    goals =
      [world.nest | Enum.map(Enum.take(world.old_nests, 1), & &1.cell)] ++
        for {id, way} <- world.to_pile, is_map_key(way, world.nest), do: world.piles[id].cell

    low = goals |> Enum.map(&Grid.row(grid, &1)) |> Enum.min()

    top =
      if k <= Grid.river_count(grid),
        do: Grid.river_start(grid, k) + Grid.river_max(grid, k),
        else: grid.rows - 1

    r1 = min(grid.rows, top + @above + 1)
    r0 = max(0, low - @below)
    r0 = max(r0, r1 - @most_rows)
    {r0 - rem(r0, 2), r1}
  end

  defp make_grid(world, r0, r1) do
    width = world.grid.width

    blocked =
      for row <- r0..(r1 - 1),
          col <- 0..(width - 1),
          not World.walkable?(world, Grid.cell(world.grid, row, col)),
          do: {col, row - r0}

    :boids_grid.new(%{
      size: {width, r1 - r0},
      shape: {:hex, :pointy, :odd},
      cell_size: 1.0,
      origin: {-0.5, r0 * @sqrt3 / 2 - 1 / @sqrt3},
      blocked: blocked
    })
  end

  defp locked_in(world, {r0, r1}) do
    width = world.grid.width

    for {cell, _body} <- world.locked,
        div(cell, width) in r0..(r1 - 1)//1,
        into: MapSet.new(),
        do: cell
  end

  # The locked cells that are the only locked cell in their row of their bridge.
  defp narrow(world, locked) do
    grid = world.grid

    locked
    |> Enum.group_by(&{Grid.river(grid, &1), Grid.row(grid, &1)})
    |> Enum.flat_map(fn
      {_row, [cell]} -> [cell]
      _ -> []
    end)
    |> MapSet.new()
  end

  defp grid_cell(world, r0, cell), do: {Grid.col(world.grid, cell), Grid.row(world.grid, cell) - r0}

  defp in_window?(world, cell) do
    {r0, r1} = world.flock.window
    Grid.row(world.grid, cell) in r0..(r1 - 1)//1
  end

  # The fields that the world needs now, each with its goal cells.
  defp wanted(world) do
    piles =
      for {id, way} <- world.to_pile,
          is_map_key(way, world.nest),
          do: {{:pile, id}, around(world, world.piles[id].cell)}

    old_nest =
      case world.old_nests do
        [%{cell: cell} | _] -> [{:old_nest, around(world, cell)}]
        [] -> []
      end

    front =
      for {cell, _gain} <- world.open,
          to <- Grid.neighbors(world.grid, cell),
          World.walkable?(world, to),
          in_window?(world, to),
          into: MapSet.new(),
          do: to

    front = if MapSet.size(front) > 0, do: [{:front, front}], else: []

    [{:nest, around(world, world.nest)} | piles ++ old_nest ++ front]
    |> Enum.reject(fn {_key, cells} -> MapSet.size(cells) == 0 end)
    |> Map.new()
  end

  # A cell and the open cells beside it, in the window.
  defp around(world, cell) do
    [cell | Grid.neighbors(world.grid, cell)]
    |> Enum.filter(&(World.walkable?(world, &1) and in_window?(world, &1)))
    |> MapSet.new()
  end

  defp sync_fields(world) do
    flock = world.flock
    {r0, _} = flock.window
    wanted = wanted(world)

    fields =
      Enum.reduce(wanted, flock.fields, fn {key, cells}, fields ->
        if Map.get(fields, key) == cells do
          fields
        else
          goals = Enum.map(cells, &grid_cell(world, r0, &1))

          :ok =
            :boids.set_field(
              flock.pid,
              key,
              :boids_field.new(flock.grid, goals, %{margin: @margin})
            )

          Map.put(fields, key, cells)
        end
      end)

    fields =
      Enum.reduce(Map.keys(fields), fields, fn key, fields ->
        if is_map_key(wanted, key) do
          fields
        else
          :ok = :boids.remove_field(flock.pid, key)
          Map.delete(fields, key)
        end
      end)

    %{world | flock: %{flock | fields: fields}}
  end

  defp sync_boids(world) do
    flock = world.flock
    ids = world.workers |> Map.keys() |> MapSet.new()
    gone = MapSet.difference(flock.ids, ids)
    for id <- gone, do: :ok = :boids.remove(flock.pid, id)
    goals = Map.drop(flock.goals, MapSet.to_list(gone))

    {world, goals} =
      ids
      |> MapSet.difference(flock.ids)
      |> Enum.sort()
      |> Enum.reduce({world, goals}, fn id, {world, goals} ->
        worker = place(world, id, Map.fetch!(world.workers, id))
        goal = goal(world, worker)

        {:ok, ^id} =
          :boids.add(flock.pid, %{
            id: id,
            pos: {worker.x, worker.z},
            max_speed: world.p.boids_speed,
            perception: world.p.boids_perception,
            tick: :manual,
            seed: :erlang.phash2({world.seed, :worker, id}),
            group: group(goal),
            rules: rules(world, goal)
          })

        world =
          %{world | workers: Map.put(world.workers, id, worker)}
          |> World.event(:positions, {id, worker.x, worker.z})

        {world, Map.put(goals, id, {goal, others(world, goal)})}
      end)

    %{world | flock: %{world.flock | ids: ids, goals: goals}}
  end

  # ---------------------------------------------------------------------------
  # The positions after the step

  defp read(world) do
    flock = world.flock
    grid = world.grid

    {world, stats} =
      Enum.reduce(:boids.snapshot(flock.pid), {world, flock.stats}, fn %{id: id, pos: {x, z}},
                                                                       {world, stats} ->
        case world.workers do
          %{^id => worker} -> moved(world, stats, grid, id, worker, x, z)
          _ -> {world, stats}
        end
      end)

    %{world | flock: %{world.flock | stats: %{stats | steps: stats.steps + 1}}}
  end

  defp moved(world, stats, grid, id, worker, x, z) do
    cell = Grid.cell_at(grid, x, z) || worker.cell
    wet = if World.walkable?(world, cell), do: 0, else: 1
    stats = %{stats | wet: stats.wet + wet}
    stats = still(world, stats, id, worker, x, z)
    stats = narrow_move(world, stats, worker, cell)
    world = %{world | workers: Map.put(world.workers, id, %{worker | x: x, z: z, cell: cell})}

    world =
      if round(x * 500) != round(worker.x * 500) or round(z * 500) != round(worker.z * 500),
        do: World.event(world, :positions, {id, x, z}),
        else: world

    world =
      if cell != worker.cell do
        world = World.cross(world, cell)

        if worker.kind == :carrier and worker.carry not in [nil, :egg],
          do: World.add_scent(world, cell, world.p.scent_carry),
          else: world
      else
        world
      end

    {world, stats}
  end

  # The time that each carrier with a goal stood still: id => ticks.
  defp still(world, stats, id, worker, x, z) do
    {goal, _} = Map.get(world.flock.goals, id, {:idle, []})

    if worker.kind == :carrier and goal != :idle and
         (x - worker.x) ** 2 + (z - worker.z) ** 2 < @still * @still do
      ticks = Map.get(stats.still, id, 0) + 1
      stats = %{stats | still: Map.put(stats.still, id, ticks)}

      if ticks > stats.longest_still,
        do: %{stats | longest_still: ticks, still_id: id},
        else: stats
    else
      %{stats | still: Map.delete(stats.still, id)}
    end
  end

  # A carrier that goes from a row to the next row on a bridge where it is one body wide.
  defp narrow_move(world, stats, worker, cell) do
    narrow = world.flock.narrow

    if worker.kind == :carrier and cell != worker.cell and
         (MapSet.member?(narrow, cell) or MapSet.member?(narrow, worker.cell)) do
      from = Grid.row(world.grid, worker.cell)
      to = Grid.row(world.grid, cell)

      cond do
        to > from -> %{stats | north: stats.north + 1}
        to < from -> %{stats | south: stats.south + 1}
        true -> stats
      end
    else
      stats
    end
  end

  # ---------------------------------------------------------------------------
  # The rules of the workers at their new positions

  defp decide(world) do
    Enum.reduce(world.workers, world, fn {id, worker}, world ->
      world = worker_changes(world, id, arrive(world, worker))
      worker = world.workers[id]
      goal = goal(world, worker)
      others = others(world, goal)

      case world.flock.goals do
        %{^id => {^goal, ^others}} ->
          world

        _ ->
          :ok = :boids.update(world.flock.pid, id, %{group: group(goal), rules: rules(world, goal)})
          goals = Map.put(world.flock.goals, id, {goal, others})
          %{world | flock: %{world.flock | goals: goals}}
      end
    end)
  end

  # A carrier does what its rules tell when it is at its goal. Returns
  # {worker, the changes for the world}.
  defp arrive(world, worker) do
    goal = goal(world, worker)

    if worker.kind == :carrier and goal != :idle and at?(world, worker, goal) do
      case {goal, worker} do
        {:nest, %{carry: :egg}} -> {%{worker | carry: nil, mode: :idle}, []}
        {:nest, %{carry: pile}} -> {%{worker | carry: nil, mode: :idle}, [{:food, pile}]}
        {:old_nest, _} -> {%{worker | carry: :egg, mode: {:egg, :bring}}, []}
        {{:pile, pile}, _} -> {%{worker | carry: pile, mode: :food}, [{:take, pile}]}
        _ -> {worker, []}
      end
    else
      {%{worker | mode: mode(worker, goal)}, []}
    end
  end

  # The mode of a worker that is not at its goal, as `Colony.Workers` gives it.
  defp mode(%{kind: :spare}, :front), do: :wait
  defp mode(%{kind: :spare}, _goal), do: :idle
  defp mode(_carrier, {:pile, _}), do: :food
  defp mode(_carrier, :idle), do: :idle
  defp mode(carrier, _goal), do: carrier.mode

  defp worker_changes(world, id, {worker, changes}) do
    old = world.workers[id]
    world = %{world | workers: Map.put(world.workers, id, worker)}

    world =
      Enum.reduce(changes, world, fn
        {:food, pile}, world ->
          World.add_nest_food(world, pile, 1)

        {:take, pile}, world ->
          {world, 1} = World.take_food(world, pile, 1)
          World.add_scent(world, worker.cell, world.p.scent_carry)
      end)

    if World.flags(old) != World.flags(worker),
      do: World.event(world, :worker_set, {id, worker.cell, World.flags(worker)}),
      else: world
  end

  # The goal of a worker, from the rules of `Colony.Workers`.
  defp goal(world, %{kind: :spare}) do
    if is_map_key(world.flock.fields, :front), do: :front, else: :idle
  end

  defp goal(world, worker) do
    fields = world.flock.fields

    cond do
      worker.carry != nil ->
        :nest

      worker.mode == {:egg, :fetch} ->
        if is_map_key(fields, :old_nest) and world.to_old_nest != %{}, do: :old_nest, else: :idle

      (pile = Workers.near_pile(world, worker.cell)) != nil and
          is_map_key(fields, {:pile, elem(pile, 0)}) ->
        {:pile, elem(pile, 0)}

      true ->
        :idle
    end
  end

  defp at?(world, worker, goal) do
    MapSet.member?(Map.fetch!(world.flock.fields, goal), worker.cell) or
      near_center?(world, worker, goal, world.p.boids_arrive)
  end

  defp near_center?(_world, _worker, _goal, arrive) when arrive <= 0, do: false

  defp near_center?(world, worker, goal, arrive) do
    {cx, cz} = Grid.center(world.grid, center(world, goal))
    (worker.x - cx) ** 2 + (worker.z - cz) ** 2 <= arrive * arrive
  end

  # The cell at the center of a goal.
  defp center(world, :nest), do: world.nest
  defp center(world, :old_nest), do: hd(world.old_nests).cell
  defp center(world, {:pile, id}), do: world.piles[id].cell

  # The groups of the carriers that come in the other direction.
  defp others(world, :nest) do
    for {key, _cells} <- world.flock.fields, key != :nest and key != :front, do: key
  end

  defp others(_world, {:pile, _}), do: [:nest]
  defp others(_world, :old_nest), do: [:nest]
  defp others(_world, _goal), do: []

  # The group of a boid: its goal. A spare body is in the group :spare.
  defp group(:front), do: :spare
  defp group(goal), do: goal

  # The rules of the boids. A carrier: the rules of two streams in a narrow way. A spare
  # body: a crowd at the crossing place. A worker with no goal stays near the nest.
  defp rules(_world, :front) do
    [
      {:flow, 1.0, %{field: {:named, :front}}},
      {:separation, 2.0, %{radius: 0.45}},
      {:walls, 1.0}
    ]
  end

  defp rules(world, :idle) do
    [
      {:flow, 1.0, %{field: {:named, :nest}}},
      {:wander, 0.5},
      {:separation, 2.0, %{radius: 0.45}},
      {:walls, 1.0}
    ]
    |> then(fn rules -> if is_map_key(world.flock.fields, :nest), do: rules, else: tl(rules) end)
  end

  defp rules(world, goal) do
    [
      {:flow, 1.0, %{field: {:named, goal}}},
      {:separation, 1.5, %{radius: 0.35, oncoming: false}},
      {:dodge, 4.0, %{groups: others(world, goal), brake: false}},
      {:walls, 1.0}
    ]
  end
end
