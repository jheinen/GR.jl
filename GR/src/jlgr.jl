# Plotting functions with implicit state: the data and settings of the current plot
# are stored in `plt`. The plots are converted to figures of `GRUtils`, which draws
# them (see `get_figure`).
module jlgr

import GR
import GR: GRUtils
import GR.GRUtils: auto_tick, extrema64, linspace, metahandle, cart2sph, meshgrid, peaks, sph2cart
# These methods are extended in jlgr
import GR: hexbin, contour, contourf, surface

using Serialization
using Sockets

export
colormap,
figure,
kvs,
gcf,
hold,
usecolorscheme,
subplot,
plot,
oplot,
stairs,
scatter,
stem,
barplot,
histogram,
polarhistogram,
contour,
contourf,
hexbin,
heatmap,
polarheatmap,
wireframe,
surface,
volume,
plot3,
scatter3,
title,
redraw,
xlabel,
ylabel,
drawgrid,
xticks,
yticks,
zticks,
xticklabels,
yticklabels,
legend,
xlim,
ylim,
savefig,
meshgrid,
meshgrid,
peaks,
imshow,
isosurface,
cart2sph,
sph2cart,
polar,
trisurf,
tricont,
shade,
setpanzoom,
mainloop

const PlotArg = Union{AbstractString, AbstractVector, AbstractMatrix, Function}

const kw_args = [:accelerate, :algorithm, :alpha, :backgroundcolor, :barwidth, :baseline, :clabels, :clines, :color, :colormap, :figsize, :font, :isovalue, :labels, :levels, :location, :nbins, :rotation, :size, :tilt, :title, :where, :xflip, :xform, :xlabel, :xlim, :xlog, :yflip, :ylabel, :ylim, :ylog, :zflip, :zlabel, :zlim, :zlog, :clim, :subplot, :linewidth, :grid, :scale, :theta_direction, :theta_zero_location, :dpi, :keepaspect, :markersize, :borderwidth, :charheight, :timestamp]

const grm_aliases = Dict(
    :nbins => :num_bins, :xform => :transform, :xlim => :x_lim, :ylim => :y_lim, :zlim => :z_lim, :clim => :c_lim, :xlabel => :x_label, :ylabel => :y_label, :zlabel => :z_label, :xflip => :x_flip, :yflip => :y_flip, :zflip => :z_flip, :xlog => :x_log, :ylog => :y_log, :zlog => :z_log)

const default_kvs = Dict{Symbol, Any}(
                    :ax      => false,
                    :subplot => [0, 1, 0, 1],
                    :clear   => true,
                    :update  => true,
                    :panzoom => nothing)

const POLAR_KINDS = (:polar, :polarhist, :polarheatmap, :nonuniformpolarheatmap)
const KINDS_3D = (:wireframe, :surface, :plot3, :scatter3, :trisurf, :volume)
const COLORBAR_KINDS = (:contour, :contourf, :tricont, :hexbin, :heatmap, :nonuniformheatmap,
    :polarheatmap, :nonuniformpolarheatmap, :surface, :trisurf, :volume)

ispolar(kind) = kind in POLAR_KINDS
is3d(kind) = kind in KINDS_3D
hascolorbar(kind) = kind in COLORBAR_KINDS

mutable struct PlotObject
  obj::Dict{Symbol, Any}
  args::Vector{NTuple{5, Any}}
  kvs::Dict{Symbol, Any}
end

function Figure(width=600, height=450, dpi=nothing)
    obj = Dict{Symbol, Any}()
    args = []
    kvs = copy(default_kvs)
    kvs[:size] = (width, height)
    kvs[:dpi] = dpi
    PlotObject(obj, args, kvs)
end

const plt = Ref{PlotObject}(Figure())
const ctx = Dict{Symbol, Any}()
const scheme = Ref(0)

function kvs()
    plt[].kvs
end

function gcf()
    obj = deepcopy(plt[].obj)
    args = deepcopy(plt[].args)
    kvs = deepcopy(plt[].kvs)
    PlotObject(obj, args, kvs)
end

function plot(p::PlotObject)
    plt[] = p
    plot_data()
end

isrowvec(x::AbstractArray) = ndims(x) == 2 && size(x, 1) == 1 && size(x, 2) > 1

isvector(x::AbstractVector) = true
isvector(x::AbstractMatrix) = size(x, 1) == 1


"""
Compute the viewport of the plot in normalized device coordinates, and store it
in the settings of the plot, together with the box that contains it.
`w` and `h` are the width and height of the figure, relative to the larger one.
"""
function set_viewport(kind, subplot, w, h, plt=plt[])
    vp = float.(subplot) .* [w, w, h, h]
    held = get(plt.kvs, :heldviewport, nothing)
    if plt.kvs[:ax] && held !== nothing && held[1] == subplot
        # This plot is drawn over the previous one, regardless of its labels
        plt.kvs[:viewport], plt.kvs[:vp] = copy(held[2]), vp
        return
    end
    vp1, vp2, vp3, vp4 = vp
    if is3d(kind)
        extent = min(vp[2] - vp[1], vp[4] - vp[3])
        vp1 = 0.5 * (vp[1] + vp[2] - extent)
        vp2 = 0.5 * (vp[1] + vp[2] + extent)
        vp3 = 0.5 * (vp[3] + vp[4] - extent)
        vp4 = 0.5 * (vp[3] + vp[4] + extent)
    end
    left_margin = haskey(plt.kvs, :ylabel) ? 0.05 : 0
    right_margin = hascolorbar(kind) ? (vp2 - vp1) * 0.1 : 0
    bottom_margin = haskey(plt.kvs, :xlabel) ? 0.05 : 0
    top_margin = haskey(plt.kvs, :title) ? 0.075 : 0
    viewport = [vp1 + (0.075 + left_margin) * (vp2 - vp1),
                vp1 + (0.95 - right_margin) * (vp2 - vp1),
                vp3 + (0.075 + bottom_margin) * (vp4 - vp3),
                vp3 + (0.975 - top_margin) * (vp4 - vp3)]

    if ispolar(kind)
        xmin, xmax, ymin, ymax = viewport
        xcenter = 0.5 * (xmin + xmax)
        ycenter = 0.5 * (ymin + ymax)
        r = 0.45 * min(xmax - xmin, ymax - ymin)
        if haskey(plt.kvs, :title)
            r *= 0.975
            ycenter -= 0.025 * r
        end
        viewport = [xcenter - r, xcenter + r, ycenter - r, ycenter + r]
    end

    if hascolorbar(kind)
        # Make place for the colorbar and its labels if they would exceed the box of the plot
        excess = viewport[2] + colorbar_margin(kind) + 0.05 + 0.045 - vp[2]
        if excess > 1e-6
            viewport[2] -= excess
            if is3d(kind) || ispolar(kind) # keep the proportions
                viewport[3] += 0.5 * excess
                viewport[4] -= 0.5 * excess
            end
        end
    end

    plt.kvs[:viewport] = viewport
    plt.kvs[:vp] = vp
    nothing
end

"""
Viewport of an image with the given proportions, which fills the plot except
for the space needed by the title.
"""
function image_viewport(width, height, plt=plt[])
    xmin, xmax, ymin, ymax = plt.kvs[:vp]
    haskey(plt.kvs, :title) && (ymax -= 0.05)
    w = min(xmax - xmin, width / height * (ymax - ymin))
    h = min(ymax - ymin, height / width * (xmax - xmin))
    xcenter, ycenter = 0.5 * (xmin + xmax), 0.5 * (ymin + ymax)
    [xcenter - 0.5w, xcenter + 0.5w, ycenter - 0.5h, ycenter + 0.5h]
end

"""
Store the ranges of the data, or the limits given by the user, in the settings
of the plot.
"""
function minmax(kind, plt=plt[])
    scale = plt.kvs[:scale]
    default = kind === :volume || kind === :isosurface ? (-1, 1) : (0, 1)
    ranges = fill((Inf, -Inf), 4)
    extend(i, r) = (ranges[i] = (min(ranges[i][1], r[1]), max(ranges[i][2], r[2])))
    positive(v, option) = scale & option != 0 ? map(a -> a > 0 ? a : NaN, v) : v
    for (x, y, z, c, _) in plt.args
        extend(1, x === nothing ? default : extrema64(positive(x, GR.OPTION_X_LOG)))
        extend(2, y === nothing ? default : extrema64(positive(y, GR.OPTION_Y_LOG)))
        z = z === nothing ? z : positive(z, GR.OPTION_Z_LOG)
        extend(3, z === nothing ? default : extrema64(z))
        if c isa AbstractArray
            extend(4, extrema64(c))
        elseif z !== nothing
            extend(4, extrema64(z))
        end
    end
    for i in 1:3
        ranges[i] = GRUtils.fix_minmax(ranges[i]...)
    end
    for (range, name) in zip(ranges, ("x", "y", "z", "c"))
        vmin, vmax = get(plt.kvs, Symbol(name, "lim"), (nothing, nothing))
        plt.kvs[Symbol(name, "range")] = (vmin === nothing ? range[1] : vmin,
                                          vmax === nothing ? range[2] : vmax)
    end
end

function set_scale(kind, plt=plt[])
    scale = ispolar(kind) ? 0 : GRUtils.set_scale(; plt.kvs...)
    plt.kvs[:scale] = scale
end

"""
Compute the limits and ticks of the axes, and store them in the settings of the
plot.
"""
function set_window(kind, plt=plt[])
    scale = set_scale(kind, plt)
    minmax(kind, plt)
    if plt.kvs[:panzoom] !== nothing
        xmin, xmax, ymin, ymax = GR.panzoom(plt.kvs[:panzoom]...)
        plt.kvs[:xrange] = (xmin, xmax)
        plt.kvs[:yrange] = (ymin, ymax)
    end

    major_count = is3d(kind) || ispolar(kind) ? 2 : 5
    exact = kind === :heatmap || kind === :polarheatmap || kind === :nonuniformpolarheatmap

    # Tick interval, limits in the direction of the axis, and number of minor ticks
    function axis(name, logoption, flipoption, fixed)
        vmin, vmax = plt.kvs[Symbol(name, "range")]
        haslimits = haskey(plt.kvs, Symbol(name, "lim"))
        if kind === :heatmap && !haslimits && name != "z"
            vmin -= 0.5
            vmax += 0.5
        elseif kind === :hist && !haslimits && name == "y"
            vmin = scale & logoption == 0 ? 0 : 1
        end
        if scale & logoption != 0
            tick = major = 1
        else
            haslimits || fixed || ((vmin, vmax) = GR.adjustlimits(vmin, vmax))
            tick, major = get(plt.kvs, Symbol(name, "ticks")) do
                auto_tick(vmin, vmax) / major_count, major_count
            end
        end
        tick, scale & flipoption == 0 ? (vmin, vmax) : (vmax, vmin), major
    end

    fixed = exact || plt.kvs[:panzoom] !== nothing
    plt.kvs[:xaxis] = axis("x", GR.OPTION_X_LOG, GR.OPTION_FLIP_X, fixed)
    plt.kvs[:yaxis] = axis("y", GR.OPTION_Y_LOG, GR.OPTION_FLIP_Y, fixed)
    if is3d(kind)
        plt.kvs[:zaxis] = axis("z", GR.OPTION_Z_LOG, GR.OPTION_FLIP_Z, false)
    end
    plt.kvs[:window] = (extrema(plt.kvs[:xaxis][2])..., extrema(plt.kvs[:yaxis][2])...)
    nothing
end

"""
Interval between the circles of polar axes
"""
function polar_tick(rmin, rmax)
    tick = auto_tick(rmin, rmax)
    trunc(Int, (rmax - rmin) / tick) <= 4 ? tick / 2 : tick
end

"""
Return the axes of the plot, as defined by `set_window`.
"""
function get_axes(kind, zrange, plt=plt[])
    kvs = plt.kvs
    if kind === :imshow || kind === :isosurface
        ranges = Dict(k => (0.0, 1.0) for k in (:x, :y, :z, :c))
        options = Dict(:scale => 0, :grid => 0)
        ticks = Dict(k => (0.0, (0.0, 1.0), 0) for k in (:x, :y))
        return GRUtils.Axes(:none; ranges=ranges, tickdata=ticks, options=options)
    end
    xmin, xmax, ymin, ymax = kvs[:window]
    kind === :polarhist && (ymin = min(ymin, 0))
    ranges = Dict{Symbol, Tuple{Float64, Float64}}(
        :x => (xmin, xmax), :y => (ymin, ymax), :z => zrange, :c => get(kvs, :crange, zrange))
    tickdata(name) = ((tick, org, major) = kvs[name]; (Float64(tick), Float64.(org), Int(major)))
    ticks = Dict(:x => tickdata(:xaxis), :y => tickdata(:yaxis))
    options = Dict{Symbol, Int}(:scale => kvs[:scale], :grid => get(kvs, :grid, true), :visible => !kvs[:ax])
    if ispolar(kind)
        ticks[:y] = (polar_tick(ymin, ymax), (ymin, ymax), 2)
        options[:foreground] = 1
        options[:theta_direction] = get(kvs, :theta_direction, 1) > 0 ? 1 : -1
        options[:theta_offset] = GRUtils.lookup(get(kvs, :theta_zero_location, "E"), GRUtils.THETA_ZERO_LOCATIONS)
        return GRUtils.Axes(:polar; ranges=ranges, tickdata=ticks, options=options)
    elseif is3d(kind)
        ticks[:z] = tickdata(:zaxis)
        ranges[:z] = extrema(ticks[:z][2])
        options[:render3d] = 1
        perspective = Float64[get(kvs, :rotation, 40), get(kvs, :tilt, 60)]
        return GRUtils.Axes(:axes3d; ranges=ranges, tickdata=ticks, options=options, perspective=perspective)
    end
    if kind === :heatmap || kind === :nonuniformheatmap || kind === :shade || kind === :contourf
        options[:tickdir] = -1
        kind === :shade && (options[:grid] = 0)
    end
    ticklabels = Dict{Symbol, Function}()
    GRUtils.set_ticklabels!(ticklabels; kvs...)
    GRUtils.Axes(:axes2d; ranges=ranges, tickdata=ticks, options=options, ticklabels=ticklabels)
end

# Extra distance between the axes and the colorbar
colorbar_margin(kind) = is3d(kind) ? 0.05 : ispolar(kind) ? 0.025 : 0.0

"""
Return the colorbar of the plot. `levels` is its number of colors.
"""
function get_colorbar(kind, range, levels, plt=plt[])
    cmin, cmax = range
    hascolorbar(kind) || return GRUtils.Colorbar()
    # The range of hexagonal bins and volumes is calculated when they are drawn
    isfinite(cmin) && isfinite(cmax) || ((cmin, cmax) = (0.0, 1.0))
    scale = plt.kvs[:scale]
    if get(plt.kvs, :zflip, false)
        scale |= GR.OPTION_FLIP_Y
    elseif get(plt.kvs, :yflip, false)
        scale &= ~GR.OPTION_FLIP_Y
    end
    scale &= GR.OPTION_Z_LOG | GR.OPTION_FLIP_Y | GR.OPTION_FLIP_Z
    tick = cmin < cmax ? auto_tick(cmin, cmax) : 1.0
    GRUtils.Colorbar((cmin, cmax), tick, scale, colorbar_margin(kind), max(levels, 2))
end

"""
Return the values of the contour lines
"""
function contour_levels(range, plt=plt[])
    zmin, zmax = range
    levels = get(plt.kvs, :levels, 0)
    levels isa Integer || return float(levels)
    levels == 0 && (levels = 20)
    [zmin + (i - 1) * (zmax - zmin) / levels for i in 1:levels]
end

"""
Edges of the cells given by the coordinates of their centers or edges. The first
and last cells of nonuniform grids end at their centers.
"""
function cell_edges(v, n, uniform)
    length(v) == n + 1 && return collect(Float64, v)
    edges = GRUtils.celledges(v)
    if !uniform && n > 1
        edges[1], edges[end] = v[1], v[end]
    end
    edges
end

"""
Return the geometry that represents one series of data. `zrange` is the range
of the Z axis.
"""
function get_geometry(kind, series, label, zrange, plt=plt[])
    x, y, z, c, spec = series
    kvs = plt.kvs
    attributes = Dict{Symbol, Float64}()
    for k in (:alpha, :linewidth, :borderwidth)
        haskey(kvs, k) && (attributes[k] = kvs[k])
    end
    # `GRUtils` draws markers with twice the given size
    attributes[:markersize] = 0.5 * get(kvs, :markersize, kind === :line ? 1 : 2)
    geometry(name; data...) = GRUtils.Geometry(name; spec=spec, label=label, attributes..., data...)
    list(v) = v === nothing ? Float64[] : vec(v)

    if kind === :line
        return geometry(:line; x=x, y=y, c=list(c))
    elseif kind === :stairs
        where = get(kvs, :where, "mid")
        attributes[:stairs_position] = where == "pre" ? -1 : where == "post" ? 1 : 0
        return geometry(:stairs; x=x, y=y)
    elseif kind === :stem
        xmin, xmax = kvs[:window]
        return geometry(:stem; x=[xmin; xmax; x], y=[0; 0; y])
    elseif kind === :scatter
        # `GRUtils` takes the sizes of the markers as percentages
        return geometry(:scatter; x=x, y=y, z=100 .* list(z), c=list(c))
    elseif kind === :hist || kind === :bar
        get(kvs, :color, nothing) isa Integer && (attributes[:color] = kvs[:color])
        if kind === :hist
            x = vec([x[i + j] for j in 0:1, i in 1:length(y)])
            y = vec([j == 0 ? kvs[:window][3] : y[i] for j in 0:1, i in 1:length(y)])
        end
        return geometry(:bar; x=x, y=y)
    elseif kind === :polar
        return geometry(:polarline; x=x, y=y)
    elseif kind === :polarhist
        return geometry(:polarhist; x=vec([x[i + j] for j in 0:1, i in 1:length(y)]), y=repeat(y, inner=2))
    elseif kind === :polarheatmap || kind === :nonuniformpolarheatmap
        w, h = size(z)
        get(kvs, :xflip, false) && (z = reverse(z, dims=1))
        get(kvs, :yflip, false) && (z = reverse(z, dims=2))
        uniform = kind === :polarheatmap
        return geometry(:polarheatmap; x=uniform ? [w] : cell_edges(x, w, false),
                        y=uniform ? [h] : cell_edges(y, h, false), c=vec(z))
    elseif kind === :heatmap || kind === :nonuniformheatmap
        w, h = size(z)
        uniform = kind === :heatmap
        return geometry(:heatmap; x=cell_edges(x, w, uniform), y=cell_edges(y, h, uniform), c=vec(z))
    elseif kind === :contour || kind === :contourf
        clabels = get(kvs, :clabels, false)
        attributes[:clabels] = kind === :contour ? (clabels ? 1001 : 1000) : clabels
        attributes[:clines] = get(kvs, :clines, true)
        return geometry(kind; x=x, y=y, z=vec(z), c=contour_levels(zrange, plt))
    elseif kind === :tricont
        levels = get(kvs, :levels, 20)
        levels isa Integer && (levels = range(zrange[1], stop=zrange[2], length=max(levels, 2)))
        return geometry(:tricont; x=x, y=y, z=vec(z), c=levels)
    elseif kind === :hexbin
        attributes[:nbins] = get(kvs, :nbins, 40)
        return geometry(:hexbin; x=x, y=y)
    elseif kind === :wireframe
        return geometry(:wireframe; x=x, y=y, z=vec(z))
    elseif kind === :surface
        attributes[:accelerate] = get(kvs, :accelerate, true)
        if x isa AbstractMatrix && y isa AbstractMatrix && z isa AbstractMatrix
            attributes[:meshrows] = size(x, 1)
            return geometry(:surface; x=vec(x), y=vec(y), z=vec(permutedims(z)))
        end
        return geometry(:surface; x=x, y=y, z=vec(z))
    elseif kind === :trisurf
        return geometry(:trisurf; x=x, y=y, z=vec(z))
    elseif kind === :volume
        attributes[:algorithm] = get(kvs, :algorithm, 0)
        w, h, d = size(c)
        return geometry(:volume; x=[w], y=[h], z=[d], c=vec(c))
    elseif kind === :plot3
        return geometry(:line3d; x=x, y=y, z=vec(z))
    elseif kind === :scatter3
        return geometry(:scatter3; x=x, y=y, z=vec(z), c=list(c))
    elseif kind === :isosurface
        attributes[:rotation], attributes[:tilt] = get(kvs, :rotation, 40), get(kvs, :tilt, 60)
        color = get(kvs, :color, (0.0, 0.5, 0.8))
        color isa Integer && (color = GRUtils.rgb(color))
        attributes[:red], attributes[:green], attributes[:blue] = color
        return geometry(:isosurface3d; x=collect(size(c)), y=[get(kvs, :isovalue, 0.5)], z=vec(c))
    elseif kind === :shade
        attributes[:xform] = get(kvs, :xform, 5)
        attributes[:shadelines] = any(isnan, x)
        return geometry(:shade; x=x, y=y)
    else
        error("Unknown kind of plot: $kind")
    end
end

"""
Return the geometry of an image, and its width and height in pixels.
"""
function get_image(I, plt=plt[])
    kvs = plt.kvs
    settings = haskey(kvs, :colormap) ? (colormap = kvs[:colormap],) : (colormap = GR.COLORMAP_VIRIDIS,)
    clim = I isa AbstractString ? (0, 1) : kvs[:crange]
    (x, y, values, pixels), = GRUtils._setargs_imshow(nothing, I; clim=clim, settings...)
    w, h = length(x), length(y)
    pixels = reshape(pixels, w, h)
    get(kvs, :xflip, false) && (pixels = reverse(pixels, dims=1))
    get(kvs, :yflip, false) && (pixels = reverse(pixels, dims=2))
    attributes = haskey(kvs, :alpha) ? (alpha = kvs[:alpha],) : NamedTuple()
    GRUtils.Geometry(:image; x=x, y=y, z=values, c=vec(pixels), attributes...), w, h
end

"""
Convert irregularly distributed points to the grid that is needed by some kinds
of plots.
"""
function grid_points(kind, series)
    x, y, z, c, spec = series
    n = kind === :wireframe ? 50 : 200
    if (kind === :contour || kind === :contourf || kind === :wireframe || kind === :surface) &&
        length(x) == length(y) == length(z) && !(x isa AbstractMatrix && kind === :surface)
        x, y, z = GR.gridit(vec(x), vec(y), vec(z), n, n)
    end
    (x, y, z, c, spec)
end

"""
Convert the current plot, which is defined by its data (`plt.args`) and settings
(`plt.kvs`), to a figure of `GRUtils`.
"""
function get_figure(plt=plt[])
    kvs = plt.kvs
    kind = get(kvs, :kind, :line)
    size = GRUtils.pixelsize(; size=kvs[:size], figsize=get(kvs, :figsize, nothing), dpi=get(kvs, :dpi, nothing))
    figure = GRUtils.Figure(GRUtils.workstationsize(size...), GRUtils.PlotObject[])

    set_viewport(kind, kvs[:subplot], GRUtils.wswindow(figure)..., plt)
    if kvs[:ax] && haskey(kvs, :window)
        get!(kvs, :scale, 0)
        minmax(kind, plt)
        if is3d(kind) && !haskey(kvs, :zaxis)
            kvs[:zaxis] = (1, kvs[:zrange], 1)
        end
    else
        kvs[:ax] = false
        set_window(kind, plt)
    end

    series = [grid_points(kind, args) for args in plt.args]
    zrange = Float64.(kvs[:zrange])
    if (kind === :contour || kind === :contourf) && series[1][3] !== plt.args[1][3]
        # The heights that are drawn are those of the grid
        zrange = Float64.(get(kvs, :zlim, extrema64(series[1][3])))
        kvs[:zrange] = zrange
    end
    axes = get_axes(kind, zrange, plt)
    if kind === :imshow
        image, w, h = get_image(plt.args[1][4], plt)
        geometries = [image]
        axes.ranges[:x], axes.ranges[:y] = (0.0, float(w)), (0.0, float(h))
        kvs[:viewport] = image_viewport(w, h, plt)
    else
        labels = get(kvs, :labels, ())
        geometries = [get_geometry(kind, args, i <= length(labels) ? String(labels[i]) : "", axes.ranges[:z], plt)
                      for (i, args) in enumerate(series)]
    end

    # Text style
    viewport = kvs[:viewport]
    diagonal = hypot(viewport[2] - viewport[1], viewport[4] - viewport[3])
    charheight = get(kvs, :charheight) do
        kind === :imshow ? 0.027 : max((is3d(kind) ? 0.024 : 0.018) * diagonal, 0.012)
    end
    attributes = Dict{Symbol, Any}(
        :classic => true, :subplot => kvs[:subplot], :scheme => scheme[],
        :colormap => get(kvs, :colormap, GR.COLORMAP_VIRIDIS), :location => get(kvs, :location, 1),
        :colorbar => hascolorbar(kind), :charheight => charheight,
        :alpha => Float64(get(kvs, :alpha, 1)), :colorbarcharheight => get(kvs, :charheight, max(0.016 * diagonal, 0.012)),
        :overlay_axes => !kvs[:ax] && (kind === :polarheatmap || kind === :nonuniformpolarheatmap))
    for k in (:title, :xlabel, :ylabel, :zlabel, :font)
        haskey(kvs, k) && (attributes[k] = kvs[k])
    end
    haskey(kvs, :backgroundcolor) && (attributes[:backgroundindex] = kvs[:backgroundcolor])

    # Legend, at the right side of the axes if there is no place in them
    legend = GRUtils.withcontext(; font=get(kvs, :font, nothing), charheight=charheight) do
        GRUtils.Legend(geometries, viewport)
    end
    if legend != GRUtils.EMPTYLEGEND && 11 <= attributes[:location] <= 13 && !kvs[:ax]
        viewport[2] -= legend.size[1]
    end

    levels = if kind === :contour || kind === :contourf
        length(geometries[1].c)
    elseif kind === :heatmap || kind === :nonuniformheatmap
        l = get(kvs, :levels, 256)
        l isa Integer ? l : length(l)
    else
        256
    end
    # Colors represent the values of the Z axis, except in heatmaps, which use `clim`
    heatmap = kind in (:heatmap, :nonuniformheatmap, :polarheatmap, :nonuniformpolarheatmap)
    colorrange = heatmap ? axes.ranges[:c] : Float64.(kvs[:zrange])
    colorbar = get_colorbar(kind, colorrange, levels, plt)

    plot = GRUtils.PlotObject(GRUtils.Viewport(kvs[:vp], viewport), axes, geometries, legend, colorbar, attributes)
    push!(figure.plots, plot)
    figure
end

function colormap()
    rgb = Vector{UInt32}(undef, 256)
    @inbounds for colorind in 1:256
        color = GR.inqcolor(999 + colorind)
        r =  color        & 0xff
        g = (color >> 8)  & 0xff
        b = (color >> 16) & 0xff
        rgb[colorind] = 0xff000000 + b << 16 + g << 8  +  r
    end
    rgb
end

function create_context(kind::Symbol, dict=plt[].kvs)
    plt[].kvs[:kind] = kind
    create_context(dict)
end

function create_context(dict::AbstractDict)
    plt[].obj = copy(plt[].kvs)
    for k in keys(dict)
        if ! (k in kw_args)
            error("Invalid keyword: $k")
        end
    end
    merge!(plt[].kvs, dict)
end

function restore_context(plt=plt[])
    empty!(ctx)
    merge!(ctx, plt.kvs)
    plt.kvs = copy(plt.obj)
end

"""
Create a new figure with the given settings.

Settings like the current colormap, title or axis limits as stored in the
current figure. This function creates a new figure, restores the default
settings and applies any settings passed to the function as keyword
arguments.

**Usage examples:**

.. code-block:: julia

    julia> # Restore all default settings
    julia> figure()
    julia> # Restore all default settings and set the title
    julia> figure(title="Example Figure")
"""
function figure(width::Int, height::Int, dpi::Int; kv...)
    plt[] = Figure(width, height, dpi)
    merge!(plt[].kvs, Dict(kv))
    plt[]
end

function figure(; kv...)
   plt[] = Figure()
   merge!(plt[].kvs, Dict(kv))
   plt[]
end

"""
Set the hold flag for combining multiple plots.

The hold flag prevents drawing of axes and clearing of previous plots, so
that the next plot will be drawn on top of the previous one.

:param flag: the value of the hold flag

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(0, 1, 100)
    julia> # Draw the first plot
    julia> plot(x, x.^2)
    julia> # Set the hold flag
    julia> hold(true)
    julia> # Draw additional plots
    julia> plot(x, x.^4)
    julia> plot(x, x.^8)
    julia> # Reset the hold flag
    julia> hold(false)
"""
function hold(flag, plt=plt[])
    if !isempty(plt.args)
        plt.kvs[:ax] = flag
        plt.kvs[:clear] = !flag
        for k in (:window, :scale, :xaxis, :yaxis, :zaxis)
            if haskey(ctx, k)
                plt.kvs[k] = ctx[k]
            end
        end
        if haskey(ctx, :viewport)
            plt.kvs[:heldviewport] = (ctx[:subplot], ctx[:viewport])
        end
    else
        error("Invalid hold state")
    end
    flag
end

function usecolorscheme(index)
    if 1 <= index <= 4
        scheme[] = index
    else
        error("Invalid color sheme")
    end
    nothing
end

"""
Set current subplot index.

By default, the current plot will cover the whole window. To display more
than one plot, the window can be split into a number of rows and columns,
with the current plot covering one or more cells in the resulting grid.

Subplot indices are one-based and start at the upper left corner, with a
new row starting after every **num_columns** subplots.

:param num_rows: the number of subplot rows
:param num_columns: the number of subplot columns
:param subplot_indices:
	- the subplot index to be used by the current plot
	- a pair of subplot indices, setting which subplots should be covered
	  by the current plot

**Usage examples:**

.. code-block:: julia

    julia> # Set the current plot to the second subplot in a 2x3 grid
    julia> subplot(2, 3, 2)
    julia> # Set the current plot to cover the first two rows of a 4x2 grid
    julia> subplot(4, 2, (1, 4))
    julia> # Use the full window for the current plot
    julia> subplot(1, 1, 1)
"""
function subplot(nr, nc, p, plt=plt[])
    xmin, xmax, ymin, ymax = 1, 0, 1, 0
    for i in collect(p)
        r = nr - div(i-1, nc)
        c = (i-1) % nc + 1
        xmin = min(xmin, (c-1)/nc)
        xmax = max(xmax, c/nc)
        ymin = min(ymin, (r-1)/nr)
        ymax = max(ymax, r/nr)
    end
    plt.kvs[:subplot] = [xmin, xmax, ymin, ymax]
    plt.kvs[:clear] = collect(p)[1] == 1
    plt.kvs[:update] = collect(p)[end] == nr * nc
end

"""
Set the flag to draw a grid in the plot axes.

:param flag: the value of the grid flag (`true` by default)

**Usage examples:**

.. code-block:: julia

    julia> # Hid the grid on the next plot
    julia> grid(false)
    julia> # Restore the grid
    julia> grid(true)
"""
drawgrid(flag, plt=plt[]) = (plt.kvs[:grid] = flag)

const doc_ticks = """
Set the intervals of the ticks for the X, Y or Z axis.

Use the function `xticks`, `yticks` or `zticks` for the corresponding axis.

:param minor: the interval between minor ticks.
:param major: (optional) the number of minor ticks between major ticks.

**Usage examples:**

.. code-block:: julia

    julia> # Minor ticks every 0.2 units in the X axis
    julia> xticks(0.2)
    julia> # Major ticks every 1 unit (5 minor ticks) in the Y axis
    julia> yticks(0.2, 5)
"""

@doc doc_ticks xticks(minor, major::Int=1, plt=plt[]) = (plt.kvs[:xticks] = (minor, major))
@doc doc_ticks yticks(minor, major::Int=1, plt=plt[]) = (plt.kvs[:yticks] = (minor, major))
@doc doc_ticks zticks(minor, major::Int=1, plt=plt[]) = (plt.kvs[:zticks] = (minor, major))

const doc_ticklabels = """
Customize the string of the X and Y axes tick labels.

The labels of the tick axis can be defined through a function
with one argument (the numeric value of the tick position) and
returns a string, or through an array of strings that are located
sequentially at X = 1, 2, etc.

:param s: function or array of strings that define the tick labels.

**Usage examples:**

.. code-block:: julia

    julia> # Label the range (0-1) of the Y-axis as percent values
    julia> yticklabels(p -> Base.Printf.@sprintf("%0.0f%%", 100p))
    julia> # Label the X-axis with a sequence of strings
    julia> xticklabels(["first", "second", "third"])
"""
@doc doc_ticklabels xticklabels(s, plt=plt[]) = (plt.kvs[:xticklabels] = s)
@doc doc_ticklabels yticklabels(s, plt=plt[]) = (plt.kvs[:yticklabels] = s)

to_double(a) = Float64[float(el) for el in a]
to_int(a) = Int32[round(Int32, el) for el in a]

function send_data(handle, name, data)
    GR.sendmetaref(handle, name, 'D', to_double(data))
    dims = size(data)
    if length(dims) > 1
        GR.sendmetaref(handle, string(name, "_dims"), 'I', to_int(dims))
    end
    nothing
end

function send_meta(target, plt=plt[])
    handle = metahandle(target)
    if handle != C_NULL
        labels = []
        for (k, v) in plt.kvs
            if haskey(grm_aliases, k)
                k = grm_aliases[k]
            end
            if k === :backgroundcolor || k === :color || k === :colormap || k === :location || k === :nbins ||
                k === :rotation || k === :tilt || k === :transform
                GR.sendmetaref(handle, string(k), 'i', Int32(v))
            elseif k === :alpha || k === :isovalue
                GR.sendmetaref(handle, string(k), 'd', Float64(v))
            elseif k === :x_lim || k === :y_lim || k === :z_lim || k === :c_lim || k === :size
                GR.sendmetaref(handle, string(k), 'D', to_double(v))
            elseif k === :title || k === :x_label || k === :y_label || k === :z_label
                GR.sendmetaref(handle, string(k), 's', String(v))
            elseif k === :labels
                labels = [String(el) for el in v]
            elseif k === :x_flip || k === :y_flip || k === :z_flip || k === :x_log || k === :y_log || k === :z_log
                GR.sendmetaref(handle, string(k), 'i', v ? 1 : 0)
            end
        end
        num_series = length(plt.args)
        GR.sendmetaref(handle, "series", 'O', "[", num_series)
        for (i, (x, y, z, c, spec)) in enumerate(plt.args)
            x !== nothing && send_data(handle, "x", to_double(x))
            y !== nothing && send_data(handle, "y", to_double(y))
            z !== nothing && send_data(handle, "z", to_double(z))
            c !== nothing && send_data(handle, "c", to_double(c))
            spec !== nothing && GR.sendmetaref(handle, "line_spec", 's', spec)
            if i <= length(labels)
                GR.sendmetaref(handle, "label", 's', labels[i])
            end
            GR.sendmetaref(handle, "", 'O', i < num_series ? "," : "]", 1)
        end
        if plt.kvs[:kind] === :hist
            GR.sendmetaref(handle, "kind", 's', "barplot")
        else
            GR.sendmetaref(handle, "kind", 's', string(plt.kvs[:kind]))
        end
        if get(plt.kvs, :keepaspect, false)
            GR.sendmetaref(handle, "keep_aspect_ratio", 'i', 1)
        end
        GR.sendmetaref(handle, "", '\0', "", 0)
    end
    nothing
end

function convert_grm_args(plt=plt[])::GR.grm.ArgsT
    args = GR.grm.args_new()
    labels = []
    for (k, v) in plt.kvs
        if haskey(grm_aliases, k)
            k = grm_aliases[k]
        end
        if k === :backgroundcolor || k === :color || k === :colormap || k === :location || k === :nbins ||
            k === :rotation || k === :tilt || k === :transform
            args[string(k)] = Int32(v)
        elseif k === :alpha || k === :isovalue
            args[string(k)] = Float64(v)
        elseif k === :x_lim || k === :y_lim || k === :z_lim || k === :c_lim || k === :size
            args[string(k)] = to_double(v)
        elseif k === :title || k === :x_label || k === :y_label || k === :z_label
            args[string(k)] = String(v)
        elseif k === :labels
            labels = [String(el) for el in v]
        elseif k === :x_flip || k === :y_flip || k === :z_flip || k === :x_log || k === :y_log || k === :z_log || k === :timestamp
            args[string(k)] = Int32(v ? 1 : 0)
        end
    end

    num_series = length(plt.args)
    series = [GR.grm.args_new() for _ in (1:num_series)]
    for (i, (x, y, z, c, spec)) in enumerate(plt.args)
        x !== nothing && (series[i]["x"] = to_double(x))
        y !== nothing && (series[i]["y"] = to_double(y))
        z !== nothing && (series[i]["z"] = to_double(z))
        c !== nothing && (series[i]["c"] = to_double(c))
        spec !== nothing && (series[i]["line_spec"] = spec)
        if i <= length(labels)
            series[i]["label"] = labels[i]
        end
    end
    args["series"] = series

    if plt.kvs[:kind] === :hist
        args["kind"] = "barplot"
    else
        args["kind"] = string(plt.kvs[:kind])
    end
    if get(plt.kvs, :keepaspect, false)
        args["keep_aspect_ratio"] = 1
    end
    args
end

function send_serialized(target, plt=plt[])
    sock = connect(target, 8001)
    serialize(sock, Dict("kvs" => plt.kvs, "args" => plt.args))
    close(sock)
end

function plot_data(flag=true, plt=plt[])

    if isempty(plt.args)
        return
    end

    GR.init()

    target = GR.displayname()
    if flag && target !== ""
        if target == "pluto" || target == "js"
            jsterm_include = GR.js.get_jsterm().content
            jsterm_data = GR.grm.dump_html(string(Base.UUID(rand(UInt128))), convert_grm_args(plt)).content
            return HTML(jsterm_include * jsterm_data)
        end
        if target == "meta" || target == "plot" || target == "edit"
            send_meta(0)
        else
            send_serialized(target)
        end
        return
    end

    plt.kvs[:clear] && GR.clearws()

    figure = get_figure(plt)
    GRUtils.setworkstation(figure)
    GRUtils.draw(figure.plots[1])

    if plt.kvs[:update]
        GR.updatews()
        if GR.isinline()
            restore_context()
            return GR.show()
        end
    end

    flag && restore_context()

    return
end

function plot_args(@nospecialize args; fmt=:xys, plt=plt[])

    args = Any[args...]

    pltargs = NTuple{5, Any}[]

    while length(args) > 0

        # parse arguments for plotting

        local x, y, z, c
        a = popfirst!(args)
        if isa(a, AbstractVecOrMat) || isa(a, Function)
            elt = eltype(a)
            if elt <: Complex
                x = real(a)
                y = imag(a)
                z = nothing
                c = nothing
            elseif elt <: Real || isa(a, Function)
                if fmt === :xys
                    if length(args) >= 1 &&
                       (isa(args[1], AbstractVecOrMat) && eltype(args[1]) <: Real || isa(args[1], Function))
                        x = a
                        y = popfirst!(args)
                        z = nothing
                        c = nothing
                    else
                        y = a
                        n = isrowvec(y) ? size(y, 2) : size(y, 1)
                        x = linspace(1, n, n)
                        z = nothing
                        c = nothing
                    end
                elseif fmt === :xyac || fmt === :xyzc
                    if length(args) >= 3 &&
                        isa(args[1], AbstractVecOrMat) && eltype(args[1]) <: Real &&
                       (isa(args[2], AbstractVecOrMat) && eltype(args[2]) <: Real || isa(args[2], Function)) &&
                       (isa(args[3], AbstractVecOrMat) && eltype(args[3]) <: Real || isa(args[3], Function))
                        x = a
                        y = popfirst!(args)
                        z = popfirst!(args)
                        if !isa(z, Function)
                            z = z'
                        end
                        c = popfirst!(args)
                    elseif length(args) >= 2 &&
                        isa(args[1], AbstractVecOrMat) && eltype(args[1]) <: Real &&
                       (isa(args[2], AbstractVecOrMat) && eltype(args[2]) <: Real || isa(args[2], Function))
                        x = a
                        y = popfirst!(args)
                        z = popfirst!(args)
                        if !isa(z, Function)
                            z = z'
                        end
                        c = nothing
                    elseif fmt === :xyac && length(args) >= 1 &&
                       (isa(args[1], AbstractVecOrMat) && eltype(args[1]) <: Real || isa(args[1], Function))
                        x = a
                        y = popfirst!(args)
                        z = nothing
                        c = nothing
                    elseif fmt === :xyzc && length(args) == 0
                        z = a'
                        nx, ny = size(z)
                        x = linspace(1, nx, nx)
                        y = linspace(1, ny, ny)
                        c = nothing
                    end
                end
            else
                error("expected Real or Complex")
            end
        else
            error("expected array or function")
        end
        if isa(y, Function)
            f = y
            y = Float64[f(a) for a in x]
        end
        if isa(z, Function)
            f = z
            z = Float64[f(a,b) for a in x, b in y]
        end
        spec = ""
        if fmt === :xys && length(args) > 0
            if isa(args[1], AbstractString)
                spec = popfirst!(args)
            elseif length(args) == 1
                c = popfirst!(args)
            end
        end

        # Setup arguments for plotting

        isa(x, UnitRange) && (x = collect(x))
        isa(y, UnitRange) && (y = collect(y))
        isa(z, UnitRange) && (z = collect(z))
        isa(c, UnitRange) && (c = collect(c))

        isvector(x) && (x = vec(x))

        if isa(y, Function)
            y = [y(a) for a in x]
        else
            isvector(y) && (y = vec(y))
        end
        if z !== nothing
            if fmt === :xyzc && isa(z, Function)
                z = [z(a,b) for a in x, b in y]
            else
                isvector(z) && (z = vec(z))
            end
        end
        if c !== nothing
            isvector(c) && (c = vec(c))
        end

        if z === nothing
            if isa(x, AbstractVector) && isa(y, AbstractVector)
                push!(pltargs, (x, y, z, c, spec))
            elseif isa(x, AbstractVector)
                if length(x) == size(y, 1)
                    for j = 1:size(y, 2)
                        push!(pltargs, (x, view(y,:,j), z, c, spec))
                    end
                else
                    for i = 1:size(y, 1)
                        push!(pltargs, (x, view(y,i,:), z, c, spec))
                    end
                end
            elseif isa(y, AbstractVector)
                if size(x, 1) == length(y)
                    for j = 1:size(x, 2)
                        push!(pltargs, (view(x,:,j), y, z, c, spec))
                    end
                else
                    for i = 1:size(x, 1)
                       push!(pltargs, (view(x,i,:), y, z, c, spec))
                    end
                end
            else
                @assert size(x) == size(y)
                for j = 1:size(y, 2)
                    push!(pltargs, (view(x,:,j), view(y,:,j), z, c, spec))
                end
            end
        elseif (isa(x, AbstractVector) && isa(y, AbstractVector) &&
                (isa(z, AbstractVector) || typeof(z) == Array{Float64,2} ||
                 typeof(z) == Array{Int32,2} || typeof(z) == Array{Any,2})) ||
                (isa(x, AbstractMatrix) && isa(y, AbstractMatrix) &&
                (isa(z, AbstractMatrix)))
            push!(pltargs, (x, y, z, c, spec))
        else
            push!(pltargs, (vec(float(x)), vec(float(y)), vec(float(z)), c, spec) )
        end
    end

    pltargs
end

"""
Draw one or more line plots.

This function can receive one or more of the following:

- x values and y values, or
- x values and a callable to determine y values, or
- y values only, with their indices as x values

:param args: the data to plot

**Usage examples:**

.. code-block:: julia-repl

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = 2 .* x .+ 4
    julia> # Plot x and y
    julia> plot(x, y)
    julia> # Plot x and a callable
    julia> plot(x, t -> t^3 + t^2 + t)
    julia> # Plot y, using its indices for the x values
    julia> plot(y)

"""
function plot(args::PlotArg...; kv...)
    create_context(:line, Dict(kv))

    if plt[].kvs[:ax]
        plt[].args = append!(plt[].args, plot_args(args))
    else
        plt[].args = plot_args(args)
    end

    plot_data()
end

"""
Draw one or more line plots over another plot.

This function can receive one or more of the following:

- x values and y values, or
- x values and a callable to determine y values, or
- y values only, with their indices as x values

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = 2 .* x .+ 4
    julia> # Draw the first plot
    julia> plot(x, y)
    julia> # Plot graph over it
    julia> oplot(x, x -> x^3 + x^2 + x)
"""
function oplot(args::PlotArg...; kv...)
    create_context(:line, Dict(kv))

    plt[].args = append!(plt[].args, plot_args(args))

    plot_data()
end

"""
Draw one or more step or staircase plots.

This function can receive one or more of the following:

- x values and y values, or
- x values and a callable to determine y values, or
- y values only, with their indices as x values

:param args: the data to plot
:param where: pre, mid or post, to decide where the step between two y values should be placed

**Usage examples:**

.. code-block:: julia
    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = 2 .* x .+ 4
    julia> # Plot x and y
    julia> stairs(x, y)
    julia> # Plot x and a callable
    julia> stairs(x, x -> x^3 + x^2 + x)
    julia> # Plot y, using its indices for the x values
    julia> stairs(y)
    julia> # Use next y step directly after x each position
    julia> stairs(y, where="pre")
    julia> # Use next y step between two x positions
    julia> stairs(y, where="mid")
    julia> # Use next y step immediately before next x position
    julia> stairs(y, where="post")
"""
function stairs(args...; kv...)
    create_context(:stairs, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyac)

    plot_data()
end

"""
Draw one or more scatter plots.

This function can receive one or more of the following:

- x values and y values, or
- x values and a callable to determine y values, or
- y values only, with their indices as x values

Additional to x and y values, you can provide values for the markers'
size and color. Size values will determine the marker size in percent of
the regular size, and color values will be used in combination with the
current colormap.

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = 0.2 .* x .+ 0.4
    julia> # Plot x and y
    julia> scatter(x, y)
    julia> # Plot x and a callable
    julia> scatter(x, x -> 0.2 * x + 0.4)
    julia> # Plot y, using its indices for the x values
    julia> scatter(y)
    julia> # Plot a diagonal with increasing size and color
    julia> x = LinRange(0, 1, 11)
    julia> y = LinRange(0, 1, 11)
    julia> s = LinRange(50, 400, 11)
    julia> c = LinRange(0, 255, 11)
    julia> scatter(x, y, s, c)
"""
function scatter(args...; kv...)
    create_context(:scatter, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyac)

    plot_data()
end

"""
Draw a stem plot.

This function can receive one or more of the following:

- x values and y values, or
- x values and a callable to determine y values, or
- y values only, with their indices as x values

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = 0.2 .* x .+ 0.4
    julia> # Plot x and y
    julia> stem(x, y)
    julia> # Plot x and a callable
    julia> stem(x, x -> x^3 + x^2 + x + 6)
    julia> # Plot y, using its indices for the x values
    julia> stem(y)
"""
function stem(args...; kv...)
    create_context(:stem, Dict(kv))

    plt[].args = plot_args(args)

    plot_data()
end

function barcoordinates(heights; barwidth=0.8, baseline=0.0, kv...)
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

"""
Draw a bar plot.

If no specific labels are given, the axis is labelled with integer
numbers starting from 1.

Use the keyword arguments **barwidth**, **baseline** or **horizontal**
to modify the default width of the bars (by default 0.8 times the separation
between bars), the baseline value (by default zero), or the direction of
the bars (by default vertical).

:param labels: the labels of the bars
:param heights: the heights of the bars

**Usage examples:**

.. code-block:: julia

    julia> # World population by continents (millions)
    julia> population = Dict("Africa" => 1216,
                             "America" => 1002,
                             "Asia" => 4436,
                             "Europe" => 739,
                             "Oceania" => 38)
    julia> barplot(keys(population), values(population))
    julia> # Horizontal bar plot
    julia> barplot(keys(population), values(population), horizontal=true)
"""
function barplot(labels, heights, plt=plt[]; kv...)
    kv = Dict(kv)
    wc, hc = barcoordinates(heights; kv...)
    horizontal = pop!(kv, :horizontal, false)
    create_context(:bar, kv)
    if horizontal
        plt.args = [(hc, wc, nothing, nothing, "")]
        yticks(1,1)
        yticklabels(string.(labels))
    else
        plt.args = [(wc, hc, nothing, nothing, "")]
        xticks(1,1)
        xticklabels(string.(labels))
    end

    plot_data()
end

barplot(heights; kv...) = barplot(string.(1:length(heights)), heights; kv...)

function hist(x, nbins::Integer=0)
    if nbins <= 1
        nbins = round(Int, 3.3 * log10(length(x))) + 1
    end

    xmin, xmax = extrema(x)
    edges = linspace(xmin, xmax, nbins + 1)
    counts = zeros(nbins)
    buckets = Int[max(2, min(searchsortedfirst(edges, xᵢ), length(edges)))-1 for xᵢ in x]
    for b in buckets
        counts[b] += 1
    end
    collect(edges), counts
end

"""
Draw a histogram.

If **nbins** is **nothing** or 0, this function computes the number of
bins as 3.3 * log10(n) + 1,  with n as the number of elements in x,
otherwise the given number of bins is used for the histogram.

:param x: the values to draw as histogram
:param num_bins: the number of bins in the histogram

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = 2 .* rand(100) .- 1
    julia> # Draw the histogram
    julia> histogram(x)
    julia> # Draw the histogram with 19 bins
    julia> histogram(x, nbins=19)
"""
function histogram(x, plt=plt[]; kv...)
    create_context(:hist, Dict(kv))

    nbins = get(plt.kvs, :nbins, 0)
    x, y = hist(x, nbins)
    plt.args = [(x, y, nothing, nothing, "")]

    plot_data()
end

"""
Draw a polar histogram.

If **nbins** is **nothing** or 0, this function computes the number of
bins as 3.3 * log10(n) + 1,  with n as the number of elements in x,
otherwise the given number of bins is used for the histogram.

:param x: the values to draw as a polar histogram
:param num_bins: the number of bins in the polar histogram

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = 2 .* rand(100) .- 1
    julia> # Draw the polar histogram
    julia> polarhistogram(x, alpha=0.5)
    julia> # Draw the polar histogram with 19 bins
    julia> polarhistogram(x, nbins=19, alpha=0.5)
"""
function polarhistogram(x, plt=plt[]; kv...)
    create_context(:polarhist, Dict(kv))

    nbins = get(plt.kvs, :nbins, 0)
    x, y = hist(x, nbins)
    plt.args = [(x, y, nothing, nothing, "")]

    plot_data()
end

"""
Draw a contour plot.

This function uses the current colormap to display a either a series of
points or a two-dimensional array as a contour plot. It can receive one
or more of the following:

- x values, y values and z values, or
- M x values, N y values and z values on a NxM grid, or
- M x values, N y values and a callable to determine z values

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example point data
    julia> x = 8 .* rand(100) .- 4
    julia> y = 8 .* rand(100) .- 4
    julia> z = sin.(x) .+ cos.(y)
    julia> # Draw the contour plot
    julia> contour(x, y, z)
    julia> # Create example grid data
    julia> x = LinRange(-2, 2, 40)
    julia> y = LinRange(0, pi, 20)
    julia> z = sin.(x') .+ cos.(y)
    julia> # Draw the contour plot
    julia> contour(x, y, z)
    julia> # Draw the contour plot using a callable
    julia> contour(x, y, (x,y) -> sin(x) + cos(y))
"""
function contour(args...; kv...)
    create_context(:contour, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

"""
Draw a filled contour plot.

This function uses the current colormap to display a either a series of
points or a two-dimensional array as a filled contour plot. It can
receive one or more of the following:

- x values, y values and z values, or
- M x values, N y values and z values on a NxM grid, or
- M x values, N y values and a callable to determine z values

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example point data
    julia> x = 8 .* rand(100) .- 4
    julia> y = 8 .* rand(100) .- 4
    julia> z = sin.(x) .+ cos.(y)
    julia> # Draw the contour plot
    julia> contourf(x, y, z)
    julia> # Create example grid data
    julia> x = LinRange(-2, 2, 40)
    julia> y = LinRange(0, pi, 20)
    julia> z = sin.(x') .+ cos.(y)
    julia> # Draw the contour plot
    julia> contourf(x, y, z)
    julia> # Draw the contour plot using a callable
    julia> contourf(x, y, (x,y) -> sin(x) + cos(y))
"""
function contourf(args...; kv...)
    create_context(:contourf, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

"""
Draw a hexagon binning plot.

This function uses hexagonal binning and the the current colormap to
display a series of points. It  can receive one or more of the following:

- x values and y values, or
- x values and a callable to determine y values, or
- y values only, with their indices as x values

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = randn(100000)
    julia> y = randn(100000)
    julia> # Draw the hexbin plot
    julia> hexbin(x, y)
"""
function hexbin(args...; kv...)
    create_context(:hexbin, Dict(kv))

    plt[].args = plot_args(args)

    plot_data()
end

"""
Draw a heatmap.

This function uses the current colormap to display a two-dimensional
array as a heatmap. The array is drawn with its first value in the bottom
left corner, so in some cases it may be neccessary to flip the columns
(see the example below).

By default the function will use the column and row indices for the x- and
y-axes, respectively, so setting the axis limits is recommended. Also note that the
values in the array must lie within the current z-axis limits so it may
be neccessary to adjust these limits or clip the range of array values.

:param data: the heatmap data

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = LinRange(0, pi, 20)
    julia> z = sin.(x') .+ cos.(y)
    julia> # Draw the heatmap
    julia> heatmap(z)
"""
function heatmap(D, plt=plt[]; kv...)
    create_context(:heatmap, Dict(kv))

    if ndims(D) == 2
        z = D'
        width, height = size(z)

        plt.args = [(1:width, 1:height, z, nothing, "")]

        plot_data()
    else
        error("expected 2-D array")
    end
end

is_uniformly_spaced(v; tol = 1e-6) =
    let dv = diff(v)
        maximum(dv) - minimum(dv) < tol * sum(abs.(dv)) / length(dv)
    end

function heatmap(x, y, z, plt=plt[]; kv...)
    if is_uniformly_spaced(x) && is_uniformly_spaced(y)
        create_context(:heatmap, Dict(kv))
    else
        create_context(:nonuniformheatmap, Dict(kv))
    end

    if ndims(z) == 2
        plt.args = [(x, y, z', nothing, "")]

        plot_data()
    else
        error("expected 2-D array")
    end
end

function polarheatmap(D; kv...)
    create_context(:polarheatmap, Dict(kv))

    if ndims(D) == 2
        z = D'
        width, height = size(z)

        plt[].args = [(1:width, 1:height, z, nothing, "")]

        plot_data()
    else
        error("expected 2-D array")
    end
end

function polarheatmap(x, y, z, plt=plt[]; kv...)
    if is_uniformly_spaced(x) && is_uniformly_spaced(y)
        create_context(:polarheatmap, Dict(kv))
    else
        create_context(:nonuniformpolarheatmap, Dict(kv))
    end

    if ndims(z) == 2
        plt.args = [(x, y, z', nothing, "")]

        plot_data()
    else
        error("expected 2-D array")
    end
end

"""
Draw a three-dimensional wireframe plot.

This function uses the current colormap to display a either a series of
points or a two-dimensional array as a wireframe plot. It can receive one
or more of the following:

- x values, y values and z values, or
- M x values, N y values and z values on a NxM grid, or
- M x values, N y values and a callable to determine z values

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example point data
    julia> x = 8 .* rand(100) .- 4
    julia> y = 8 .* rand(100) .- 4
    julia> z = sin.(x) .+ cos.(y)
    julia> # Draw the wireframe plot
    julia> wireframe(x, y, z)
    julia> # Create example grid data
    julia> x = LinRange(-2, 2, 40)
    julia> y = LinRange(0, pi, 20)
    julia> z = sin.(x') .+ cos.(y)
    julia> # Draw the wireframe plot
    julia> wireframe(x, y, z)
    julia> # Draw the wireframe plot using a callable
    julia> wireframe(x, y, (x,y) -> sin(x) + cos(y))
"""
function wireframe(args...; kv...)
    create_context(:wireframe, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

"""
Draw a three-dimensional surface plot.

This function uses the current colormap to display a either a series of
points or a two-dimensional array as a surface plot. It can receive one or
more of the following:

- x values, y values and z values, or
- M x values, N y values and z values on a NxM grid, or
- M x values, N y values and a callable to determine z values

If a series of points is passed to this function, their values will be
interpolated on a grid. For grid points outside the convex hull of the
provided points, a value of 0 will be used.

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example point data
    julia> x = 8 .* rand(100) .- 4
    julia> y = 8 .* rand(100) .- 4
    julia> z = sin.(x) .+ cos.(y)
    julia> # Draw the surface plot
    julia> surface(x, y, z)
    julia> # Create example grid data
    julia> x = LinRange(-2, 2, 40)
    julia> y = LinRange(0, pi, 20)
    julia> z = sin.(x') .+ cos.(y)
    julia> # Draw the surface plot
    julia> surface(x, y, z)
    julia> # Draw the surface plot using a callable
    julia> surface(x, y, (x,y) -> sin(x) + cos(y))
"""
function surface(args...; kv...)
    create_context(:surface, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

function volume(V, plt=plt[]; kv...)
    create_context(:volume, Dict(kv))

    plt.args = [(nothing, nothing, nothing, V, "")]

    plot_data()
end

"""
Draw one or more three-dimensional line plots.

:param x: the x coordinates to plot
:param y: the y coordinates to plot
:param z: the z coordinates to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(0, 30, 1000)
    julia> y = cos.(x) .* x
    julia> z = sin.(x) .* x
    julia> # Plot the points
    julia> plot3(x, y, z)
"""
function plot3(args...; kv...)
    create_context(:plot3, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

"""
Draw one or more three-dimensional scatter plots.

Additional to x, y and z values, you can provide values for the markers'
color. Color values will be used in combination with the current colormap.

:param x: the x coordinates to plot
:param y: the y coordinates to plot
:param z: the z coordinates to plot
:param c: the optional color values to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = 2 .* rand(100) .- 1
    julia> y = 2 .* rand(100) .- 1
    julia> z = 2 .* rand(100) .- 1
    julia> c = 999 .* rand(100) .+ 1
    julia> # Plot the points
    julia> scatter3(x, y, z)
    julia> # Plot the points with colors
    julia> scatter3(x, y, z, c)
"""
function scatter3(args...; kv...)
    create_context(:scatter3, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

"""
Redraw current plot

This can be used to update the current plot, after setting some
attributes like the title, axes labels, legend, etc.

**Usage examples:**

.. code-block:: julia-repl

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = 2 .* x .+ 4
    julia> # Add title and labels
    julia> title("Example plot")
    julia> xlabel("x")
    julia> ylabel("y")
    julia> # Redraw the plot with the new attributes
    julia> redraw()

"""
function redraw(; kv...)
    create_context(Dict(kv))
    plot_data()
end

"""
Set the plot title.

The plot title is drawn using the extended text function GR.textext.
You can use a subset of LaTeX math syntax, but will need to escape
certain characters, e.g. parentheses. For more information see the
documentation of GR.textext.

:param title: the plot title

**Usage examples:**

.. code-block:: julia

    julia> # Set the plot title to "Example Plot"
    julia> title("Example Plot")
    julia> # Clear the plot title
    julia> title("")
"""
function title(s, plt=plt[])
    if s != ""
        plt.kvs[:title] = s
    else
        delete!(plt.kvs, :title)
    end
    s
end

"""
Set the x-axis label.

The axis labels are drawn using the extended text function GR.textext.
You can use a subset of LaTeX math syntax, but will need to escape
certain characters, e.g. parentheses. For more information see the
documentation of GR.textext.

:param x_label: the x-axis label

**Usage examples:**

.. code-block:: julia

    julia> # Set the x-axis label to "x"
    julia> xlabel("x")
    julia> # Clear the x-axis label
    julia> xlabel("")
"""
function xlabel(s, plt=plt[])
    if s != ""
        plt.kvs[:xlabel] = s
    else
        delete!(plt.kvs, :xlabel)
    end
    s
end

"""
Set the y-axis label.

The axis labels are drawn using the extended text function GR.textext.
You can use a subset of LaTeX math syntax, but will need to escape
certain characters, e.g. parentheses. For more information see the
documentation of GR.textext.

:param y_label: the y-axis label
"""
function ylabel(s, plt=plt[])
    if s != ""
        plt.kvs[:ylabel] = s
    else
        delete!(plt.kvs, :ylabel)
    end
    s
end

"""
Set the legend of the plot.

The plot legend is drawn using the extended text function GR.textext.
You can use a subset of LaTeX math syntax, but will need to escape
certain characters, e.g. parentheses. For more information see the
documentation of GR.textext.

:param args: The legend strings

**Usage examples:**

.. code-block:: julia

    julia> # Set the legends to "a" and "b"
    julia> legend("a", "b")
"""
function legend(args::AbstractString...; kv...)
    plt[].kvs[:labels] = args
end

"""
Set the limits for the x-axis.

The x-axis limits can either be passed as individual arguments or as a
tuple of (**x_min**, **x_max**). Setting either limit to **nothing** will
cause it to be automatically determined based on the data, which is the
default behavior.

:param x_min:
	- the x-axis lower limit, or
	- **nothing** to use an automatic lower limit, or
	- a tuple of both x-axis limits
:param x_max:
	- the x-axis upper limit, or
	- **nothing** to use an automatic upper limit, or
	- **nothing** if both x-axis limits were passed as first argument
:param adjust: whether or not the limits may be adjusted

**Usage examples:**

.. code-block:: julia

    julia> # Set the x-axis limits to -1 and 1
    julia> xlim((-1, 1))
    julia> # Reset the x-axis limits to be determined automatically
    julia> xlim()
    julia> # Reset the x-axis upper limit and set the lower limit to 0
    julia> xlim((0, nothing))
    julia> # Reset the x-axis lower limit and set the upper limit to 1
    julia> xlim((nothing, 1))
"""
function xlim(a, plt=plt[])
    plt.kvs[:xlim] = a
end

"""
Set the limits for the y-axis.

The y-axis limits can either be passed as individual arguments or as a
tuple of (**y_min**, **y_max**). Setting either limit to **nothing** will
cause it to be automatically determined based on the data, which is the
default behavior.

:param y_min:
	- the y-axis lower limit, or
	- **nothing** to use an automatic lower limit, or
	- a tuple of both y-axis limits
:param y_max:
	- the y-axis upper limit, or
	- **nothing** to use an automatic upper limit, or
	- **nothing** if both y-axis limits were passed as first argument
:param adjust: whether or not the limits may be adjusted

**Usage examples:**

.. code-block:: julia

    julia> # Set the y-axis limits to -1 and 1
    julia> ylim((-1, 1))
    julia> # Reset the y-axis limits to be determined automatically
    julia> ylim()
    julia> # Reset the y-axis upper limit and set the lower limit to 0
    julia> ylim((0, nothing))
    julia> # Reset the y-axis lower limit and set the upper limit to 1
    julia> ylim((nothing, 1))
"""
function ylim(a, plt=plt[])
    plt.kvs[:ylim] = a
end

"""
Save the current figure to a file.

This function draw the current figure using one of GR's workstation types
to create a file of the given name. Which file types are supported depends
on the installed workstation types, but GR usually is built with support
for .png, .jpg, .pdf, .ps, .gif and various other file formats.

:param filename: the filename the figure should be saved to

**Usage examples:**

.. code-block:: julia

    julia> # Create a simple plot
    julia> x = 1:100
    julia> plot(x, 1 ./ (x .+ 1))
    julia> # Save the figure to a file
    julia> savefig("example.png")
"""
function savefig(filename, plt=plt[]; kv...)
    merge!(plt.kvs, Dict(kv))
    GR.beginprint(filename)
    plot_data(false)
    GR.endprint()
end

"""
Draw an image.

This function can draw an image either from reading a file or using a
two-dimensional array and the current colormap.

:param image: an image file name or two-dimensional array

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> x = LinRange(-2, 2, 40)
    julia> y = LinRange(0, pi, 20)
    julia> z = sin.(x') .+ cos.(y)
    julia> # Draw an image from a 2d array
    julia> imshow(z)
    julia> # Draw an image from a file
    julia> imshow("example.png")
"""
function imshow(I, plt=plt[]; kv...)
    create_context(:imshow, Dict(kv))

    plt.args = [(nothing, nothing, nothing, I, "")]

    plot_data()
end

"""
Draw an isosurface.

This function can draw an image either from reading a file or using a
two-dimensional array and the current colormap. Values greater than the
isovalue will be seen as outside the isosurface, while values less than
the isovalue will be seen as inside the isosurface.

:param v: the volume data
:param isovalue: the isovalue

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> s = LinRange(-1, 1, 40)
    julia> v = 1 .- (s .^ 2 .+ (s .^ 2)' .+ reshape(s,1,1,:) .^ 2) .^ 0.5
    julia> # Draw an image from a 2d array
    julia> isosurface(v, isovalue=0.2)
"""
function isosurface(V; kv...)
    create_context(:isosurface, Dict(kv))

    plt[].args = [(nothing, nothing, nothing, V, "")]

    plot_data()
end
# Backwards compatability where isovalue can be specified as a second positional argument
isosurface(V, v; kv...) = isosurface(V; isovalue = v, kv...)

"""
Draw one or more polar plots.

This function can receive one or more of the following:

- angle values and radius values, or
- angle values and a callable to determine radius values

:param args: the data to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example data
    julia> angles = LinRange(0, 2pi, 40)
    julia> radii = LinRange(0, 2, 40)
    julia> # Plot angles and radii
    julia> polar(angles, radii)
    julia> # Plot angles and a callable
    julia> polar(angles, r -> cos(r) ^ 2)
"""
function polar(args...; kv...)
    create_context(:polar, Dict(kv))

    plt[].args = plot_args(args)

    plot_data()
end

"""
Draw a triangular surface plot.

This function uses the current colormap to display a series of points
as a triangular surface plot. It will use a Delaunay triangulation to
interpolate the z values between x and y values. If the series of points
is concave, this can lead to interpolation artifacts on the edges of the
plot, as the interpolation may occur in very acute triangles.

:param x: the x coordinates to plot
:param y: the y coordinates to plot
:param z: the z coordinates to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example point data
    julia> x = 8 .* rand(100) .- 4
    julia> y = 8 .* rand(100) .- 4
    julia> z = sin.(x) .+ cos.(y)
    julia> # Draw the triangular surface plot
    julia> trisurf(x, y, z)
"""
function trisurf(args...; kv...)
    create_context(:trisurf, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

"""
Draw a triangular contour plot.

This function uses the current colormap to display a series of points
as a triangular contour plot. It will use a Delaunay triangulation to
interpolate the z values between x and y values. If the series of points
is concave, this can lead to interpolation artifacts on the edges of the
plot, as the interpolation may occur in very acute triangles.

:param x: the x coordinates to plot
:param y: the y coordinates to plot
:param z: the z coordinates to plot

**Usage examples:**

.. code-block:: julia

    julia> # Create example point data
    julia> x = 8 .* rand(100) .- 4
    julia> y = 8 .* rand(100) .- 4
    julia> z = sin.(x) + cos.(y)
    julia> # Draw the triangular contour plot
    julia> tricont(x, y, z)
"""
function tricont(args...; kv...)
    create_context(:tricont, Dict(kv))

    plt[].args = plot_args(args, fmt=:xyzc)

    plot_data()
end

function shade(args...; kv...)
    create_context(:shade, Dict(kv))

    plt[].args = plot_args(args, fmt=:xys)

    plot_data()
end

function setpanzoom(x, y, zoom, plt=plt[])
    empty!(plt.kvs)
    merge!(plt.kvs, ctx)
    plt.kvs[:panzoom] = (x, y, zoom)

    plot_data()
end

function mainloop(plt=plt[])
    server = listen(8001)
    try
        while true
            sock = accept(server)
            while isopen(sock)
                io = IOBuffer()
                write(io, read(sock))
                seekstart(io)

                obj = deserialize(io)
                if haskey(obj, "figure") # sent by GR.GRUtils
                    GRUtils.draw(obj["figure"])
                    continue
                end
                merge!(plt.kvs, obj["kvs"])
                plt.args = obj["args"]

                plot_data(false)
            end
        end
    catch
        true
    end
end

function plot(path::String; kwargs...)
    args = [["julia", path]; [string(k, ":", v) for (k, v) in pairs(kwargs)]]
    ccall(GR.libGRM_ptr(:grm_plot_from_file),
          Nothing,
          (Cint, Ptr{Ptr{UInt8}}, ),
          length(args), args)
end

end # module
