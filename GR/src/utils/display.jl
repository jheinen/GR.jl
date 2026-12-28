# Display of figures through GRM: in web pages (Jupyter and Pluto notebooks with
# `GRDISPLAY` set to "js" or "pluto"), in the application "GR Plot"
# (`GRDISPLAY` set to "plot", "edit" or "meta"), or in another Julia session.

const HTML_TARGETS = ("js", "pluto")

htmltarget() = GR.displayname() ∈ HTML_TARGETS

const GRMDict = Dict{String, Any}

# Attributes of a plot that are passed to GRM: attribute => (name, conversion)
const GRM_ATTRIBUTES = Dict(
    :alpha => ("alpha", Float64),
    :colormap => ("colormap", Int32),
    :location => ("location", Int32),
    :timestamp => ("timestamp", v -> Int32(v ? 1 : 0)),
    :title => ("title", String),
    (Symbol(ax, :label) => ("$(ax)_label", String) for ax in "xyz")...,
    (Symbol(ax, :log) => ("$(ax)_log", v -> Int32(v ? 1 : 0)) for ax in "xyz")...,
    (Symbol(ax, :flip) => ("$(ax)_flip", v -> Int32(v ? 1 : 0)) for ax in "xyz")...
)

# Kinds of geometries and their corresponding names in GRM
const GRM_KINDS = Dict(
    :line => "line", :line3d => "line3", :scatter => "scatter", :scatter3 => "scatter3",
    :stairs => "stairs", :stem => "stem", :bar => "barplot",
    :polarline => "polar_line", :polarhist => "polar_histogram", :polarheatmap => "polar_heatmap",
    :contour => "contour", :contourf => "contourf", :tricont => "tricontour",
    :surface => "surface", :trisurf => "trisurface", :wireframe => "wireframe",
    :heatmap => "heatmap", :hexbin => "hexbin", :shade => "shade", :image => "imshow",
    :volume => "volume", :isosurf => "isosurface"
)

"""
    grmseries(g::Geometry)

Return a dictionary with the data of a geometry, as expected by GRM.
"""
function grmseries(g::Geometry)
    series = GRMDict("x" => g.x, "y" => g.y)
    isempty(g.spec) || (series["line_spec"] = g.spec)
    isempty(g.label) || (series["label"] = g.label)
    haskey(g.attributes, :alpha) && (series["alpha"] = g.attributes[:alpha])
    grmseries!(series, g, Val(g.kind))
    return series
end

function grmseries!(series, g, ::Any)
    isempty(g.z) || (series["z"] = g.z)
    isempty(g.c) || (series["c"] = g.c)
end

function grmseries!(series, g, ::Val{:stairs})
    position = get(g.attributes, :stairs_position, 0.0)
    series["step_where"] = position < 0 ? "pre" : position > 0 ? "post" : "mid"
end

function grmseries!(series, g, ::Val{:stem}) # the first two points are the baseline
    series["x"] = g.x[3:end]
    series["y"] = g.y[3:end]
end

function grmseries!(series, g, ::Val{:scatter}) # sizes in GRUtils are given in percent
    isempty(g.z) || (series["z"] = g.z ./ 100)
    isempty(g.c) || (series["c"] = g.c)
end

function grmseries!(series, g, ::Val{:bar})
    horizontal = get(g.attributes, :horizontal, 0.0) == 1.0
    horizontal && @warn "The current display target shows horizontal bars as vertical ones"
    edges, heights = horizontal ? (g.y, g.x) : (g.x, g.y)
    heights = heights[2:2:end]
    delete!(series, "x")
    if ishistogram(g)
        # One point with the total weight in each bin, and the limits with no weight
        series["x"] = [edges[1]; (edges[1:2:end] .+ edges[2:2:end]) ./ 2; edges[end]]
        series["weights"] = [0.0; heights; 0.0]
        series["num_bins"] = Int32(length(heights))
        delete!(series, "y")
    else
        series["y"] = heights
    end
end

# Bars without gaps and with equal widths
function ishistogram(g)
    (g.kind === :bar && get(g.attributes, :horizontal, 0.0) != 1.0 && length(g.x) > 2) || return false
    left, right = g.x[1:2:end], g.x[2:2:end]
    left[2:end] ≈ right[1:end-1] && all(right .- left .≈ right[1] - left[1])
end

grmkind(g) = ishistogram(g) ? "histogram" : GRM_KINDS[g.kind]

function grmseries!(series, g, ::Val{:polarline})
    series["theta"] = pop!(series, "x")
    series["r"] = pop!(series, "y")
end

function grmseries!(series, g, ::Val{:polarhist})
    delete!(series, "x")
    delete!(series, "y")
    counts = g.y[2:2:end]
    left, right = g.x[1:2:end], g.x[2:2:end]
    # Reproduce the data from the number of points in each bin
    if !all(counts .≈ round.(counts))
        throw(ArgumentError("polar histograms with normalized heights are not supported by the current display target"))
    end
    centers = (left .+ right) ./ 2
    series["theta"] = reduce(vcat, fill(θ, round(Int, n)) for (θ, n) in zip(centers, counts))
    series["bin_edges"] = clamp.([left; right[end]], 0, 2π)
end

function grmgrid!(series, g, name, data)
    series[name] = data
    series[name * "_dims"] = Int32[length(g.x), length(g.y)]
end

for kind in (:contour, :contourf, :surface, :wireframe)
    @eval function grmseries!(series, g, ::Val{$(QuoteNode(kind))})
        rows = Int(get(g.attributes, :meshrows, 0.0))
        rows > 0 && throw(ArgumentError("parametric surfaces are not supported by the current display target"))
        grmgrid!(series, g, "z", g.z)
    end
end

function grmseries!(series, g, ::Val{:heatmap})
    edges = [length(a) == 1 ? collect(0.0:a[1]) : a for a in (g.x, g.y)]
    # GRM takes the centers of the cells in regular grids, and otherwise their edges
    uniform = all(e -> all(isapprox.(diff(e), e[2] - e[1]; rtol=1e-6)), edges)
    series["x"], series["y"] = uniform ? [(e[1:end-1] .+ e[2:end]) ./ 2 for e in edges] : edges
    series["z"] = g.c
    series["z_dims"] = Int32[length(e) - 1 for e in edges]
end

function grmseries!(series, g, ::Val{:polarheatmap}) # with the centers of the cells
    centers(a, len) = length(a) == 1 ? collect(LinRange(0, len, Int(a[1]))) : (a[1:end-1] .+ a[2:end]) ./ 2
    delete!(series, "x")
    delete!(series, "y")
    θ, r = centers(g.x, 2π), centers(g.y, g.y[1])
    series["theta"], series["r"] = θ, r
    series["z"] = g.c
    series["z_dims"] = Int32[length(θ), length(r)]
end

function grmseries!(series, g, ::Val{:image})
    # GRM only maps values to colors, so the original matrix of values is needed
    isempty(g.z) && throw(ArgumentError("color images are not supported by the current display target"))
    delete!(series, "x")
    delete!(series, "y")
    grmgrid!(series, g, "c", g.z)
end

grmseries!(series, g, ::Val{:hexbin}) = nothing
grmseries!(series, g, ::Val{:tricont}) = (series["z"] = g.z)
grmseries!(series, g, ::Val{:trisurf}) = (series["z"] = g.z)

function grmseries!(series, g, ::Val{:volume})
    delete!(series, "x")
    delete!(series, "y")
    series["c"] = g.c
    series["c_dims"] = Int32[g.x[1], g.y[1], g.z[1]]
    haskey(g.attributes, :algorithm) && (series["algorithm"] = Int32(g.attributes[:algorithm]))
end

function grmseries!(series, g, ::Val{:isosurf}) # values normalized to 0:(2^16-1)
    delete!(series, "x")
    delete!(series, "y")
    series["c"] = g.z ./ (2^16 - 1)
    series["c_dims"] = Int32.(g.x)
    series["isovalue"] = g.y[1]
end

"""
    grmplot(p::PlotObject)

Return a dictionary with the contents of a plot, as expected by GRM.
Geometries that GRM does not support are left out with a warning.
"""
function grmplot(p::PlotObject)
    supported = filter(g -> haskey(GRM_KINDS, g.kind), p.geoms)
    if length(supported) < length(p.geoms)
        kinds = unique(g.kind for g in p.geoms if !haskey(GRM_KINDS, g.kind))
        @warn "The current display target does not support: $(join(kinds, ", "))"
    end
    isempty(supported) && return nothing
    plot = GRMDict("kind" => grmkind(first(supported)))
    series = grmseries.(supported)
    if length(unique(grmkind.(supported))) > 1
        for (s, g) in zip(series, supported)
            s["series_kind"] = grmkind(g)
        end
    end
    plot["series"] = series
    for (key, value) in p.attributes
        if haskey(GRM_ATTRIBUTES, key)
            name, convertvalue = GRM_ATTRIBUTES[key]
            plot[name] = convertvalue(value)
        end
    end
    haskey(plot, "colormap") || (plot["colormap"] = Int32(COLOR_INDICES[:colormap]))
    for ax in "xyz"
        limits = get(p.attributes, Symbol(ax, :lim), nothing)
        if limits isa Tuple && all(isa.(limits, Real)) && !(ax in "xy" && p.axes.kind === :none)
            plot["$(ax)_lim"] = collect(Float64.(limits))
        end
    end
    if get(p.attributes, :clim, nothing) !== nothing
        cmin, cmax = p.axes.ranges[:c]
        for (s, g) in zip(series, supported)
            if g.kind ∈ (:heatmap, :polarheatmap)
                s["z"] = clamp.(s["z"], cmin, cmax)
                s["z_range"] = [cmin, cmax]
            elseif g.kind !== :image
                @warn "The current display target ignores `clim` in this kind of plot"
            end
        end
    end
    if p.axes.kind === :axes3d && p.axes.perspective != [0, 90]
        plot["rotation"] = Float64(p.axes.perspective[1])
        plot["tilt"] = Float64(p.axes.perspective[2])
    end
    if get(p.attributes, :keepaspect, false)
        plot["keep_aspect_ratio"] = Int32(1)
    end
    return plot
end

"""
    grmfigure(f::Figure)

Return a dictionary with the contents of a figure, as expected by GRM.
"""
function grmfigure(f::Figure)
    objects = [p for p in f.plots if !isempty(p.geoms)]
    plots = Any[grmplot(p) for p in objects]
    keep = findall(!isnothing, plots)
    isempty(keep) && throw(ArgumentError("the figure has no contents that can be shown in the current display target"))
    if length(keep) == 1
        figure = plots[keep[1]]
    else
        for i in keep
            plots[i]["subplot"] = Float64.(objects[i].attributes[:subplot])
        end
        figure = GRMDict("subplots" => GRMDict[plots[i] for i in keep])
    end
    mwidth, _, width, _ = GR.inqdspsize()
    figure["size"] = collect(f.workstation .* (width / mwidth))
    return figure
end

# Conversion to GRM argument containers
function grmargs(d::GRMDict)
    args = GR.grm.args_new()
    for (key, value) in d
        args[key] = isa(value, AbstractVector{GRMDict}) ? grmargs.(value) : value
    end
    return args
end

"""
    html(f::Figure)

Return the representation of a figure as an interactive HTML element.
"""
function html(f::Figure)
    script = GR.js.get_jsterm().content
    figure = GR.grm.dump_html(string(Base.UUID(rand(UInt128))), grmargs(grmfigure(f))).content
    return GR.HTML(script * figure)
end

# Transmission of the contents of a figure as a sequence of GRM messages
function sendfields(sendref, d::GRMDict)
    for (key, value) in d
        if isa(value, AbstractVector{GRMDict})
            sendref(key, 'O', "[", length(value))
            for (i, item) in enumerate(value)
                sendfields(sendref, item)
                sendref("", 'O', i < length(value) ? "," : "]", 1)
            end
        elseif isa(value, String)
            sendref(key, 's', value, -1)
        elseif isa(value, Vector{String})
            sendref(key, 'S', value, -1)
        else
            format = eltype(value) <: Integer ? 'i' : 'd'
            sendref(key, isa(value, AbstractVector) ? uppercase(format) : format, value, -1)
        end
    end
end

# Connection to "GR Plot", which is shared with the functions of `jlgr`
const METAHANDLE = Ref{Ptr{Nothing}}(C_NULL)

function metahandle(target=0)
    if METAHANDLE[] === C_NULL
        METAHANDLE[] = GR.openmeta(target)
        atexit(closemeta)
    end
    METAHANDLE[]
end

function closemeta()
    if METAHANDLE[] != C_NULL
        GR.sendmetaref(METAHANDLE[], "request", 's', "close")
        GR.sendmetaref(METAHANDLE[], "", '\0', "", 0)
    end
end

const REMOTE_PORT = 8001

"""
    send(f::Figure, target)

Send a figure to the application "GR Plot" if `target` is `"plot"`, `"edit"` or
`"meta"`, or otherwise to the Julia session that is running `GR.mainloop`
in the host with the name given by `target`.
"""
function send(f::Figure, target)
    if target ∈ ("plot", "edit", "meta")
        handle = metahandle()
        handle == C_NULL && return nothing
        sendfields((args...) -> GR.sendmetaref(handle, args...), grmfigure(f))
        GR.sendmetaref(handle, "", '\0', "", 0)
    else
        socket = Sockets.connect(target, REMOTE_PORT)
        try
            Serialization.serialize(socket, Dict("figure" => f))
        finally
            close(socket)
        end
    end
    return nothing
end
