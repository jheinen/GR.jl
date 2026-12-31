module GRM

import GR


"""
    ArgsT

An argument container of GRM (`grm_args_t`), created with [`args_new`](@ref).

A container that has been pushed into another one belongs to that container. It can still be
modified, but it must not be used after its key was removed or overwritten in the owner.
"""
mutable struct ArgsT
    ptr::Ptr{Nothing}
    deleted::Bool  # could also be named _is_child, analogous to python-gr
    owner::Any     # keeps the owner of a child container alive
end

ArgsT(ptr::Ptr{Nothing}, deleted::Bool) = ArgsT(ptr, deleted, nothing)

# Passing the container itself (not its pointer) to `ccall` protects it from garbage collection.
Base.unsafe_convert(::Type{Ptr{Nothing}}, args::ArgsT) = args.ptr

function _args_delete(args::ArgsT)
    if args.deleted
        return
    end
    args.deleted = true
    @ccall $(GR.libGRM_ptr(:grm_args_delete))(
        args.ptr::Ptr{Nothing}
    )::Nothing
end

function _check_unowned(args::ArgsT)
    args.deleted && throw(ArgumentError("Argument container is already consumed or deleted!"))
    return args
end

function _consume(args::ArgsT, owner)
    args.deleted = true
    args.owner = owner
    return args
end

"""
    args_new()
    args_new("key" => value, ...)

Create an argument container, optionally with contents (see [`args_push`](@ref)).
"""
function args_new()
    handle = ccall(GR.libGRM_ptr(:grm_args_new),
                   Ptr{Nothing},
                   ()
                   )
    handle == C_NULL && throw(OutOfMemoryError())

    return finalizer(_args_delete, ArgsT(handle, false))
end

function args_new(contents::Pair...)
    args = args_new()
    for (key, value) in contents
        args_push(args, string(key), value)
    end
    return args
end

"""
    args_delete(args)

Delete an argument container now, instead of leaving that to the garbage collector.
"""
function args_delete(args::ArgsT)
    _check_unowned(args)
    _args_delete(args)
    args.ptr = C_NULL
    return nothing
end

function args_clear(args::ArgsT)
    ccall(GR.libGRM_ptr(:grm_args_clear),
          Nothing,
          (Ptr{Nothing},),
          args)
end

# Buffers for the functions of GRM that take a format string and a pointer to the values. They are
# used instead of the variadic functions, since their arguments are only known at run time.

const _FORMAT_TYPES = Dict{Char,DataType}('i' => Cint, 'd' => Cdouble, 'c' => Cchar)

_cvector(::Type{T}, value) where {T} = T[convert(T, v) for v in value]
_cvector(::Type{T}, value::Array{T}) where {T} = value

# Append the bytes of `value`, aligned to its size
function _pack!(buffer::Vector{UInt8}, value::T) where {T}
    while length(buffer) % sizeof(T) != 0
        push!(buffer, 0x00)
    end
    append!(buffer, reinterpret(UInt8, T[value]))
end

# Returns the buffer, the objects that must be preserved while it is in use, and the containers in it
function _pack(format::AbstractString, values)
    # Leave only the types: remove member names ("x:"), objects ("o(...)") and separators
    types = [(only(m[1]), m[2]) for m in eachmatch(r"([a-zA-Z])(?:\((\d+)\))?", replace(replace(format, r"\w+:" => ""), "o(" => ""))]
    length(types) == length(values) ||
        throw(ArgumentError("format \"$format\" needs $(length(types)) values, got $(length(values))"))
    buffer, roots, containers = UInt8[], Any[], ArgsT[]
    count = 1
    for ((type, len), value) in zip(types, values)
        if type == 'n'
            count = Int(value)
            _pack!(buffer, Csize_t(count))
        elseif haskey(_FORMAT_TYPES, type)
            _pack!(buffer, convert(_FORMAT_TYPES[type], value))
        elseif type == 's'
            _pack!(buffer, _string_pointer!(roots, value))
        elseif type == 'a'
            push!(containers, value)
            _pack!(buffer, value.ptr)
        elseif type in "IDCSA"
            needed = len === nothing ? count : parse(Int, len)
            if type == 'C'
                data = Vector{UInt8}(codeunits(String(value)))
            elseif type == 'S'
                data = Ptr{Nothing}[_string_pointer!(roots, v) for v in value]
            elseif type == 'A'
                append!(containers, value)
                data = Ptr{Nothing}[v.ptr for v in value]
            else
                data = _cvector(_FORMAT_TYPES[lowercase(type)], value)
            end
            length(data) >= needed ||
                throw(ArgumentError("format \"$format\" needs an array of $needed elements, got $(length(data))"))
            push!(roots, data)
            _pack!(buffer, Ptr{Nothing}(pointer(data)))
        else
            throw(ArgumentError("invalid type '$type' in format \"$format\""))
        end
    end
    return buffer, roots, containers
end

function _string_pointer!(roots, value)
    str = String(value)
    '\0' in str && throw(ArgumentError("embedded NULs are not allowed in strings: $(repr(str))"))
    push!(roots, str)
    return Ptr{Nothing}(pointer(str))
end

"""
    args_push(args, key, value)
    args[key] = value

Store a value in an argument container. Supported are strings, integers, real numbers, containers,
and vectors or tuples of these; dictionaries are converted to containers. A matrix is stored row by
row, together with its dimensions `(columns, rows)` in `key * "_dims"`.

    args_push(args, key, format, values...)

Store values with an explicit GRM format string, as in C: `args_push(args, "error", "nDD", n, up, down)`.
Lower case characters are scalars and upper case characters are arrays of `i`ntegers, `d`oubles,
`c`haracters, `s`trings and `a`rgument containers. The length of the arrays is given by `n` or, as in
`"D(3)"`, by the format itself.

Containers that are stored in another one are owned by it afterwards.
"""
function args_push(args::ArgsT, key::AbstractString, format::AbstractString, value, values...)
    buffer, roots, containers = _pack(format, (value, values...))
    foreach(_check_unowned, containers)
    allunique(c.ptr for c in containers) || throw(ArgumentError("Argument container is used more than once!"))
    success = GC.@preserve roots containers ccall(
        GR.libGRM_ptr(:grm_args_push_buf),
        Cint,
        (Ptr{Nothing}, Cstring, Cstring, Ptr{UInt8}, Cint),
        args, key, format, buffer, 1)
    success == 1 || throw(ArgumentError("could not store \"$key\" with format \"$format\""))
    foreach(c -> _consume(c, args), containers)
    return nothing
end

args_push(args::ArgsT, key::AbstractString, value::AbstractString) = args_push(args, key, "s", value)
args_push(args::ArgsT, key::AbstractString, value::Symbol) = args_push(args, key, "s", String(value))
args_push(args::ArgsT, key::AbstractString, value::Integer) = args_push(args, key, "i", value)
args_push(args::ArgsT, key::AbstractString, value::Real) = args_push(args, key, "d", value)
args_push(args::ArgsT, key::AbstractString, value::ArgsT) = args_push(args, key, "a", value)
args_push(args::ArgsT, key::AbstractString, value::AbstractDict) = args_push(args, key, args_new(value...))

args_push(args::ArgsT, key::AbstractString, values::AbstractVector{<:AbstractString}) =
    args_push(args, key, "nS", length(values), values)
args_push(args::ArgsT, key::AbstractString, values::AbstractVector{<:Integer}) =
    args_push(args, key, "nI", length(values), values)
args_push(args::ArgsT, key::AbstractString, values::AbstractVector{<:Real}) =
    args_push(args, key, "nD", length(values), values)
args_push(args::ArgsT, key::AbstractString, values::AbstractVector{ArgsT}) =
    args_push(args, key, "nA", length(values), values)
args_push(args::ArgsT, key::AbstractString, values::AbstractVector{<:AbstractDict}) =
    args_push(args, key, ArgsT[args_new(v...) for v in values])
args_push(args::ArgsT, key::AbstractString, values::Tuple) = args_push(args, key, collect(values))

# Support for matrices for ints and doubles
function args_push(args::ArgsT, key::AbstractString, values::AbstractMatrix{<:Real})
    values = permutedims(values)
    args_push(args, key, vec(values))
    args_push(args, key * "_dims", Int32[i for i in size(values)])
end

# convenience function for args[key] = value
Base.setindex!(args::ArgsT, value::T, key::AbstractString) where {T} = args_push(args, key, value)


function args_remove(args::ArgsT, key::AbstractString)
    ccall(GR.libGRM_ptr(:grm_args_remove),
          Nothing,
          (Ptr{Nothing}, Cstring),
          args, key)
end

Base.delete!(args::ArgsT, key::AbstractString) = args_remove(args, key)

function args_contains(args::ArgsT, key::AbstractString)
    ccall(GR.libGRM_ptr(:grm_args_contains),
          Cint,
          (Ptr{Nothing}, Cstring),
          args, key) == 1
end

Base.haskey(args::ArgsT, key::AbstractString) = args_contains(args, key)

# Memory layout of `grm_arg_t` and of the iterators
struct _Arg
    key::Ptr{UInt8}
    value_ptr::Ptr{Nothing}
    value_format::Ptr{UInt8}
    priv::Ptr{Nothing}
end

struct _ArgsIterator
    next::Ptr{Nothing}
    arg::Ptr{_Arg}
    priv::Ptr{Nothing}
end

struct _ValueIterator
    next::Ptr{Nothing}
    value_ptr::Ptr{Nothing}
    format::Cchar
    is_array::Cint
    array_length::Csize_t
    priv::Ptr{Nothing}
end

# GRM has no public functions to delete its iterators
function _iterator_delete(iterator::Ptr)
    Libc.free(unsafe_load(iterator).priv)
    Libc.free(iterator)
end

function _load_value(ptr::Ptr{Nothing}, type::Char, args::ArgsT)
    if type == 's'
        unsafe_string(unsafe_load(Ptr{Ptr{UInt8}}(ptr)))
    elseif type == 'a'
        ArgsT(unsafe_load(Ptr{Ptr{Nothing}}(ptr)), true, args)
    elseif type == 'c'
        Char(unsafe_load(Ptr{UInt8}(ptr)))
    else
        unsafe_load(Ptr{_FORMAT_TYPES[type]}(ptr))
    end
end

function _load_values(arg::Ptr{_Arg}, args::ArgsT)
    iterator = ccall(GR.libGRM_ptr(:grm_arg_value_iter), Ptr{_ValueIterator}, (Ptr{_Arg},), arg)
    iterator == C_NULL && throw(OutOfMemoryError())
    values = Any[]
    try
        next = unsafe_load(iterator).next
        while ccall(next, Ptr{Nothing}, (Ptr{_ValueIterator},), iterator) != C_NULL
            it = unsafe_load(iterator)
            type = Char(it.format)
            if it.is_array == 0
                push!(values, _load_value(it.value_ptr, type, args))
                continue
            end
            data, n = unsafe_load(Ptr{Ptr{Nothing}}(it.value_ptr)), Int(it.array_length)
            if type == 'c'
                push!(values, unsafe_string(Ptr{UInt8}(data), n))
            elseif haskey(_FORMAT_TYPES, type)
                T = _FORMAT_TYPES[type]
                push!(values, n == 0 ? T[] : copy(unsafe_wrap(Array, Ptr{T}(data), n)))
            else
                T = type == 's' ? String : ArgsT
                push!(values, T[_load_value(data + (i - 1) * sizeof(Ptr{Nothing}), type, args) for i in 1:n])
            end
        end
    finally
        _iterator_delete(iterator)
    end
    return length(values) == 1 ? values[1] : Tuple(values)
end

# Call f(key, arg) for the arguments in a container until it returns `true`
function _each_arg(f, args::ArgsT)
    iterator = ccall(GR.libGRM_ptr(:grm_args_iter), Ptr{_ArgsIterator}, (Ptr{Nothing},), args)
    iterator == C_NULL && throw(OutOfMemoryError())
    GC.@preserve args try
        next = unsafe_load(iterator).next
        while true
            arg = ccall(next, Ptr{_Arg}, (Ptr{_ArgsIterator},), iterator)
            (arg == C_NULL || f(unsafe_string(unsafe_load(arg).key), arg) === true) && break
        end
    finally
        _iterator_delete(iterator)
    end
    return nothing
end

"""
    keys(args)

The keys that are stored in an argument container.
"""
function Base.keys(args::ArgsT)
    result = String[]
    _each_arg((key, arg) -> (push!(result, key); false), args)
    return result
end

"""
    args_format(args, key)

The GRM format string of a stored value, e.g. `"nD"` for an array of doubles.
"""
function args_format(args::ArgsT, key::AbstractString)
    result = Ref{Union{Nothing,String}}(nothing)
    _each_arg(args) do k, arg
        k == key || return false
        result[] = unsafe_string(unsafe_load(arg).value_format)
        return true
    end
    result[] === nothing && throw(KeyError(key))
    return result[]::String
end

"""
    args[key]
    get(args, key, default)

Return a copy of a stored value, or a tuple if the argument has more than one (as the errors of an
error bar plot do). Containers are not copied, but belong to `args`.
"""
function Base.getindex(args::ArgsT, key::AbstractString)
    value = get(args, key, _each_arg)  # any object that cannot be stored
    value === _each_arg && throw(KeyError(key))
    return value
end

function Base.get(args::ArgsT, key::AbstractString, default)
    result = Ref{Any}(default)
    _each_arg(args) do k, arg
        k == key || return false
        result[] = _load_values(arg, args)
        return true
    end
    return result[]
end

"""
    args_values(args, key, format)

Read a value like `grm_args_values` does, which converts between a stored array and scalars: with
`"dd"`, an array of two doubles is returned as a tuple. Returns `nothing` if the key does not exist or
is not compatible to the format. The format can only have scalars; use `args[key]` to get arrays.
"""
function args_values(args::ArgsT, key::AbstractString, format::AbstractString)
    all(in("idcsa"), format) && 1 <= length(format) <= 4 ||
        throw(ArgumentError("format must have 1 to 4 of the characters \"idcsa\""))
    # GRM only checks an array against the number of requested values if it was stored with one format
    stored = haskey(args, key) ? args[key] : nothing
    stored isa Union{AbstractVector,Tuple} && length(stored) < length(format) && return nothing
    slots = zeros(UInt64, 4)
    success = GC.@preserve slots args begin
        p = [Ptr{Nothing}(pointer(slots, i)) for i in 1:4]
        f = GR.libGRM_ptr(:grm_args_values)
        n = length(format)
        if n == 1
            @ccall $f(args::Ptr{Nothing}, key::Cstring, format::Cstring; p[1]::Ptr{Nothing})::Cint
        elseif n == 2
            @ccall $f(args::Ptr{Nothing}, key::Cstring, format::Cstring; p[1]::Ptr{Nothing},
                      p[2]::Ptr{Nothing})::Cint
        elseif n == 3
            @ccall $f(args::Ptr{Nothing}, key::Cstring, format::Cstring; p[1]::Ptr{Nothing},
                      p[2]::Ptr{Nothing}, p[3]::Ptr{Nothing})::Cint
        else
            @ccall $f(args::Ptr{Nothing}, key::Cstring, format::Cstring; p[1]::Ptr{Nothing},
                      p[2]::Ptr{Nothing}, p[3]::Ptr{Nothing}, p[4]::Ptr{Nothing})::Cint
        end
    end
    success == 1 || return nothing
    values = GC.@preserve slots args [_load_value(Ptr{Nothing}(pointer(slots, i)), c, args) for (i, c) in enumerate(format)]
    return length(values) == 1 ? values[1] : Tuple(values)
end

"""
    args_first_value(args, key, format)

Read the first value of an argument like `grm_args_first_value` does. `format` is a single character;
with an upper case one, a stored scalar is returned as an array. Returns `nothing` if the key does not
exist or is not compatible to the format.
"""
function args_first_value(args::ArgsT, key::AbstractString, format::AbstractString)
    length(format) == 1 && lowercase(format[1]) in "idcsa" ||
        throw(ArgumentError("format must be one of the characters \"idcsaIDCSA\""))
    type, slot, n = format[1], Ref{UInt64}(0), Ref{Cuint}(0)
    GC.@preserve slot args begin
        ptr = Ptr{Nothing}(Base.unsafe_convert(Ptr{UInt64}, slot))
        ccall(GR.libGRM_ptr(:grm_args_first_value), Cint,
              (Ptr{Nothing}, Cstring, Cstring, Ptr{Nothing}, Ptr{Cuint}),
              args, key, format, ptr, n) == 1 || return nothing
        islowercase(type) && return _load_value(ptr, type, args)
        data, type = unsafe_load(Ptr{Ptr{Nothing}}(ptr)), lowercase(type)
        type == 'c' && return unsafe_string(Ptr{UInt8}(data), n[])
        step = type in "sa" ? sizeof(Ptr{Nothing}) : sizeof(_FORMAT_TYPES[type])
        return [_load_value(data + (i - 1) * step, type, args) for i in 1:Int(n[])]
    end
end

"""
    args_length(value, unit)

A length with a unit (`"m"`, `"dm"`, `"cm"`, `"mm"`, `"in"`, `"ft"`, `"pc"`, `"pt"` or `"px"`), for the
size of a plot: `args["size"] = [grm.args_length(10, "cm"), grm.args_length(3, "in")]`.
"""
function args_length(value::Real, unit::AbstractString)
    handle = ccall(GR.libGRM_ptr(:grm_length), Ptr{Nothing}, (Cdouble, Cstring), value, unit)
    handle == C_NULL && throw(OutOfMemoryError())
    return finalizer(_args_delete, ArgsT(handle, false))
end

# Take over a string that was allocated by GRM. (Constant strings, which must not be freed, are empty.)
function _take_string(ptr::Ptr{UInt8})
    ptr == C_NULL && return ""
    str = unsafe_string(ptr)
    isempty(str) || Libc.free(ptr)
    return str
end

function dump_html(plotId::AbstractString)
    _init()
    ret = ccall(GR.libGRM_ptr(:grm_dump_html),
          Ptr{UInt8},
          (Cstring,),
          plotId
          )
    HTML(_take_string(ret))
end

function dump_html(plotId::AbstractString, args::ArgsT)
    ret = ccall(GR.libGRM_ptr(:grm_dump_html_args),
          Ptr{UInt8},
          (Cstring, Ptr{Nothing}),
          plotId, args
          )
    HTML(_take_string(ret))
end

include("grm/plot.jl")
include("grm/event.jl")
include("grm/interaction.jl")
include("grm/layout.jl")
include("grm/net.jl")

end
