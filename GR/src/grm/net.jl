# Communication with other processes (grm/net.h)

const SENDER = Cint(0)
const RECEIVER = Cint(1)

"""
    Handle

A connection that was opened with [`open`](@ref).
"""
mutable struct Handle
    ptr::Ptr{Nothing}
    key::Union{Tuple{Cint,String,Cuint},Nothing}  # of the callback of a custom connection
end

function Base.unsafe_convert(::Type{Ptr{Nothing}}, handle::Handle)
    handle.ptr == C_NULL && throw(ArgumentError("the connection is closed"))
    return handle.ptr
end

# GRM calls the functions of custom connections with the name and the id of the connection
const _net_callbacks = Dict{Tuple{Cint,String,Cuint},Any}()
const _net_message = Ref("")  # GRM copies the message right after the callback

function _recv_callback(name::Ptr{UInt8}, id::Cuint)
    try
        message = Base.invokelatest(_net_callbacks[(RECEIVER, unsafe_string(name), id)], unsafe_string(name), Int(id))
        message === nothing && return Ptr{UInt8}(C_NULL)
        _net_message[] = String(message)
        return pointer(_net_message[])
    catch err
        @error "Exception in a GRM receiver" exception = (err, catch_backtrace())
        return Ptr{UInt8}(C_NULL)
    end
end

function _send_callback(name::Ptr{UInt8}, id::Cuint, message::Ptr{UInt8})
    try
        callback = _net_callbacks[(SENDER, unsafe_string(name), id)]
        Base.invokelatest(callback, unsafe_string(name), Int(id), unsafe_string(message))
        return Cint(1)  # success
    catch err
        @error "Exception in a GRM sender" exception = (err, catch_backtrace())
        return Cint(0)
    end
end

"""
    open(SENDER, host, port)
    open(RECEIVER, host, port)

Connect to a receiver, or wait for the connection of a sender.

    open(callback, SENDER, name, id)
    open(callback, RECEIVER, name, id)

Use a custom connection instead: `callback(name, id, message)` has to send a string, and
`callback(name, id)` has to return a received one (or `nothing` if that failed).

The Julia session is blocked while GRM waits for a connection or for data.
"""
function open(kind::Integer, name::AbstractString, id::Integer)
    ptr = ccall(GR.libGRM_ptr(:grm_open), Ptr{Nothing}, (Cint, Cstring, Cuint, Ptr{Nothing}, Ptr{Nothing}),
                kind, name, id, C_NULL, C_NULL)
    ptr == C_NULL && throw(GRMError(:grm_open, nothing))
    return Handle(ptr, nothing)
end

function open(callback, kind::Integer, name::AbstractString, id::Integer)
    key = (Cint(kind), String(name), Cuint(id))
    haskey(_net_callbacks, key) && throw(ArgumentError("there is already such a connection"))
    recv = kind == RECEIVER ? @cfunction(_recv_callback, Ptr{UInt8}, (Ptr{UInt8}, Cuint)) : C_NULL
    send = kind == SENDER ? @cfunction(_send_callback, Cint, (Ptr{UInt8}, Cuint, Ptr{UInt8})) : C_NULL
    ptr = ccall(GR.libGRM_ptr(:grm_open), Ptr{Nothing}, (Cint, Cstring, Cuint, Ptr{Nothing}, Ptr{Nothing}),
                kind, key[2], id, recv, send)  # GRM does not copy the name, so the handle has to keep it
    ptr == C_NULL && throw(GRMError(:grm_open, nothing))
    _net_callbacks[key] = callback
    return Handle(ptr, key)
end

"""
    close(handle)

Close a connection.
"""
function close(handle::Handle)
    ccall(GR.libGRM_ptr(:grm_close), Nothing, (Ptr{Nothing},), handle)
    handle.ptr = C_NULL
    handle.key === nothing || delete!(_net_callbacks, handle.key)
    return nothing
end

"""
    recv(handle)
    recv(handle, args)

Wait for data and return it in a new argument container or in `args`. Returns `nothing` if that failed.
"""
function recv(handle::Handle, args::ArgsT)
    ptr = ccall(GR.libGRM_ptr(:grm_recv), Ptr{Nothing}, (Ptr{Nothing}, Ptr{Nothing}), handle, args)
    return ptr == C_NULL ? nothing : args
end

recv(handle::Handle) = recv(handle, args_new())

function _check_sender(handle::Handle)
    # GRM itself only checks this in some of the functions
    handle.key !== nothing && handle.key[1] == RECEIVER &&
        throw(ArgumentError("cannot send with the receiver of a custom connection"))
    return handle
end

"""
    send(handle, args)

Send the contents of an argument container.

    send(handle, format, values...)

Send values that are described by a format, as in C: `send(handle, "o(x:nD,kind:s)", 3, x, "line")`.
Data can be sent in several parts; the message is complete with the bracket that closes the object.
"""
function send(handle::Handle, args::ArgsT)
    _check(ccall(GR.libGRM_ptr(:grm_send_args), Cint, (Ptr{Nothing}, Ptr{Nothing}), _check_sender(handle), args),
           :grm_send_args)
end

function send(handle::Handle, format::AbstractString, values...)
    buffer, roots, containers = _pack(format, values)
    isempty(buffer) && resize!(buffer, 1)
    GC.@preserve roots containers _check(
        ccall(GR.libGRM_ptr(:grm_send_buf), Cint, (Ptr{Nothing}, Cstring, Ptr{UInt8}, Cint),
              _check_sender(handle), format, buffer, 1), :grm_send_buf)
end

"""
    send_ref(handle, key, format, value, len=length(value))

Send a single value as a part of a message. `format` is one of the characters `idcsIDCS`. With `'o'` or
`'O'`, `value` is a bracket that starts or ends an object or an array of objects, or `","` between
these; `key` can be `nothing`. The message is completed by `send_ref(handle)`.
"""
function send_ref(handle::Handle, key::Union{AbstractString,Nothing}, format::Char, value, len::Integer=length(value))
    roots = Any[]
    if format in "soO"
        ptr = _string_pointer!(roots, value)
    elseif haskey(_FORMAT_TYPES, format)
        push!(roots, _FORMAT_TYPES[format][value])
        ptr = Ptr{Nothing}(pointer(roots[1]))
    elseif format in "IDCS"
        _, roots, _ = _pack("n$format", (len, value))
        ptr = Ptr{Nothing}(pointer(last(roots)))
    else
        throw(ArgumentError("invalid format '$format'"))
    end
    GC.@preserve roots _send_ref(handle, key, format, ptr, len)
end

send_ref(handle::Handle) = _send_ref(handle, nothing, '\0', C_NULL, 0)

function _send_ref(handle::Handle, key, format::Char, ptr::Ptr, len::Integer)
    _check(ccall(GR.libGRM_ptr(:grm_send_ref), Cint, (Ptr{Nothing}, Cstring, Cchar, Ptr{Nothing}, Cint),
                 _check_sender(handle), key === nothing ? C_NULL : key, format % Cchar, ptr, len), :grm_send_ref)
end
