# User interaction (grm/interaction.h). All mouse positions are pixels, with the origin at the top left.

"""
    input(args)
    input("key" => value, ...)

Zoom, pan or rotate a plot by means of a user input. Call [`render`](@ref) afterwards to draw it.
Returns whether the input had any effect. Possible arguments are

* `x`, `y` and `factor` or `angle_delta`: zoom around a point
* `x1`, `y1`, `x2`, `y2` and optionally `keep_aspect_ratio`: zoom into a box
* `x`, `y`, `x_shift`, `y_shift`: pan
* `x`, `y` and `key` (`"r"`): reset the ranges
"""
function input(args::ArgsT)
    _require_figure()
    ccall(GR.libGRM_ptr(:grm_input), Cint, (Ptr{Nothing},), args) == 1
end

input(content::Pair, contents::Pair...) = input(args_new(content, contents...))

"""
    get_box(x1, y1, x2, y2; keep_aspect_ratio=true)

The box `(x, y, w, h)` that will be used for a box zoom, or `nothing` if the points are not in a plot.
"""
function get_box(x1::Integer, y1::Integer, x2::Integer, y2::Integer; keep_aspect_ratio::Bool=true)
    _require_figure()
    x, y, w, h = Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0), Ref{Cint}(0)
    ccall(GR.libGRM_ptr(:grm_get_box), Cint,
          (Cint, Cint, Cint, Cint, Cint, Ptr{Cint}, Ptr{Cint}, Ptr{Cint}, Ptr{Cint}),
          x1, y1, x2, y2, keep_aspect_ratio, x, y, w, h) == 1 || return nothing
    return (x=Int(x[]), y=Int(y[]), w=Int(w[]), h=Int(h[]))
end

"""
    is3d(x, y)

Whether there is a three-dimensional plot at a position.
"""
function is3d(x::Integer, y::Integer)
    _require_figure()
    ccall(GR.libGRM_ptr(:grm_is3d), Cint, (Cint, Cint), x, y) == 1
end

"""
    get_hover_mode(x, y; disable_movable_xform=false)

The kind of object at a position, as defined by GRM.
"""
function get_hover_mode(x::Integer, y::Integer; disable_movable_xform::Bool=false)
    _require_figure()
    Int(ccall(GR.libGRM_ptr(:grm_get_hover_mode), Cint, (Cint, Cint, Cint), x, y, disable_movable_xform))
end

struct TooltipInfo
    x::Float64
    y::Float64
    x_px::Int
    y_px::Int
    x_label::String
    y_label::String
    label::String
    x_time::String
end

struct AccumulatedTooltipInfo
    x::Float64
    y::Vector{Float64}
    x_px::Int
    y_px::Int
    x_label::String
    y_labels::Vector{String}
    x_time::String
end

# Memory layout of `grm_tooltip_info_t` and `grm_accumulated_tooltip_info_t`
struct _TooltipInfo
    x::Cdouble
    y::Cdouble
    x_px::Cint
    y_px::Cint
    x_label::Ptr{UInt8}
    y_label::Ptr{UInt8}
    label::Ptr{UInt8}
    x_time::Ptr{UInt8}
end

struct _AccumulatedTooltipInfo
    n::Cint
    x::Cdouble
    y::Ptr{Cdouble}
    x_px::Cint
    y_px::Cint
    x_label::Ptr{UInt8}
    y_labels::Ptr{Ptr{UInt8}}
    x_time::Ptr{UInt8}
end

_string(ptr::Ptr{UInt8}) = ptr == C_NULL ? "" : unsafe_string(ptr)

# The strings belong to GRM, but the structure itself does not. There is no data point if x_px < 0.
function _take_tooltip(ptr::Ptr{_TooltipInfo})
    ptr == C_NULL && return nothing
    t = unsafe_load(ptr)
    info = t.x_px < 0 ? nothing :
        TooltipInfo(t.x, t.y, t.x_px, t.y_px, _string(t.x_label), _string(t.y_label), _string(t.label), _string(t.x_time))
    Libc.free(ptr)
    return info
end

"""
    get_tooltip(x, y)

The data point that is close to a position, or `nothing`.
"""
function get_tooltip(x::Integer, y::Integer)
    _require_figure()
    _take_tooltip(ccall(GR.libGRM_ptr(:grm_get_tooltip), Ptr{_TooltipInfo}, (Cint, Cint), x, y))
end

"""
    get_tooltips_x(x, y)

The data points of all series that are close to a horizontal position.
"""
function get_tooltips_x(x::Integer, y::Integer)
    _require_figure()
    n = Ref{Cuint}(0)
    ptr = ccall(GR.libGRM_ptr(:grm_get_tooltips_x), Ptr{Ptr{_TooltipInfo}}, (Cint, Cint, Ptr{Cuint}), x, y, n)
    ptr == C_NULL && return TooltipInfo[]
    infos = [_take_tooltip(unsafe_load(ptr, i)) for i in 1:Int(n[])]
    Libc.free(unsafe_load(ptr, Int(n[]) + 1))  # the list has an additional, empty element
    Libc.free(ptr)
    return TooltipInfo[info for info in infos if info !== nothing]
end

"""
    get_accumulated_tooltip_x(x, y)

The values of all series that are close to a horizontal position, or `nothing`.
"""
function get_accumulated_tooltip_x(x::Integer, y::Integer)
    _require_figure()
    ptr = ccall(GR.libGRM_ptr(:grm_get_accumulated_tooltip_x), Ptr{_AccumulatedTooltipInfo}, (Cint, Cint), x, y)
    ptr == C_NULL && return nothing
    t = unsafe_load(ptr)
    info = t.x_px < 0 ? nothing :
        AccumulatedTooltipInfo(t.x, [unsafe_load(t.y, i) for i in 1:Int(t.n)], t.x_px, t.y_px, _string(t.x_label),
                               [_string(unsafe_load(t.y_labels, i)) for i in 1:Int(t.n)], _string(t.x_time))
    Libc.free(t.y)
    Libc.free(t.y_labels)
    Libc.free(ptr)
    return info
end
