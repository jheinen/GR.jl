# Plotting, the graphics tree and error handling (grm/plot.h, grm/import.h, grm/dump.h, grm/base64.h)

"""
The error codes of GRM, without the prefix `GRM_`.
"""
@enum Error::Cint begin
    ERROR_NONE = 0
    ERROR_UNSPECIFIED = 1
    ERROR_INTERNAL = 2
    ERROR_MALLOC = 3
    ERROR_UNSUPPORTED_OPERATION = 4
    ERROR_UNSUPPORTED_DATATYPE = 5
    ERROR_INVALID_ARGUMENT = 6
    ERROR_ARGS_INVALID_KEY = 7
    ERROR_ARGS_INCREASING_NON_ARRAY_VALUE = 8
    ERROR_ARGS_INCREASING_MULTI_DIMENSIONAL_ARRAY = 9
    ERROR_PARSE_NULL = 10
    ERROR_PARSE_BOOL = 11
    ERROR_PARSE_INT = 12
    ERROR_PARSE_DOUBLE = 13
    ERROR_PARSE_STRING = 14
    ERROR_PARSE_ARRAY = 15
    ERROR_PARSE_OBJECT = 16
    ERROR_PARSE_UNKNOWN_DATATYPE = 17
    ERROR_PARSE_INVALID_DELIMITER = 18
    ERROR_PARSE_INCOMPLETE_STRING = 19
    ERROR_PARSE_MISSING_OBJECT_CONTAINER = 20
    ERROR_PARSE_XML_NO_SCHEMA_FILE = 21
    ERROR_PARSE_XML_INVALID_SCHEMA = 22
    ERROR_PARSE_XML_FAILED_SCHEMA_VALIDATION = 23
    ERROR_PARSE_XML_PARSING = 24
    ERROR_NETWORK_WINSOCK_INIT = 25
    ERROR_NETWORK_SOCKET_CREATION = 26
    ERROR_NETWORK_SOCKET_BIND = 27
    ERROR_NETWORK_SOCKET_LISTEN = 28
    ERROR_NETWORK_CONNECTION_ACCEPT = 29
    ERROR_NETWORK_HOSTNAME_RESOLUTION = 30
    ERROR_NETWORK_CONNECT = 31
    ERROR_NETWORK_RECV = 32
    ERROR_NETWORK_RECV_UNSUPPORTED = 33
    ERROR_NETWORK_RECV_CONNECTION_SHUTDOWN = 34
    ERROR_NETWORK_SEND = 35
    ERROR_NETWORK_SEND_UNSUPPORTED = 36
    ERROR_NETWORK_SOCKET_CLOSE = 37
    ERROR_NETWORK_WINSOCK_CLEANUP = 38
    ERROR_CUSTOM_RECV = 39
    ERROR_CUSTOM_SEND = 40
    ERROR_PLOT_COLORMAP = 41
    ERROR_PLOT_NORMALIZATION = 42
    ERROR_PLOT_UNKNOWN_KEY = 43
    ERROR_PLOT_UNKNOWN_ALGORITHM = 44
    ERROR_PLOT_MISSING_ALGORITHM = 45
    ERROR_PLOT_UNKNOWN_KIND = 46
    ERROR_PLOT_MISSING_DATA = 47
    ERROR_PLOT_COMPONENT_LENGTH_MISMATCH = 48
    ERROR_PLOT_MISSING_DIMENSIONS = 49
    ERROR_PLOT_MISSING_LABELS = 50
    ERROR_PLOT_INVALID_ID = 51
    ERROR_PLOT_OUT_OF_RANGE = 52
    ERROR_PLOT_INCOMPATIBLE_ARGUMENTS = 53
    ERROR_PLOT_INVALID_REQUEST = 54
    ERROR_BASE64_BLOCK_TOO_SHORT = 55
    ERROR_BASE64_INVALID_CHARACTER = 56
    ERROR_LAYOUT_INVALID_INDEX = 57
    ERROR_LAYOUT_CONTRADICTING_ATTRIBUTES = 58
    ERROR_LAYOUT_INVALID_ARGUMENT_RANGE = 59
    ERROR_LAYOUT_COMPONENT_LENGTH_MISMATCH = 60
    ERROR_TMP_DIR_CREATION = 61
    ERROR_NOT_IMPLEMENTED = 62
    ERROR_DATAREADER_UNKNOWN_FILETYPE = 63
end

"""
    GRMError(func, code)

A function of GRM failed. `code` is the [`Error`](@ref) that was reported last, or `nothing` if GRM did
not tell the reason.
"""
struct GRMError <: Exception
    func::Symbol
    code::Union{Error,Nothing}
end

function Base.showerror(io::IO, e::GRMError)
    print(io, "GRMError: ", e.func, " failed")
    e.code === nothing || print(io, " (", e.code, ")")
end

_error(code::Integer) = 0 < code <= Integer(typemax(Error)) ? Error(code) : nothing

"""
    get_error_code()

The [`Error`](@ref) that was reported last, or `nothing`. Most successful calls do not reset it.
"""
get_error_code() = _error(ccall(GR.libGRM_ptr(:grm_get_error_code), Cint, ()))

_check(success::Integer, func::Symbol) = success == 0 ? throw(GRMError(func, get_error_code())) : nothing

# Several functions of GRM access global objects that are created by the first call of `grm_merge` etc.
const _initialized = Ref(false)

function _init()
    if !_initialized[]
        _check(ccall(GR.libGRM_ptr(:grm_merge), Cint, (Ptr{Nothing},), C_NULL), :grm_merge)
        _initialized[] = true
    end
    return nothing
end

# Without a figure, the functions for user interaction return zeros or placeholders. An error is more helpful.
const _has_figure = Ref(false)

_require_figure() = _has_figure[] ? nothing : throw(ArgumentError("nothing has been plotted yet"))

const _MaybeArgs = Union{ArgsT,Nothing}
_ptr(::Nothing) = C_NULL
_ptr(args::ArgsT) = args

"""
    plot(args)
    plot("key" => value, ...)
    plot()

Merge the arguments into the active plot and draw it.

```julia
x = 0:0.1:10
GR.grm.plot("x" => x, "y" => sin.(x), "kind" => "line", "title" => "Sine")
```

In Jupyter, Pluto and VS Code, the plot is returned as an SVG image, which these environments display.

If the environment variable `GRDISPLAY` is set, the plot is shown by the external application `grplot`
instead, which is started if necessary, and `nothing` is returned. The exceptions are `"js"` and
`"pluto"`, with which an interactive HTML element is returned. As this does not draw anything in the Julia
session, the functions for user interaction are not available then.
"""
function plot(args::_MaybeArgs=nothing)
    GR.init()
    target = GR.displayname()
    if target in ("js", "pluto")
        merge(args)
        return HTML(GR.js.get_jsterm().content * dump_html(string(Base.UUID(rand(UInt128)))).content)
    elseif !isempty(target)
        merge(args)
        _send_to_grplot(_active_args())
        return nothing
    elseif GR.mime_type[] == "svg" && _has_memory_output()
        return _plot_svg(args)
    end
    _plot(args)
    return GR.isinline() ? GR.show() : nothing
end

function _plot(args::_MaybeArgs)
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_plot), Cint, (Ptr{Nothing},), _ptr(args)), :grm_plot)
    _has_figure[] = true
    return nothing
end

_has_memory_output() = GR.Libdl.dlsym(GR.libGR_handle[], :gr_inqwsmemory; throw_error=false) !== nothing

function _plot_svg(args::_MaybeArgs)
    GR.emergencyclosegks()
    # Without the workstation type "nul", the plot would also be written to a file
    return withenv("GKS_WSTYPE" => "nul") do
        try
            GR.beginprint("!mem.svg")
            try
                _plot(args)
            finally
                GR.endprint()
            end
            return GR.SVG(GR.inqwsmemory())  # must be read before GKS is closed
        finally
            GR.freewsmemory()
            GR.emergencyclosegks()
        end
    end
end

# A copy of the arguments of the active plot, which include those of previous calls of `merge`
function _active_args()
    json = dump_json_str()
    handle = open((name, id) -> json, RECEIVER, "active plot", 0)
    try
        args = recv(handle)
        args === nothing && throw(GRMError(:grm_recv, get_error_code()))
        args["hold_plots"] = 0  # these are complete, so the receiver must not keep settings of the previous plot
        return args
    finally
        close(handle)
    end
end

# The connection to `grplot` is shared with the other plotting functions, since it only accepts one
function _send_to_grplot(args::ArgsT)
    connection = GR.GRUtils.METAHANDLE
    # `GR.init` has already started the application for these
    connection[] == C_NULL && !(GR.displayname() in ("plot", "edit")) && GR.startgrplot()
    for attempt in 1:2
        handle = GR.GRUtils.metahandle()
        if handle != C_NULL
            ccall(GR.libGRM_ptr(:grm_send_args), Cint, (Ptr{Nothing}, Ptr{Nothing}), handle, args) == 1 && return nothing
            ccall(GR.libGRM_ptr(:grm_close), Nothing, (Ptr{Nothing},), handle)
            connection[] = C_NULL
        end
        attempt == 1 && GR.startgrplot()  # it may have been closed by the user
    end
    error("could not send the plot to grplot")
end

plot(content::Pair, contents::Pair...) = plot(args_new(content, contents...))

"""
    merge(args; hold=false, name=nothing)

Merge the arguments into the active plot without drawing it. With `hold`, existing contents are kept.
`name` is passed on to the callback for [`EVENT_MERGE_END`](@ref register).
"""
function merge(args::_MaybeArgs=nothing; hold::Bool=false, name::Union{AbstractString,Nothing}=nothing)
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_merge_extended), Cint, (Ptr{Nothing}, Cint, Cstring),
                 _ptr(args), hold, name === nothing ? C_NULL : name), :grm_merge_extended)
    return nothing
end

merge_hold(args::_MaybeArgs) = merge(args; hold=true)
merge_named(args::_MaybeArgs, name::AbstractString) = merge(args; name=name)

"""
    clear()

Remove the arguments of the active plot.
"""
function clear()
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_clear), Cint, ()), :grm_clear)
    return nothing
end

"""
    switch(id)

Make the plot with the given number (starting with 0) the active one; it is created if necessary.
"""
function switch(id::Integer)
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_switch), Cint, (Cuint,), id), :grm_switch)
end

"""
    max_plot_id()

The highest number of a plot.
"""
function max_plot_id()
    _init()
    Int(ccall(GR.libGRM_ptr(:grm_max_plot_id), Cuint, ()))
end

"""
    render()

Draw the graphics tree again, e.g. after [`input`](@ref) or [`load_graphics_tree`](@ref).
"""
function render()
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_render), Cint, ()), :grm_render)
end

"""
    process_tree()

Update the graphics tree without drawing it.
"""
function process_tree()
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_process_tree), Cint, ()), :grm_process_tree)
end

"""
    export_plot(filename; xml=false)

Draw the active plot into a file, whose type is given by the extension. (This is `grm_export`; `export`
is a keyword in Julia.) With `xml`, the graphics tree is embedded in PDF, PNG and SVG files.
"""
function export_plot(filename::AbstractString; xml::Bool=false)
    _init()
    _check(ccall(GR.libGRM_ptr(:grm_export), Cint, (Cstring, Cint), filename, xml), :grm_export)
    return filename
end

"""
    finalize()

Release all plots and event callbacks. GRM can be used again afterwards.
"""
function finalize()
    ccall(GR.libGRM_ptr(:grm_finalize), Nothing, ())
    empty!(_event_callbacks)
    _initialized[] = _has_figure[] = false
    return nothing
end

"""
    validate()

Check the graphics tree against the schema of GRM.
"""
function validate()
    _init()
    ccall(GR.libGRM_ptr(:grm_validate), Cint, ()) == 1
end

# The arguments follow the conventions of `main`, so the first one is the name of the program
_argv(args) = String["grplot"; collect(String, args)]

"""
    plot_from_file(args...)

Plot a data file. The arguments are those of the application `grplot`, e.g.
`plot_from_file("data.csv", "kind:scatter")`.
"""
function plot_from_file(args::AbstractString...)
    _init()
    argv = _argv(args)
    _check(ccall(GR.libGRM_ptr(:grm_plot_from_file), Cint, (Cint, Ptr{Ptr{UInt8}}), length(argv), argv),
           :grm_plot_from_file)
    _has_figure[] = true
    return nothing
end

"""
    interactive_plot_from_file(container, args...)

Like [`plot_from_file`](@ref), but store the plot in an argument container instead of drawing it.
"""
function interactive_plot_from_file(container::ArgsT, args::AbstractString...)
    _init()
    argv = _argv(args)
    _check(ccall(GR.libGRM_ptr(:grm_interactive_plot_from_file), Cint, (Ptr{Nothing}, Cint, Ptr{Ptr{UInt8}}),
                 container, length(argv), argv), :grm_interactive_plot_from_file)
end

# Call f(file) with a C file handle and return what was written to it
function _capture(f)
    path, io = mktemp()
    try
        file = Libc.FILE(io)
        try
            f(file)
        finally
            Base.close(file)
        end
        return read(path, String)
    finally
        Base.close(io)
        rm(path; force=true)
    end
end

"""
    dump([io], args)

Print the contents of an argument container.
"""
dump(io::IO, args::ArgsT) = print(io, _capture() do file
    ccall(GR.libGRM_ptr(:grm_dump), Nothing, (Ptr{Nothing}, Ptr{Nothing}), args, file)
end)
dump(args::ArgsT) = dump(stdout, args)

"""
    dump_json([io], args)

Print the contents of an argument container as JSON.
"""
dump_json(io::IO, args::ArgsT) = print(io, _capture() do file
    ccall(GR.libGRM_ptr(:grm_dump_json), Nothing, (Ptr{Nothing}, Ptr{Nothing}), args, file)
end)
dump_json(args::ArgsT) = dump_json(stdout, args)

"""
    dump_json_str()

The arguments of the active plot as JSON.
"""
function dump_json_str()
    _init()
    _take_string(ccall(GR.libGRM_ptr(:grm_dump_json_str), Ptr{UInt8}, ()))
end

"""
    dump_bson([io], args)

Print the contents of an argument container as a hexadecimal dump of BSON.
"""
dump_bson(io::IO, args::ArgsT) = print(io, _capture() do file
    ccall(GR.libGRM_ptr(:grm_dump_bson), Nothing, (Ptr{Nothing}, Ptr{Nothing}), args, file)
end)
dump_bson(args::ArgsT) = dump_bson(stdout, args)

"""
    dump_graphics_tree([io])

Print the graphics tree as XML.
"""
function dump_graphics_tree(io::IO=stdout)
    _init()
    print(io, _capture() do file
        ccall(GR.libGRM_ptr(:grm_dump_graphics_tree), Nothing, (Ptr{Nothing},), file)
    end)
end

"""
    dump_graphics_tree_str()

The graphics tree as XML, in the form that can be loaded with [`load_graphics_tree`](@ref).
"""
function dump_graphics_tree_str()
    _init()
    _take_string(ccall(GR.libGRM_ptr(:grm_dump_graphics_tree_str), Ptr{UInt8}, ()))
end

"""
    can_load_graphics_tree()

Whether [`load_graphics_tree`](@ref) is available. It needs a GR library that was built with Xerces-C, which is not the
case for the one in `GR_jll`.
"""
function can_load_graphics_tree()
    GR.libs_loaded[] || GR.load_libs(true)
    return GR.Libdl.dlsym(GR.libGRM_handle[], :grm_load_graphics_tree; throw_error=false) !== nothing
end

"""
    load_graphics_tree(xml)
    load_graphics_tree(io)

Replace the graphics tree with the one described by a string or a stream. It is drawn by
[`render`](@ref). Together with [`dump_graphics_tree_str`](@ref), this gives access to all attributes of
a plot; the document object model of GRM itself only has a C++ interface.

Not all GR libraries support this, see [`can_load_graphics_tree`](@ref).
"""
function load_graphics_tree(xml::AbstractString)
    can_load_graphics_tree() || error("this GR library was built without Xerces-C, so it cannot load a graphics tree")
    _init()
    path, io = mktemp()
    try
        write(io, xml)
        flush(io)
        seekstart(io)
        file = Libc.FILE(io)
        success = try
            ccall(GR.libGRM_ptr(:grm_load_graphics_tree), Cint, (Ptr{Nothing},), file)
        finally
            Base.close(file)
        end
        _check(success, :grm_load_graphics_tree)
        _has_figure[] = true
        return nothing
    finally
        Base.close(io)
        rm(path; force=true)
    end
end

load_graphics_tree(io::IO) = load_graphics_tree(read(io, String))

"""
    base64_encode(data)

Encode a string or a vector of bytes.
"""
function base64_encode(data::Union{AbstractString,AbstractVector{UInt8}})
    bytes = Vector{UInt8}(data isa AbstractString ? codeunits(String(data)) : data)
    success = Ref{Cint}(0)
    ptr = ccall(GR.libGRM_ptr(:grm_base64_encode), Ptr{UInt8}, (Ptr{UInt8}, Ptr{UInt8}, Csize_t, Ptr{Cint}),
                C_NULL, bytes, length(bytes), success)
    success[] == 1 && ptr != C_NULL || throw(ArgumentError("the data could not be encoded"))
    str = unsafe_string(ptr)
    Libc.free(ptr)
    return str
end

"""
    base64_decode(str)

Decode a string into a vector of bytes.
"""
function base64_decode(str::AbstractString)
    success, len = Ref{Cint}(0), Ref{Csize_t}(0)
    ptr = ccall(GR.libGRM_ptr(:grm_base64_decode), Ptr{UInt8}, (Ptr{UInt8}, Cstring, Ptr{Csize_t}, Ptr{Cint}),
                C_NULL, str, len, success)
    success[] == 1 && ptr != C_NULL || throw(ArgumentError("invalid base64 data"))
    bytes = copy(unsafe_wrap(Array, ptr, Int(len[])))
    Libc.free(ptr)
    return bytes
end
