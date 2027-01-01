# The examples of ../grplot/grplot_gallery.jl, drawn with the GRM wrapper functions of GR.jl instead of Plots.jl and
# the grplot application.
#
#   julia grm_gallery.jl [names]               show the examples in a GR window
#   julia grm_gallery.jl --svg=<dir> [names]   render them to <dir>/*.svg
#
# --png=<dir> and --pdf=<dir> write these formats instead. Without names, all examples are shown one after the other.
const options = filter(contains(r"^--(svg|png|pdf)="), ARGS)
const names_ = filter(!startswith("--"), ARGS)
const format, outdir = isempty(options) ? (nothing, nothing) : split(last(options)[3:end], '='; limit=2)
if outdir !== nothing
    mkpath(outdir)
    ENV["GKSwstype"] = "100"  # no windows
end

using Random
import GR
const grm = GR.grm

# SVG files are transparent, which makes black text unreadable on dark pages
function add_white_background(file)
    svg = read(file, String)
    write(file, replace(svg, r"<svg[^>]*>" => s"\0\n<rect width=\"100%\" height=\"100%\" fill=\"white\"/>"; count=1))
end

# The arguments are the "key" => value pairs of grm.plot
function show_plot(name, args::Pair...)
    isempty(names_) || name in names_ || return
    println(name)
    grm.clear()  # otherwise, the arguments would be merged into the previous plot
    grm.plot(args...)
    if outdir === nothing
        println("Press enter to continue...")
        readline()
    else
        output = joinpath(outdir, "$name.$format")
        grm.export_plot(output)
        format == "svg" && add_white_background(output)
    end
    return
end

# Plots with several curves have one argument container for each of them
series(args::Pair...) = grm.args_new(args...)

# GRM counts the samples of a histogram itself, but not those of outlines and of two-dimensional histograms
function bin_index(value, edges)
    clamp(floor(Int, (value - first(edges)) / step(edges)) + 1, 1, length(edges) - 1)
end

bin_edges(data, bins) = range(extrema(data)..., length=bins + 1)
bin_centers(edges) = edges[1:end-1] .+ step(edges) / 2

# The outline of a normalized histogram, for the kind "stairs"
function step_histogram(data, bins)
    edges = bin_edges(data, bins)
    density = zeros(bins)
    for value in data
        density[bin_index(value, edges)] += 1 / (length(data) * step(edges))
    end
    return [first(edges); edges], [0; density; 0]
end

function histogram2d(x, y, bins)
    x_edges, y_edges = bin_edges(x, bins), bin_edges(y, bins)
    counts = zeros(bins, bins)
    for (a, b) in zip(x, y)
        counts[bin_index(b, y_edges), bin_index(a, x_edges)] += 1
    end
    counts[counts .== 0] .= NaN  # leave empty bins blank
    return bin_centers(x_edges), bin_centers(y_edges), counts
end

# The first plot
t = 0:0.01:1.99
show_plot("line",
          "series" => [series("x" => t, "y" => 1 .+ sin.(2π .* t), "label" => "sin"),
                       series("x" => t, "y" => 1 .+ cos.(2π .* t), "label" => "cos")],
          "kind" => "line", "title" => "About as simple as it gets", "x_label" => "time (s)",
          "y_label" => "voltage (mV)")

# Heatmap
x = range(-2, 2, length=100)
y = range(-2, 2, length=80)
z = [sin(a^2 + b^2) for b in y, a in x]
show_plot("heatmap", "x" => x, "y" => y, "z" => z, "kind" => "heatmap", "title" => "Waves",
          "x_label" => "x", "y_label" => "y")

# Contour lines
x = range(-1.5, 1.5, length=100)
y = range(-1, 1, length=80)
z = [(a^2 - 1)^2 + b^2 for b in y, a in x]
show_plot("contour", "x" => x, "y" => y, "z" => z, "kind" => "contour", "levels" => 8,
          "title" => "Double well", "x_label" => "x", "y_label" => "y")

# Surface
x = y = range(-10, 10, length=60)
z = [(r = hypot(a, b); sin(r) / r) for b in y, a in x]
show_plot("surface", "x" => x, "y" => y, "z" => z, "kind" => "surface", "title" => "Sombrero",
          "x_label" => "x", "y_label" => "y", "z_label" => "z")

# Histogram with an automatic number of bins
Random.seed!(1)
show_plot("histogram", "x" => randn(1000), "kind" => "histogram", "title" => "Histogram")

# Gallery
Random.seed!(1)

# Pie chart
sources = ["Wind", "Solar", "Biomass", "Hydro", "Coal", "Gas"]
show_plot("pie", "x" => [33.0, 15, 10, 5, 22, 15], "labels" => sources, "kind" => "pie",
          "title" => "Electricity mix")

# Bar plot with positive and negative values
years = 1961:2020
deviation = [0.018(t - 1990) + 0.15sin(1.3t) + 0.1cos(2.9t) for t in years]
# The bars are placed by x_range and start at y_line_pos, by default at the lower edge of the plot
show_plot("bar", "y" => deviation, "x_range" => float.(extrema(years)), "y_line_pos" => 0.0, "kind" => "barplot",
          "title" => "Deviation from the mean", "x_label" => "year", "y_label" => "K")

# Stacked and grouped bars
energy = [45 28 25 41;   # wind, by quarter
          12 19 20  9;   # solar
          20 14 15 21]   # gas
# Each location on the x axis is a series. The containers are created for each plot, since it takes them over.
quarters(args...) = [series("y" => float(quarter), args...) for quarter in eachcol(energy)]
show_plot("bars_stacked", "series" => quarters("y_labels" => ["Wind", "Solar", "Gas"]), "kind" => "barplot",
          "style" => "stacked", "title" => "Electricity by quarter", "x_label" => "quarter", "y_label" => "TWh")
show_plot("bars_grouped", "series" => quarters(), "kind" => "barplot", "style" => "lined",
          "title" => "Electricity by quarter", "x_label" => "quarter", "y_label" => "TWh")

# Histogram, normalized to a probability density by weights
young = 50 .+ 8 .* randn(5000)
adult = 75 .+ 5 .* randn(5000)
lengths, bins = vcat(young, adult), 60
weight = 1 / (length(lengths) * step(bin_edges(lengths, bins)))
show_plot("histogram_pdf", "x" => lengths, "weights" => fill(weight, length(lengths)), "num_bins" => bins,
          "kind" => "histogram", "title" => "Two populations", "x_label" => "length (mm)", "y_label" => "density")

# Comparing distributions with a model; `series_kind` allows for different kinds in one plot
normal(x, m, s) = exp(-(x - m)^2 / 2s^2) / (s * sqrt(2pi))
x = range(20, 95, length=300)
young_x, young_y = step_histogram(young, 50)
adult_x, adult_y = step_histogram(adult, 50)
show_plot("stephist",
          "series" => [series("x" => young_x, "y" => young_y, "series_kind" => "stairs", "step_where" => "post",
                              "label" => "young"),
                       series("x" => adult_x, "y" => adult_y, "series_kind" => "stairs", "step_where" => "post",
                              "label" => "adult"),
                       series("x" => x, "y" => normal.(x, 50, 8), "series_kind" => "line", "label" => "model (young)"),
                       series("x" => x, "y" => normal.(x, 75, 5), "series_kind" => "line", "label" => "model (adult)")],
          "kind" => "line", "location" => 2, "title" => "Samples and model", "x_label" => "length (mm)",
          "y_label" => "density")

# Two-dimensional histogram with marginals
u = randn(20000)
v = 0.7u .+ 0.5randn(20000)
x, y, counts = histogram2d(u, v, 50)
show_plot("histogram2d", "x" => x, "y" => y, "z" => counts, "kind" => "heatmap",
          "title" => "Correlated samples", "x_label" => "u", "y_label" => "v")
show_plot("marginal_heatmap", "x" => x, "y" => y, "z" => counts, "kind" => "marginal_heatmap",
          "marginal_heatmap_kind" => "all", "algorithm" => "sum", "title" => "Correlated samples",
          "x_label" => "u", "y_label" => "v")

# Contour plots
peaks(x, y) = 3(1 - x)^2 * exp(-x^2 - (y + 1)^2) - 10(x / 5 - x^3 - y^5) * exp(-x^2 - y^2) -
              exp(-(x + 1)^2 - y^2) / 3
x = range(-3, 3, length=101)
y = range(-3, 3, length=81)
z = [peaks(a, b) for b in y, a in x]   # rows are y, columns are x

show_plot("contour_labels", "x" => x, "y" => y, "z" => z, "kind" => "contour", "levels" => 16,
          "z_lim" => (-8.0, 8.0), "major_h" => 1002, "title" => "Peaks", "x_label" => "x", "y_label" => "y")
show_plot("contourf", "x" => x, "y" => y, "z" => z, "kind" => "contourf", "levels" => 16,
          "z_lim" => (-8.0, 8.0), "title" => "Peaks", "x_label" => "x", "y_label" => "y")

# 3D surfaces
show_plot("surface_peaks", "x" => x, "y" => y, "z" => z, "kind" => "surface", "rotation" => 40.0, "tilt" => 75.0,
          "title" => "Peaks", "x_label" => "x", "y_label" => "y", "z_label" => "z")
show_plot("wireframe", "x" => x[1:4:end], "y" => y[1:4:end], "z" => z[1:4:end, 1:4:end], "kind" => "wireframe",
          "title" => "Wireframe", "x_label" => "x", "y_label" => "y", "z_label" => "z")

px, py = 6rand(400) .- 3, 6rand(400) .- 3
show_plot("trisurface", "x" => px, "y" => py, "z" => peaks.(px, py), "kind" => "trisurface",
          "title" => "Scattered points", "x_label" => "x", "y_label" => "y", "z_label" => "z")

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
show_plot("lorenz", "x" => p[:, 1], "y" => p[:, 2], "z" => p[:, 3], "kind" => "line3",
          "title" => "Lorenz attractor", "x_label" => "x", "y_label" => "y", "z_label" => "z")

# Volume
r = range(-6, 6, length=48)
density(x, y, z) = (R = sqrt(x^2 + y^2 + z^2); (3z^2 - R^2)^2 * exp(-R))
c = [density(a, b, c) for a in r, b in r, c in r]
show_plot("volume", "c" => vec(c), "c_dims" => size(c), "kind" => "volume", "title" => "Hydrogen 3d orbital")

# Measurements with error bars and a fit
time = 0:0.5:10
signal = 10 .- 0.8time .+ 0.6randn(length(time))
offset, slope = [ones(length(time)) time] \ signal
errors = fill(0.6, length(time))
error_bars = grm.args_new()
grm.args_push(error_bars, "absolute", "nDD", length(time), errors, errors)  # upwards and downwards
show_plot("fit",
          "series" => [series("x" => time, "y" => signal, "error" => error_bars, "series_kind" => "scatter",
                              "label" => "data"),
                       series("x" => time, "y" => offset .+ slope .* time, "series_kind" => "line", "label" => "fit")],
          "kind" => "line", "title" => "Linear fit", "x_label" => "time (s)", "y_label" => "signal (V)")

# Polar plot
phi = range(0, 2pi, length=400)
show_plot("polar",
          "series" => [series("theta" => phi, "r" => abs.(cos.(2phi)), "label" => "n=2"),
                       series("theta" => phi, "r" => cos.(phi) .^ 2, "label" => "n=1")],
          "kind" => "polar_line", "title" => "Dipole and quadrupole")

# The scattering curve of grplot-for-plots-users.md
Random.seed!(1)
q = range(0.05, 6, length=40)
model = 120 ./ (1 .+ (2q) .^ 2) .^ 2 .+ 0.05
measured = model .* exp.(0.25 .* randn(40))
curves() = [series("x" => q, "y" => measured, "series_kind" => "scatter", "label" => "measured"),
            series("x" => q, "y" => model, "series_kind" => "line", "label" => "model")]
show_plot("decay_linear", "series" => curves(), "kind" => "line", "title" => "Scattering curve",
          "x_label" => "q (1/nm)", "y_label" => "intensity")
show_plot("decay_log", "series" => curves(), "kind" => "line", "y_log" => 1, "title" => "Scattering curve",
          "x_label" => "q (1/nm)", "y_label" => "intensity")

grm.finalize()
