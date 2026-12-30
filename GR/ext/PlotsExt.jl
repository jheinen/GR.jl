# Adapter from Plots.jl to the GRPlot CLI: adds methods for Plots figures to GR.grplot.
#
# Plots' GR backend reduces every plot to a few primitive series types before we see it
# (bar -> shape, sticks -> path, ...). Each primitive has one writer below; a writer emits a
# GRPlot data file and returns the kind(s) to pass on the command line.
module PlotsExt

import GR
import Plots
using DelimitedFiles

const _grplot_matrix_kinds = (:heatmap, :contour, :contourf, :surface, :wireframe)
const _grplot_curve_types = (:path, :scatter, :straightline, :shape)
const _grplot_point3_kinds = Dict(:path3d => "line3", :scatter3d => "scatter3",
                                  :mesh3d => "trisurface", :surface => "trisurface")

# ---------------------------------------------------------------- helpers

function _grplot_text(value; legend=false)
    text = string(value)
    occursin(r"[\r\n]", text) && throw(ArgumentError("Multiline metadata is unsupported"))
    legend && occursin(',', text) && throw(ArgumentError("Comma in legend label: $text"))
    return text
end

# GRPlot takes any first-column token except numbers and uppercase NAN for a molecule symbol.
_grplot_cell(v) = ismissing(v) || !isfinite(v) ? "NAN" : v
_grplot_pad(v, n) = Any[i <= length(v) ? _grplot_cell(v[i]) : "NAN" for i in 1:n]

_grplot_numeric(v) = v isa AbstractVector && all(a -> ismissing(a) || a isa Real, v)
_grplot_isgap(v) = ismissing(v) || !isfinite(v)
_grplot_lims(v) = v isa Tuple && length(v) == 2 && all(a -> a isa Real && isfinite(a), v)
_grplot_unwrap(z) = z isa AbstractArray ? z : z.surf

# Plots represents contourf as contour with fill=true (fillrange).
function _grplot_kind(s)
    kind = s[:seriestype]
    if kind == :contour
        fill = s[:fillrange]
        fill !== nothing && fill !== false && return :contourf
    end
    return kind
end

# Surfaces over scattered x, y, z points carry a vector instead of a grid.
_grplot_isgrid(s) = s[:seriestype] in _grplot_matrix_kinds && !(s[:z] isa AbstractVector)
# :hline and :vline markers are the caps of error bars, which GRPlot cannot draw as markers.
_grplot_hasmarker(s) = !(s[:markershape] in (:none, :hline, :vline)) && s[:markersize] != 0 && s[:markeralpha] != 0
_grplot_hasline(s) = s[:linewidth] != 0 && s[:linealpha] != 0 && s[:linestyle] !== :none

# Recipes split one plot into several series, of which Plots lists only some in the legend.
_grplot_label(s) = Plots.should_add_to_legend(s) ? _grplot_text(s[:label]; legend=true) : ""

# With fitlims, limits left automatic in Plots are exported as Plots chose them.
function _grplot_axes!(metadata, sp; fitlims=false)
    for axis in (:x, :y)
        a = sp[Symbol(axis, :axis)]
        a[:scale] in (:identity, :log10) || throw(ArgumentError("Unsupported axis scale: $(a[:scale])"))
        push!(metadata, "$(axis)_log" => string(Int(a[:scale] == :log10)))
        push!(metadata, "$(axis)_flip" => string(Int(a[:flip] == true)))
        lims = fitlims ? Plots.axis_limits(sp, axis) : a[:lims]
        _grplot_lims(lims) && push!(metadata, "$(axis)_lim" => join(lims, ','))
    end
    return metadata
end

function _grplot_metadata(sp, kind; zlabel=false)
    metadata = ["kind" => kind, "title" => _grplot_text(sp[:title]),
                "x_label" => _grplot_text(sp[:xaxis][:guide]),
                "y_label" => _grplot_text(sp[:yaxis][:guide])]
    zlabel && push!(metadata, "z_label" => _grplot_text(sp[:zaxis][:guide]))
    return metadata
end

function _grplot_header(io, metadata)
    for (key, value) in metadata
        isempty(value) && continue
        println(io, "# ", key, ": ", value)
    end
end

function _grplot_single(ss, what)
    length(ss) == 1 || throw(ArgumentError("$what require a single series"))
    return only(ss)
end

# ---------------------------------------------------------------- grids, images, volumes

function _grplot_matrix(io, sp, s; cmap=nothing)
    kind = _grplot_kind(s)
    x, y, z = collect(s[:x]), collect(s[:y]), _grplot_unwrap(s[:z])
    # Plots convention: rows correspond to y, columns to x.
    size(z) == (length(y), length(x)) ||
        throw(ArgumentError("Expected grid-center coordinates and z[y,x]"))
    for (name, v) in (("x", x), ("y", y))
        v isa AbstractVector && !isempty(v) &&
            all(a -> a isa Real && isfinite(a), v) && all(>(0), diff(v)) ||
            throw(ArgumentError("Grid coordinates must be finite and strictly increasing"))
        d = diff(v)
        isempty(d) || maximum(d) - minimum(d) <= 1e-6 * maximum(d) ||
            @warn "GRPlot assumes evenly spaced grids; the $name coordinates will be distorted"
    end
    all(a -> ismissing(a) || a isa Real, z) || throw(ArgumentError("Expected numeric z values"))
    metadata = _grplot_metadata(sp, string(kind); zlabel=kind in (:surface, :wireframe))
    # Without explicit ranges GRPlot merges the coordinates with the index range 0:n-1.
    push!(metadata, "xyz_file" => "1", "legend" => "x,y,z",
          "x_range" => "$(first(x)),$(last(x))", "y_range" => "$(first(y)),$(last(y))")
    _grplot_axes!(metadata, sp)
    if kind != :wireframe && _grplot_lims(sp[:clims])
        push!(metadata, "z_lim" => join(sp[:clims], ','))
    end
    if kind in (:contour, :contourf)
        levels = s[:levels]
        levels isa Integer && levels > 0 && push!(metadata, "levels" => string(levels))
    end
    if cmap !== nothing
        kind == :wireframe && throw(ArgumentError("cmap unsupported for wireframe"))
        push!(metadata, "cmap" => string(cmap))
    end
    _grplot_header(io, metadata)
    # GRPlot xyz_file format: space-separated triplets, x varies fastest.
    for (j, yj) in enumerate(y), (i, xi) in enumerate(x)
        println(io, xi, ' ', yj, ' ', _grplot_cell(z[j, i]))
    end
    return string(kind)
end

function _grplot_image(io, sp, s; cmap=nothing)
    z = _grplot_unwrap(s[:z])
    gray = [Float64(Plots.Colors.Gray(c).val) for c in z]
    all(c -> c isa Plots.Colors.Colorant && Plots.Colors.RGB(c) == Plots.Colors.RGB(Plots.Colors.Gray(c)), z) ||
        @warn "GRPlot images are colormapped; exporting the image as grayscale"
    metadata = _grplot_metadata(sp, "imshow")
    push!(metadata, "cmap" => string(something(cmap, 2)))  # GR colormap 2: grayscale
    push!(metadata, "legend" => join(1:size(gray, 2), ','))
    _grplot_header(io, metadata)
    writedlm(io, reverse(gray; dims=1), ',')  # GRPlot draws the first row at the bottom
    return "imshow"
end

function _grplot_volume(io, sp, s; cmap=nothing)
    # Depending on the call, Plots stores the volume in x, y or z.
    i = findfirst(c -> hasproperty(s[c], :v), (:x, :y, :z))
    i === nothing && throw(ArgumentError("Expected volume data"))
    v = s[(:x, :y, :z)[i]].v
    nx, ny, nz = size(v)
    metadata = _grplot_metadata(sp, "volume"; zlabel=true)
    cmap === nothing || push!(metadata, "cmap" => string(cmap))
    push!(metadata, "legend" => join(1:nx, ','))
    _grplot_header(io, metadata)
    for k in 1:nz
        k > 1 && println(io)  # a blank line starts the next slice
        # GRPlot reads each slice column by column but declares it as nx columns by ny rows.
        # Reshaping in that order hands GR the x-fastest layout for non-square slices too.
        writedlm(io, map(_grplot_cell, reshape(view(v, :, :, k), ny, nx)), ',')
    end
    return "volume"
end

# ---------------------------------------------------------------- 3D points

function _grplot_points3(io, sp, ss; cmap=nothing)
    types = unique(s[:seriestype] for s in ss)
    length(types) == 1 || throw(ArgumentError("Mixed 3D series types are unsupported"))
    type = only(types)
    kind = _grplot_point3_kinds[type]
    kind == "trisurface" && _grplot_single(ss, "Triangulated surfaces")
    type == :mesh3d && @warn "GRPlot triangulates points itself; mesh3d connections are ignored"
    if cmap !== nothing && kind != "trisurface"
        throw(ArgumentError("cmap is only supported for matrix, image, volume and surface plots"))
    end
    rows = Matrix{Any}(undef, 0, 3)
    for s in ss
        columns = [collect(s[c]) for c in (:x, :y, :z)]
        all(_grplot_numeric, columns) && allequal(length.(columns)) ||
            throw(ArgumentError("Expected numeric x, y and z of equal length"))
        points = map(_grplot_cell, reduce(hcat, columns))
        rows = vcat(rows, points)
    end
    isempty(rows) && throw(ArgumentError("Empty series"))
    # GRPlot has one 3D series per plot and draws lines straight across NAN gaps.
    length(ss) > 1 && @warn "GRPlot has one 3D series per plot; merging $(length(ss)) series" *
                            (type == :path3d ? " (joined by a line)" : "")
    label = length(ss) == 1 ? _grplot_text(ss[1][:label]; legend=true) : ""
    metadata = _grplot_metadata(sp, kind; zlabel=true)
    cmap === nothing || push!(metadata, "cmap" => string(cmap))
    isempty(label) || push!(metadata, "legend" => "$label,y,z")  # avoids an empty legend box
    _grplot_axes!(metadata, sp)
    _grplot_header(io, metadata)
    writedlm(io, rows, ',')
    return kind
end

# ---------------------------------------------------------------- shapes

# Split NaN-separated polygons into vectors of (x, y) points.
function _grplot_polygons(s)
    polygons = [Tuple{Float64,Float64}[]]
    for (x, y) in zip(s[:x], s[:y])
        if _grplot_isgap(x) || _grplot_isgap(y)
            isempty(last(polygons)) || push!(polygons, Tuple{Float64,Float64}[])
        else
            push!(last(polygons), (x, y))
        end
    end
    isempty(last(polygons)) && pop!(polygons)
    return polygons
end

# Recover (centers, heights, width) from vertical bars that start at zero, else nothing.
function _grplot_bars(s)
    s[:seriestype] == :shape || return nothing
    centers, heights, widths = Float64[], Float64[], Float64[]
    for p in _grplot_polygons(s)
        xs, ys = unique(first.(p)), unique(last.(p))
        length(p) == 5 && first(p) == last(p) && length(xs) == 2 || return nothing
        length(ys) == 1 && ys[1] == 0 && (ys = [0.0, 0.0])
        length(ys) == 2 && 0 in ys || return nothing
        push!(centers, sum(xs) / 2)
        push!(heights, sum(ys))
        push!(widths, abs(xs[2] - xs[1]))
    end
    isempty(widths) && return nothing
    maximum(widths) - minimum(widths) <= 1e-6 * maximum(widths) || return nothing
    return centers, heights, first(widths)
end

# Recover the slice sizes of a pie: wedges around the origin that add up to a full circle.
function _grplot_slices(ss)
    slices = Float64[]
    for s in ss
        s[:seriestype] == :shape || return nothing
        polygons = _grplot_polygons(s)
        length(polygons) == 1 || return nothing
        p = only(polygons)
        length(p) > 2 && p[1] == (0.0, 0.0) || return nothing
        all(q -> isapprox(hypot(q...), 1; atol=1e-6), p[2:end]) || return nothing
        angle = sum(abs(rem2pi(atan(b[2], b[1]) - atan(a[2], a[1]), RoundNearest))
                    for (a, b) in zip(p[2:end-1], p[3:end]))
        push!(slices, angle / 2pi)
    end
    return isapprox(sum(slices), 1; atol=1e-3) ? slices : nothing
end

function _grplot_pie(io, sp, ss, slices)
    metadata = ["kind" => "pie", "title" => _grplot_text(sp[:title]),
                "legend" => join([_grplot_text(s[:label]; legend=true) for s in ss], ',')]
    _grplot_header(io, metadata)
    println(io, join(round.(100 .* slices; digits=6), ','))
    return "pie"
end

function _grplot_barplot(io, sp, s, (centers, heights, width))
    metadata = _grplot_metadata(sp, "barplot")
    push!(metadata, "bar_width" => string(width), "x_columns" => "1", "y_columns" => "2",
          "legend" => "x," * _grplot_text(s[:label]; legend=true))
    _grplot_axes!(metadata, sp)
    _grplot_header(io, metadata)
    writedlm(io, hcat(centers, heights), ',')
    return "barplot"
end

# ---------------------------------------------------------------- 2D curves

# Curves as (kind, x, y, label); a path with markers becomes a line plus a scatter.
function _grplot_curves(s)
    type, label = s[:seriestype], _grplot_label(s)
    # Straight lines and spans are unbounded; end them at the axis limits.
    x, y = type == :straightline ? Plots.straightline_data(s, 0) :
           type == :shape ? Plots.shape_data(s, 0) : (s[:x], s[:y])
    x, y = collect(x), collect(y)
    _grplot_numeric(x) && _grplot_numeric(y) && length(x) == length(y) ||
        throw(ArgumentError("Expected numeric x and y of equal length"))
    keep = findall(i -> !(_grplot_isgap(x[i]) || _grplot_isgap(y[i])), eachindex(x))
    isempty(keep) && throw(ArgumentError("Empty series"))
    x, y = x[first(keep):last(keep)], y[first(keep):last(keep)]
    type == :shape && @warn "GRPlot data files cannot hold polygons; exporting outlines"
    type == :path && !(s[:fillrange] in (nothing, false)) &&
        @warn "GRPlot data files cannot hold filled areas; exporting the line only"
    type == :path && s[:arrow] !== nothing && s[:arrow] !== false &&
        @warn "GRPlot data files cannot hold arrowheads; exporting the lines only"
    type == :scatter && return [("scatter", x, y, label)]
    curves = []
    marker = type == :path && _grplot_hasmarker(s)
    (_grplot_hasline(s) || !marker) && push!(curves, ("line", x, y, label))
    marker && push!(curves, ("scatter", x, y, isempty(curves) ? label : ""))
    return curves
end

function _grplot_table(io, sp, ss)
    curves = reduce(vcat, map(_grplot_curves, ss))
    kinds, xs, ys, labels = ntuple(i -> [c[i] for c in curves], 4)
    n = maximum(length, xs)
    n >= 50 && length(curves) >= 50 &&
        @warn "GRPlot turns 50 or more curves with 50 or more points into a heatmap"
    if all(x -> isequal(x, first(xs)), xs)
        columns = [first(xs), ys...]
        xc = [1]; yc = collect(2:length(curves)+1)
        legends = ["x", labels...]
    else
        columns = [v for (x, y) in zip(xs, ys) for v in (x, y)]
        xc = collect(1:2:2*length(curves)); yc = xc .+ 1
        legends = [v for label in labels for v in ("x", label)]
    end
    kind = allequal(kinds) ? first(kinds) : join(kinds, ',')
    metadata = _grplot_metadata(sp, kind)
    push!(metadata, "x_columns" => join(xc, ','), "y_columns" => join(yc, ','),
          "legend" => join(legends, ','))
    unbounded(s) = s[:seriestype] == :straightline ||
                   s[:seriestype] == :shape && any(isinf, Iterators.flatten((s[:x], s[:y])))
    _grplot_axes!(metadata, sp; fitlims=any(unbounded, ss))
    _grplot_header(io, metadata)
    writedlm(io, reduce(hcat, [_grplot_pad(c, n) for c in columns]), ',')
    return kind
end

function _grplot_polar(io, sp, ss)
    curves = reduce(vcat, map(_grplot_curves, ss))
    allequal(first.(curves)) || throw(ArgumentError("Mixed polar series types are unsupported"))
    length(curves) <= 2 || throw(ArgumentError("GRPlot crashes on more than two polar series"))
    kind = "polar_" * first(first(curves))
    n = maximum(c -> length(c[2]), curves)
    metadata = ["kind" => kind, "title" => _grplot_text(sp[:title]),
                "legend" => join([[c[4] for c in curves]; fill("r", length(curves))], ',')]  # one label per series
    _grplot_header(io, metadata)
    writedlm(io, reduce(hcat, [_grplot_pad(v, n) for c in curves for v in (c[2], c[3])]), ',')
    return kind
end

# ---------------------------------------------------------------- dispatch

function _grplot_write(io, fig, subplot, cmap)
    Plots.prepare_output(fig)  # settles the axis limits that straight lines extend to
    sp = fig.subplots[subplot]
    # bar and histogram add an invisible scatter to carry hover data
    ss = filter(s -> !(s[:seriestype] == :scatter && !_grplot_hasmarker(s)), sp.series_list)
    isempty(ss) && throw(ArgumentError("Empty subplot"))
    types = [s[:seriestype] for s in ss]
    any(_grplot_isgrid, ss) &&
        return _grplot_matrix(io, sp, _grplot_single(ss, "Matrix plots"); cmap)
    :image in types && return _grplot_image(io, sp, _grplot_single(ss, "Images"); cmap)
    :volume in types && return _grplot_volume(io, sp, _grplot_single(ss, "Volumes"); cmap)
    all(t -> haskey(_grplot_point3_kinds, t), types) && return _grplot_points3(io, sp, ss; cmap)
    for t in types
        t in _grplot_curve_types || throw(ArgumentError("Unsupported series type or combination: $t"))
    end
    cmap === nothing ||
        throw(ArgumentError("cmap is only supported for matrix, image, volume and surface plots"))
    Plots.ispolar(sp) && return _grplot_polar(io, sp, ss)
    slices = _grplot_slices(ss)
    slices === nothing || return _grplot_pie(io, sp, ss, slices)
    if length(ss) == 1
        bars = _grplot_bars(only(ss))
        bars === nothing || return _grplot_barplot(io, sp, only(ss), bars)
    end
    return _grplot_table(io, sp, ss)
end

# Documented in src/grplot.jl.
function GR.grplot(io::IO, fig::Plots.Plot; subplot::Integer=1, cmap::Union{Nothing,Integer}=nothing)
    _grplot_write(io, fig, subplot, cmap)
    return nothing
end

function GR.grplot(fig::Plots.Plot, filename::AbstractString; subplot::Integer=1, cmap::Union{Nothing,Integer}=nothing)
    # Serialize first so validation errors do not truncate an existing file.
    io = IOBuffer()
    GR.grplot(io, fig; subplot, cmap)
    write(filename, take!(io))
    return filename
end

function GR.grplot(fig::Plots.Plot; subplot::Integer=1, cmap::Union{Nothing,Integer}=nothing,
                   args::AbstractVector{<:AbstractString}=String[], output::Union{Nothing,AbstractString}=nothing)
    mktempdir() do dir
        filename = joinpath(dir, "plot.csv")
        kind = open(io -> _grplot_write(io, fig, subplot, cmap), filename, "w")
        cli = ["kind:$kind"]
        Symbol(kind) in _grplot_matrix_kinds && push!(cli, "xyz_file:1")
        return GR.grplot(filename, cli..., args...; output)
    end
end

end
