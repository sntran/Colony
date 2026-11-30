# Decisions

The plans do not decide everything. This file records what I selected, and each rule that I
changed after a test. The newest plan is at the bottom.

## Plan 0001: First prototype

### Stack

1. **BEAM.com release.** The address `releases/latest/download/beam.com` of the BEAM.com
   README gives "404": all the releases are release candidates, and GitHub does not call a
   release candidate "latest". I use the newest release, `v0.1.0-rc.8`. It has Erlang/OTP
   29.1.2 and Elixir 1.20.5. The other versions are Phoenix 1.8.17 and Bandit 1.15.0.
2. **No JSON package.** Phoenix uses the `JSON` module of Elixir. The only packages in
   `mix.exs` are `phoenix` and `bandit`. All the packages in the lock file are Erlang or
   Elixir only.
3. **No build step for the page.** The page is plain JavaScript modules in `priv/static`.
   The channel client is the file `phoenix.mjs` of the Phoenix package. The plug
   `ColonyWeb.Static` sends the files with gzip. The first load is 43 KB after compression.
4. **The key of the endpoint.** The prototype has no accounts and signs nothing. The server
   makes a new random key at each start. `SECRET_KEY_BASE` can set it.
5. **Values from the environment.** `COLONY_WORKERS`, `COLONY_SEED` and `COLONY_SAVE_FILE`
   change the config for one run. The play test with 0 workers uses them.

### World

6. **The grid.** The rows with an odd number are half a cell to the right. The distance
   between two cells that touch is 1. Thus "4 cells each second" is 4 units each second in
   all directions.
7. **The nest and the food.** The nest is in row 7 of the near bank (of 14), in column 30.
   The food is in the same column, in row 4 of the far bank. The camera shows the food from
   the nest.
8. **The end of the world.** There is no wall. A body cannot go off the grid. Outside of
   the grid the ground goes up and has no cell lines.
9. **Stones and grass** are only for the look. A body goes through them.

### Messages

10. **The position of a player.** The page moves the body of its player and sends the
    position 10 times each second. The server checks each position: the cell must be a bank
    cell or a locked body, and the distance must agree with the speed. If not, the server
    keeps the old position and sends it back. This is the simplest option that has no delay
    for the player. The server holds the truth.
11. **The position of a worker.** A worker goes from cell to cell. The server sends 2 bytes
    for each step: the number of the worker and the direction. The page moves the picture
    of the worker smoothly at 4 cells each second. Thus 1,000 workers need about 7 KB each
    second.
12. **Limits of the format.** A move has 13 bits for the number of the worker, thus the
    maximum is 8,191 workers. A player number has 16 bits. A later plan with more bodies
    must change the format, but only the file `lib/colony/protocol.ex` and the file
    `priv/static/js/state.js`.
13. **Scent in the messages.** The server sends a scent value only when a body changes it.
    The page subtracts 1 each second, as the server does.
14. **Join.** The snapshot goes out after the join, when the channel gets the ticks. The
    page keeps the ticks that come before the snapshot and uses the newer ones after it.

### Lock, support and fall

15. **Which cell.** A body can touch more than one cell where a lock is possible. The page
    selects the cell in the direction that the body looks. It shows that cell full and
    bright, the other possible cells with a yellow outline, and the cells where a lock is
    not possible with a red outline.
16. **"Its support will be more than 0."** The server calculates the support that the new
    body gets, with the lower cost of the bodies beside it. It does not use the old values
    only. A test compares this calculation with a full calculation.
17. **Fall.** All the bodies with support 0 or less fall at the same time. Then the server
    calculates again, and does this until no body falls.
18. **A free body on a body that falls** falls also. A worker starts again at the nest. A
    player gets a new body at the nest after 1 second, as after a lock.
19. **Low support shows.** A locked body with support 2 or less gets red and shakes. The
    lower the support, the more red. This tells a player why the bridge stops.

### Workers

I changed no number of sections 4.3 and 4.6. These are the points that the rules do not
decide.

20. **The order of the rules.** At each step a worker uses the first rule that applies:
    carry, go to food, bridge, go out, move at random.
21. **Where a bridge starts.** A worker starts a bridge only from a cell on the edge of the
    near bank that has scent. Thus the scent of a player tells the workers where to build.
22. **"Scent near"** is scent on a cell that touches the cell of the worker.
23. **"The end of the bridge"** is the end of the way that the worker follows: from its
    cell, always to a locked body in the next row. If a body can lock there, the worker
    goes there. If not, the worker locks beside the first body that it is on and that is
    alone in its row.
24. **The side.** A worker that locks beside a body takes the side that touches more
    locked bodies. The bridge then stays straight.
25. **Too far.** A worker with no scent near that is more than 6 cells from scent and from
    the nest goes home by the shortest way. Thus a worker that crosses a bridge and finds
    no food comes back. If the bridge of a player is far from the food, the player must put
    scent on the far bank.
26. **No way home.** A worker on the far bank with no bridge moves at random there and
    waits for a bridge.
27. **Rest.** A worker that moves at random stays where it is half of the time.
28. **Use of a locked body.** A free body that stands on a locked body uses it, as a body
    that goes on it. Thus a bridge does not let go below a player who waits.
29. **Let go.** A locked worker that lets go steps to a cell that touches it: a bank cell,
    or the locked body with the most support. If there is no such cell, it falls and starts
    again at the nest.
30. **Scent on a bridge.** A cell with a locked body can have scent. Workers follow it.
    The page shows scent only on the ground.

### Food

31. **The pile fills again.** 200 workers take the 500 units in about 1 minute. Then the
    world has no goal and the demo mode has nothing to show. Thus the pile becomes full
    again 60 seconds after it becomes empty. `food_refill_seconds: nil` stops this.
32. **A player does not carry food.** When a player touches the food for the first time,
    the page shows a message with the time from the load of the page.

### Save

33. **The file** is `priv/data/world.bin`: one Erlang term. Git does not track it.
34. **What is not in the file:** the free workers and the players. After a load, the locked
    workers are locked, the other workers start near the nest, and the time to let go
    starts again.
35. **Shutdown.** The server saves when it stops in the usual way (the signal `TERM`).
    Two times Ctrl+C stops the VM immediately, with no save. Then the world is as it was at
    the last save, 30 seconds ago or less.

### Player and page

36. **The name** is two words and a number, for example "Swift Fern 27". The server keeps
    letters, digits, spaces, "-" and "_", and 16 characters at most.
37. **The color** of a player is a bright color from a hash of the name. Workers are dark
    brown. A locked body of a player keeps the color.
38. **The stick** shows at the lower left. When the thumb touches the lower left part of
    the screen, the stick moves to the thumb.
39. **The mark of the player.** A white triangle is above the body of the player, and a
    white ring is below it. With 200 workers near, the body was not easy to find.
40. **The time of a lock** is the clock of the server in seconds. The page shows it as a
    local date and time.
41. **Fewer pixels.** The page uses 2 canvas pixels for each page pixel at most. If the
    picture is below 27 frames each second for 3 seconds, the page uses fewer pixels.
    `?scale=1` sets the number and stops the automatic change.
42. **Smooth edges.** A screen with 2 or more pixels for each page pixel gets no smooth
    edges from the graphics card. The picture is then faster, and such a screen does not
    need them. A phone has such a screen.
43. **Slow frames.** The body of the player moves with the real time. A slow frame does not
    make the body slow.

### Demo mode

44. **A demo client has no body.** While one or more demo clients are there, the server
    puts scent on the straight line from the nest to the gap. The front of the scent moves
    at the speed of a body. The world is the same world that the players see.
45. **The camera** goes from the nest to the middle of the gap in 14 seconds and turns
    slowly. For a video from an empty gap, use `mix colony.reset` first.

### Load test

46. **The clients** are real WebSocket connections from the same VM. Each one joins as a
    player and moves 10 times each second near the nest. One of three puts scent. The scent
    of the demo mode is on, thus the 1,000 workers build a bridge and carry food.
47. **The bytes** are all the bytes that a client gets after the handshake, with the
    WebSocket frames and the channel headers.

### Play test

48. **A script plays.** The scripts in `test/play/` open the page in Chromium. They use
    real touch events at 390 x 844 and real key events at 1280 x 800. They read the state
    of the page to decide where to go. They need Node.js and Playwright. They are not part
    of `mix test`.
49. **The player of the script** goes to the end of the bridge and locks in the next row.
    If that is not possible, it locks beside the body that is nearest to the end and alone
    in its row.

### TLA+ contracts

These decisions are from the work after the report: I added contracts in TLA+ and the
native TLA+ checker of accord.

50. **The package.** `accord` comes from the branch `feat/native-tla-checker` of
    `sntran/accord`. `mix.lock` has the commit. It is a package for development and tests
    only: the server that runs does not have it. It brings 8 other packages (pentiment,
    makeup, makeup_elixir, makeup_erlang, nimble_parsec, propcheck, proper, libgraph). All
    are Erlang or Elixir only.
51. **Two contracts.** `specs/Bridge.tla` has the lock rule, the support rule and the
    fall. `specs/Colony.tla` adds the free body of each player. `specs/README.md` tells
    what each one says.
52. **Half units.** The contracts use integers. A support or a cost in a contract is two
    times the number of `config/game.exs`.
53. **Small models.** The checker looks at all the states of a gap 2 cells wide and 3
    rows, with bank support 2.0. With these numbers a bridge one cell wide stops at 1 row
    and a bridge two cells wide crosses, as the numbers of the plan do at 7 and 12 rows.
    The model with the numbers of the plan is one cell wide. A gap 2 cells wide and 12
    rows has too many states for a check of all of them: a test follows one bridge there.
54. **The monitor is in the tests, not in the server.** A step of the monitor is an
    interpreter of TLA+. It takes some milliseconds. The server has 100 ms for a tick
    with 1,000 workers.
55. **A move in the contract is a move to a cell.** The contract says: a free body goes
    to its cell or to a cell that touches it. The real world has positions. The test
    moves a body from the center of a cell to the center of a cell.
56. **Rule change: a move cannot go across a cell.** The monitor found that the world
    accepted a move to a cell two rows away, across a cell where a body cannot be. The
    world looked only at the end of a move and at its length. A changed client could jump
    across a hole of one cell. Now a body can keep the movement for 1.5 cells, not 2.0,
    and the world looks at points along the straight way of each move. A point can be 0.2
    cells into a cell where a body cannot be: a body that goes around a corner between
    two messages does this.
57. **An event for the tests.** The world records the cells of the workers that let go.
    The clients do not get this event. The contract tests need it: the step `LetGo` of
    the contract has the set of these cells.
58. **Where a worker can lock.** `Bridge.tla` explores bridges that grow from the near
    bank: all the free bodies come from there. `Colony.tla` has no positions of workers,
    thus a worker can lock there into each cell that will have support.
59. **`mix colony.contracts`** calls the checker for each module. I do not use
    `mix accord.check` for this: its engine sets the deadlock check to "on" and does not
    read `CHECK_DEADLOCK FALSE` from the config file. A bridge of bodies of players only,
    with no cell where a lock is possible, has no next step. That is correct, not a fault.
60. **Slow checks.** `mix test` runs the checks that take seconds. The check of
    `Colony.tla` and of `BridgeWide.tla` take minutes: `mix test --include slow` or
    `mix colony.contracts --all`.

## Plan 0002: The players are the bridge

The rules of plan 0001 that this plan replaces are not in the code: workers that lock,
locked bodies that let go, the pile that fills again. The decisions 16 to 18, 20 to 31, 44,
45, 49, 52, 53, 57 and 58 above are history. They are true on the branch
`feat/0001-first-prototype`.

### Numbers that I changed

61. **A helper locks one time each 16 seconds, not each 4.** With 4 seconds, the 4 helpers
    of the demo mode completed the first bridge 7 seconds after the start. The plan wants
    15 to 45 seconds. `helper_lock_seconds` is 16. The helpers also lock in turn: with
    `n` helpers, one lock each `16 / n` seconds. Thus 4 helpers make one lock each 4
    seconds, and a person sees each body. The first bridge of the demo mode is complete
    after 23 to 27 seconds.
62. **The widths of the piles.** The first pile is across the narrowest place: 5 or 6
    rows. `pile_widths` has the widths of the next piles: 9, 12, 14 and 16. A pile goes to
    a column with that width, or with the nearest width that the river has.
63. **`food_touch`** is 2.0 cells (fault 3 of section 4.10). All the other numbers of
    section 4 are the numbers of the plan.

### The river

64. **How the river comes from the seed.** The width of each column is a sum of three
    sine waves, from 8 to 16 rows, with a valley to 5 rows near the nest. The world tries
    seeds until the river obeys these rules: the width changes by 2 rows or less from one
    column to the next, the narrowest place is 5 rows, and each width of `pile_widths` is
    there. A test checks the rivers of 40 seeds.
65. **The far bank is deeper than 14 rows where the river is narrow.** The grid has 14
    rows of far bank after the widest place. All the cells after the river are far bank.
66. **The page gets the width of each column** in the snapshot, with the seed. The page
    makes the ground, the bank and the water from these numbers.
67. **A new pile** is in a column that the old pile did not have. It is 8 columns or more
    from each complete bridge, if such a column exists. Of those columns, the world takes
    one at random from the columns with the best width.
68. **The loss of a pile** starts at the first lock after the pile appears. If no body
    locks, the pile loses nothing. If the loss makes the pile empty, the next pile appears
    and there is no record.
69. **The far bank is one piece of land.** After the first complete bridge, a body can
    walk along the far bank to each later pile, and scent leads the workers there. See
    the report: this is the largest risk for the design of the piles.

### The body of a worker

70. **"Nearest by steps on foot"** is a search from the locked body across the bank cells
    and the locked bodies. Thus a worker on the other bank with no bridge is never the
    next body.
71. **The reply to a lock** has the position of the new body. The page puts the body of
    the player there and moves the camera to it in about half a second. If the reply has
    no body, the camera goes slowly to the nest, and the new body is there after 3
    seconds. The page shows no sign for this wait: see the report.
72. **The number of a worker.** A worker that a player takes gives its number back. The
    next new worker uses it. Thus the numbers stay small in the messages.
73. **The limit of 200** is for the free workers. Locked bodies and the bodies of players
    do not count.
74. **Food for a worker.** The nest counts the food. Each 10 units make one worker. At
    the limit, the count stops at 10.
75. **The save file has the number of free workers, not their places.** After a load,
    the workers start near the nest.

### Workers

76. **The rules of a worker**, the first rule that applies: carry food to the nest, go to
    a pile that is 6 cells away or less, go along a bridge to the far bank, go out along
    scent, move at random near scent or near the nest.
77. **Workers wait at the end of a bridge** that is not complete, if that end is 6 cells
    or less from scent or from the nest. They are the next bodies of the builder. This is
    the use of scent in section 4.3.
78. **The way to the pile and the way across** are searches on the cells where a body can
    be. The first rule was "go to the cell that is nearer". With it, workers went from
    one cell to the other and back at a corner of a bridge, and no food went across.
79. **A worker keeps one locked body of its way.** The record needs it: the bridge of a
    record is the group of bodies that has this body.

### Support, lock and reach

80. **A lock is a full calculation** for the group of bodies that the new body touches.
    A new body changes the cost of all the bodies of its line. The calculation takes the
    highest support first (the method of Dijkstra), with integers.
81. **Nothing removes a body, thus no body falls in a game.** A new body never decreases
    a support: the contract `SupportOnlyGrows` shows this. The function that makes bodies
    fall is in `lib/colony/support.ex` for a later plan and has a test. The world does
    not call it.
82. **The page calculates the support also.** `priv/static/js/support.js` has the same
    rule with the same integers. The page needs it for the reach before a lock. The play
    test compares the supports of the page with the supports of the server.
83. **The reach marks.** A yellow mark is on each row that the bridge can get to. A large
    green mark on the far bank tells that the bridge gets across. If it does not, a small
    orange mark is on the first row that the bridge cannot get to. The orange mark is
    larger when the bridge almost gets there. A wave goes along the marks, away from the
    bridge. There are no words.
84. **A body with low support** is red and shakes, as in plan 0001. Low is 2 or less of
    the 8 of the bank.

### Helpers

85. **A helper is a player with no connection.** It uses the same functions for the move
    and the lock. Thus it obeys the same rules, and its lock gives it the body of a worker.
86. **Where a helper locks.** In the next row, into the cell nearest to the pile. If no
    lock is possible there, beside the body where the new reach is the longest.
87. **When the work is done.** A helper stops when a complete bridge is fewer than 8
    columns from the pile. Then it does the next item.
88. **Helpers show the way.** One time for each pile, a helper goes from the nest across
    the bridge to the pile and puts scent. Without this, the 30 workers did not find the
    later piles in the demo mode, and no food went across.
89. **The demo mode** makes 4 helpers while a demo client is there. They go away when the
    last demo client goes. Their locked bodies stay. The camera looks at a point between
    the helpers and the pile, and turns slowly.
90. **The look of a helper.** Grey, with a name label that has a line of dashes around it.
    In a record, the name of a helper is grey also.

### The look of a bridge

91. **A locked body** is flat and lower than a body that walks. A dark plate is below
    it. Each of its 6 legs goes to the edge of the cell if a body or the bank is in that
    direction. If not, the leg stays short. All the locked bodies look to the far bank.
    The color of the player stays on the body.

### Records

92. **The seconds of a record** go from the first lock after the pile appeared to the
    first food of that pile at the nest. With no lock for a pile, they go from the moment
    when the pile appeared.
93. **The rows** are the rows of the river that have a body of the bridge. The record has
    also the width of the river at the pile and the number of bodies.
94. **The record is complete** when its pile has 0 units and no worker carries food of
    that pile. The page shows "and more" after the food number before that.
95. **Who sees the record.** The server sends each record to all the clients. The page
    shows the card for 5 seconds only if the name of its player is in the record. The
    list has all the records.
96. **`mix colony.records`** prints the records of the save file as JSON. The play
    session uses it for the artifact.

### Messages and page

97. **A body on the edge of a cell.** The page sends positions with 3 decimals. The server
    accepts a position that is 0.004 cells or less into a cell where a body cannot be.
    Before this, the server refused small moves along the bank, and the body jumped back.
98. **After a lock, the page sends no move** before the reply comes. A move that was on
    its way would put the new body at the old place.
99. **The buttons use `pointerup`.** With one thumb on the stick, a browser does not make
    a `click` event for the second finger.
100. **Wrong data from a client** gets the reply "error". The channel continues (fault 2
     of section 4.10).
101. **The two numbers at the top** have signs that the page draws: a body for the free
     workers, and three grains for the food.

### The play session

102. **The workflow** has one job. It gets no secret, and its token can only read the
     repo. The actions have the full commit hash. The script gets `beam.com` and
     `cloudflared` from their releases and compares the SHA-256 of each file with the
     value in the script.
103. **The server runs with `MIX_ENV=prod`.** Thus the checker package is not there.
104. **If the tunnel stops**, the job fails. The artifact has the world file all the same.
105. **GitHub starts a workflow by hand only if its file is on the default branch.** The
     branch of this plan is not merged. Thus I could not start the workflow: see the
     report.

### Tests

106. **The script of the play test** obeys section 5.3: it pushes forward and taps "Lock"
     when the button is bright. If the button is not bright, it tries the two sides, then
     one step back. The left thumb stays on the stick. For the bridge across 12 rows, the
     script uses a place where the 3 columns on each side are 12 rows wide or more. At a
     place with a narrower column beside it, a bridge ends on that bank with fewer rows.
107. **The load test** has 8 helpers that build bridges to the piles. The workers carry
     food all the time. The clients move near the nest, and one of three puts scent.

### TLA+ contracts

108. **The integers of the contracts are the integers of the server**: 96 for the bank,
     and 12, 6, 4 and 3 for the costs. `Costs` and `River` are constants.
109. **No fall and no "let go" in the contracts.** A step can only add a body.
110. **15 and 23 rows.** A model with all the bridges two bodies wide has too many
     states. The contract uses this: more bodies never decrease a support. Thus the
     river with a body in each cell gives the highest support that a row can have. The
     checker looks at that one state.
111. **Workers are not in the contracts.** A worker changes no locked body. The contract
     of the player says only that a lock gives the body of a worker, or no body.
112. **The monitor test** has one helper and 5 workers in its world. The world tells the
     monitor three events: a helper locked, a body can lock again, and a player has a new
     body at the nest.

## Plan 0003: The crossing

These are the decisions that the plan does not make. The plan is
[`0003-the-crossing.md`](plans/0003-the-crossing.md).

### Numbers that I changed

113. **3 units of food make one worker, not 5.** With 5, a new player who locks fast gets
     to river 4 with 4 spare bodies. Then each lock uses the worker that the nest made a
     moment before, and the new body is far from the bridge. With 3, the same player gets
     to river 4 with 20 to 30 spare bodies and never waits. The plan permits this change.
114. **A player takes food at 0.75 cells from the center of a pile.** A body that walks
     on a cell beside a pile does not take food. With a larger distance, a player on the
     way to the next river took 10 units and lost them at the next lock.
115. **With no bridge, the workers wait 6 columns or less from the column of the pile, not
     3.** The first body of a bridge can lock 6 columns from the pile. With 3, the first
     lock of a bridge gave a body that was 5 cells away. The number is `start_columns`:
     the workers wait on the cells that touch an open cell.

### The world

116. **Each land after a river is 8 rows deep at the widest place of the river.** At a
     narrower place it is deeper. The world has 96 rows. Each river has a place with its
     least width and a place with its largest width.
117. **A position in a message has a step of 0.002 cells.** The world is longer than 64
     cells, and a position is 16 bits.
118. **Pile 1 loses units from the first tick of the world**, as the plan says: no body
     can walk to it. A server that waits one minute for its first player has a pile of
     240 units. See the report.
119. **A pile with 0 units stays.** No new pile comes from an empty pile.

### Open cells and locks

120. **The page gets the open cells from the server.** The server sends all the open
     cells each time a body locks. Thus the page and the server cannot have different
     rules. The page calculates no support. The marks of the reach of plan 0002 are
     gone: the open cells show where a lock helps.
121. **"Forward" is the row after the top row.** A cell of that row is open if it touches
     the bridge and a body there has support. Support from the far land counts. Thus the
     last body of a bridge is open as soon as the bridge is one row from the land.
122. **"Wider" compares the highest support of the top row** before the lock and after
     it. If the new body is in the top row, its support counts also.
123. **The colony builds across one river at a time.** River `k + 1` has no open cell
     before the crossing of river `k`: its pile is not there.
124. **Each worker is a spare body**, also a worker that carries food. The number at the
     top is the number of workers. A lock uses the nearest worker with no food. If all
     the workers carry food, it uses the nearest worker, and the player has the unit of
     food of that worker.
125. **A lock that the server refuses makes no error on the screen**: a second player got
     the cell, or the last spare body. The button is not bright after that.

### Workers

126. **One worker waits on each cell.** The workers that wait go as near to the crossing
     place as possible. The crossing place is each cell where a body can stand and lock
     into an open cell: the edge of the land before the first lock, then bodies of the
     bridge. Thus the workers make a line on the bridge and a crowd behind it, and a
     lock at each open cell finds a spare body near.
127. **"One of each three waits" is a count.** The world keeps the number of workers that
     wait at the number of workers divided by 3, to the next integer. A worker that
     starts to wait is the worker with no food that is nearest to the crossing place.
128. **A new pile calls workers.** Without a rule for this, the workers go to the nearest
     pile, and the first food of pile 4 comes only when piles 1 to 3 are empty: the
     world does not get complete. Thus:
     - At a crossing, all the workers that waited go across the bridge. The worker at
       the end of the line goes to the new pile. The others go to the next crossing
       place. After the last crossing, all of them go to the pile.
     - Until the first food of a pile is at the nest, 3 workers go to that pile or carry
       food from it. They are the workers with no food that are nearest to the pile. A
       worker that waits at the crossing place is called only if no other worker is
       there.
129. **A worker number is not used again in the tick of its lock.** A client then gets
     "worker gone" and "worker set" of one number in two messages.

### Food and records

130. **The record of a bridge is made at the crossing.** It has the bodies of each name
     in that bridge, the seconds from the first lock of the bridge to the crossing, the
     units of the pile at the crossing, and the width of the river in the widest column
     of the bridge.
131. **The food of a player counts in the record of the bridge that the colony builds at
     that time.** Food after the last crossing counts in the last record. The story has
     all the food of each player.
132. **A player puts food into the nest at 1.5 cells from the nest.**

### Helpers

133. **The helpers lock in turn.** After its lock, a helper waits until the other helpers
     had time for theirs. A helper takes food only when it goes for food.

### The page

134. **The arrow shows the way on foot**, not the straight line: it points along the
     land and the bridges to its target. The order of its rules is the order of the
     plan: an open cell if the colony has a spare body, then the nest if I carry food,
     then a pile if the colony has no spare body.
135. **The way of the arrow does not go across a pile.**
136. **The body goes around a corner.** If the push of the stick is blocked by water, and
     the player pushes in the direction of the target of the arrow, the body goes along
     the way on foot for half a second. Without this, a body on a side body of a wide
     row cannot get to the open cells with a push "at what I see".
137. **A client that only looks has no body**: the demo mode and the story.
138. **The water is 0.3 cells below the land**, not at the bottom of a deep gap. The
     locked bodies are at the level of the land, a small distance above the water.

### Save

139. **A save file of an older version gets the name `world.bin.v2`** (the number is its
     version). The server then starts a new world.

### Tests

140. **The script of the new player** is `test/play/newplayer.mjs`. "The body did not
     move" is: the place of the body in the world changed less than 0.03 cells in 0.1
     seconds. While the right thumb taps, the left thumb stays where it is.
141. **The 20 clients with no browser use the code of the page** for the world, the body
     and the arrow, and the same script. They calculate what a person sees on a screen
     of 390 x 844 from the camera of a player.
142. **The table of section 4.5.** "Best" takes the open cell that gives the highest
     support of the top row. My "Random" row is not the row of the plan: the highest of
     25 random runs changes with the random numbers. In 3,000 runs at width 10, 13
     bodies came 2,959 times and 14 bodies 41 times.

### TLA+ contracts

143. **`Bridge.tla` has one river.** The rule for each river of the game is the same. A
     test makes the contract of river 1 and of river 2 of the real world.
144. **Two models of a bridge.** `Bridge` and `BridgeWide` let a body lock into each cell
     where it has support: they check the support rule in all the structures.
     `BridgeOpen` permits only locks into open cells: it checks the rules of the open
     cells.
145. **`BridgeNineRows` has the numbers of the plan**: a river of 9 rows needs 10 bodies,
     and no bridge stops before the far land. This check needs 80 seconds or more.
146. **The contract has the number of spare bodies, not the workers.** A lock subtracts
     one. The nest adds one. The contract permits each number of workers at the start.

### The moment of a lock and of a crossing

147. **The order of a lock on the page.** The note plays and the phone shakes when the
     reply of the server comes. The light starts at the same time and flies for 0.4
     seconds. The locked body goes down when the next message of the server has the lock:
     0.1 seconds later or less. The ring on the water starts when the body is down.
148. **The new body has the color of a worker while the light flies.** When the light
     gets to it, it gets the color of the player and is large for a moment. The mark
     above the body shows again at that time.
149. **Each player sees the light of each lock**: the light of an other player flies to
     the new body of that player, in the color of that player.
150. **The camera shows the full bridge** only to a player who has a body in that bridge
     or who is 40 cells or less from it. The other players get the record card
     immediately. A change of the stick stops the camera after the first 0.3 seconds:
     at the lock, the thumb is on the stick.
151. **The record card shows after the camera**, for 6 seconds. The light and the number
     of the next pile appear 3.4 seconds after the crossing.

### Sound

152. **The keys of the rivers** are G, D, B flat and G one octave lower: a longer river
     has a lower key, thus the note of its last row is not too high. The scale is 0, 2,
     4, 7 and 9 half tones. Row 1 is the first note, row 6 is one octave higher.
153. **The limit is 8 lock notes each second.** The note of my own lock always plays. A
     lock far away is quiet. The sounds of the nest play only near the nest, 4 each
     second at most.
154. **The page counts the notes** in `window.colony.sound.counts`. A test reads them.
155. **The sound is on at the start.** The button keeps its state on the device.

### The look

156. **The seasons are colors**: the ground, the grass, the stones, the fog and the
     light. The fog and the light change across each river. Spring has flowers, summer
     has tall grass, winter has not much grass.
157. **A worker that waits** looks to the pile across the river, moves its legs, and
     moves a little to the front and back.
158. **The page uses fewer pixels in steps**: 0.8 times at each step, down to 0.75
     canvas pixels for each page pixel.

### The story

159. **The time of the story** is 0.3 seconds for each lock: 20 seconds or more, 40
     seconds or less. The bodies appear at the same rate. The free bodies do not show
     while the story plays.
160. **The first tap on the cross goes to the end of the story.** The second tap closes
     it. The end shows the world from above, the names, and the record of each bridge:
     the list of the records of plan 0002 is here now.
161. **The page shows the story one time when the world gets complete** while the page
     is open, 5 seconds after the first food of the last pile. A page that opens a
     complete world does not start the story: the button does.
162. **The picture** is the world from above with 2 canvas pixels for each page pixel,
     and a part below it with the numbers of the world and the names. The date is the
     date of the first tick of the world. If the browser can share a file, the button
     opens the share function. If not, it saves the file.
163. **A new name** goes to the server in the message "name". The bodies that the player
     locked before keep the old name.

### The play session

164. **The workflow file is on `main` and on the branch.** The file on `main` gets the
     branch of its input and runs `scripts/play_session.sh` of that branch. It makes
     sure that the branch has `mix.exs` and the script.

## Plan 0004: The road north

### Numbers

165. **The factor of the size of a pile is 1.2, not 1.5** (section 4.3). With 1.5, the
     slow player of play test 1 had 70 and 87 spare bodies at the crossing of river 5
     (seeds 2027 and 11): more than 60. I tried two changes with the slow script and no
     browser, for 3 seeds. With 4 carriers for each crossing, seed 11 still had 69. With
     the factor 1.2, the seeds had 38, 39 and 27, and river 5 came at the same time. The
     other three numbers stay: 12 carriers at the start, 8 more at each crossing, and 5
     units for one spare body.
166. **The table of the open cells** uses the seeds 1 to 200 and the start columns 24 to
     36 of a river with the same width in all its columns. `mix colony.table` makes it
     again. The normal tests make the table with 25 runs. The test with 200 runs has the
     tag `slow`. A river narrower than 5 rows (only in tests) uses its width for `B` and
     `R`: a straight line is the best bridge there.
167. **The sizes of the piles are whole units**: `round(5 × 1.2 × R)` and
     `round(5 × 1.1 × B)`. Pile 1 is 114 units with 88 at the least. Pile 6 and each pile
     after it are 600 units with 517 at the least.

### Workers

168. **The look of the two kinds.** A carrier is 0.78 times the size of the body of a
     player and almost black. A spare body is the size of the body of a player and red
     brown. A carrier with food has a yellow piece in front of its head, and a carrier
     with an egg has a white egg.
169. **The eggs.** At a crossing, the 8 new carriers come out of the new nest and go for
     food at once. Each older carrier with no food goes to the old nest for an egg and
     brings it to the new nest. A carrier with food brings it to the new nest first.
170. **The crowd at the crossing place spreads.** A spare body that cannot go ahead goes
     to a free cell beside it that has a free cell in front of it. Without this rule, all
     the spare bodies stood in one line behind the first body.
171. **The way to the crossing place goes 30 steps past the nest.** A spare body that is
     farther away walks to the nest first. Thus a lock in a long world does not make a
     map of all the world.
172. **A carrier goes to the pile with food that is nearest to the carrier**, not to the
     nest. After a crossing, carriers can be on long trips to old piles. Automatic test 1
     thus checks that the time with no food is not longer than one trip to the farthest
     pile with food and 5 seconds.

### The nest

173. **The cell of the new nest** is 3 rows south of the body of the bridge with the lowest
     lock number, in its column. If that cell has a pile, the nest is on the nearest free
     land cell. The row is 0 or more.
174. **An old nest** is a low ring of earth with an empty hole, and the number of its land
     as a label.

### Piles

175. **The column of a pile comes from the seed and the number of the pile** (a hash), not
     from the random state of the world. One seed gives the same piles each time, and
     automatic test 7 checks the piles of 20 rivers from the grid only.
176. **A way on foot does not go across the cell of a pile.** The guide of the page and
     of the server use the same rule.

### The world stops

177. **A helper is not a player.** With only helpers in the world, the server makes no
     tick. A page that only looks is not a player.
178. **Each save has its own temporary file.** Before, the save when the last player goes
     and the save at the stop used the same file, and one of them failed.

### The guide

179. **The nearest target** is the target with the fewest steps on foot from the body.
     With the same number of steps, the target nearer in a straight line comes first,
     then the cell with the lower number. The page and the server have the same rule. A
     test compares them for 225 places of a body.
180. **The nest rule needs a way on foot to the nest.** The pile rule needs a pile on a
     land that the colony crossed to.
181. **"Players" in the rule "share the work"** are the players and the helpers in the
     world.
182. **The button "wait"** shows when no rule of the guide applies and no other state of
     the button applies. With no spare body, the button shows the body sign with 0: it
     is first in the table of section 4.7.
183. **The mark** is two rings in my color on the target. They turn, and they get larger
     and smaller. The arrow at the edge points along the way on foot, not in a straight
     line to the target.
184. **The gain of an open cell.** A cell ahead has the gain 0. In the "wider" phase,
     the server sends the increase of the highest support of the top row. The page makes
     the cells with the largest gain bright. When all the cells are ahead, all are bright.

### Messages

185. **A cell and a position along the world are u32** in all the messages. A position
     is `(value + 1) × 500`. The test makes a world of 32 rivers (more than 1,000 rows).
186. **A tick sends only the changes**: the supports that changed and the piles that
     changed. Section 15 of a tick sends the new rivers when the grid grows.
187. **The secret number** is 32 hexadecimal characters from `crypto.getRandomValues`, in
     local storage. The server keeps only its SHA-256. A join with no number makes a new
     person. The server accepts 16 to 64 letters and digits.

### The world with no end

188. **The grid grows at each crossing**: the server makes the grid again with the
     rivers as far as two rivers after the newest pile. The cells of the old grid do not
     change. For 23 rivers this takes about 130 ms, one time at a crossing.
189. **The page makes the world in parts of 24 rows.** It draws the parts that the camera
     sees before the end of the fog. The grass and the stones of a part come from the
     seed and the number of the part. When the grid grows, the page makes the new parts
     and the part at the old north end again.
190. **The seasons.** Land 0 and land 1 are spring, then summer, autumn and winter, and
     then spring again. The fog and the light change across each river.
191. **The end of the story** shows the full world above the list of the names. The
     picture of a long world has parts, from the north to the south, each with the full
     width of the world. A long picture has fewer pixels: about 6,000 in its length, but
     not less than one canvas pixel for each page pixel. Thus a very long world makes a
     longer picture: 390 x 7,268 pixels for 35 crossings.
192. **The names in the picture** are in two columns only when each name and its numbers
     fit. If not, they are in one column. The list on the screen has one column.
193. **The story button flashes 7 times** after a crossing.
194. **The demo page** shows the colony from the nest to the next river, not from land 0.

### My name

195. **A tap on my name opens the panel.** Before, a tap gave a new name at once. The
     button with two arrows in the panel gives the new name. The panel asks the server
     for its numbers each 2 seconds while it is open.

### The play session

196. **The input `workers` of the workflow is not used.** The config has the carriers and
     the spare bodies. The plan permits only one change on `main`, thus the input stays
     in the workflow file.
197. **The session with no player** does not tick: the artifact of a session with no
     player has a world with no lock.

### Tests

198. **The contract has one river.** The world now gets the next river at the crossing.
     Thus the monitor test stops at the crossing, and the test world of the contract
     takes the helpers away there.
199. **The world of the load test** comes from fast locks into random open cells, with no
     walk, until the colony crossed 20 rivers and has 2,000 locked bodies. With random
     cells the bridges are narrow: the world has 25 crossings when it gets to 2,000
     bodies.
200. **The fast clients of play test 2 have no browser.** They use the code of the page
     (the world, the guide, the button) and the script of the new player. The time with
     no guide and no bright button counts from 6.5 seconds after the join.
201. **Play test 6 compares the frame time with the same picture.** The young world has
     22 workers near the nest, and the long world 350, with bridges near the nest. The test
     thus measures the two worlds also with no body drawn: only the ground, the water, the
     grass and the stones. The target "the frame time does not increase" uses this measure.
     The report also gives the frame time with the bodies.
202. **Play test 5 compares the story with no walks.** The walks on the bodies are a live
     number, and the two pages ask for the story at two moments.
203. **The screenshots of lands 5 to 8 and of a story of 10 rivers** use a world from
     `scripts/make_long_world.exs`: 6 players lock fast, with no walk. The other
     screenshots come from play.

## Plan 0005: Fair food and safe names

### Food only on purpose

204. **A body stands on a pile** when it stays 0.75 cells or less from the center of the
     pile (the distance of a touch). It takes food after 1 second (`stand_seconds`, 10
     ticks). A body that goes out of that distance starts again at 0.
205. **The guide case.** At the tick when the body touches a pile, the server makes the
     guide of the player with the rules of `Colony.Guide`. If the guide shows that pile,
     the body takes food at once. The page can show an other target for one moment, when
     the number of spare bodies changes: then the body takes food also.
206. **The ring** is white on a dark track, as the ring of the button of a body that rests.
     It shows only while the guide does not show the pile: with the guide on the pile, the
     body takes food at once.
207. **The way of the guide goes across piles now.** Decision 176 is not true any more: a
     body that walks across a pile takes nothing, thus the way does not go around it.
208. **A helper in rule 4 goes to the nest** and waits there.

### Rule 4

209. **Rule 4 shows the nest** with a mark and the arrow, as rule 1. The guide has the
     flag `wait`. The button shows "wait" for rule 4 only when the colony has a spare
     body. With no spare body, the button shows the body sign with 0: it is first in the
     table of plan 0004, section 4.7.

### Names

210. **The lists of words** are in `lib/colony/names.ex`: 24 words, 20 words and the
     numbers 10 to 99, thus 43,200 names. A new name comes from the random state of the
     world. After 200 names that other persons have, the server takes the first free name
     in the order of the lists.
211. **`World.join` has no name.** The channel does not read a name from the join.
212. **The message `name` asks for a new name only with no data** (an empty map). Each
     other message gets "error": text, a number, or no map. The reply has the new name.
     A second message in less than 2 seconds (`rename_seconds`) gets "error". The time of
     the last new name of a person is not in the save file.
213. **At a load, a name that the lists cannot make** gets a new random name. The bodies,
     the records and the story of the person get it.
214. **The page keeps only the secret number.** It removes the name that an older page
     kept in local storage.
215. **The first message has two numbers more**: the distance of a touch and the ticks to
     stand on a pile. The page uses them for the ring.

### The story of a long world

216. **The story shows the known world**: from land 0 to the north end of the newest land,
     the land of the pile across the river of the next bridge. The rivers after it do not
     show.
217. **The end view** has the width of the world (60 columns and 3 more) on the width of
     the screen. The view is between the buttons at the top (64 pixels) and the top of the
     list of the names. A finger moves the view by the same distance as the finger. The
     wheel of a mouse also moves it.
218. **The strip** is 20 pixels wide at the right edge, from the buttons to the list. It
     has the lands in the colors of their seasons, the water, the bridges in light yellow,
     and the nest as a dark dot. A white frame shows the view. A tap or a finger on the
     strip moves the middle of the view there.
219. **Labels that cover each other.** A label of a pile or of an old nest does not show
     if it covers a label that is there already in the same frame.
220. **The picture is a JPEG file.** A PNG file of the grass and the water is too large:
     5.4 MB in plan 0004. The quality is 0.9, and 0.8 to 0.5 if the file is larger than
     3 MB. The picture has 2 canvas pixels for each page pixel, or fewer for 4,096 pixels
     in its length. If all the world does not fit with 1 canvas pixel for each page pixel
     or more, the picture shows the newest 8 lands, with the strip of all the world at its
     right side over the picture.

### Tests

221. **The function `freeze` of the page for the tests** also holds the ticks of the
     server and the clock of the ring until the screenshot is made.
222. **Play test 1 counts the food from the page**: the body gets food, and in the step
     before, the guide of the page did not show a pile.
223. **The player who wants to carry food** walks with the way on foot of the page to the
     nearest pile, not with the guide, and stands there. The new player script does not
     do this: it follows the guide.
224. **The script that makes a long world** is `scripts/make_long_world.exs`. A `.exs` file
     in `test/` that is not a test gives a warning in `mix test`.

## Plan 0006: No body is held, and workers that flock

### The body goes around

225. **A held body.** The stick pushes in one direction (the dot product with the first
     push of the time is 0.9 or more) for 0.6 seconds, and the body went less than a
     quarter of the distance of its speed in that time (0.6 cells). Then `around()` runs,
     also when a slide moved the body, and the body goes along the way for 0.5 seconds.
     The page counts these times (`helds`) for the tests.
226. **`around()` tries three points:** the aim of the route, the center of the next cell
     of the way, and the center of the cell of the body. For each point it tries the
     direction to the point and 4 directions near it (0.3 and 0.6 radians to each side),
     as before. The routes of `guide.js` give the center of the first cell of the way
     (`nextX`, `nextZ`). The server does not change.
227. **The automatic tests of a held body** run the code of the page in Node.js
     (`test/js/held.mjs`) on small worlds that the test makes by hand: a river of 10 rows,
     a bridge, a locked cell beside the bridge with water on three sides, and a pocket
     between the bank and the bridge. The stick pushes at the mark of the guide, as the
     script of the new player does. With the code of plan 0005, 29 of the 72 places do not
     get to the open cell in 10 seconds. With the new code, all get there in 2.2 seconds
     or less.

### The tests of a held body and of the food

228. **The time with no lock while the stick pushes.** The dead screen test, the slow test
     and `crowd.mjs` count the time with no lock while the colony has 5 spare bodies or
     more and the stick pushes. The time starts again when the stick does not push, when
     the colony has fewer than 5 spare bodies, or at a lock. The tests write the position
     of the body at the start of the longest such time.
229. **The reasons of the food takes.** The server writes one line for each food take of a
     player: `food take: tick T, player P, reason guide|stand, spare S`. The play tests
     count the reasons in the log of the server.
230. **The slow test with fast clients.** With `FAST=N`, the slow test also runs N fast
     clients with no browser in the same world (play tests 3 and 4).

### Small things

231. **The button of a new name** is dim (opacity 0.35) after a tap, and a tap on it does
     nothing, for the time `wait` of the reply of the server: `rename_seconds`, 2 seconds.
232. **The strip of the story** is in a canvas of 44 pixels wide. The strip that a person
     sees is 14 pixels wide at the right side of that canvas. A tap in the 44 pixels moves
     the view.

### The workers that flock (a trial)

233. **The library.** `boids` at the commit `f9cabbc5774f6e04d472a498b4fea6ee684aa935`.
     When the work started, the head of `main` was `58fd763`. Later the history of `main`
     was written again, and `58fd763` is on no branch now: a new clone cannot get it, and
     the first play session stopped there. `f9cabbc` is the same merge (pull request 27)
     in the new history, with the same tree (`1d910b1`): the code is the same. It is Erlang
     code only, and it needs Erlang/OTP 29: beam.com of the project has it. I did not need
     a change of the library.
234. **The window of the grid** is from an even row R0 to 6 rows above the north bank of
     the river that the colony builds across. R0 is 8 rows below the lowest of: the nest,
     the piles with food that a body can walk to from the nest, and the newest old nest
     (also when no carrier goes for an egg: thus the window changes only at a crossing).
     R0 is 0 or more, and the window has 148 rows at the most (a position along the rows
     is 2 bytes). The north bank, not the crossing place: the crossing place moves at
     each lock, and the north bank does not.
235. **A lock** sets the cost of the new locked cells to 1, and of the cells that are not
     locked now to "blocked". Then the boids get the new grid and a new field of the
     crossing place. The other fields stay: until the crossing, a body of the bridge is on
     no way between two places of the land. At a crossing, the window and all the fields
     are new.
236. **The goal of the crossing place** is the cells where a body can stand and lock: the
     cells beside the open cells, as the map `front` of the workers that move one cell at
     a time. The goal of the nest, of a pile and of the old nest is the cell and the open
     cells beside it.
237. **The perception** of a boid is 1.5 cells (`boids_perception`), and the cells of the
     boids world are 1.5 cells. The plan has no perception. With the default of the
     library (10 cells), `dodge` sees boids 2.5 cells away, and on the save of seed 2027
     the carriers brought half of the food (37, against 72 with 1.5).
238. **A worker with no goal** (a carrier with no pile that it can walk to, a spare body
     with no open cell): `flow` to the nest (1.0), `wander` (0.5), `separation` (2.0,
     radius 0.45) and `walls` (1.0). The plan has no rules for such a worker.
239. **The groups.** A carrier that goes to pile N is in the group `{pile, N}`, and the
     others of `dodge` are `[nest]`. A carrier that goes to the nest with food or an egg
     is in the group `nest`, and the others are all the piles and the old nest. A carrier
     that goes to the old nest is in the group `old_nest`, with the others `[nest]`. A
     spare body is in the group `spare`.
240. **The order in a tick:** the boids make their step, then each carrier at its goal does
     its work (it takes food, gives food, takes or gives an egg), then a worker whose goal
     changed gets its new rules for the next step. The goal comes from the rules of
     `Colony.Workers`: the nearest pile by steps on foot from the cell of the worker.
241. **A new worker** gets a position 0.05 to 0.25 cells from the center of its cell, from
     the seed and its number. Thus two new workers of the nest do not have one position.
242. **A lock uses the spare body nearest to the center of the open cell** by the distance
     of its position. The player gets the body at the position of the spare body, with the
     step 1/500 of the messages. If that point is not on a cell where a body can be, the
     player gets the center of the cell of the spare body.
243. **The save** has `positions`: `{id, kind, carry, mode, x, z}` for each worker. The
     version stays 5, and a save with no positions loads as before. A load uses the
     positions only when the world flocks and the numbers of the workers of the save are
     the numbers of the positions (the load test changes the numbers). A save of a flock
     loads into a world of cells, and back.
244. **The messages.** Section 16 has the first row R0 of the window (u32), and section 17
     the workers that moved: id u16, x u16, z u16. z is `(z - R0 * sqrt(3) / 2 + 1) * 500`.
     The snapshot has the positions of all the workers. The page draws a worker from the
     place where it is on the screen to its new position, in the time of one tick.
245. **The contracts.** `specs/Colony.tla` does not have the places of the workers: after a
     lock, it permits each cell that a free body can get to on foot from the locked body.
     A boid is only on cells where a body can be (the hard limit of the grid), and the grid
     has only the land and the locked bodies of the window. Thus the cell of the position
     of the spare body obeys the contract, and no rule of a contract changes. The monitor
     runs two more seeds with workers that flock.
246. **The speed.** With the rules of the plan and the largest speed of 4 cells each second,
     the carriers brought half of the food of the workers that move one cell at a time: on
     saves of 3 crossings with 36 carriers, 72 of 144, 72 of 144 and 66 of 108 in 60
     seconds (seeds 2027, 11 and 42). The rule `flow` gives the wanted velocity minus the
     velocity: a boid gets near its largest speed in about 1 second, and it is slower at
     each turn and at each goal. A single carrier went at 2.9 cells each second on average.
     The `separation` of radius 0.35 takes 30 % more in a crowd: with only `flow` and
     `walls`, 108 of 144. A sweep of the largest speed (4 to 12) and of the arrival (0 to
     3 cells): **12 cells each second and the arrival 0** (in a cell of the goal) gave 137
     of 144, 143 of 144 and 107 of 108. The mean speed of the carriers is then 3.2 to 4.8
     cells each second. An arrival of 3 cells gives food to a carrier 3 cells from the
     pile, and a person sees that: I did not use it.
247. **The numbers of the flock in the log.** Each 10 seconds, the server writes the steps,
     the positions in water, the longest time that a carrier with a goal stood still, the
     moves of the carriers on a bridge of one body (north and south), and the food. A
     position is in water when its cell is not land and not a locked body. A bridge of one
     body is a locked cell that is the only locked cell in its row of its river.
248. **The load test** makes its long world with workers that move one cell at a time:
     only the save of that world is used.
249. **"The body is never held"** (section 8, item 1) is measured directly: the longest
     time that the stick pushes while the guide shows an open cell or a pile, and the body
     stays less than 0.5 cells from one point. The target of the dead screen test is less
     than 3 seconds. When the guide shows the nest (rule 4), the body waits at the nest: the
     mark is on the body, and the script pushes a little to it in each step. That is not a
     held body, and the measure does not count it. The first runs of the measure counted it:
     3.5 to 5 seconds at the center of the nest.
250. **The trace of the slow test.** With `TRACE=1`, the slow test prints one line each
     second about the slow player: the position, the cell, the target of the guide, the
     button, the open cells, the spare bodies and the locks. It also prints the food takes
     of the slow player from the log of the server. The script does not change.
251. **Two play tests at one time.** A test uses the port of `PORT`, and its save file is
     `tmp/play-world-PORT.bin`. Thus two tests can run on two ports.

## Plan 0007: Ready for the stores

### A fair open cell and the crossing

252. **The tie rule of a claim.** Of the players whose guide shows the same open cell, the
     claim goes to the player with the fewest steps on foot. Of two players with the same
     steps, the player that has the claim keeps it. Then the player nearer in a straight
     line gets it, then the lower player number. Thus a claim does not jump between two
     players in each tick.
253. **When the server makes the claims.** At the end of each tick, after the moves. The
     guide of each player uses the claims of the tick before, as the guide of the page
     does: the page gets the claims in the message of the same tick (section 18 of the
     protocol). A guide does not show a cell that another player claimed while a free open
     cell is there. With no free open cell, it shows a claimed cell, as before.
254. **The end of a claim after 8 seconds.** The claim ends, and the same player does not
     get the same cell again while its guide shows that cell. When its guide shows
     another thing, the player can get the cell again. Without this, a player that stands
     still keeps the cell for all time: each 8 seconds it gets a new claim.
255. **The claims and the contracts.** A claim changes only what the guide shows. Each
     body can still lock into each open cell ("locks stay open to all"). The contracts in
     `specs/` have no guide: thus no contract changes. `test/claims_test.exs` and
     `test/guide_test.exs` test the claims.
256. **The cost of the claims.** The server searches the guide of each player for the
     claims. A search on foot from the nest to the bank of the long world of the load test
     visits about 950 cells, in about 0.9 ms. The first version searched for each player in
     each tick: the median tick of the load test was 21.9 ms (1.04 ms in plan 0006). Now:
     - The server keeps the last answer of the guide of each player, with the things that
       change it: the cell of the body, the load, the last act, the claims of the other
       players, the locks, the stage and the spare bodies. With no change, it does not
       search again.
     - The claims of the other players change the guide only while an open cell has no
       claim of another player. When each open cell has such a claim, they are not in the
       key. In the load test, 18 to 20 of the 20 open cells had a claim: with them in the
       key, each change of one claim made all the players search again.
     - In one tick, the server makes `claim_searches` (6) searches or fewer. A player with
       no answer, a player that carries food, and a player whose open cell is not open now
       search first. The others search in their turn, the oldest answer first. An answer is
       0.5 seconds old or less with 28 players. Thus a lock does not make 28 searches in one
       tick.
     The result is in the report (section 5.2).
257. **The ring of a claim.** The page draws a thin ring in the color of the player on each
     open cell that another player claims. It draws no ring on my own claim: the mark of
     the guide is on that cell.
258. **The time after a crossing.** `crossing_seconds: 3` in `config/game.exs`. The hello
     message gives it to the page, and the camera of the page shows the full bridge for
     that time. During that time the server does not count the stand of a body on a pile.
     The count starts again at the end of that time: a body that stays on the pile takes
     food after 1 more second.
259. **The log of the crossings.** The server writes one line for each crossing
     (`crossing: tick T, river K`). The slow play test compares the ticks of the "stand"
     takes with it.

### The connection

260. **The time with no tick** counts from the last message of the server. A page that only
     looks (the title screen) gets ticks only while a person plays: for it, only the state
     of the socket counts. "Try again" loads the page again.
261. **The version.** `priv/static/js/version.js` has the name, the version and the version
     of the protocol (`PROTOCOL`, now 7). The server reads the same file at compile time.
     A join with another version, or with no version, gets the answer `update`.
262. **A full world.** `max_players` counts persons with a body. A page that only looks (the
     title screen) can always join. A tap on "Play" in a full world shows "The world is
     full".
263. **The limit of the joins** counts the joins that the server accepts, also the joins to
     look, in a window of 60 seconds. A refused join does not count. The address is the
     address of the connection; behind the tunnel (a connection from the machine itself),
     it is the first address of `X-Forwarded-For`. Over the limit, the page shows "Too many
     joins from this network. Try again in a minute.": the plan gives no words for it.
264. **The origin of the WebSocket.** The apps connect from `https://localhost` (Android) and
     `capacitor://localhost` (iOS): the server does not check the origin
     (`check_origin: false`). The game has no login, thus no other page can act for a
     person.

### The title screen and the words

265. **The words.** All the words of the page are in `priv/static/js/words.js`: the title
     screen, the screens of the connection, "About" and "Forget me". The screen of the game
     still has only signs, numbers and names. I changed CONTRIBUTING.md for this.
266. **"Play as NAME".** The page keeps the last name that the server gave
     (`colony.lastName` in the storage of the browser). The server can give another name
     after a "Forget me" or a new world: then the next title shows the new name.
267. **The credits** say that all the ants, the lands and the sounds come from code, and
     name Elixir, Phoenix and WebGL.

### The server that is always on

268. **The release and beam.com.** The script `bin/colony start` of `mix release` runs
     `elixir` with a boot file, and beam.com does not start the release that way. The
     release has its own script `bin/server` (`rel/overlays/bin/server`): it runs beam.com
     as `erl` with the boot file, the config and `vm.args` of the release. The release has
     no ERTS (`include_erts: false`): the install script gets beam.com.
269. **The world file** is written each 30 seconds (as before) and when the server stops.
     The plan asks for each minute: 30 seconds is more often.
270. **The copies.** The server makes a copy when the last copy is older than
     `copy_seconds` (3,600), and at the start when there is no copy. A copy of an hour has
     the name of its hour in UTC. The copy of a day is the last copy of the hours of that
     day. The server deletes the copies of the hours after 7 days and the copies of the
     days after 90 days, by the date in the name. Each copy has a `.json` file with the
     records and the story (the same as `mix colony.records`). The server writes each file
     to a temporary name first, then renames it.
271. **`GET /health`** answers 200 with the version, the tick, the persons and the time of
     the last copy, or 503 when the world process does not answer.
272. **The logs keep the addresses for 14 days.** The install script sets
     `MaxRetentionSec=14day` for journald. The server logs the address of each join.
273. **The test machine.** The machine of the tests has cgroup version 1. The systemd of
     Debian 13 does not start on it in a container. Thus I tested the install script on
     Debian 12 in Docker. An LXC container of Proxmox has cgroup version 2: Debian 12 and
     13 are both correct there.
274. **The address of a test build** of the apps: `http://10.0.2.2:4000` (the machine of
     the Android emulator) and `http://localhost:4000` (the iOS simulator). Only a test
     build permits a connection with no TLS (`cleartext` and `allowMixedContent`).

### Privacy

275. **"Forget me"** gives all the bodies of the person a new random name in the world, the
     records and the story, and deletes the secret number from the world. The server
     writes the world file at once. The page deletes its secret number and its last name,
     and loads again as a new person. The copies from before keep the old name until the
     server deletes them.
276. **The privacy text** is one static file, `priv/static/privacy.html`, with no script.
     The server sends it at `/privacy`. The apps have the same file. The contact email is
     a placeholder (`privacy@example.com`) until the owner gives the address.

### The web app and the apps

277. **The icons.** `priv/static/icon.svg` is the one picture of the game: text with
     rectangles, polygons, circles and ellipses. `Colony.Icon` (Elixir, no NIF) draws it
     into PNG files of each size: the web icons at request time, and the pictures of the
     stores and of the native projects with `mix colony.icons`. The repository has no PNG
     file of an icon. The PNG files have no alpha: the App Store refuses an icon with
     alpha.
278. **The service worker** gets each file of the page from the network first, and keeps a
     copy. With no network, it gives the copy. It does not touch the socket: the ticks and
     the messages never go through it. A page with no network shows "No network.".
279. **The native projects are not in the repository.** `app/` has the package of
     Capacitor, its config and `prepare.mjs`. Each run of a workflow makes the projects
     with `npx cap add`, then `prepare.mjs native` and `mix colony.icons --native` change
     them: the version, the build number, the color and the pictures of the icon. Thus the
     repository has no generated files, and the projects are always those of the current
     Capacitor.
280. **The SHA-256 of Gradle.** The wrapper of the Android project gets Gradle from the
     network. `prepare.mjs` writes its SHA-256 (`distributionSha256Sum`) into the wrapper,
     as CONTRIBUTING.md asks.
281. **The app ID** is `com.sntran.colony`, in `app/app.config.json`.
282. **No network.** The page asks the Network plugin of Capacitor, or the browser
     (`navigator.onLine`). That is only a hint: the Android emulator says "no network" at
     each start while the socket is open. The first build of the app showed "No network",
     loaded the page again when the plugin said "connected", and did that again and again.
     Now the page shows "No network" only when the messages stop and the phone says that it
     has no network. It does not load again: the socket connects again by itself each
     second, and the sign or the screen goes. Before the first connection, the screen "The
     game server does not answer" shows after 5 seconds, not at the first error. The
     simulator of iOS cannot turn its network off: its third screenshot is "The game server
     does not answer", after the workflow stops the server for 36 seconds.
283. **`PLAY_AFTER`** in `priv/static/js/config.js` is 0. Only the test builds of the
     workflows set it: the app taps "Play" by itself that many seconds after the world is
     ready (10 seconds on Android, 60 seconds on iOS), for the screenshot of the game. The
     emulator and the simulator draw with software: the page loads in 6 to 40 seconds.
284. **The secrets of the workflows.** The two workflows of the apps read the signing keys
     from the secrets of the repository, only in the step that signs. With no keys they
     skip that step. Their token can still only read the repository. I changed
     CONTRIBUTING.md for this.
285. **The iPad.** The iOS app of Capacitor works on an iPhone and an iPad. Thus the App
     Store asks for pictures of the iPad too (docs/store.md).
286. **The page while it loads.** The body of `index.html` starts with the class
     `loading`: the key help and the controls do not show until the code of the page runs.
     The first build of the app showed the key help (W A S D) on the phone while it
     loaded.
287. **The arrow at a crossing.** The camera shows the full bridge for `crossing_seconds`
     (3 seconds; it was 2.5 seconds in the code before). In that time, the page did not
     show the arrow, and the target was often not on the screen. The dead screen test then
     had 3.1 seconds with no guide and no bright button (seed 42; the target of plan 0006
     is less than 3 seconds). Now the arrow shows also while the camera shows the bridge:
     0.4 seconds. This also closes fault 2 of plan 0007: "the mark and the arrow do not
     show".
288. **The cause of a "stand" take with no crossing near it.** In the slow test, the first
     time that the body is on a pile with no food, the test made a picture
     (`walk-across-pile.jpg`) with `session.shot`. That stops the time of the page for
     about 3 seconds: the page sends no move, and the body stands on the pile. The server
     then gives food with the reason "stand" (seed 2027, tick 241: the trace has no line
     from 22.0 to 25.8 seconds). The test now makes a plain picture, with no stop. The
     plan 0006 runs made the same picture in seed 2027 only.
289. **The log of the crossings.** A crossing comes from a lock message, between two ticks.
     The server writes the line `crossing: tick T, river K` at the next tick, with the tick
     of the lock (`crossed_at`).
290. **The test builds of the apps draw fewer pixels.** The simulator of iOS on the runner
     of GitHub has no graphics card: in the first runs, the start of the app took 4.5
     minutes and one screenshot 6 minutes. `SCALE` in `priv/static/js/config.js` (0: the
     page selects it) is 0.5 in the iOS test build, as `?scale=0.5` in the address. The
     simulator starts at the start of the job, while the app builds.
291. **No network on the Android emulator.** With Wi-Fi and data off, the emulator kept the
     connection to the machine (10.0.2.2) open, and the messages came: the page correctly
     showed no screen. The script now also turns on airplane mode, and a rule of the
     firewall of the emulator (with `adb root`) refuses the connection to the server.
292. **A screen of the connection hides the title.** The screen "No network." or "The game
     server does not answer." is over the title screen, with a dark background. The words
     of the title showed through it, and the words overlapped. Now the title is hidden
     while such a screen shows.
293. **The Android emulator of the workflow** is slow: the launcher of the emulator can stop
     to answer, and the system then shows a dialog over the app. The script hides the
     dialogs of errors (`hide_error_dialogs`) and stops the launcher before each picture.
     The Gradle build tries again two times: Maven Central can answer 429 (too many
     requests) to a runner.
294. **The size of the canvas, one time in each frame.** `Renderer.project` read
     `canvas.clientWidth` and `clientHeight`. The labels of the names change their style in
     each frame, and each such read after a change makes the browser do the layout again at
     once: 20 or more layouts in each frame with 20 players. Now `resize()` reads the size
     one time at the start of the frame, and `project`, `pick`, the arrow and the view of
     the guide use it. With the processor 4 times slower, `project` took 296 ms of 4
     seconds before, and is not in the profile now.
295. **The frame time of the slow phone test.** The test machine has no graphics card. Then
     Chromium (the headless shell and the full Chromium) composites the page with
     software: in each frame, it reads back the picture of the WebGL canvas
     (`GLES2::ReadPixels`) and waits for the drawing of SwiftShader. In a trace, that was
     38 to 68 ms of each frame. A phone composites with its GPU and has no such read. The
     test thus also gives the work of the main thread of the page in each frame, with no
     read back, from a trace of 3 seconds.
296. **Maven Central and the runners.** Maven Central answered 429 (too many requests) to
     the Android workflow in 2 of 5 runs, also after the tries again. I did not change the
     repositories of Gradle: a mirror is a change of where the build gets its code, and that
     is a decision of the owner. The workflow tries the build 3 times. If the answers 429
     stay, a mirror or a cache of Gradle is the next step.
297. **The start of the iOS app on the simulator** can come before the home screen of the
     simulator is ready (`FBSOpenApplicationServiceErrorDomain`): the simulator of the runner
     needed up to 9.5 minutes to start. The script tries the start again each 15 seconds.
298. **The date of a new world.** The world ticks only with a person in it, and the server
     set the start of the world at its first tick. The first person of a new world got the
     hello before that tick: the page showed the date 1/1/1970 in the story until it loaded
     again (the pictures of the stores showed it). The fault is from plan 0003. Now the
     server gives a new world its start when it makes the world.
