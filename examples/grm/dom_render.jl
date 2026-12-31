include("common.jl")

# The C++ program uses the document object model of GRM, which has no C interface. Attributes that only affect
# drawing can be changed in the XML representation of the graphics tree instead; for a different kind or
# orientation, GRM has to create the tree again.
function test_dom_render()
    println("filling argument container...")
    x = circle(100)
    series = [grm.args_new("x" => x, "y" => f.(x)) for f in (sin, cos)]
    args = grm.args_new("series" => series, "labels" => ["sin", "cos"], "kind" => "line")

    println("plotting data...")
    grm.plot(args)
    wait_for_key()

    color = 982
    xml = replace(grm.dump_graphics_tree_str(), r"(?<=<polyline line_color=\")\d+(?=\" x=\"x\d+\")" => _ -> string(color += 1))
    grm.load_graphics_tree(xml)
    grm.render()
    wait_for_key()

    println(stderr, "Change orientation of the lines")
    args["orientation"] = "vertical"
    grm.plot(args)
    wait_for_key()

    println(stderr, "Set line to scatter")
    args["kind"] = "scatter"
    grm.plot(args)
    wait_for_key()

    println(stderr, "Change marker type")
    grm.load_graphics_tree(replace(grm.dump_graphics_tree_str(), r"(?<= marker_type=\")-?\d+" => "-7"))
    grm.render()
    wait_for_key()
end

if grm.can_load_graphics_tree()
    test_dom_render()
else
    println(stderr, "This GR library cannot load a graphics tree")
end
grm.finalize()
