# Layout of subplots in a grid (grm/layout.h). As in C, rows and columns are counted from 0, and the
# end of a slice is not included.

"""
    Element

A cell of a [`Grid`](@ref), created with [`element_new`](@ref). It is deleted by the grid it is put into.
"""
mutable struct Element
    ptr::Ptr{Nothing}
    owner::Any  # keeps the grid alive
end

"""
    Grid

A grid of elements, argument containers or other grids, created with [`grid_new`](@ref).
"""
mutable struct Grid
    ptr::Ptr{Nothing}
    owner::Any
    contents::Vector{Any}  # argument containers are only referenced by the grid
end

const _GridElement = Union{Element,Grid}

function Base.unsafe_convert(::Type{Ptr{Nothing}}, element::_GridElement)
    element.ptr == C_NULL && throw(ArgumentError("the element was deleted"))
    return element.ptr
end

_check_layout(code::Integer, func::Symbol) = code == 0 ? nothing : throw(GRMError(func, _error(code)))

"""
    grid_new(nrows, ncols)

Create a grid. It is deleted by the garbage collector or with [`grid_delete`](@ref).
"""
function grid_new(nrows::Integer, ncols::Integer)
    ref = Ref{Ptr{Nothing}}(C_NULL)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_new), Cint, (Cint, Cint, Ptr{Ptr{Nothing}}), nrows, ncols, ref),
                  :grm_grid_new)
    return finalizer(_grid_delete, Grid(ref[], nothing, Any[]))
end

function _grid_delete(grid::Grid)
    if grid.ptr != C_NULL && grid.owner === nothing
        ccall(GR.libGRM_ptr(:grm_grid_delete), Nothing, (Ptr{Nothing},), grid.ptr)
        grid.ptr = C_NULL
    end
    return nothing
end

"""
    grid_delete(grid)

Delete a grid and the elements in it, which must not be used anymore. Argument containers are kept.
"""
function grid_delete(grid::Grid)
    grid.owner === nothing || throw(ArgumentError("the grid belongs to another grid"))
    _grid_delete(grid)
    for element in grid.contents
        element isa _GridElement && _invalidate(element)
    end
    empty!(grid.contents)
    return nothing
end

_invalidate(element::Element) = (element.ptr = C_NULL; nothing)
function _invalidate(grid::Grid)
    grid.ptr = C_NULL
    foreach(e -> e isa _GridElement && _invalidate(e), grid.contents)
end

function grid_print(grid::Grid)
    ccall(GR.libGRM_ptr(:grm_grid_print), Nothing, (Ptr{Nothing},), grid)
end

function _adopt(grid::Grid, element)
    if element isa _GridElement
        element === grid && throw(ArgumentError("a grid cannot contain itself"))
        element.owner === nothing || element.owner === grid || element isa Element ||
            throw(ArgumentError("the grid belongs to another grid"))
    end
    return element
end

function _adopted(grid::Grid, element)
    element isa _GridElement && (element.owner = grid)
    any(e -> e === element, grid.contents) || push!(grid.contents, element)
    return nothing
end

"""
    grid_set_element(grid, row, col, element)
    grid_set_element(grid, rows, cols, element)

Put an [`Element`](@ref), another [`Grid`](@ref) or the argument container of a subplot into a cell of a
grid, or into the cells of the ranges `rows` and `cols`. An element that is replaced is deleted.
"""
function grid_set_element(grid::Grid, row::Integer, col::Integer, element::_GridElement)
    _adopt(grid, element)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_set_element), Cint, (Cint, Cint, Ptr{Nothing}, Ptr{Nothing}),
                        row, col, element, grid), :grm_grid_set_element)
    _adopted(grid, element)
end

function grid_set_element(grid::Grid, row::Integer, col::Integer, args::ArgsT)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_set_element_args), Cint, (Cint, Cint, Ptr{Nothing}, Ptr{Nothing}),
                        row, col, args, grid), :grm_grid_set_element_args)
    _adopted(grid, args)
end

function grid_set_element(grid::Grid, rows::AbstractUnitRange, cols::AbstractUnitRange, element::_GridElement)
    _adopt(grid, element)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_set_element_slice), Cint,
                        (Cint, Cint, Cint, Cint, Ptr{Nothing}, Ptr{Nothing}),
                        first(rows), last(rows) + 1, first(cols), last(cols) + 1, element, grid),
                  :grm_grid_set_element_slice)
    _adopted(grid, element)
end

function grid_set_element(grid::Grid, rows::AbstractUnitRange, cols::AbstractUnitRange, args::ArgsT)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_set_element_args_slice), Cint,
                        (Cint, Cint, Cint, Cint, Ptr{Nothing}, Ptr{Nothing}),
                        first(rows), last(rows) + 1, first(cols), last(cols) + 1, args, grid),
                  :grm_grid_set_element_args_slice)
    _adopted(grid, args)
end

"""
    grid_get_element(grid, row, col)

The [`Element`](@ref) in a cell of a grid, or `nothing` if the cell is empty.
"""
function grid_get_element(grid::Grid, row::Integer, col::Integer)
    ref = Ref{Ptr{Nothing}}(C_NULL)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_get_element), Cint, (Cint, Cint, Ptr{Nothing}, Ptr{Ptr{Nothing}}),
                        row, col, grid, ref), :grm_grid_get_element)
    ref[] == C_NULL && return nothing
    for element in grid.contents
        element isa _GridElement && element.ptr == ref[] && return element
    end
    return Element(ref[], grid)
end

"""
    grid_ensure_cell_is_grid(grid, row, col)
    grid_ensure_cell_is_grid(grid, rows, cols)

Put a new grid into a cell (or into the cells of a slice), unless there is one already.
"""
function grid_ensure_cell_is_grid(grid::Grid, row::Integer, col::Integer)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_ensure_cell_is_grid), Cint, (Cint, Cint, Ptr{Nothing}),
                        row, col, grid), :grm_grid_ensure_cell_is_grid)
end

function grid_ensure_cell_is_grid(grid::Grid, rows::AbstractUnitRange, cols::AbstractUnitRange)
    _check_layout(ccall(GR.libGRM_ptr(:grm_grid_ensure_cells_are_grid), Cint, (Cint, Cint, Cint, Cint, Ptr{Nothing}),
                        first(rows), last(rows) + 1, first(cols), last(cols) + 1, grid),
                  :grm_grid_ensure_cells_are_grid)
end

"""
    grid_finalize(grid)

Calculate the positions of all elements. For argument containers, they are stored as `"subplot"`.
"""
function grid_finalize(grid::Grid)
    ccall(GR.libGRM_ptr(:grm_grid_finalize), Nothing, (Ptr{Nothing},), grid)
end

"""
    trim(grid)

Remove empty rows and columns from a grid.
"""
function trim(grid::Grid)
    ccall(GR.libGRM_ptr(:grm_trim), Nothing, (Ptr{Nothing},), grid)
end

"""
    element_new()

Create an element for a [`Grid`](@ref).
"""
function element_new()
    ref = Ref{Ptr{Nothing}}(C_NULL)
    _check_layout(ccall(GR.libGRM_ptr(:grm_element_new), Cint, (Ptr{Ptr{Nothing}},), ref), :grm_element_new)
    return Element(ref[], nothing)
end

for name in (:abs_height, :relative_height, :abs_width, :relative_width, :aspect_ratio)
    f, sym = Symbol(:element_set_, name), QuoteNode(Symbol(:grm_element_set_, name))
    @eval function $f(element::_GridElement, value::Real)
        _check_layout(ccall(GR.libGRM_ptr($sym), Cint, (Ptr{Nothing}, Cdouble), element, value), $sym)
    end
end

for name in (:fit_parents_height, :fit_parents_width)
    f, sym = Symbol(:element_set_, name), QuoteNode(Symbol(:grm_element_set_, name))
    @eval function $f(element::_GridElement, value::Bool)
        ccall(GR.libGRM_ptr($sym), Nothing, (Ptr{Nothing}, Cint), element, value)
    end
end

"""
    element_get_subplot(element)

The position `(xmin, xmax, ymin, ymax)` of an element, after [`grid_finalize`](@ref).
"""
function element_get_subplot(element::_GridElement)
    ref = Ref{Ptr{Cdouble}}(C_NULL)
    GC.@preserve element begin
        ccall(GR.libGRM_ptr(:grm_element_get_subplot), Nothing, (Ptr{Nothing}, Ptr{Ptr{Cdouble}}), element, ref)
        return ntuple(i -> unsafe_load(ref[], i), 4)
    end
end
