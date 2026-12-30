# Your Plots.jl figure, now interactive: meet grplot

You know the loop. You plot your data, notice that the interesting part is squeezed into a corner, add
`yscale=:log10`, run the script again, adjust the limits, run it again, move the legend, run it again.

The next release of GR.jl shortens that loop. A single call hands your finished Plots.jl figure over to
`grplot`, the interactive plotting application of the [GR framework](https://gr-framework.org). There
you explore and polish the figure with the mouse, while your script stays as it is.

## One more line

Here is a measurement that falls off over three orders of magnitude, together with its model:

```julia
using Plots, Random
import GR

Random.seed!(1)
q = range(0.05, 6, length=40)
model = 120 ./ (1 .+ (2q) .^ 2) .^ 2 .+ 0.05
measured = model .* exp.(0.25 .* randn(40))

fig = scatter(q, measured, label="measured", title="Scattering curve", xlabel="q (1/nm)", ylabel="intensity")
plot!(fig, q, model, label="model")

GR.grplot(fig)
```

Everything up to the last line is ordinary Plots.jl code. The last line opens the figure in a `grplot`
window, and the script continues when you close it.

<img src="images/decay_linear.png" alt="The scattering curve on a linear scale: most points lie on the zero line" width="712">

As expected, there is not much to see on a linear scale. But now you can do something about it without
going back to the editor: click the **ln** button in the toolbar and choose *Y Log*.

<img src="images/decay_log.png" alt="The scattering curve on a log scale" width="712">

## What you can do in the window

- **Read values.** Hover over a point to see its coordinates. Hold Shift to compare all curves at that position.
- **Zoom and pan.** Scroll, or drag a box with the right mouse button. Press `r` to get back.
- **Hide a curve.** Click its entry in the legend.
- **Turn 3D plots.** Drag a surface to look behind the peak, instead of guessing `camera` angles.
- **Change the plot type.** Turn a line plot into a scatter plot, or a heatmap into a contour plot.
- **Edit details.** Enable the editor, click a curve, an axis or a label, and change its attributes. You can
  also add text and images.
- **Save.** Export to PDF, SVG, PNG or JPEG, or save the plot as XML and continue editing it later.

This suggests a simple division of labor: the script prepares the data, and the window is for exploring
it and for the finishing touches. What you find out there can go back into the script whenever the
figure has to be reproducible.

## Things your figure could not do before

`grplot` is more than a viewer. It has plot types and options of its own, and `args` gives you access to
them from Julia. Take a two-dimensional histogram:

```julia
u = randn(20000)
v = 0.7u .+ 0.5randn(20000)
fig = histogram2d(u, v, bins=(50, 50), title="Correlated samples", xlabel="u", ylabel="v")

GR.grplot(fig; args=["kind:marginal_heatmap"])
```

Overriding the plot type adds the distributions along both axes:

![A heatmap with histograms along its upper and right edges](images/marginal_heatmap.svg)

Or label the lines of a contour plot. Here `major_h:1002` labels every second line:

```julia
peaks(x, y) = 3(1 - x)^2 * exp(-x^2 - (y + 1)^2) - 10(x / 5 - x^3 - y^5) * exp(-x^2 - y^2) -
              exp(-(x + 1)^2 - y^2) / 3
x = range(-3, 3, length=101)
y = range(-3, 3, length=81)
fig = contour(x, y, peaks, levels=16, clims=(-8, 8), title="Peaks", xlabel="x", ylabel="y")

GR.grplot(fig; args=["major_h:1002"])
```

![A contour plot with integer labels on every second line](images/contour_labels.svg)

The same function also works for 3D surfaces, volumes, pie charts, bar plots, polar plots and more.

## Share a plot, not just a picture

A picture is the end of the road for the person who receives it. A `grplot` data file is not:

```julia
fig = scatter(q, measured, label="measured", title="Scattering curve", xlabel="q (1/nm)", ylabel="intensity")
GR.grplot(fig, "scattering.csv")
```

This writes a plain text file with the data, title and labels. Your colleagues can open it from the command
line and explore the data themselves. They need a GR installation, but no Julia:

```sh
grplot scattering.csv kind:scatter
```

## No window? No problem

On a server or in a batch job, let `grplot` render straight to a file:

```julia
GR.grplot(fig; output="scattering.pdf")
```

## Good to know

`GR.grplot` transfers your data, titles, labels, limits and logarithmic axes. It does not copy the look
of the figure:

- Colors, line styles, marker shapes and annotations from Plots are not transferred.
- Ribbons and filled areas become outlines, with a warning.
- `grplot` shows one subplot at a time. Choose it with `subplot=2`.
- Changes made in the window stay there. They do not flow back into the Plots figure.

So keep using `savefig` when the figure should look exactly as you styled it in Plots, and reach for
`grplot` when you want to look closer.

## Try it

You need Julia 1.9 or later, Plots.jl 1.x and the new version of GR.jl. `grplot` itself comes with GR, so
there is nothing else to install. If you prefer your own GR installation, point to it before loading Plots:

```julia
ENV["GRDIR"] = "/usr/local/gr"
```

The [tutorial](https://github.com/jheinen/GR.jl/blob/master/examples/grplot/tutorial.md) has many more
examples, from stacked bars to the Lorenz attractor. Tell us what works for you and what is missing in the
[issue tracker](https://github.com/jheinen/GR.jl/issues).
