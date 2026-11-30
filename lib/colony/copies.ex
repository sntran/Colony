defmodule Colony.Copies do
  @moduledoc """
  The copies of the world in a second place (plan 0007, 4.5). The world is the history of
  the game: a lost world file is the worst fault.

  Each hour the server writes the world file, then it copies it and the records (as JSON)
  to the folder of `copy_dir`: another disk, or a mounted bucket.

      copy_dir/hours/2026-11-30T14.bin   and   2026-11-30T14.json
      copy_dir/days/2026-11-30.bin       and   2026-11-30.json

  The copy of a day is the last copy of the hours of that day. The server keeps the copies
  of the hours for `copy_hour_days` days and the copies of the days for `copy_day_days`
  days. To start the server from a copy, copy the `.bin` file to the place of the save file
  (docs/deploy.md).
  """

  @doc """
  Copies the world file `file` and the records `json` (text) to the folder `dir`, with the
  time `now` (a `DateTime` in UTC). Then deletes the old copies. Returns `:ok`.
  """
  def make(dir, file, json, now, cfg) do
    hour = Calendar.strftime(now, "%Y-%m-%dT%H")
    day = Calendar.strftime(now, "%Y-%m-%d")

    for {folder, name} <- [{"hours", hour}, {"days", day}] do
      path = Path.join(dir, folder)
      File.mkdir_p!(path)
      copy(file, Path.join(path, name <> ".bin"))
      write(Path.join(path, name <> ".json"), json)
    end

    prune(dir, now, cfg)
  end

  @doc "Deletes the copies of the hours and of the days that are older than their days."
  def prune(dir, now, cfg) do
    prune_folder(Path.join(dir, "hours"), now, Keyword.fetch!(cfg, :copy_hour_days), "%Y-%m-%dT%H")
    prune_folder(Path.join(dir, "days"), now, Keyword.fetch!(cfg, :copy_day_days), "%Y-%m-%d")
    :ok
  end

  @doc "The time of the newest copy in the folder, as a `DateTime`, or nil."
  def latest(nil), do: nil

  def latest(dir) do
    dir
    |> Path.join("hours/*.bin")
    |> Path.wildcard()
    |> Enum.map(&time_of(Path.basename(&1, ".bin")))
    |> Enum.reject(&is_nil/1)
    |> Enum.max(DateTime, fn -> nil end)
  end

  defp prune_folder(path, now, days, _format) do
    limit = DateTime.add(now, -days * 86_400, :second)

    for file <- Path.wildcard(Path.join(path, "*.*")),
        time = time_of(Path.rootname(Path.basename(file))),
        time != nil and DateTime.compare(time, limit) == :lt do
      File.rm(file)
    end
  end

  # The time in the name of a copy: "2026-11-30T14" or "2026-11-30".
  defp time_of(name) do
    text = if String.length(name) == 10, do: name <> "T00", else: name

    case DateTime.from_iso8601(text <> ":00:00Z") do
      {:ok, time, 0} -> time
      _ -> nil
    end
  end

  # A write goes to a second file first: a stop in the middle does not break a copy.
  defp copy(from, to) do
    temporary = to <> ".tmp"
    File.cp!(from, temporary)
    File.rename!(temporary, to)
  end

  defp write(to, text) do
    temporary = to <> ".tmp"
    File.write!(temporary, text)
    File.rename!(temporary, to)
  end
end
