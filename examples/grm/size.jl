include("common.jl")

function test_size_container()
    println("filling argument container...")
    x = circle(1000)
    size = [grm.args_new("value" => value, "unit" => "dm") for value in (3.0, 2.0)]
    args = grm.args_new("x" => x, "y" => sin.(x), "kind" => "line", "hold_plots" => 1, "size" => size)

    println("plotting data in a window of size (3.0 dm, 2.0 dm)...")
    grm.plot(args)
    wait_for_key()

    args["size"] = [grm.args_new("value" => 10.0, "unit" => "cm"), grm.args_new("value" => 500, "unit" => "px")]
    println("Change the output size to (10.0 cm, 500 px)...")
    grm.plot(args)
    wait_for_key()

    grm.args_push(args, "size", "aa", grm.args_length(0.25, "ft"), grm.args_length(3, "in"))
    println("Change the output size to (0.25 ft, 3 in)...")
    grm.plot(args)
    wait_for_key()
end

test_size_container()
grm.finalize()
