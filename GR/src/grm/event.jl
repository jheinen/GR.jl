# Event handling (grm/event.h)

@enum EventType::Cint begin
    EVENT_NEW_PLOT = 0
    EVENT_UPDATE_PLOT = 1
    EVENT_SIZE = 2
    EVENT_MERGE_END = 3
    EVENT_REQUEST = 4
    EVENT_INTEGRAL_UPDATE = 5
end

struct NewPlotEvent
    plot_id::Int
end

struct UpdatePlotEvent
    plot_id::Int
end

struct SizeEvent
    plot_id::Int
    width::Int
    height::Int
end

struct MergeEndEvent
    identificator::Union{String,Nothing}
end

struct RequestEvent
    request_string::String
end

struct IntegralUpdateEvent
    int_lim_low::Float64
    int_lim_high::Float64
end

# Memory layout of the events that do not only consist of integers
struct _StringEvent
    type::Cint
    string::Ptr{UInt8}
end

struct _IntegralUpdateEvent
    type::Cint
    low::Cdouble
    high::Cdouble
end

function _load_event(ptr::Ptr{Nothing})
    type = EventType(unsafe_load(Ptr{Cint}(ptr)))
    int(i) = Int(unsafe_load(Ptr{Cint}(ptr), i + 1))
    if type == EVENT_NEW_PLOT
        NewPlotEvent(int(1))
    elseif type == EVENT_UPDATE_PLOT
        UpdatePlotEvent(int(1))
    elseif type == EVENT_SIZE
        SizeEvent(int(1), int(2), int(3))
    elseif type == EVENT_INTEGRAL_UPDATE
        event = unsafe_load(Ptr{_IntegralUpdateEvent}(ptr))
        IntegralUpdateEvent(event.low, event.high)
    else
        str = unsafe_load(Ptr{_StringEvent}(ptr)).string
        value = str == C_NULL ? nothing : unsafe_string(str)
        type == EVENT_REQUEST ? RequestEvent(something(value, "")) : MergeEndEvent(value)
    end
end

const _event_callbacks = Dict{EventType,Any}()

# This is the only callback that GRM gets, since closures cannot be converted to C functions on all
# platforms. Exceptions must not be thrown through the functions of GRM.
function _event_callback(ptr::Ptr{Nothing})
    try
        callback = get(_event_callbacks, EventType(unsafe_load(Ptr{Cint}(ptr))), nothing)
        callback === nothing || Base.invokelatest(callback, _load_event(ptr))
    catch err
        @error "Exception in a GRM event callback" exception = (err, catch_backtrace())
    end
    return nothing
end

"""
    register(callback, type)

Call `callback(event)` for the events of a type. These are

| `type`                  | `event`                                    |
|:------------------------|:-------------------------------------------|
| `EVENT_NEW_PLOT`        | `NewPlotEvent(plot_id)`                    |
| `EVENT_UPDATE_PLOT`     | `UpdatePlotEvent(plot_id)`                 |
| `EVENT_SIZE`            | `SizeEvent(plot_id, width, height)`        |
| `EVENT_MERGE_END`       | `MergeEndEvent(identificator)`             |
| `EVENT_REQUEST`         | `RequestEvent(request_string)`             |
| `EVENT_INTEGRAL_UPDATE` | `IntegralUpdateEvent(int_lim_low, int_lim_high)` |

There is one callback for each type, until [`unregister`](@ref) or [`finalize`](@ref) is called.

```julia
GR.grm.register(GR.grm.EVENT_SIZE) do event
    println("new size: ", event.width, " x ", event.height)
end
```
"""
function register(callback, type::EventType)
    _init()
    _event_callbacks[type] = callback
    _check(ccall(GR.libGRM_ptr(:grm_register), Cint, (Cint, Ptr{Nothing}), Integer(type),
                 @cfunction(_event_callback, Cvoid, (Ptr{Nothing},))), :grm_register)
end

"""
    unregister(type)

Remove the callback for the events of a type.
"""
function unregister(type::EventType)
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_unregister), Cint, (Cint,), Integer(type)), :grm_unregister)
    delete!(_event_callbacks, type)
    return nothing
end
