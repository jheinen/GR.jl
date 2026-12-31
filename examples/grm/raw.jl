include("common.jl")

const graphics_filename = joinpath(mktempdir(), "gr.xml.base64")

function create_example_graphics_export()
    x = [2 * π * i / 100 for i in 0:99]
    GR.begingraphics(graphics_filename)
    GR.setviewport(0.1, 0.95, 0.1, 0.95)
    GR.setwindow(0, 2π, -1, 1)
    GR.polyline(x, sin.(x))
    GR.endgraphics()
    write(graphics_filename, grm.base64_encode(read(graphics_filename)))
end

function test_raw()
    grm.plot("raw" => read(graphics_filename, String))
    wait_for_key()
end

create_example_graphics_export()
test_raw()
grm.finalize()
