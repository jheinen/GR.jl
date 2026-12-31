include("common.jl")

# The C++ program changes single bars with the document object model of GRM, which has no C interface.
# Here, this is done in the XML representation of the graphics tree.
function set_attributes(xml, element, attributes...)
    name, index = element
    count = 0
    replace(xml, Regex("<$name [^>]*>") => function (tag)
        (count += 1) == index || return tag
        for (key, value) in attributes
            tag = replace(tag, Regex(" $key=\"[^\"]*\"") => " $key=\"$value\"")
        end
        return tag
    end)
end

function show_plot(args)
    grm.plot(args)
    wait_for_key()
end

const y = [4.0, 5.0, 8.0]
const yy = [[4.0, 8.0, 2.0], [7.0, 3.0, 9.0], [1.0, 4.0, 6.0]]
const yy_labels = [["4", "8", "2"], ["7", "3", "9"], ["1", "4", "6"]]
const c = [984, 992, 993]
const c_rgb = [0.5, 0.4, 0.3, 0.3, 0.4, 0.5, 0.4, 0.3, 0.5]

function test_barplot()
    # Draw the bar plot
    args = grm.args_new("y" => y, "kind" => "barplot")
    show_plot(args)

    # Draw the bar plot with names of the locations and values in the bars
    ticks = [Dict("tick_value" => i, "tick_label" => label) for (i, label) in enumerate(["eins", "zwei", "drei"])]
    args["axes_mod"] = Dict("x" => ticks)
    args["y_labels"] = ["4", "5", "8"]
    show_plot(args)

    # Draw the bar plot with different bar_width, edge_width, edge_color and bar_color
    args["edge_width"] = 1.5
    args["bar_width"] = 0.85
    args["edge_color"] = 989
    args["bar_color"] = 992
    show_plot(args)
    # or
    args["bar_color"] = (0.66, 0.66, 0.66)
    args["edge_color"] = (0.33, 0.33, 0.33)
    show_plot(args)

    # Draw the bar plot with bars that have individual bar_color, edge_color, edge_width
    edge, green, blue = 950, 951, 952
    GR.setcolorrep(edge, 0.9, 0.6, 0.3)
    GR.setcolorrep(green, 0.0, 0.666, 0.333)
    GR.setcolorrep(blue, 0.111, 0.222, 0.333)
    xml = grm.dump_graphics_tree_str()
    xml = set_attributes(xml, "draw_rect" => 3, "line_width" => 5.0, "line_color" => edge)
    for (i, color) in enumerate((green, green, blue))
        xml = set_attributes(xml, "fill_rect" => i, "fill_color" => color)
    end
    if grm.can_load_graphics_tree()
        grm.load_graphics_tree(xml)
        grm.render()
        wait_for_key()
    end

    # Draw the bar plot with colorlist
    args = grm.args_new("y" => y, "kind" => "barplot", "c" => c)
    show_plot(args)
    # or
    args["c"] = c_rgb
    show_plot(args)

    # Draw a 2D bar plot lined
    series = [grm.args_new("y" => y, "y_labels" => labels) for (y, labels) in zip(yy, yy_labels)]
    args = grm.args_new("kind" => "barplot", "style" => "lined", "series" => series)
    show_plot(args)

    # Draw a 2D bar plot stacked
    args["style"] = "stacked"
    show_plot(args)

    # Draw a 2D bar plot with colorlist
    series = [grm.args_new("y" => y) for y in yy]
    series[1]["c"] = c
    show_plot(grm.args_new("kind" => "barplot", "style" => "stacked", "series" => series))

    # Draw a 2D bar plot stacked with positive and negative values, which are stacked separately
    show_plot(grm.args_new("y" => [5.0, -5.0, 3.0, -3.0], "kind" => "barplot", "style" => "stacked",
                           "y_labels" => ["5", "-5", "3", "-3"]))

    # Draw a bar plot that is lined and stacked with inner color list (rgb)
    inner_series = [grm.args_new("y" => y) for y in ([5.0, 2.0], [3.0], [9.0])]
    inner_series[1]["c"] = [0.5, 0.4, 0.3, 0.8, 0.1, 0.1]
    series = [grm.args_new("y" => yy[1], "c" => c_rgb), grm.args_new("inner_series" => inner_series, "c" => c_rgb),
              grm.args_new("y" => yy[3], "c" => c_rgb)]
    show_plot(grm.args_new("kind" => "barplot", "style" => "lined", "series" => series))

    # Draw a bar plot that is lined and stacked with inner color list and y_labels
    inner_series = [grm.args_new("y" => y) for y in ([5.0, 2.0], [3.0], [9.0])]
    inner_series[1]["c"] = [989, 984]
    # y_labels for series containing inner_series can alternatively be put in each inner_series
    series = [grm.args_new("y" => yy[1], "y_labels" => yy_labels[1]),
              grm.args_new("inner_series" => inner_series, "y_labels" => ["5", "2", "3", "9"]),
              grm.args_new("y" => yy[3], "y_labels" => yy_labels[3])]
    show_plot(grm.args_new("kind" => "barplot", "style" => "lined", "series" => series))
end

test_barplot()
grm.finalize()
