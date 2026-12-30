# Using grplot with Plots.jl

`grplot` is the interactive plotting application of the [GR framework](https://gr-framework.org).
`GR.grplot` opens a [Plots.jl](https://docs.juliaplots.org) figure in it: create the figure in a Julia
script as usual, then zoom, inspect values, change the plot type or edit elements in the `grplot` window.

## 1. Setup

You need Julia 1.9 or later, Plots.jl 1.x and a GR version with `GR.grplot`.

`grplot` is taken from the GR run-time that GR.jl uses. To use your own GR installation, set the
environment variable `GRDIR` *before* loading Plots or GR, either in the shell

```sh
export GRDIR=/usr/local/gr
```

or at the top of the script:

```julia
ENV["GRDIR"] = "/usr/local/gr"
```

Without `GRDIR`, GR.jl uses the binaries of the `GR_jll` package, unless you selected others with
`GR.GRPreferences`. This shows which application will be started:

```julia
import GR
GR.GRPreferences.grplot[]
```

## 2. The first plot

```julia
using Plots
import GR

t = 0:0.01:1.99
fig = plot(t, 1 .+ sin.(2π .* t), label="sin", xlabel="time (s)", ylabel="voltage (mV)",
           title="About as simple as it gets")
plot!(fig, t, 1 .+ cos.(2π .* t), label="cos")

GR.grplot(fig)
```

![Two curves drawn by grplot](images/line.svg)

The script continues when you close the window. Use `import GR` rather than `using GR`: both packages
export functions such as `plot`, and Julia could not tell which one you mean.

## 3. Working in the window

- **Zoom and pan:** scroll, or drag a box with the right mouse button. Press `r` or double-click to reset.
- **Read values:** hover over a point. Hold Shift to see all curves at that x position.
- **Toolbar:** change the plot type, logarithmic or flipped axes, limits, colormap and grid.
- **Edit:** enable the editor in the *Editor* menu, click an element and change its attributes.
- **Save:** the *File* menu exports to PNG, JPEG, PDF and SVG, or saves the plot as XML to reopen later.

Set `ENV["GRDISPLAY"] = "view"` just before calling `GR.grplot` to disable the editor.

## 4. Heatmap, contour lines and surface

The rows of `z` are `y`, the columns are `x`.

### Heatmap

```julia
x = range(-2, 2, length=100)
y = range(-2, 2, length=80)
z = [sin(a^2 + b^2) for b in y, a in x]
fig = heatmap(x, y, z, title="Waves", xlabel="x", ylabel="y")
GR.grplot(fig)
```

![Heatmap](images/heatmap.svg)

### Contour lines

```julia
x = range(-1.5, 1.5, length=100)
y = range(-1, 1, length=80)
z = [(a^2 - 1)^2 + b^2 for b in y, a in x]
fig = contour(x, y, z, title="Double well", levels=8, xlabel="x", ylabel="y")
GR.grplot(fig)
```

![Contour lines](images/contour.svg)

### Surface

```julia
x = y = range(-10, 10, length=60)
z = [(r = hypot(a, b); sin(r) / r) for b in y, a in x]
fig = surface(x, y, z, title="Sombrero", xlabel="x", ylabel="y", zlabel="z")
GR.grplot(fig)
```

![Surface](images/surface.svg)

If a figure has several subplots, `grplot` shows one at a time. Select it with `subplot`, for example
`GR.grplot(fig; subplot=2)`.

## 5. Options

`cmap` selects a [GR colormap](https://gr-framework.org/colormaps.html) by number, for matrix, image,
volume and surface plots. Colormaps chosen in Plots are not passed on.

```julia
GR.grplot(heatmap(x, y, z); cmap=3)
```

`args` passes `key:value` pairs to `grplot`. They take precedence over the settings of the figure:

```julia
GR.grplot(plot(1:100, (1:100) .^ 2); args=["y_log:1"])
```

## 6. Rendering without a window

With `output`, `grplot` writes an image instead of opening a window. The extension selects the format:

```julia
GR.grplot(histogram(randn(1000), title="Histogram"); output="histogram.png")
```

![Histogram drawn by grplot](images/histogram.svg)

## 7. Gallery

The following examples continue one script, which starts with:

```julia
using Plots, Random
import GR
Random.seed!(1)
```

[grplot_gallery.jl](grplot_gallery.jl) contains all examples of this page. Pass names to see only some, for
example `julia grplot_gallery.jl pie contour_labels`.

### Pie chart

Labels become the legend, and `grplot` adds the values and percentages.

```julia
sources = ["Wind", "Solar", "Biomass", "Hydro", "Coal", "Gas"]
fig = pie(sources, [33, 15, 10, 5, 22, 15], title="Electricity mix")
GR.grplot(fig)
```

![Pie chart: pie](images/pie.svg)

### Bar plot with positive and negative values

```julia
years = 1961:2020
deviation = [0.018(t - 1990) + 0.15sin(1.3t) + 0.1cos(2.9t) for t in years]
fig = bar(years, deviation, label="", title="Deviation from the mean", xlabel="year", ylabel="K")
GR.grplot(fig)
```

![Bar plot with positive and negative values: bar](images/bar.svg)

### Stacked and grouped bars

Several bar series in one Plots figure are exported as outlines only. For stacked or grouped bars, write a
data file instead: one line per series, one column per group. `y_labels` starts with the number of labels
and names the bars of the first group.

```julia
energy = [45 28 25 41;   # wind, by quarter
          12 19 20  9;   # solar
          20 14 15 21]   # gas
datafile = joinpath(mktempdir(), "energy.csv")
open(datafile, "w") do io
    println(io, "# title: Electricity by quarter")
    println(io, "# x_label: quarter")
    println(io, "# y_label: TWh")
    foreach(row -> println(io, join(row, ',')), eachrow(energy))
end
GR.grplot(datafile, "kind:barplot", "style:stacked", "y_labels:3,Wind,Solar,Gas")
GR.grplot(datafile, "kind:barplot", "style:lined")
```

![Stacked and grouped bars: bars stacked](images/bars_stacked.svg)

![Stacked and grouped bars: bars grouped](images/bars_grouped.svg)

### Histogram

Plots computes the bins, so options such as `bins`, `normalize` and `weights` work as usual.

```julia
young = 50 .+ 8 .* randn(5000)
adult = 75 .+ 5 .* randn(5000)
fig = histogram(vcat(young, adult), bins=60, normalize=:pdf, title="Two populations",
                xlabel="length (mm)", ylabel="density")
GR.grplot(fig)
```

![Histogram: histogram pdf](images/histogram_pdf.svg)

### Comparing distributions with a model

`stephist` draws outlines, which can be combined with curves. `location:2` moves the legend to the top left.

```julia
normal(x, m, s) = exp(-(x - m)^2 / 2s^2) / (s * sqrt(2pi))
x = range(20, 95, length=300)
fig = stephist(young, bins=50, normalize=:pdf, label="young", title="Samples and model",
               xlabel="length (mm)", ylabel="density")
stephist!(fig, adult, bins=50, normalize=:pdf, label="adult")
plot!(fig, x, normal.(x, 50, 8), label="model (young)")
plot!(fig, x, normal.(x, 75, 5), label="model (adult)")
GR.grplot(fig; args=["location:2"])
```

![Comparing distributions with a model: stephist](images/stephist.svg)

### Two-dimensional histogram with marginals

A `histogram2d` becomes a heatmap. Overriding the plot type with `kind:marginal_heatmap` adds the
distributions along both axes, which the figure in Plots does not have.

```julia
u = randn(20000)
v = 0.7u .+ 0.5randn(20000)
fig = histogram2d(u, v, bins=(50, 50), title="Correlated samples", xlabel="u", ylabel="v")
GR.grplot(fig)
GR.grplot(fig; args=["kind:marginal_heatmap"])
```

![Two-dimensional histogram with marginals: histogram2d](images/histogram2d.svg)

![Two-dimensional histogram with marginals: marginal heatmap](images/marginal_heatmap.svg)

### Contour plots

`major_h:2` labels every second line; adding 1000 also colors the lines. With `clims=(-8, 8)` and 16 levels
the lines are at integer heights.

```julia
peaks(x, y) = 3(1 - x)^2 * exp(-x^2 - (y + 1)^2) - 10(x / 5 - x^3 - y^5) * exp(-x^2 - y^2) -
              exp(-(x + 1)^2 - y^2) / 3
x = range(-3, 3, length=101)
y = range(-3, 3, length=81)
z = [peaks(a, b) for b in y, a in x]   # rows are y, columns are x

fig = contour(x, y, z, levels=16, clims=(-8, 8), title="Peaks", xlabel="x", ylabel="y")
GR.grplot(fig; args=["major_h:1002"])

fig = contourf(x, y, z, levels=16, clims=(-8, 8), title="Peaks", xlabel="x", ylabel="y")
GR.grplot(fig)
```

![Contour plots: contour labels](images/contour_labels.svg)

![Contour plots: contourf](images/contourf.svg)

### 3D surfaces

`rotation` and `tilt` set the camera angles in degrees. In the window you can also turn the plot with the mouse.
Plots accepts scattered points as well, which `grplot` triangulates.

```julia
fig = surface(x, y, z, title="Peaks", xlabel="x", ylabel="y", zlabel="z")
GR.grplot(fig; args=["rotation:40", "tilt:75"])

fig = wireframe(x[1:4:end], y[1:4:end], z[1:4:end, 1:4:end], title="Wireframe",
                xlabel="x", ylabel="y", zlabel="z")
GR.grplot(fig)

px, py = 6rand(400) .- 3, 6rand(400) .- 3
fig = surface(px, py, peaks.(px, py), title="Scattered points", xlabel="x", ylabel="y", zlabel="z")
GR.grplot(fig)
```

![3D surfaces: surface peaks](images/surface_peaks.svg)

![3D surfaces: wireframe](images/wireframe.svg)

![3D surfaces: trisurface](images/trisurface.svg)

### 3D curve

```julia
function lorenz(n; dt=0.01)
    points = zeros(n, 3)
    x, y, z = 1.0, 1.0, 1.0
    for i in 1:n
        x, y, z = x + dt * 10(y - x), y + dt * (x * (28 - z) - y), z + dt * (x * y - 8z / 3)
        points[i, :] = [x, y, z]
    end
    return points
end
p = lorenz(5000)
fig = plot(p[:, 1], p[:, 2], p[:, 3], label="", title="Lorenz attractor", xlabel="x", ylabel="y", zlabel="z")
GR.grplot(fig)
```

![3D curve: lorenz](images/lorenz.svg)

### Volume

```julia
r = range(-6, 6, length=48)
density(x, y, z) = (R = sqrt(x^2 + y^2 + z^2); (3z^2 - R^2)^2 * exp(-R))
fig = plot([density(a, b, c) for a in r, b in r, c in r], seriestype=:volume, title="Hydrogen 3d orbital")
GR.grplot(fig)
```

![Volume: volume](images/volume.svg)

### Measurements with error bars and a fit

```julia
time = 0:0.5:10
signal = 10 .- 0.8time .+ 0.6randn(length(time))
offset, slope = [ones(length(time)) time] \ signal
fig = scatter(time, signal, yerror=0.6, label="data", title="Linear fit", xlabel="time (s)", ylabel="signal (V)")
plot!(fig, time, offset .+ slope .* time, label="fit")
GR.grplot(fig)
```

![Measurements with error bars and a fit: fit](images/fit.svg)

### Polar plot

```julia
phi = range(0, 2pi, length=400)
fig = plot(phi, abs.(cos.(2phi)), proj=:polar, label="n=2", title="Dipole and quadrupole")
plot!(fig, phi, cos.(phi) .^ 2, label="n=1")
GR.grplot(fig)
```

![Polar plot: polar](images/polar.svg)

## 8. Data files

You can also write the data file without starting `grplot`, and open it later:

```julia
fig = surface(-2:0.1:2, -2:0.1:2, (x, y) -> sin(x^2 + y^2))
GR.grplot(fig, "surface.csv")
GR.grplot("surface.csv", "kind:surface", "xyz_file:1")
```

The second form does not need Plots and opens any file that `grplot` can read.

## What is passed on

| Plots.jl | grplot |
| --- | --- |
| lines, steps, sticks, error bars, `hline`/`vline` | `line`, with `scatter` for markers |
| `scatter` | `scatter` |
| `bar`, `histogram` | `barplot` |
| `pie` | `pie` |
| `heatmap`, `histogram2d`, `contour`, `contourf`, `surface`, `wireframe` | the plot type of the same name (`heatmap` for `histogram2d`) |
| images | `imshow`, in grayscale |
| 3D lines and points, scattered surfaces, `mesh3d` | `line3`, `scatter3`, `trisurface` |
| `volume` | `volume` |
| polar lines and points (at most two series) | `polar_line`, `polar_scatter` |

Titles, axis labels, series labels, explicit limits, flipped and `log10` axes are kept. Colors, line
styles, marker shapes, fonts and annotations are not. Filled areas, ribbons and general polygons become
outlines, with a warning; this includes several bar series in one figure. Series labels must not contain commas, and labels of bar plots are not shown.
Figures that cannot be represented raise an `ArgumentError`.

`julia grplot_gallery.jl --svg=images` recreates the pictures on this page.
