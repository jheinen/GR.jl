# The examples of tutorial.md and grplot-for-plots-users.md: Plots.jl figures of many kinds in the grplot application.
#
#   GRDIR=/usr/local/gr julia grplot_gallery.jl [names]               open the examples in grplot windows
#   GRDIR=/usr/local/gr julia grplot_gallery.jl --svg=<dir> [names]   render them to <dir>/*.svg
#
# --png=<dir> and --pdf=<dir> write these formats instead. Without names, all examples are shown one after the other.
const options = filter(contains(r"^--(svg|png|pdf)="), ARGS)
const names_ = filter(!startswith("--"), ARGS)
const format, outdir = isempty(options) ? (nothing, nothing) : split(last(options)[3:end], '='; limit=2)
if outdir !== nothing
    mkpath(outdir)
    ENV["GKSwstype"] = "100"  # no windows from Plots either
end

using Plots, Random
import GR

# SVG files from grplot are transparent, which makes black text unreadable on dark pages
function add_white_background(file)
    svg = read(file, String)
    write(file, replace(svg, r"<svg[^>]*>" => s"\0\n<rect width=\"100%\" height=\"100%\" fill=\"white\"/>"; count=1))
end

function show_in_grplot(name, args...; kwargs...)
    isempty(names_) || name in names_ || return
    println(name)
    output = outdir === nothing ? nothing : joinpath(outdir, "$name.$format")
    GR.grplot(args...; output, kwargs...)
    format == "svg" && add_white_background(output)
end

# The first plot
t = 0:0.01:1.99
fig = plot(t, 1 .+ sin.(2π .* t), label="sin", xlabel="time (s)", ylabel="voltage (mV)",
           title="About as simple as it gets")
plot!(fig, t, 1 .+ cos.(2π .* t), label="cos")
show_in_grplot("line", fig)

# Heatmap
x = range(-2, 2, length=100)
y = range(-2, 2, length=80)
z = [sin(a^2 + b^2) for b in y, a in x]
fig = heatmap(x, y, z, title="Waves", xlabel="x", ylabel="y")
show_in_grplot("heatmap", fig)

# Contour lines
x = range(-1.5, 1.5, length=100)
y = range(-1, 1, length=80)
z = [(a^2 - 1)^2 + b^2 for b in y, a in x]
fig = contour(x, y, z, title="Double well", levels=8, xlabel="x", ylabel="y")
show_in_grplot("contour", fig)

# Surface
x = y = range(-10, 10, length=60)
z = [(r = hypot(a, b); sin(r) / r) for b in y, a in x]
fig = surface(x, y, z, title="Sombrero", xlabel="x", ylabel="y", zlabel="z")
show_in_grplot("surface", fig)

# Rendering without a window
Random.seed!(1)
show_in_grplot("histogram", histogram(randn(1000), title="Histogram"))

# Gallery
Random.seed!(1)

# Pie chart
sources = ["Wind", "Solar", "Biomass", "Hydro", "Coal", "Gas"]
fig = pie(sources, [33, 15, 10, 5, 22, 15], title="Electricity mix")
show_in_grplot("pie", fig)

# Bar plot with positive and negative values
years = 1961:2020
deviation = [0.018(t - 1990) + 0.15sin(1.3t) + 0.1cos(2.9t) for t in years]
fig = bar(years, deviation, label="", title="Deviation from the mean", xlabel="year", ylabel="K")
show_in_grplot("bar", fig)

# Stacked and grouped bars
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
show_in_grplot("bars_stacked", datafile, "kind:barplot", "style:stacked", "y_labels:3,Wind,Solar,Gas")
show_in_grplot("bars_grouped", datafile, "kind:barplot", "style:lined")

# Histogram
young = 50 .+ 8 .* randn(5000)
adult = 75 .+ 5 .* randn(5000)
fig = histogram(vcat(young, adult), bins=60, normalize=:pdf, title="Two populations",
                xlabel="length (mm)", ylabel="density")
show_in_grplot("histogram_pdf", fig)

# Comparing distributions with a model
normal(x, m, s) = exp(-(x - m)^2 / 2s^2) / (s * sqrt(2pi))
x = range(20, 95, length=300)
fig = stephist(young, bins=50, normalize=:pdf, label="young", title="Samples and model",
               xlabel="length (mm)", ylabel="density")
stephist!(fig, adult, bins=50, normalize=:pdf, label="adult")
plot!(fig, x, normal.(x, 50, 8), label="model (young)")
plot!(fig, x, normal.(x, 75, 5), label="model (adult)")
show_in_grplot("stephist", fig; args=["location:2"])

# Two-dimensional histogram with marginals
u = randn(20000)
v = 0.7u .+ 0.5randn(20000)
fig = histogram2d(u, v, bins=(50, 50), title="Correlated samples", xlabel="u", ylabel="v")
show_in_grplot("histogram2d", fig)
show_in_grplot("marginal_heatmap", fig; args=["kind:marginal_heatmap"])

# Contour plots
peaks(x, y) = 3(1 - x)^2 * exp(-x^2 - (y + 1)^2) - 10(x / 5 - x^3 - y^5) * exp(-x^2 - y^2) -
              exp(-(x + 1)^2 - y^2) / 3
x = range(-3, 3, length=101)
y = range(-3, 3, length=81)
z = [peaks(a, b) for b in y, a in x]   # rows are y, columns are x

fig = contour(x, y, z, levels=16, clims=(-8, 8), title="Peaks", xlabel="x", ylabel="y")
show_in_grplot("contour_labels", fig; args=["major_h:1002"])

fig = contourf(x, y, z, levels=16, clims=(-8, 8), title="Peaks", xlabel="x", ylabel="y")
show_in_grplot("contourf", fig)

# 3D surfaces
fig = surface(x, y, z, title="Peaks", xlabel="x", ylabel="y", zlabel="z")
show_in_grplot("surface_peaks", fig; args=["rotation:40", "tilt:75"])

fig = wireframe(x[1:4:end], y[1:4:end], z[1:4:end, 1:4:end], title="Wireframe",
                xlabel="x", ylabel="y", zlabel="z")
show_in_grplot("wireframe", fig)

px, py = 6rand(400) .- 3, 6rand(400) .- 3
fig = surface(px, py, peaks.(px, py), title="Scattered points", xlabel="x", ylabel="y", zlabel="z")
show_in_grplot("trisurface", fig)

# 3D curve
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
show_in_grplot("lorenz", fig)

# Volume
r = range(-6, 6, length=48)
density(x, y, z) = (R = sqrt(x^2 + y^2 + z^2); (3z^2 - R^2)^2 * exp(-R))
fig = plot([density(a, b, c) for a in r, b in r, c in r], seriestype=:volume, title="Hydrogen 3d orbital")
show_in_grplot("volume", fig)

# Measurements with error bars and a fit
time = 0:0.5:10
signal = 10 .- 0.8time .+ 0.6randn(length(time))
offset, slope = [ones(length(time)) time] \ signal
fig = scatter(time, signal, yerror=0.6, label="data", title="Linear fit", xlabel="time (s)", ylabel="signal (V)")
plot!(fig, time, offset .+ slope .* time, label="fit")
show_in_grplot("fit", fig)

# Polar plot
phi = range(0, 2pi, length=400)
fig = plot(phi, abs.(cos.(2phi)), proj=:polar, label="n=2", title="Dipole and quadrupole")
plot!(fig, phi, cos.(phi) .^ 2, label="n=1")
show_in_grplot("polar", fig)

# The scattering curve of grplot-for-plots-users.md
Random.seed!(1)
q = range(0.05, 6, length=40)
model = 120 ./ (1 .+ (2q) .^ 2) .^ 2 .+ 0.05
measured = model .* exp.(0.25 .* randn(40))
fig = scatter(q, measured, label="measured", title="Scattering curve", xlabel="q (1/nm)", ylabel="intensity")
plot!(fig, q, model, label="model")
show_in_grplot("decay_linear", fig)
show_in_grplot("decay_log", fig; args=["y_log:1"])
