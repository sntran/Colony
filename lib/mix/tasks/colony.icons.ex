defmodule Mix.Tasks.Colony.Icons do
  @shortdoc "Makes the icons and the pictures of the stores from priv/static/icon.svg"

  @moduledoc """
  Makes the PNG files of the icons from the one source, `priv/static/icon.svg`
  (see `Colony.Icon`).

      mix colony.icons --out DIR        # the icons of the web and the pictures of the stores
      mix colony.icons --native DIR     # replace the icons and the first screens of an app

  `--native` takes the folder of a native project of Capacitor (`app/android` or
  `app/ios`): each `ic_launcher*.png`, `AppIcon*.png` and `splash*.png` gets the picture of
  the game at its own size.
  """

  use Mix.Task

  @impl true
  def run(args) do
    {opts, _} = OptionParser.parse!(args, strict: [out: :string, native: :string])
    Mix.Task.run("app.config")
    Application.ensure_all_started(:colony) |> ignore()

    if dir = opts[:out] do
      File.mkdir_p!(dir)

      for {name, {kind, w, h}} <- Colony.Icon.files() do
        File.write!(Path.join(dir, name), Colony.Icon.draw(Colony.Icon.source(), kind, w, h))
        Mix.shell().info("#{name}: #{w} x #{h}")
      end
    end

    if dir = opts[:native] do
      for {path, kind, w, h} <- Colony.Icon.replace_in(dir) do
        Mix.shell().info("#{Path.relative_to(path, dir)}: #{kind}, #{w} x #{h}")
      end
    end
  end

  defp ignore(_), do: :ok
end
