"""
Settings of the plot that is being drawn, which its components need to know
but do not store: text style, and the ranges of the color scale and polar axes.
They are set by [`withcontext`](@ref).
"""
Base.@kwdef struct DrawContext
    font::Union{Nothing, Int, String} = nothing
    charheight::Float64 = 0.0 # 0 = calculate from the size of the viewport
    colorrange::Tuple{Float64, Float64} = (NaN, NaN)
    radialrange::Tuple{Float64, Float64} = (NaN, NaN)
    theta_direction::Int = 1
    theta_offset::Int = 0 # degrees
    classic::Bool = false # use the design of the functions in `jlgr`
end

const CONTEXT = Ref(DrawContext())

"""
    withcontext(f; kwargs...)

Call `f()` with the given fields of the current [`DrawContext`](@ref) replaced.
"""
function withcontext(f; kwargs...)
    previous = CONTEXT[]
    fields = NamedTuple{fieldnames(DrawContext)}(map(k -> getfield(previous, k), fieldnames(DrawContext)))
    CONTEXT[] = DrawContext(; fields..., kwargs...)
    try
        return f()
    finally
        CONTEXT[] = previous
    end
end

# Text style defined by the attributes of a plot
textstyle(attributes) = (
    font = get(attributes, :font, nothing),
    charheight = float(get(attributes, :charheight, 0.0))
)

const THETA_ZERO_LOCATIONS = Dict("E" => 0, "N" => 90, "W" => 180, "S" => 270)

"""
    colorindices(c)

Return the indices in the current colormap of the values in `c`, scaled to the
color range of the plot. Values that are not finite get the index `-1`.
"""
function colorindices(c)
    cmin, cmax = CONTEXT[].colorrange
    if !(isfinite(cmin) && isfinite(cmax))
        cmin, cmax = extrema64(c)
    end
    [isnan(v) ? -1 : round(Int, 1000 + normalize_color(v, cmin, cmax) * 255) for v in c]
end

# Radius (relative to the size of the axes) and angle in degrees of polar coordinates
function polarradius(r, default=0.0)
    rmin, rmax = CONTEXT[].radialrange
    if !(isfinite(rmin) && isfinite(rmax))
        rmin, rmax = 0.0, default
    end
    (r - rmin) / (rmax - rmin)
end

polarangle(θ) = CONTEXT[].theta_direction * θ * 180/π + CONTEXT[].theta_offset
