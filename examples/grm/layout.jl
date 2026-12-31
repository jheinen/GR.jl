include("common.jl")

const STD_COLORS = [989, 982, 980, 981, 996, 983, 995, 988, 986, 990, 991, 984, 992, 993, 994, 987, 985, 997, 998, 999]

function visualize(elements)
    GR.setwindow(0, 1, 0, 1)
    GR.setviewport(0, 1, 0, 1)
    GR.setfillintstyle(1)
    for (element, color) in zip(elements, STD_COLORS)
        GR.setfillcolorind(color)
        GR.fillrect(grm.element_get_subplot(element)...)
    end
    GR.updatews()
    wait_for_key()
    GR.clearws()
end

function test_grid()
    grid1 = grm.grid_new(1, 1)
    elements = [grm.element_new() for _ in 1:6]

    grm.grid_set_element(grid1, 0:0, 0:0, elements[1])
    grm.grid_set_element(grid1, 0:0, 1:1, elements[2])
    grm.grid_finalize(grid1)
    visualize(elements)

    grm.element_set_abs_width(elements[3], 0.25)
    grm.element_set_abs_height(elements[3], 0.2)
    grm.element_set_fit_parents_height(elements[3], true)
    grm.grid_set_element(grid1, 0:0, 2:2, elements[3])
    grm.grid_finalize(grid1)
    visualize(elements)

    grm.element_set_fit_parents_width(elements[3], false)
    grm.grid_set_element(grid1, 1:1, 0:1, elements[3])
    grm.grid_finalize(grid1)
    visualize(elements)

    grm.trim(grid1)
    grm.grid_finalize(grid1)
    visualize(elements)

    # In the C program, the elements 4 and 5 are used for both grids. They are deleted when they are replaced
    # in the first one, so this needs new elements for the second one.
    grm.grid_set_element(grid1, 0:0, 2:2, elements[4])
    grm.grid_set_element(grid1, 1:1, 2:2, elements[5])
    grm.grid_finalize(grid1)
    visualize(elements)

    grid2 = grm.grid_new(2, 1)
    elements[4:5] = [grm.element_new() for _ in 1:2]
    grm.grid_set_element(grid2, 0:0, 0:0, elements[4])
    grm.grid_set_element(grid2, 1:1, 0:0, elements[5])
    grm.grid_set_element(grid1, 0:1, 2:2, grid2)
    grm.grid_finalize(grid1)
    visualize(elements)

    grm.grid_delete(grid1)
end

function subplot_data(numbers)
    n = 1000
    x = circle(n)
    [grm.args_new("x" => x, "y" => [f((j * i * 2) * π / n) for j in 0:n-1]) for (f, i) in numbers]
end

function test_grid_with_grm()
    println("filling argument container...")
    subplots = subplot_data([(sin, 1), (sin, 2), (cos, 1), (cos, 2)])
    grid = grm.grid_new(2, 2)
    for (i, subplot) in enumerate(subplots)
        grm.grid_set_element(grid, divrem(i - 1, 2)..., subplot)
    end
    grm.grid_finalize(grid)

    println("plotting data...")
    grm.plot("subplots" => subplots)
    wait_for_key()
    grm.grid_delete(grid)
end

function test_grid_with_grm_args()
    println("filling argument container...")
    subplots = subplot_data([(sin, 1), (sin, 2), (cos, 1), (cos, 2)])
    subplots[1]["row"] = 0
    subplots[1]["col"] = 0
    for i in 0:2
        subplots[i+2]["row"] = (0, div(i, 2))
        subplots[i+2]["col"] = (1, i % 2)
        subplots[i+2]["col_span"] = 2
    end
    subplots[4]["col_span"] = (2, 2)

    println("plotting data...")
    grm.plot("subplots" => subplots)
    wait_for_key()
end

function test_grid_with_grm_args_and_width_parameters()
    println("filling argument container...")
    subplots = subplot_data([(sin, 1), (sin, 2), (cos, 1), (cos, 2), (cos, 3), (cos, 4)])
    for i in 0:2
        subplots[i+1]["row"] = div(i, 2)
        subplots[i+1]["col"] = i % 2
        subplots[i+4]["row"] = i % 2
        subplots[i+4]["col"] = 2 + div(i, 2)
    end
    subplots[3]["col_span"] = 2
    subplots[6]["row_span"] = 2

    # The subplots belong to `args` now, but they can still be modified
    args = grm.args_new("subplots" => subplots)
    grm.plot(args)
    println("Lets give the lower left subplot an absolute height...")
    wait_for_key()

    subplots[3]["abs_height"] = 0.15
    grm.plot(args)
    println("There is a lot of whitespace now so lets set the fit_parents_height parameter of the lower left plot to ",
            "true so that the grid is aware of its height...")
    wait_for_key()

    subplots[3]["fit_parents_height"] = 1
    grm.plot(args)
    println("On the left side of the layout the available space is now better distributed however this also affected ",
            "the right side of the layout so lets put these subplots in a separate grid...")
    wait_for_key()

    for i in 0:2
        subplots[i+4]["row"] = (0, i % 2)
        subplots[i+4]["col"] = (2, div(i, 2))
        subplots[i+4]["col_span"] = 2
    end
    subplots[6]["row_span"] = (2, 2)
    grm.plot(args)
    println("Now we want to change some attributes of the subplot on the right side...")
    wait_for_key()

    subplots[6]["abs_width"] = (-1.0, 0.1)
    subplots[6]["rel_height"] = (-1.0, 2 / 3.0)
    grm.plot(args)
    println("Next...")
    wait_for_key()
end

# As in the C program, only the last test is run by default
if "all" in ARGS
    test_grid()
    test_grid_with_grm()
    test_grid_with_grm_args()
end
test_grid_with_grm_args_and_width_parameters()
grm.finalize()
