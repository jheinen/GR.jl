include("common.jl")

function test_plot()
    println("filling argument container...")
    rows, cols = 20, 40
    image = [sin(4.0 * i / cols - 2.0) + cos(π * j / rows) for j in 0:rows-1, i in 0:cols-1]

    args = grm.args_new("kind" => "imshow", "title" => "imshow-test from julia!")
    args["c"] = image  # this also stores the dimensions as "c_dims"
    args["colormap"] = 44

    println("plotting data...")
    grm.plot(args)
    wait_for_key()
end

test_plot()
grm.finalize()
