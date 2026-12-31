include("common.jl")

function test_multiple_plots()
    println("filling argument container...")
    x = circle(1000)

    args = grm.args_new("x" => x, "y" => sin.(x))
    println("plotting sin...")
    grm.plot(args)
    wait_for_key()

    grm.args_clear(args)
    args["x"] = x
    args["y"] = cos.(x)
    println("plotting cos...")
    grm.plot(args)
    wait_for_key()

    grm.switch(1)

    grm.args_clear(args)
    args["x"] = x
    args["y"] = sin.(x)
    println("plotting sin...")
    grm.plot(args)
    wait_for_key()

    grm.args_clear(args)
    args["x"] = x
    args["y"] = cos.(x)
    args["id"] = ":.2"
    println("plotting sin AND cos...")
    grm.plot(args)
    wait_for_key()
end

test_multiple_plots()
grm.finalize()
