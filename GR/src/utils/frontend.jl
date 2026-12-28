## Select keyword arguments from lists
const KEYS_GEOM_ATTRIBUTES = [:accelerate, :algorithm, :alpha, :baseline, :borderwidth, :clabels, :clines, :color, :headsize,
    :horizontal, :label, :linecolor, :linewidth, :markercolor, :markersize, :meshrows, :nbins, :shadelines, :spec, :stairs_position, :xform, :wc]
const KEYS_PLOT_ATTRIBUTES = [:backgroundalpha, :backgroundcolor, :charheight, :clim, :colorbar, :colormap, :font, :keepaspect, :levels, :location, :hold, :overlay_axes, :radians, :ratio, :scale, :scheme, :subplot, :theta_direction, :theta_zero_location, :timestamp, :title,
    :xflip, :xlabel, :xlim, :xlog, :xticks, :xticklabels,
    :yflip, :ylabel, :ylim, :ylog, :yticks, :yticklabels,
    :zflip, :zlabel, :zlim, :zlog, :zticks]

geom_attributes(; kwargs...) = filter(p -> p.first ∈ KEYS_GEOM_ATTRIBUTES, kwargs)
plot_attributes(; kwargs...) = filter(p -> p.first ∈ KEYS_PLOT_ATTRIBUTES, kwargs)

_setargs_default(f, args...; kwargs...) = (args, kwargs)

# Process the keyword arguments common to all plotting functions
function _setcommon!(f; size=nothing, figsize=nothing, dpi=nothing, kwargs...)
    if size !== nothing
        resize!(f; size=size, figsize=figsize, dpi=dpi)
    elseif figsize !== nothing || dpi !== nothing
        resize!(f; figsize=figsize, dpi=dpi)
    end
    kwargs = (; kwargs...)
    if haskey(kwargs, :location)
        kwargs = (; kwargs..., location=lookup(kwargs.location, LOCATIONS))
    elseif haskey(kwargs, :labels)
        kwargs = (; kwargs..., location=1)
    end
    return kwargs
end

# Assign the labels given by the keyword argument `labels` to the new geometries
function _setlabels(geoms; labels=(), kwargs...)
    [i <= length(labels) ? Geometry(g; label=String(labels[i])) : g for (i, g) in enumerate(geoms)]
end

# Draw different series in recursive calls, `calls` being functions that
# take the keyword arguments
function _plotseries!(calls, f; labels=nothing, kwargs...)
    p = currentplot(f)
    holdstate = get(kwargs, :hold, get(p.attributes, :hold, false))
    previous = holdstate ? length(p.geoms) : 0
    for call in calls
        call(kwargs)
        p = currentplot(f)
        hold!(p, true)
    end
    hold!(p, holdstate)
    if labels !== nothing
        new = previous+1:length(p.geoms)
        p.geoms = [p.geoms[1:previous]; _setlabels(p.geoms[new]; labels=labels)]
        legend!(p; location=get(kwargs, :location, 1))
    end
    return f
end

"""
    @plotfunction(fname, options...)

Macro to create plotting functions. E.g. `@plotfunction plot` creates two
functions:

    * `plot!(f::Figure, args...; kwargs...)`
    * `plot(args...; kwargs...)`

The first of those functions (the one whose name ends with an exclamation)
edits the figure given as first argument, replacing its last plot by a new
one. The second function (the one without exclamation) creates the plot in the
current figure. How those functions work depends on the options that are passed
after the function name to the macro. Those options are expressed in the fashion
of keyword argments, i.e. as `key = value`, and they can be the following:

* **`geom`**: a `Symbol` with the name of the kind of the `Geometry` that is created.
* **`axes`**: a `Symbol` with the name of the kind of the `Axes` that are created.
* **`plotkind`**: a `Symbol` with the name of the plot kind (only needed as meta-data).
    If this option is not given, the name of the function is used by default.
* **`setargs`**: a function that takes the positional and keyword arguments that are
    passed to the functions, and returns: (a) a tuple of positional arguments
    to be passed to the function [`geometries`](@ref)), and
    (b) the set of keyword arguments that are passed to the constructor of
    geometries, axes, and the plot object. If `setargs` is not defined, the
    positional and keyword arguments are returned untransformed.
* **`kwargs`**: a named tuple with extra keyword arguments that are passed to
    the constructors of geometries, axes and the plot object.
* **`docstring`**: the documentation string that will be assigned to the plotting function.
"""
macro plotfunction(fname, options...)
    # Parse options - minimum geom and axes
    dict_op = Dict{Symbol, Any}()
    for op in options
        if typeof(op) <: Expr && op.head ∈ (:(=), :kw)
            dict_op[op.args[1]] = op.args[2]
        end
    end
    if !haskey(dict_op, :geom)
        throw(ArgumentError("`geom` not specified"))
    end
    if !haskey(dict_op, :axes)
        throw(ArgumentError("`axes` not specified"))
    end
    # Define functions
    geom_k = dict_op[:geom]
    axes_k = dict_op[:axes]
    setargs_fun = get(dict_op, :setargs, _setargs_default)
    plotkind = get(dict_op, :kind, Symbol(fname))
    def_kwargs = get(dict_op, :kwargs, NamedTuple())
    fname! = Symbol(fname, :!)
    expr = quote
        function $(fname!)(f::GRUtils.Figure, args...; kwargs...)
            kwargs = GRUtils._setcommon!(f; $(def_kwargs)..., kwargs...)
            p = GRUtils.currentplot(f)
            if haskey(kwargs, :hold)
                holdstate = kwargs[:hold]
            else
                holdstate = get(p.attributes, :hold, false)
            end
            if holdstate
                # Keep all attributes
                kwargs = (; p.attributes..., kwargs...)
                args, kwargs = $setargs_fun(f, args...; kwargs...)
                newgeoms = GRUtils.geometries(Symbol($geom_k), args...; GRUtils.geom_attributes(;kwargs...)...)
                geoms = [p.geoms; GRUtils._setlabels(newgeoms; kwargs...)]
            else
                # Only keep previous subplot
                kwargs = (subplot = p.attributes[:subplot], kwargs...)
                args, kwargs = $setargs_fun(f, args...; kwargs...)
                geoms = GRUtils.geometries(Symbol($geom_k), args...; GRUtils.geom_attributes(;kwargs...)...)
                geoms = GRUtils._setlabels(geoms; kwargs...)
            end
            axes = GRUtils.Axes(Symbol($axes_k), geoms; kwargs...)
            GRUtils.makeplot!(f.plots[end], axes, geoms; kind=$plotkind, GRUtils.plot_attributes(; kwargs...)...)
            return f
        end
        $fname(args...; kwargs...) = $fname!(GRUtils.gcf(), args...; kwargs...)
    end
    # Add docstrings if available
    if haskey(dict_op, :docstring)
        push!(expr.args, quote @doc $(dict_op[:docstring]) $fname end)
    end
    esc(expr)
end

function _setargs_line(f, args...; kwargs...)
    if typeof(args[end]) <: AbstractString
        kwargs = (spec=args[end], kwargs...)
        args = args[1:end-1]
    end
    return (args, kwargs)
end

function _setargs_plot(f, args...; kwargs...)
    args, kwargs = _setargs_line(f, args...; kwargs...)
    if length(args) == 3 && isa(args[3], AbstractVector{<:Real}) # values of the color scale
        args = (args[1], args[2], emptyvector(Float64), args[3])
    end
    return (args, kwargs)
end

@plotfunction(plot, geom = :line, axes = :axes2d, setargs=_setargs_plot, kind = :line, docstring="""
    plot(x[, y, spec; kwargs...])
    plot(x1, y1, x2, y2...; kwargs...)
    plot(x1, y1, spec1...; kwargs...)

Draw one or more line plots.

Lines are defined by the `x` and `y` coordinates of the connected points, given as
numeric vectors, and optionally the format string `spec` that defines the line
and marker style and color as in
[matplotlib](https://matplotlib.org/3.1.1/api/_as_gen/matplotlib.pyplot.plot.html).

The `y` vector can be replaced by a callable that defines the Y coordinates as a
function of the X coordinates.

Multiple lines can be defined by pairs of `x` and `y` coordinates (and optionally
their format strings), passed sequentially as arguments of `plot`.
Alternatively, if various lines have the same X coordinates, their Y values can
be grouped as columns in a matrix.

If no `spec` is given, the series will be plotted as solid lines with a
predefined sequence of colors.

Additionally, specifications of lines and markers can be defined by keyword arguments:

* `linewidth`: line width scale factor.
* `markersize`: marker size scale factor.
* `linecolor`: hexadecimal RGB color code for the line.
* `markercolor`: hexadecimal RGB color code for the markers.

This function can receive a single numeric vector or matrix, which will be
interpreted as the Y coordinates; in such case the X coordinates will be a
sequence of integers starting at 1.

# Examples

```julia
$(_example("plot"))
```
""")

function _setargs_stairs(f, args...; kwargs...)
    stairs_position_str = get(kwargs, :where, "mid")
    if stairs_position_str == "mid"
        stairs_position = 0.0
    elseif stairs_position_str == "post"
        stairs_position = 1.0
    elseif stairs_position_str == "pre"
        stairs_position = -1.0
    else
        throw(ArgumentError("""`where` must be one of `"mid"`, `"pre"` or `"post"`"""))
    end
    return _setargs_line(f, args...; stairs_position=stairs_position, kwargs...)
end

@plotfunction(stairs, geom = :stairs, axes = :axes2d, setargs=_setargs_stairs, docstring="""
    stairs(x[, y, spec; kwargs...])
    stairs(x1, y1, x2, y2...; kwargs...)
    stairs(x1, y1, spec1...; kwargs...)

Draw one or more staircase or step plots.

The coordinates and format of the stair outlines are defined as for line plots
(cf. [`plot`](@ref)).

Additionally, the keyword argument `where` can be used to define where the "stairs"
(vertical discontinuities between Y values) shoud be placed:

* `where = "pre"` to make the steps stop at each point (`x[i]`, `y[i]`),
    starting at the previous `x` coordinate except for the first point.
* `where = "post"` to make the steps start at each point (`x[i]`, `y[i]`),
    stopping at the next `x` coordinate except for the last point.
* `where = "mid"` (default) to make the steps go through each point (`x[i]`, `y[i]`)
    starting and ending in the middle of the surrounding x-intervals,
    except for the first and last points.

# Examples

```julia
$(_example("stairs"))
```
""")

function _setargs_stem(f, args...; baseline=0.0, kwargs...)
    args, kwargs = _setargs_line(f, args...; kwargs...)
    if length(args) == 1
        x, y = eltype(args[1]) <: Complex ? (real.(args[1]), imag.(args[1])) : (1:length(matchshapes(args[1])[1][:, 1]), args[1])
        args = ()
    else
        x, y = args[1], args[2]
        args = args[3:end]
    end
    isa(y, Function) && (y = y.(x))
    x, y = matchshapes(x, y)
    # Coordinates of the baseline, before the actual data
    x = [minimum(x, dims=1); maximum(x, dims=1); x]
    y = [fill(float(baseline), 2, size(y, 2)); y]
    x, y = (size(a, 2) == 1 ? vec(a) : a for a in (x, y))
    return ((x, y, args...), kwargs)
end

@plotfunction(stem, geom = :stem, axes = :axes2d, setargs=_setargs_stem, docstring="""
    stem(x[, y, spec; kwargs...])
    stem(x1, y1, x2, y2...; kwargs...)
    stem(x1, y1, spec1...; kwargs...)

Draw a stem plot

The coordinates and format of the stems and markers are defined as for line plots
(cf. [`plot`](@ref)).

Additionally, the keyword argument `baseline` can be used to define the
Y coordinate where stems should start from.

# Examples

```julia
$(_example("stem"))
```
""")

function _setargs_errorbar(f, x, y, args...; kwargs...)
    if typeof(args[end]) <: AbstractString
        kwargs = (; spec=args[end], kwargs...)
        return _setargs_errorbar(f, x, y, args[1:end-1]...; kwargs...)
    end
    # Define bar size
    if length(args) == 0
        throw(ArgumentError("errorbar sizes not defined"))
    else
        low = args[1]
        high = (length(args)==1) ? low : args[2]
    end
    if length(low) == 1
        low = repeat(low, length(x))
    end
    if length(high) == 1
        high = repeat(high, length(x))
    end
    # Cap width
    horizontal = get(kwargs, :horizontal, false)
    if haskey(kwargs, :capwidth)
        w = kwargs[:capwidth]/2
    elseif horizontal
        w = 0.015 * (maximum(y) - minimum(y))
    else
        w = 0.015 * (maximum(x) - minimum(x))
    end
    # Coordinates
    if horizontal
        x3 = (x' .+ [-vec(low)'; zeros(1, length(x)); vec(high)'])[:]
        y3 = (y' .+ [-w; 0.0; w])[:]
    else
        x3 = (x' .+ [-w; 0.0; w])[:]
        y3 = (y' .+ [-vec(low)'; zeros(1, length(y)); vec(high)'])[:]
    end
    return ((x3, y3), kwargs)
end

@plotfunction(errorbar, geom = :errorbar, axes = :axes2d, setargs=_setargs_errorbar, docstring="""
    errorbar(x, y, err[, spec; kwargs...])
    errorbar(x, y, errlow, errhigh[, spec; kwargs...])

Draw a series of error bars.

Error bars are defined by their `x` and `y` coordinates, and the size of the
error bars at either of each `(x, y)` point. For symmetric error bars,
only a vector `err` is required, such that their total size will be `2 .* err`.
For asymmetric error bars, two vectors `errlow` and `errhigh` are required,
such that the size of the error bars will be `errlow .+ errhigh`.

The optional format string `spec` defines the style and color of the lines
of error bars and the markers at `(x, y)`, as in
[matplotlib](https://matplotlib.org/3.1.1/api/_as_gen/matplotlib.pyplot.plot.html).
If no `specs` are given, the error bars will be plotted as solid lines with a
predefined sequence of colors, without markers.

Additionally, the following keyword arguments can be used to modify the aspect
of the error bars:

* `linewidth::Float64`: line width scale factor.
* `markersize::Float64`: marker size scale factor.
* `linecolor`: hexadecimal RGB color code for the line.
* `horizontal::Bool`: set it to `true` to draw horizontal error bars).
* `capwidth`: fixed value of the width of the bar "caps", in units of
    the X axis (or Y axis if `horizontal` is `true`). If it is not given,
    the cap width will be automatically adjusted to 0.3 times the mean
    separation between data points.

# Examples

```julia
$(_example("errorbar"))
```
""")

function _setargs_polar(f, x, y, args...; kwargs...)
    if !get(kwargs, :radians, true)
        x = collect(x) .* (π/180)
    end
    _setargs_line(f, x, y, args...; kwargs...)
end

# Only the radii (or complex numbers)
_setargs_polar(f, y; kwargs...) = _setargs_polar(f, 1:length(y), y; kwargs...)
_setargs_polar(f, y, spec::AbstractString; kwargs...) = _setargs_polar(f, 1:length(y), y, spec; kwargs...)
_setargs_polar(f, z::AbstractVecOrMat{<:Complex}; kwargs...) = _setargs_polar(f, real.(z), imag.(z); kwargs...)

@plotfunction(polar, geom = :polarline, axes = :polar, setargs=_setargs_polar,
kwargs = (ratio=1.0,), docstring="""
    polar(angle, radius[, spec; kwargs...])

Draw one or more polar plots.

The first coordinate the represents the angle, and the second the
radius of the line points. The rest is defined as for line plots,
except that the first variable (`angle`) is always required.
(cf. [`plot`](@ref)).

The first variable is by default considered to be radians, and the angular
labels of the grid are shown as factors of π. Use the keyword argument
`radians = false` to pass and show angles in degrees.

Angles grow counterclockwise, starting from the right-hand side ("east"). Use
`theta_direction = -1` to make them grow clockwise, and `theta_zero_location` with
`"N"`, `"W"` or `"S"` to start from other side.

!!! note

    Logarithmic and reversed scales ar disabled in polar plots

# Examples

```julia
$(_example("polar"))
```
""")

# Recursive call in case of multiple x-y pairs
for fun = [:plot!, :stairs!, :stem!, :polar!]
    @eval function $fun(f::Figure, x, y, u, v, args...; kwargs...)
        if typeof(u) <: AbstractString
            first, rest = (x, y, u), (v, args...)
        else
            first, rest = (x, y), (u, v, args...)
        end
        _plotseries!((kw -> $fun(f, first...; kw...), kw -> $fun(f, rest...; kw..., hold=true)), f; kwargs...)
    end
end

@plotfunction(scatter, geom = :scatter, axes = :axes2d, kwargs=(colorbar=true,),
docstring="""
    scatter(x[, y, size, color; kwargs...])

Draw a scatter plot.

Points are defined by their `x` and `y` coordinates, given as numeric vectors.
Additionally, values for markers' `size` and `color` can be provided.
Size values will determine the marker size in percent of the regular size,
and color values will be used in combination with the current colormap.

The last variable can be replaced by a callable that defines it as a
function of the previous variables.

This function can receive a single numeric vector or matrix, which will be
interpreted as the Y coordinates; in such case the X coordinates will be a
sequence of integers starting at 1.

# Examples

```julia
$(_example("scatter"))
```
""")

# horizontal and vertical coordinates of bar edges
function barcoordinates(heights; barwidth=0.8, baseline=0.0, kwargs...)
    n = length(heights)
    halfw = barwidth/2
    wc = zeros(2n)
    hc  = zeros(2n)
    for (i, value) in enumerate(heights)
        wc[2i-1] = i - halfw
        wc[2i]   = i + halfw
        hc[2i-1] = baseline
        hc[2i]   = value
    end
    (wc, hc)
end

function barcoordinates(heights::AbstractMatrix; barposition="grouped", kwargs...)
    if barposition == "grouped"
        groupedbars(heights; kwargs...)
    elseif barposition == "stacked"
        stackedbars(heights; kwargs...)
    else
        throw(ArgumentError("""`barposition` must be `"grouped"` or `"stacked"`"""))
    end
end

# stacked bar coordinates
function stackedbars(heights; barwidth=0.8, baseline=0.0, kwargs...)
    n, m = size(heights)
    halfw = barwidth/2
    wc = zeros(2n, m)
    hc  = zeros(2n, m)
    bases = repeat([baseline], n)
    for c=1:m, r=1:n
        value = heights[r, c]
        wc[2r-1, c] = r - halfw
        wc[2r, c]   = r + halfw
        hc[2r-1, c] = bases[r]
        hc[2r, c]   = bases[r] + value
        bases[r] = hc[2r, c]
    end
    (wc, hc)
end

# grouped bar coordinates
function groupedbars(heights; barwidth=0.8, baseline=0.0, kwargs...)
    n, m = size(heights)
    halfw = barwidth/2m
    wc = zeros(2n, m)
    hc  = zeros(2n, m)
    for c=1:m, r=1:n
        value = heights[r, c]
        offset = (2c - 1 - m) * halfw
        wc[2r-1, c] = r - halfw + offset
        wc[2r, c]   = r + halfw + offset
        hc[2r-1, c] = baseline
        hc[2r, c]   = value
    end
    (wc, hc)
end

function _setargs_bar(f, labels, heights; fillcolor=nothing, horizontal=false, kwargs...)
    if fillcolor ≠ nothing # deprecate?
        kwargs = (; color=fillcolor, kwargs...)
    end
    wc, hc = barcoordinates(heights; kwargs...)
    if horizontal
        args = (hc, wc)
        tickoptions = (yticks = (1,1), yticklabels = string.(labels), horizontal = 1.0)
    else
        args = (wc, hc)
        tickoptions = (xticks = (1,1), xticklabels = string.(labels))
    end
    return (args, (; tickoptions..., kwargs...))
end

function _setargs_bar(f, heights; kwargs...)
    n = length(heights)
    _setargs_bar(f, string.(1:n), heights; kwargs...)
end

@plotfunction(barplot, geom = :bar, axes = :axes2d, setargs=_setargs_bar, docstring="""
    bar(labels, heights; kwargs...)
    bar(heights; kwargs...)

Draw a bar plot.

If no specific labels are given, the bars are labelled with integer
numbers starting from 1.

If `heights` is a matrix, each column is taken as a different set of data,
which are represented as bars of different colors.
Use the keyword argument `barposition` with the values `"grouped"` (default)
or `"stacked"` to control if the bars are positioned side by side or
stacked on top of the previous series.

The keyword arguments `barwidth`, `baseline` and `horizontal`
can also be used to modify the aspect of the bars, which by default is:

* `barwidth = 0.8` (80% of the separation between bars).
* `baseline = 0.0` (bars starting at zero).
* `horizontal = false` (vertical bars)

The color of the bars is selected automatically, unless
a specific hexadecimal RGB color code is given through
the keyword argument `color`.

# Examples

```julia
$(_example("barplot"))
```
""")


# https://github.com/JuliaLang/julia/pull/39071/commits/874e6412fadd78b7e58deba7dc02a02f6af342cf
function logrange(lo, hi, n::Integer)
    lo, hi = promote(lo, hi)
    if lo>0 && hi>0
        (exp(x) for x in range(log(lo), log(hi), length=n))
    elseif lo<0 && hi<0
        (-exp(x) for x in range(log(-lo), log(-hi), length=n))
    else
        throw(DomainError((lo, hi), "logrange requires that first and last elements are both positive, or both negative"))
    end
end


# Coordinates of the bars of a histogram of the values in `x`
function hist(x, nbins=0, baseline=0.0, log_scale=false)
    if nbins <= 1
        nbins = round(Int, 3.3 * log10(length(x))) + 1
    end
    xmin, xmax = extrema(x)
    if log_scale
        edges = collect(logrange(xmin, xmax, nbins + 1))
    else
        edges = range(xmin, stop = xmax, length = nbins + 1)
    end
    counts = zeros(nbins)
    buckets = Int[max(2, min(searchsortedfirst(edges, xᵢ), length(edges)))-1 for xᵢ in x]
    for b in buckets
        counts[b] += 1
    end
    wc = zeros(2nbins)
    hc  = zeros(2nbins)
    for (i, value) in enumerate(counts)
        wc[2i-1] = edges[i]
        wc[2i]   = edges[i+1]
        hc[2i-1] = baseline
        hc[2i]   = value
    end
    (wc, hc)
end

function _setargs_hist(f, x; nbins = 0, fillcolor=nothing, horizontal = false, kwargs...)
    if fillcolor ≠ nothing # deprecate?
        kwargs = (; color=fillcolor, kwargs...)
    end
    # Define baseline - 0.0 by default, unless using log scale
    if !horizontal && get(kwargs, :ylog, false) || horizontal && get(kwargs, :xlog, false)
        baseline = 1.0
    else
        baseline = 0.0
    end
    bins_log_scale =  !horizontal && get(kwargs, :xlog, false) || horizontal && get(kwargs, :ylog, false)
    wc, hc = hist(x, nbins, baseline, bins_log_scale)
    args = horizontal ? (hc, wc) : (wc, hc)
    return (args, horizontal ? (; kwargs..., horizontal = 1.0) : kwargs)
end

@plotfunction(histogram, geom = :bar, axes = :axes2d, kind = :hist, setargs = _setargs_hist,
docstring="""
    histogram(data; kwargs...)

Draw a histogram of `data`.

The following keyword arguments can be supplied:

* `nbins`: Number of bins; by default, or if a number smaller than 1 is given,
    the number of bins is computed as `3.3 * log10(n) + 1`,  with `n` being the
    number of elements in `data`.
* `horizontal`: whether the histogram should be horizontal (`false` by default).
* `color`: hexadecimal RGB color code for the bars.

!!! note

    If the vertical axis (or the horizontal axis if `horizontal == true`) is set
    in logarithmic scale, the bars of the histogram will start at 1.0.

# Examples

```julia
$(_example("histogram"))
```
""")

function _setargs_polarhist(f, x; kwargs...)
    if get(kwargs, :fullcircle, false)
        minval, maxval = extrema(x)
        x = (collect(x) .- minval) .* (2π / (maxval - minval))
    elseif !get(kwargs, :radians, true)
        x = collect(x) .* π / 180
    end
    _setargs_hist(f, x; kwargs..., horizontal=false)
end

@plotfunction(polarhistogram, geom = :polarhist, axes = :polar, kind = :polarhist,
setargs = _setargs_polarhist, kwargs = (ratio=1.0, overlay_axes=true), docstring="""
    polarhistogram(data; kwargs...)

Draw a polar histogram of angle values contained in `data`.

The following keyword arguments can be supplied:

* `nbins`: Number of bins; by default, or if a number smaller than 1 is given,
    the number of bins is computed as `3.3 * log10(n) + 1`,  with `n` being the
    number of elements in `data`.
* `radians`: Set this argument to `false` to pass and show the angles as degrees.
    By default, `data` is assumed to be radians and the angular labels of the
    grid are presented as factors of π.
* `fullcircle`: Set this argument to `true` to scale the angular coordinates of
    the histogram and make the bars span over the whole circle.
* `color`: hexadecimal RGB color code for the bars.

!!! note

    Logarithmic and reversed scales ar disabled in polar plots

# Examples

```julia
$(_example("polarhistogram"))
```
""")

@plotfunction(plot3, geom = :line3d, axes = :axes3d, kwargs = (ratio=1.0, render3d=1), setargs=_setargs_line, docstring="""
    plot3(x, y, z[, spec; kwargs...])
    plot3(x1, y1, z1, x2, y2, z2...; kwargs...)
    plot3(x1, y1, z1, spec1...; kwargs...)

Draw one or more three-dimensional line plots.

Lines are defined by the `x`, `y` and `z` coordinates of the connected points,
given as numeric vectors, and optionally the format string `spec` that defines
the line and marker style and color as in
[matplotlib](https://matplotlib.org/3.1.1/api/_as_gen/matplotlib.pyplot.plot.html).

The `z` vector can be replaced by a callable that defines the Z coordinates as a
function of the X and Y coordinates.

Multiple lines can be defined by triplets of `x`, `y` and `z` coordinates (and
optionally their format strings), passed sequentially as arguments of `plot3`.

If no `specs` are given, the series will be plotted as solid lines with a
predefined sequence of colors.

Additionally, specifications of lines and markers can be defined by keyword arguments:

* `linewidth`: line width scale factor.
* `markersize`: marker size scale factor.
* `linecolor`: hexadecimal RGB color code for the line.
* `markercolor`: hexadecimal RGB color code for the markers.

# Examples

```julia
$(_example("plot3"))
```
""")

function plot3!(f::Figure, x, y, z, u, v, args...; kwargs...)
    if typeof(u) <: AbstractString
        first, rest = (x, y, z, u), (v, args...)
    else
        first, rest = (x, y, z), (u, v, args...)
    end
    _plotseries!((kw -> plot3!(f, first...; kw...), kw -> plot3!(f, rest...; kw..., hold=true)), f; kwargs...)
end

# Quiver:

# Arrow head corners for a given relative size
# The arrow flanks are 22.5º away from (u,v)
# The point of the arrow is at (0, 0)
# Arrows are scaled by xf, yf in the X, Y axes
function arrowhead(u, v, hsize, xf, yf)
    x1 = -0.1848 * hsize * u - 0.0765 * hsize * v *xf
    x2 = x1 + 0.1531 * hsize * v *xf
    y1 = -0.1848 * hsize * v + 0.0765 * hsize * u * yf
    y2 = y1 - 0.1531 * hsize * u * yf
    return (x1, x2, y1, y2)
end

# Calculate the x and y factors taking into account
# the ranges of the area covered by the arrows
function quiver_xyfactors(x, y, u, v)
    xrange = max(maximum(x), maximum(x.+u)) - min(minimum(x), minimum(x.+u))
    yrange = max(maximum(y), maximum(y.+v)) - min(minimum(y), minimum(y.+v))
    xrange = max(xrange, 0.01*yrange)
    yrange = max(yrange, 0.01*xrange)
    xf = xrange/yrange
    yf = yrange/xrange
    return xf, yf
end

function _setargs_quiver(f, x, y, u, v, spec=""; arrowscale=1.0, kwargs...)
    n = length(x)
    xa = zeros(2n)
    ya = zeros(2n)
    for i = 1:n
        j = 2i - 1
        xa[j] = x[i]
        xa[j+1] = x[i] + arrowscale*u[i]
        ya[j] = y[i]
        ya[j+1] = y[i] + arrowscale*v[i]
    end
    if !isempty(spec)
        kwargs = (; spec=spec, kwargs...)
    end
    return ((xa, ya), kwargs)
end

@plotfunction(quiver, geom = :quiver, axes = :axes2d, setargs = _setargs_quiver, docstring="""
    quiver(x, y, u, v[, spec; kwargs...])

Draw a vector field at points `(x,y)` with arrows
of size `(u,v)`.

The style and color of the arrow lines and -- optionally --
the markers drawn at the `(x,y)` points can be configured through the
format string `spec` and keyword arguments, as in [`plot`](@ref) and other functions.

Use the keyword arguments `arrowscale` and `headsize` to give a scale factor
for the size of the arrows and their heads.

# Examples

```julia
$(_example("quiver"))
```
""")

function _setargs_quiver3(f, x, y, z, u, v, w, spec=""; arrowscale=1.0, kwargs...)
    n = length(x)
    xa = zeros(2n)
    ya = zeros(2n)
    za = zeros(2n)
    for i = 1:n
        j = 2i - 1
        xa[j] = x[i]
        xa[j+1] = x[i] + arrowscale*u[i]
        ya[j] = y[i]
        ya[j+1] = y[i] + arrowscale*v[i]
        za[j] = z[i]
        za[j+1] = z[i] + arrowscale*w[i]
    end
    if !isempty(spec)
        kwargs = (; spec=spec, kwargs...)
    end
    return ((xa, ya, za), kwargs)
end

@plotfunction(quiver3, geom = :quiver3, axes = :axes3d, setargs = _setargs_quiver3,
kwargs = (ratio=1.0, render3d=1), docstring="""
    quiver3(x, y, z, u, v, w[, spec; kwargs...])

Draw a three-dimensional vector field at points `(x,y,z)` with arrows
of size `(u,v,w)`.

The style and color of the arrow lines and -- optionally --
the markers drawn at the `(x,y,z)` points can be configured through the
format string `spec` and keyword arguments, as in [`plot`](@ref) and other functions.

Use the keyword argument `arrowscale` to give a scale factor for the size of the arrows.

!!! note

    Unlike in the case of 2d [`quiver`](@ref) plots, the 3-D arrows of
    `quiver3` do not have heads.

# Examples

```julia
$(_example("quiver3"))
```
""")

_setargs_scatter3(f, x, y, z; kwargs...) = ((x,y,z), kwargs)
_setargs_scatter3(f, x, y, z, c; kwargs...) = ((x,y,z,c), (;colorbar=true, kwargs...))

@plotfunction(scatter3, geom = :scatter3, axes = :axes3d, setargs = _setargs_scatter3,
kwargs = (ratio=1.0, render3d=1), docstring="""
    scatter3(x, y, z[, color; kwargs...])

Draw a three-dimensional scatter plot.

Points are defined by their `x`, `y` and `z` coordinates, given as numeric vectors.
Additionally, values for markers' `color` can be provided, which will be used in
combination with the current colormap.

The last variable can be replaced by a callable that defines it as a
function of the previous variables.

# Examples

```julia
$(_example("scatter3"))
```
""")

# Contour arguments for different inputs:
# Coordinates (x, y, z) and countour line levels
function _setargs_contour(f, x, y, z, h; clabels=nothing, kwargs...)
    # `clabels` can be a flag to label all the levels
    if isa(clabels, Bool)
        colored = get(kwargs, :colorbar, true)
        kwargs = (; kwargs..., clabels = colored ? 1000.0 + clabels : float(clabels))
    elseif clabels !== nothing
        kwargs = (; kwargs..., clabels = float(clabels))
    end
    if length(x) == length(y) == length(z)
        x, y, z = GR.gridit(vec(x), vec(y), vec(z), 200, 200)
    else
        z = z'
    end
    if get(kwargs, :colorbar, true)
        majorlevels = get(kwargs, :majorlevels, 0)
        clabels = float(1000 + majorlevels)
        kwargs = (; colorbar = true, clabels = clabels, kwargs...)
    else
        majorlevels = get(kwargs, :majorlevels, 1)
        clabels = float(majorlevels)
        kwargs = (; clabels = clabels, kwargs...)
    end
    if majorlevels ≠ 0
        kwargs = (; kwargs..., ratio = 1.0)
    end
    return ((vec(x), vec(y), vec(z), vec(h)), kwargs)
end

# Coordinates (x, y, z) with contour lines automatically calculated
function _setargs_contour(f, x, y, z; levels = nothing, kwargs...)
    if isa(levels, AbstractVector)
        return _setargs_contour(f, x, y, z, float.(levels); levels = levels, kwargs...)
    elseif levels === nothing
        levels = 20
    else
        kwargs = (; levels = Int(levels), kwargs...)
    end
    (x, y, z, _), kwargs = _setargs_contour(f, x, y, z, []; kwargs...)
    levels = Int(levels)
    zmin, zmax = get(kwargs, :zlim, (_min(z), _max(z)))
    hmin, hmax = GR.adjustrange(zmin, zmax)
    h = range(hmin, stop = hmax, length = levels + 1)
    return ((x, y, z, h), kwargs)
end

# z values are calculated from a function
function _setargs_contour(f, x, y, fz::Function, args...; kwargs...)
    z = fz.(transpose(vec(x)), vec(y))
    _setargs_contour(f, x, y, z, args...; kwargs...)
end

# z values alone, without x,y coordinates
function _setargs_contour(f, z; kwargs...)
    sz = size(z)
    _setargs_contour(f, 1:sz[2], 1:sz[1], z; kwargs...)
end

function _setargs_contour(f, z, h; kwargs...)
    sz = size(z)
    _setargs_contour(f, 1:sz[2], 1:sz[1], z, h; kwargs...)
end

@plotfunction(contour, geom = :contour, axes = :axes3d, setargs = _setargs_contour,
kwargs = (rotation=0, tilt=90), docstring="""
    contour([x, y,] z; kwargs...)

Draw a contour plot.

The current colormap is used to display a either a series of
points or a two-dimensional array as a contour plot. It can receive one
of the following:

- `x` values, `y` values and `z` values.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a set of `z` values on a *N*×*M* grid.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a callable to determine `z` values.
- `z` values on a *N*×*M* grid, with the *x* and *y* axes
    defined as the indices of the columns and rows of the grid, respectively.

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

Contour lines are colored by default, using the current colormap as color scale.
Colored lines can be disabled by removing the color bar (with keyword argument
`colorbar == false`).

The following keyword arguments can be provided to set the number and aspect of
the contour lines:

* `levels::Int`, the number of contour lines that will be fitted to the data
    (20 by default).
* `majorlevels::Int`, the number of levels between labelled contour lines
    (no labels by default for colored lines, all lines labelled by default
    if color is removed).

# Examples

```julia
$(_example("contour"))
```
""")

@plotfunction(contourf, geom = :contourf, axes = :axes3d, setargs = _setargs_contour,
kwargs = (rotation=0, tilt=90, tickdir=-1), docstring="""
    contourf([x, y,] z; kwargs...)

Draw a filled contour plot.

The current colormap is used to display a either a series of
points or a two-dimensional array as a filled contour plot. It can receive one
of the following:

- `x` values, `y` values and `z` values.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a set of `z` values on a *N*×*M* grid.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a callable to determine `z` values.
- `z` values on a *N*×*M* grid, with the *x* and *y* axes
    defined as the indices of the columns and rows of the grid, respectively.

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

The following keyword arguments can be provided to set the number and aspect of
the contour lines:

* `levels::Int`, the number of contour lines that will be fitted to the data
    (20 by default).
* `majorlevels::Int`, the number of levels between labelled contour lines
    (no labels by default).

# Examples

```julia
$(_example("contourf"))
```
""")

_setargs_tricont(f, x, y, z, h; kwargs...) = ((x, y, z, h), kwargs)

function _setargs_tricont(f, x, y, z; levels = 20, kwargs...)
    isa(levels, AbstractVector) && return _setargs_tricont(f, x, y, z, float.(levels); kwargs...)
    levels = Int(levels)
    zmin, zmax = get(kwargs, :zlim, (_min(z), _max(z)))
    hmin, hmax = GR.adjustrange(zmin, zmax)
    h = range(hmin, stop = hmax, length = levels)
    return ((x, y, z, h), kwargs)
end

function _setargs_tricont(f, x, y, fz::Function, args...; kwargs...)
    z = fz.(transpose(vec(x)), vec(y))
    _setargs_tricont(f, x, y, z, args...; kwargs...)
end

@plotfunction(tricont, geom = :tricont, axes = :axes3d, setargs = _setargs_tricont,
kwargs = (colorbar=true, rotation=0, tilt=90), docstring="""
    tricont(x, y, z; kwargs...)

Draw a triangular contour plot.

The current colormap is used to display a series of points
as a triangular contour plot. `z` values are interpolated between `x` and `y`
values through [Delaunay triangulation](http://mathworld.wolfram.com/DelaunayTriangulation.html).

The number of contour lines can be set by the keyword argument `levels`
(by default `levels = 20`).

!!! note

    If the series of points is concave, there may be interpolation artifacts on
    the edges of the plot, as the interpolation may occur in very acute triangles.

# Examples

```julia
$(_example("tricont"))
```
""")

# Parametric surface
function _setargs_surface(f, x::AbstractMatrix, y::AbstractMatrix, z::AbstractMatrix; kwargs...)
    if !(size(x) == size(y) == size(z)) || any(size(z) .== 1)
        return _setargs_surface(f, vec(x), vec(y), length(x) == length(y) == length(z) ? vec(z) : z; kwargs...)
    end
    ((vec(x), vec(y), vec(z), vec(z)), (; kwargs..., accelerate = 1.0, meshrows = float(size(z, 1))))
end

function _setargs_surface(f, x, y, z; accelerate = true, kwargs...)
    if length(x) == length(y) == length(z)
        x, y, z = GR.gridit(vec(x), vec(y), vec(z), 200, 200)
    else
        z = z'
    end
    accelerate = Bool(accelerate) ? 1.0 : 0.0
    ((vec(x), vec(y), vec(z), vec(z)), (; accelerate = accelerate, kwargs...))
end

# z values are calculated from a function
function _setargs_surface(f, x, y, fz::Function, args...; kwargs...)
    z = fz.(transpose(vec(x)), vec(y))
    _setargs_surface(f, x, y, z, args...; kwargs...)
end

# z values alone, without x,y coordinates
function _setargs_surface(f, z; kwargs...)
    sz = size(z)
    _setargs_surface(f, 1:sz[2], 1:sz[1], z; kwargs...)
end

function _setargs_surface(f, z, h; kwargs...)
    sz = size(z)
    _setargs_surface(f, 1:sz[2], 1:sz[1], z, h; kwargs...)
end

@plotfunction(surface, geom = :surface, axes = :axes3d, setargs = _setargs_surface,
kwargs = (ratio=1.0, colorbar=true, accelerate=true, render3d=1), docstring="""
    surface([x, y,] z; kwargs...)

Draw a three-dimensional surface plot.

Either a series of points or a two-dimensional array is drawn as
a surface plot, colored according to the Z coordinates and the
current colormap. It can receive one of the following:

- `x` values, `y` values and `z` values.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a set of `z` values on a *N*×*M* grid.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a callable to determine `z` values.
- `z` values on a *N*×*M* grid, with the *x* and *y* axes
    defined as the indices of the columns and rows of the grid, respectively.

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

# Examples

```julia
$(_example("surface"))
```
""")

function _setargs_wireframe(f, x, y, z; kwargs...)
    isa(z, Function) && (z = z.(transpose(vec(x)), vec(y)))
    # Interpolate scattered points in a coarser grid than for surfaces
    if length(x) == length(y) == length(z)
        x, y, z = GR.gridit(vec(x), vec(y), vec(z), 50, 50)
        return ((x, y, z, z), kwargs)
    end
    _setargs_surface(f, x, y, z; kwargs...)
end
_setargs_wireframe(f, z; kwargs...) = _setargs_surface(f, z; kwargs...)

@plotfunction(wireframe, geom = :wireframe, axes = :axes3d, setargs = _setargs_wireframe,
kwargs = (ratio=1.0, render3d=1), docstring="""
    wireframe([x, y,] z; kwargs...)

Draw a three-dimensional wireframe plot.

Either a series of points or a two-dimensional array is drawn as
a wireframe plot. It can receive one of the following:

- `x` values, `y` values and `z` values.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a set of `z` values on a *N*×*M* grid.
- *M* sorted values of the `x` axis, *N* sorted values of the `y` axis,
    and a callable to determine `z` values.
- `z` values on a *N*×*M* grid, with the *x* and *y* axes
    defined as the indices of the columns and rows of the grid, respectively.

Also use the attributes `color` and `linecolor` to set the color of the
surface and lines of the mesh, as RGB hexadecimal color values.

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

# Examples

```julia
$(_example("wireframe"))
```
""")

@plotfunction(trisurf, geom = :trisurf, axes = :axes3d, setargs = _setargs_tricont,
kwargs = (colorbar=true, ratio=1.0, render3d=1), docstring="""
    tricont(x, y, z; kwargs...)

Draw a triangular surface plot.

Either a series of points or a two-dimensional array is drawn as a
triangular surface plot. `z` values are interpolated between `x` and `y`
values through [Delaunay triangulation](http://mathworld.wolfram.com/DelaunayTriangulation.html).

!!! note

    If the series of points is concave, there may be interpolation artifacts on
    the edges of the plot, as the interpolation may occur in very acute triangles.

# Examples

```julia
$(_example("tricont"))
```
""")

# Edges of the cells whose centers are `v`
function celledges(v)
    length(v) == 1 && return [v[1] - 0.5, v[1] + 0.5]
    middle = (v[1:end-1] .+ v[2:end]) ./ 2
    [1.5v[1] - 0.5v[2]; middle; 1.5v[end] - 0.5v[end-1]]
end

function _setargs_heatmap(f, args...; kwargs...)
    if length(args) == 1
        data = args[1]
        h, w = float.(size(data))
        x = [w]
        y = [h]
        xl = (0.0, w)
        yl = (0.0, h)
    else
        x, y, data = args
        # The coordinates can be the centers or the edges of the cells
        if size(data) == (length(y), length(x))
            x, y = celledges(x), celledges(y)
        end
        @assert size(data) == (length(y)-1, length(x)-1) "inconsistent dimensions of input data"
        xl = extrema(x)
        yl = extrema(y)
    end
    kwargs = (; xlim = xl, ylim = yl, kwargs...)
    ((x, y, emptyvector(Float64), vec(data')), kwargs)
end

@plotfunction(heatmap, geom = :heatmap, axes = :axes2d, setargs = _setargs_heatmap,
kwargs = (colorbar=true, tickdir=-1), docstring="""
    heatmap([x, y,] data; kwargs...)

Draw a heatmap.

The current colormap is used to display a two-dimensional array `data` as a heatmap.

If `data` is an *N*×*M* array, the cells of the heatmap will be plotted in
a grid of rectangular cells, whose edges are defined by the coordinates
`x` (a sorted vector with `M+1` values) and `y` (a sorted vector with `N+1` values).

If `x` and `y` are not given, a uniform grid is drawn spanning the interval
`[0, M]` in the X-axis, and `[0, N]` in the Y-axis.

The array is drawn with its first value in the bottom left corner, so in some
cases it may be neccessary to flip the axes.

By default column and row indices are used for the x- and
y-axes, respectively, so setting the axis limits is recommended. Also note that the
values in the array must lie within the current z-axis limits so it may
be neccessary to adjust these limits or clip the range of array values.

# Examples

```julia
$(_example("heatmap"))
```
""")

function _setargs_polarheatmap(f, args...; xflip=false, yflip=false, kwargs...)
    if length(args) == 3
        θ, ρ, data = args
        get(kwargs, :radians, true) || (θ = θ .* (π/180))
        if size(data) == (length(ρ), length(θ))
            edges = celledges(θ)
            if abs(edges[end] - edges[1]) > 2π + 1e-6 # the first and last cells would overlap
                edges[1], edges[end] = θ[1], θ[end]
            end
            θ, ρ = edges, max.(celledges(ρ), min(0, minimum(ρ)))
        end
        args = (θ, ρ, data)
    end
    # Reversed scales are not available in polar axes
    data = args[end]
    xflip && (data = reverse(data, dims=2))
    yflip && (data = reverse(data, dims=1))
    _setargs_heatmap(f, args[1:end-1]..., data; kwargs...)
end

@plotfunction(polarheatmap, geom = :polarheatmap, axes = :polar, setargs = _setargs_polarheatmap,
kwargs = (colorbar=true, overlay_axes=true, ratio=1.0), docstring="""
    polarheatmap(data; kwargs...)

Draw a polar heatmap

The current colormap is used to display a two-dimensional array `data` as a polar heatmap.

If `data` is an *N*×*M* array, the cells of the matrix will be plotted in
a circle divided in *M* angular sectors and *N* rings, such that
the values of the first row will be concentrated in the center of the circle,
and the following rows will be drawn in increasing concentric rings.
The columns of the array are drawn as radii of the circle in a
counterclockwise order, starting and ending in horizontal axis pointing to the right.

# Examples

```julia
$(_example("polarheatmap"))
```
""")

_setargs_hexbin(f, x, y; kwargs...) = ((x, y, emptyvector(Float64), [0.0, 1.0]), kwargs)

@plotfunction(hexbin, geom = :hexbin, axes = :axes2d, setargs = _setargs_hexbin,
kwargs = (colorbar=true, nbins=40), docstring="""
    hexbin(x, y; kwargs...)

Draw a hexagon binning plot.

Hexagonal binning and the the current colormap are used to display a bi-dimensional
series of points given by `x` and `y`.
The number of bins is 40 by default; use the keyword argument `nbins` to set
it as a different number.

# Examples

```julia
$(_example("hexbin"))
```
""")

function _setargs_imshow(f, data, limits=(0,1); clim=limits, kwargs...)
    limits = clim
    values = emptyvector(Float64) # values mapped to colors, for GRM
    if isa(data, AbstractString)
        w, h, rgbdata = GR.readimage(data)
    else
        sz = size(data)
        if length(sz) == 2
            h, w = sz
            data_t = data'
            minval, maxval = set_limits(limits, extrema64(data))
            valrange = maxval > minval ? maxval - minval : 1.0
            values = Float64.(vec(clamp.(data_t, minval, maxval)))
            GR.setcolormap(colormapindex(get(kwargs, :colormap, COLOR_INDICES[:colormap])))
            rgbdata = zeros(UInt32, w, h)
            for j=1:h, i=1:w
                value = clamp(data_t[i,j], minval, maxval)
                rgbdata[i,j] = to_rgba((value - minval)/valrange)
            end
        elseif length(sz) == 3
            h, w, c = sz
            rgbdata = switchbytes.(color.(data[:,:,1], data[:,:,2], data[:,:,3]))
            if c > 3
                rgbdata .+= round.(UInt32, data[:,:,4] * 255) .<< 24
            else
                rgbdata .+= 0xff000000
            end
            rgbdata = transpose(rgbdata)
        end
    end
    kwargs = (; xlim = (0.0, float(w)), ylim = (0.0, float(h)), ratio = w/h, kwargs...)
    ((1.0:w, 1.0:h, values, float.(rgbdata[:])), kwargs)
end

@plotfunction(imshow, geom = :image, axes = :axes2d, setargs = _setargs_imshow,
kwargs = (xticks=NULLPAIR, yticks=NULLPAIR, noframe=true), docstring="""
    imshow(img; kwargs...)
    imshow(img, (minval, maxval); kwargs...)

Draw an image, defined by any of the following:
* A string with a valid file name of an image.
* A 3-dimensional *H*×*W*×*C* array, which will be drawn as an
  image *W* pixels wide and *H* pixels high, with *C* channels
  (3 or 4), corresponding to RGB or RGBA values between 0 and 1.
* A matrix of values, which will be drawn with a hue corresponding to
  their relative position in the current colormap. The range of values
  mapped in the colormap is by default `[0, 1]`, but can be set to
  an arbitrary range between `minval` and `maxval`. Setting either limit
  to `nothing` will cause it to be automatically determined based on the data.

# Examples

```julia
$(_example("imshow"))
```
""")

_setargs_isosurf(f, v; isovalue=0.5, kwargs...) = _setargs_isosurf(f, v, isovalue; kwargs...)

function _setargs_isosurf(f, v, isovalue; skincolor=nothing, kwargs...)
    if isa(get(kwargs, :color, nothing), Tuple) # RGB components
        kwargs = (; kwargs..., color=color(kwargs[:color]...))
    end
    if skincolor ≠ nothing # deprecate?
        kwargs = (; color=skincolor, kwargs...)
    end
    values = round.((v .- _min(v)) ./ (_max(v) .- _min(v)) .* (2^16-1))
    dimensions = float.(collect(size(v)))
    isoval_norm = (isovalue - _min(v)) / (_max(v) - _min(v))
    # x = dimensions, y = isovalue, z = values, c = color
    ((dimensions, [isoval_norm], values[:]), kwargs)
end

@plotfunction(isosurface, geom = :isosurf, axes = :axes3d, setargs = _setargs_isosurf,
kwargs = (xticks=NULLPAIR, yticks=NULLPAIR, zticks=NULLPAIR, ratio=1.0, render3d=2), docstring="""
    isosurface(data[, isovalue]; kwargs...)

Draw an isosurface determined by the region of the three-dimensional array `data`
around a given `isovalue` (`0.5` by default), which can also be given as a
keyword argument.

The isosurface is calculated so that values in `data` greater than `isovalue` are
considered to be outside the surface, and the values lower than `isovalue` are
inside the surface.

The color of the isosurface can be chosen with the keyword argument
`color`, with the hexadecimal RGB color code.

# Examples

```julia
$(_example("isosurface"))
```
""")

const XFORMS = Dict(
    "boolean"=>0, "linear"=>1, "log"=>2,
    "loglog"=>3, "cubic"=>4, "equalized"=>5
)

function _setargs_shade(f, x, y; kwargs...)
    # Determine type of footprint
    default_footprint = hasnan(x) || hasnan(y) ? "lines" : "points"
    footprint = get(kwargs, :footprint, default_footprint)
    if footprint == "lines"
        kwargs = (; shadelines = 1.0, kwargs...)
    elseif footprint == "points"
        kwargs = (; shadelines = 0.0, kwargs...)
    else
        throw(ArgumentError("""`footprint` must be either `"lines"` or `"points"`"""))
    end
    # Transformation
    if haskey(kwargs, :xform)
        xf = lookup(kwargs[:xform], XFORMS)
        kwargs = (; kwargs..., xform=float(xf))
    end
    return ((x, y), kwargs)
end

@plotfunction(shade, geom = :shade, axes = :axes2d, kwargs = (tickdir=-1,),
setargs = _setargs_shade, docstring="""
    shade(x, y; kwargs...)

Draw a point- or line-based heatmap.

The current colormap is used to display the footprint left by the pairs of
`x`, `y` values. If the data contain `NaN` or `missing`, the footprints
will be based on lines separated by those values. Otherwise the footprints
will be based on points. The type of footprint can be enforced regardless
of the input by the keyword argument `footprint = "lines"` or
`footprint = "points"`.

The value of that footprint is determined by a transformation that can be
adjusted by the keyword argument `xform` --- a number or a string from the
following table:

| # |String       |description                  |
|:-:|:------------|:----------------------------|
| 0 |`"boolean"`  |boolean                      |
| 1 |`"linear"`   |linear                       |
| 2 |`"log"`      |logarithmic                  |
| 3 |`"loglog"`   |double logarithmic           |
| 4 |`"cubic"`    |cubic                        |
| 5 |`"equalized"`|histogram equalized (default)|

# Examples

```julia
$(_example("shade"))
```
""")

const ALGORITHMS = Dict("emission"=>0, "absorption"=>1, "mip"=>2)

function _setargs_volume(f, v::Array{T, 3}; kwargs...) where {T}
    (nx, ny, nz) = size(v)
    # Algorithm
    if haskey(kwargs, :algorithm)
        alg = lookup(kwargs[:algorithm], ALGORITHMS)
        kwargs = (; kwargs..., algorithm=float(alg))
    end
    (([nx], [ny], [nz], vec(v)), kwargs)
end

@plotfunction(volume, geom = :volume, axes = :axes3d, setargs = _setargs_volume,
kwargs = (colorbar=true, ratio=1.0, render3d=1, xlim=(-1, 1), ylim=(-1, 1), zlim=(-1, 1)), docstring="""
    volume(v; kwargs...)

Draw a the three-dimensional array `v`, using volume rendering.

The volume data is reduced to a two-dimensional image using
an emission or absorption model, or by a maximum intensity projection.
After the projection the current colormap is applied to the result.

The method to reduce volume data can be defined by the keyword argument
`algorithm` --- a number or a string from the
following table:

| # |String        |description                 |
|:-:|:-------------|:---------------------------|
| 0 |`"emission"`  |emission model (default)    |
| 1 |`"absorption"`|absorption model            |
| 2 |`"mip"`       |maximum intensity projection|

# Examples

```julia
$(_example("volume"))
```
""")

function oplot!(f::Figure, args...; kwargs...)
    p = currentplot(f)
    kwargs = (; p.attributes..., kwargs...)
    if typeof(args[end]) <: AbstractString
        kwargs = (spec=args[end], kwargs...)
        args = args[1:end-1]
    end
    append!(p.geoms, geometries(:line, args...; geom_attributes(; kwargs...)...))
    return f
end

"""
    oplot(args...; kwargs...)

Draw one or more line plots over another plot.

Equivalent to calling [`plot`](@ref) after holding the current plot,
except that the axes limits are not re-adjusted to the new data.

# Examples

```julia
$(_example("oplot"))
```
"""
oplot(args...; kwargs...) = oplot!(gcf(), args...; kwargs...)

function _setargs_annotation(f, x, y, s::AbstractString; kwargs...)
    # only works in axes2d
    p = currentplot(f)
    p.axes.kind ≠ :axes2d && throw(ErrorException("annotations are only available for 2D plots"))
    # Get coordinates of text box in world coordinates
    GR.savestate()
    GR.setwindow(p.axes.ranges[:x]..., p.axes.ranges[:y]...)
    GR.setviewport(p.viewport.inner...)
    width, height = stringsize(s, charheight(p.viewport.inner), true)
    GR.restorestate()
    halign = get(kwargs, :halign, "left")
    valign = get(kwargs, :valign, "bottom")
    if halign == "center"
        x -= 0.5 * width
    elseif halign == "right"
        x -= width
    end
    if valign == "center"
        y -= 0.5 * height
    elseif valign == "top"
        y -= height
    end
    (([x, x+width], [y, y+height]), (; kwargs..., label=s))
end

@plotfunction(_annotation, kind=:text, geom=:text, axes=:axes2d, setargs=_setargs_annotation)

function annotations!(f::Figure, x::Real, y::Real, s::AbstractString; kwargs...)
    holdstate = get(currentplot(f).attributes, :hold, false)
    hold!(currentplot(f), true)
    _annotation!(f, x, y, s; kwargs...)
    hold!(currentplot(f), holdstate)
    draw(f)
end

function annotations!(f::Figure, x::AbstractArray, y::AbstractArray, s::AbstractArray{<:AbstractString}; kwargs...)
    p = currentplot(f)
    kwargs_ext = (; p.attributes..., kwargs...)
    for i = 1:length(s)-1
        args, kwargs_ext = _setargs_annotation(f, x[i], y[i], s[i]; kwargs_ext...)
        append!(p.geoms, GRUtils.geometries(:text, args...; GRUtils.geom_attributes(;kwargs_ext...)...))
    end
    annotations!(f, x[end], y[end], s[end]; kwargs...)
end

"""
    annotations(x, y, s; kwargs...)

Add one ore more text annotations to the current plot.

`x` and `y` can be scalars or vectors of coordinates, and `s` a string
or a vector of strings, respectively. Annotations are only available
for 2-D plots.

By default the coordinates indicate the lower left corner of the text box.
This can be changed by the following keyword arguments:

* `halign` for the horizontal alignment (`"left"`, `"center"` or `"right"`).
* `valign` for the vertical alignment (`"bottom"`, `"center"` or `"top"`).

Use the keyword argument `wc = false` if `x` and `y` are expressed in normalized
device coordinates, instead of world coordinates -- which is the default.

# Examples
```julia
$(_example("annotations"))
```
"""
annotations(x, y, s; kwargs...) = annotations!(gcf(), x, y, s; kwargs...)

"""
    savefig(filename[, fig])

Save a figure to a file.

Draw the current figure in a file of the given name.
Which file types are supported depends on the installed workstation types,
but GR usually is built with support for
.png, .jpg, .pdf, .ps, .gif and various other file formats.

If no figure is given (optional argument `fig`), the current figure
is used.

# Examples

```julia
# Create a simple plot
x = 1:100
plot(x, 1 ./ (x .+ 1))
# Save the figure to a file
savefig("example.png")
```
"""
function savefig(filename, fig=gcf())
    GR.beginprint(filename)
    draw(fig)
    GR.endprint()
end
