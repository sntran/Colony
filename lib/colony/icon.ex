defmodule Colony.Icon do
  @moduledoc """
  The icons of the game, made by code from one SVG source: `priv/static/icon.svg`.

  The source has only `rect`, `polygon`, `circle` and `ellipse`, with `fill` and `opacity`.
  This module draws these shapes into a picture of any size, with smooth edges, and makes
  a PNG file. It uses no other program and no NIF.

  The kinds of picture:

  - `:icon`: the picture fills the square.
  - `:maskable`: the shapes other than the background are 80 % of their size, around the
    middle. A phone can then cut a circle or a rounded square from the icon.
  - `:wide`: the background fills a wide picture, and the other shapes are in its middle
    at the height of the picture (the picture of 1,024 x 500 of Google Play).
  - `:adaptive`: as `:maskable`, at 60 %: the front layer of an adaptive icon of Android,
    whose middle 66 % shows.
  - `:splash`: the background fills the picture, and the other shapes are in its middle at
    40 % of its shorter side (the first screen of an app).

  A shape with the full width of the source (the background, a line of water) always gets
  the full width of the picture.
  """

  import Bitwise

  # Rows of samples in each row of pixels. The edges along x are exact.
  @rows 4

  @doc "The sizes of the files: name => {kind, width, height}."
  def files do
    %{
      "icon-180.png" => {:icon, 180, 180},
      "icon-192.png" => {:icon, 192, 192},
      "icon-512.png" => {:icon, 512, 512},
      "icon-maskable-512.png" => {:maskable, 512, 512},
      "icon-1024.png" => {:icon, 1024, 1024},
      "feature-1024x500.png" => {:wide, 1024, 500}
    }
  end

  @doc "The PNG file of a name of `files/0`, or nil. The result stays in memory."
  def png(name) do
    case Map.get(files(), name) do
      nil ->
        nil

      {kind, width, height} ->
        key = {__MODULE__, name}

        case :persistent_term.get(key, nil) do
          nil ->
            data = draw(source(), kind, width, height)
            :persistent_term.put(key, data)
            data

          data ->
            data
        end
    end
  end

  @doc "The text of the SVG source."
  def source, do: File.read!(Application.app_dir(:colony, "priv/static/icon.svg"))

  @doc """
  Replaces each icon and each first screen of a native project of Capacitor (a folder) with
  a picture of the source at the same size: `ic_launcher*.png` and `splash*.png` of
  Android, `AppIcon*.png` and `splash*.png` of iOS. Returns the list of the files.
  """
  def replace_in(dir) do
    svg = source()

    dir
    |> Path.join("**/*.png")
    |> Path.wildcard()
    |> Enum.flat_map(fn path ->
      name = Path.basename(path)

      kind =
        cond do
          name == "ic_launcher_foreground.png" -> :adaptive
          String.starts_with?(name, "ic_launcher") -> :icon
          String.starts_with?(name, "AppIcon") -> :icon
          String.starts_with?(name, "splash") -> :splash
          true -> nil
        end

      if kind do
        {w, h} = size(File.read!(path))
        key = {__MODULE__, :replace, kind, w, h}
        data = :persistent_term.get(key, nil) || draw(svg, kind, w, h)
        :persistent_term.put(key, data)
        File.write!(path, data)
        [{path, kind, w, h}]
      else
        []
      end
    end)
  end

  # The size of a PNG file, from its header.
  defp size(<<137, 80, 78, 71, 13, 10, 26, 10, _::32, "IHDR", w::32, h::32, _::binary>>),
    do: {w, h}

  @doc "Draws the SVG text as a PNG file of a kind and a size."
  def draw(svg, kind, width, height) do
    {view_w, view_h} = view_box(svg)
    shapes = svg |> shapes() |> place(kind, {view_w, view_h}, {width, height})
    rows = for y <- 0..(height - 1), do: row(shapes, y, width)
    encode(width, height, rows)
  end

  # ---------------------------------------------------------------------------
  # The SVG source

  defp view_box(svg) do
    [_, w, h] = Regex.run(~r/viewBox="0 0 ([\d.]+) ([\d.]+)"/, svg)
    {number(w), number(h)}
  end

  @doc false
  def shapes(svg) do
    ~r/<(rect|polygon|circle|ellipse)\s([^>]*?)\/?>/
    |> Regex.scan(svg)
    |> Enum.map(fn [_, tag, text] ->
      attrs = Map.new(Regex.scan(~r/([a-z-]+)="([^"]*)"/, text), fn [_, k, v] -> {k, v} end)
      color = rgb(Map.fetch!(attrs, "fill"))
      alpha = number(Map.get(attrs, "opacity", "1")) * number(Map.get(attrs, "fill-opacity", "1"))
      base = %{color: color, alpha: alpha, bg: attrs["id"] == "bg"}

      case tag do
        "rect" ->
          [x, y, w, h] = Enum.map(~w(x y width height), &number(Map.get(attrs, &1, "0")))
          Map.put(base, :points, [{x, y}, {x + w, y}, {x + w, y + h}, {x, y + h}])

        "polygon" ->
          points =
            Regex.scan(~r/(-?[\d.]+)[ ,]+(-?[\d.]+)/, attrs["points"])
            |> Enum.map(fn [_, x, y] -> {number(x), number(y)} end)

          Map.put(base, :points, points)

        "circle" ->
          r = number(attrs["r"])
          Map.put(base, :ellipse, {number(attrs["cx"]), number(attrs["cy"]), r, r})

        "ellipse" ->
          Map.put(
            base,
            :ellipse,
            {number(attrs["cx"]), number(attrs["cy"]), number(attrs["rx"]), number(attrs["ry"])}
          )
      end
    end)
  end

  defp number(text) do
    case Float.parse(text) do
      {value, _} -> value
      :error -> 0.0
    end
  end

  defp rgb("#" <> <<r::binary-size(2), g::binary-size(2), b::binary-size(2)>>) do
    {String.to_integer(r, 16) / 255, String.to_integer(g, 16) / 255, String.to_integer(b, 16) / 255}
  end

  # The shapes in the pixels of the picture: each point is scaled and moved. A shape with
  # the full width of the source (the background, a line of water) gets the full width
  # of the picture.
  defp place(shapes, kind, {vw, vh}, {w, h}) do
    Enum.map(shapes, fn shape ->
      full? = shape.bg or full_width?(shape, vw)

      {scale_x, scale_y, dx, dy} =
        case {kind, full?} do
          {_, true} -> {w / vw, h / vh, 0.0, 0.0}
          {:icon, _} -> {w / vw, h / vh, 0.0, 0.0}
          {:maskable, _} -> middle(0.8 * w, 0.8 * h, vw, vh, w, h)
          {:adaptive, _} -> middle(0.6 * w, 0.6 * h, vw, vh, w, h)
          {:wide, _} -> middle(h * vw / vh, h, vw, vh, w, h)
          {:splash, _} -> middle(0.4 * min(w, h), 0.4 * min(w, h), vw, vh, w, h)
        end

      case shape do
        %{points: points} ->
          %{shape | points: Enum.map(points, fn {x, y} -> {x * scale_x + dx, y * scale_y + dy} end)}

        %{ellipse: {cx, cy, rx, ry}} ->
          %{shape | ellipse: {cx * scale_x + dx, cy * scale_y + dy, rx * scale_x, ry * scale_y}}
      end
    end)
  end

  # The shapes in a box of the size (bw, bh) in the middle of the picture.
  defp middle(bw, bh, vw, vh, w, h), do: {bw / vw, bh / vh, (w - bw) / 2, (h - bh) / 2}

  defp full_width?(%{points: points}, vw) do
    xs = Enum.map(points, &elem(&1, 0))
    Enum.min(xs) <= 0 and Enum.max(xs) >= vw
  end

  defp full_width?(_shape, _vw), do: false

  # ---------------------------------------------------------------------------
  # The drawing: one row of pixels at a time. For each shape, the parts of each row of
  # samples that are inside the shape give the cover of each pixel.

  defp row(shapes, y, width) do
    Enum.reduce(shapes, List.duplicate({0.0, 0.0, 0.0}, width), fn shape, pixels ->
      cond do
        # A shape that covers all the row, with no opacity: the row has its color.
        shape.alpha == 1 and full_row?(shape, y, width) ->
          List.duplicate(shape.color, width)

        true ->
          blend(pixels, shape, cover(shape, y, width))
      end
    end)
  end

  defp full_row?(%{points: _} = shape, y, width) do
    Enum.all?(0..(@rows - 1), fn sub ->
      case spans(shape, y + (sub + 0.5) / @rows) do
        [{x0, x1}] -> x0 <= 0 and x1 >= width
        _ -> false
      end
    end)
  end

  defp full_row?(_shape, _y, _width), do: false

  # The color of the shape over the pixels, with the cover of each pixel. Only the part of
  # the row between the first and the last covered pixel changes.
  defp blend(pixels, _shape, cover) when cover == %{}, do: pixels

  defp blend(pixels, shape, cover) do
    {first, last} = cover |> Map.keys() |> Enum.min_max()
    {left, rest} = Enum.split(pixels, first)
    {part, right} = Enum.split(rest, last - first + 1)
    {r, g, b} = shape.color

    part =
      part
      |> Enum.with_index(first)
      |> Enum.map(fn {{pr, pg, pb} = pixel, x} ->
        case Map.get(cover, x) do
          nil ->
            pixel

          c ->
            a = c * shape.alpha
            {pr + (r - pr) * a, pg + (g - pg) * a, pb + (b - pb) * a}
        end
      end)

    left ++ part ++ right
  end

  # The cover of the pixels of row y: x => part of the pixel inside the shape, 0 to 1.
  defp cover(shape, y, width) do
    Enum.reduce(0..(@rows - 1), %{}, fn sub, cover ->
      sample_y = y + (sub + 0.5) / @rows

      shape
      |> spans(sample_y)
      |> Enum.reduce(cover, fn {x0, x1}, cover ->
        add_span(cover, max(x0, 0.0), min(x1, width * 1.0))
      end)
    end)
  end

  defp add_span(cover, x0, x1) when x1 <= x0, do: cover

  defp add_span(cover, x0, x1) do
    first = trunc(x0)
    last = min(trunc(Float.ceil(x1)) - 1, trunc(x1))

    Enum.reduce(first..max(first, last)//1, cover, fn x, cover ->
      part = min(x1, x + 1.0) - max(x0, x * 1.0)
      if part > 0, do: Map.update(cover, x, part / @rows, &(&1 + part / @rows)), else: cover
    end)
  end

  # The parts of the line at height y that are inside the shape: [{x0, x1}].
  defp spans(%{ellipse: {cx, cy, rx, ry}}, y) do
    t = (y - cy) / ry

    if abs(t) >= 1 do
      []
    else
      half = rx * :math.sqrt(1 - t * t)
      [{cx - half, cx + half}]
    end
  end

  defp spans(%{points: points}, y) do
    edges = Enum.zip(points, tl(points) ++ [hd(points)])

    xs =
      for {{x0, y0}, {x1, y1}} <- edges,
          (y0 <= y and y < y1) or (y1 <= y and y < y0) do
        x0 + (y - y0) / (y1 - y0) * (x1 - x0)
      end

    xs |> Enum.sort() |> Enum.chunk_every(2, 2, :discard) |> Enum.map(fn [a, b] -> {a, b} end)
  end

  # ---------------------------------------------------------------------------
  # The PNG file: 8 bits for each color, no filter.

  defp encode(width, height, rows) do
    data =
      for row <- rows, into: <<>> do
        bytes = for {r, g, b} <- row, into: <<>>, do: <<byte(r), byte(g), byte(b)>>
        <<0, bytes::binary>>
      end

    IO.iodata_to_binary([
      <<137, 80, 78, 71, 13, 10, 26, 10>>,
      chunk("IHDR", <<width::32, height::32, 8, 2, 0, 0, 0>>),
      chunk("IDAT", :zlib.compress(data)),
      chunk("IEND", <<>>)
    ])
  end

  defp byte(value), do: value |> Kernel.*(255) |> round() |> max(0) |> min(255)

  defp chunk(type, data) do
    crc = :erlang.crc32(type <> data) &&& 0xFFFFFFFF
    <<byte_size(data)::32, type::binary, data::binary, crc::32>>
  end
end
