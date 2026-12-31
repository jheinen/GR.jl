include("common.jl")

function test_hold_append()
    println("filling argument container...")
    x = circle(1000)
    series = [grm.args_new("x" => x, "y" => f.(x)) for f in (sin, cos)]

    args = grm.args_new()
    args["append_plots"] = 1  # Automatically create new plots, if no `plot_id` is given
    args["hold_plots"] = 1    # Do not delete contents of the default plot automatically
    grm.merge(args)
    args["series"] = series[1]
    println("plotting data...")
    grm.plot(args)
    wait_for_key()

    args = grm.args_new("size" => (800.0, 800.0), "plot_id" => 0)  # Avoid creating a new plot
    println("plotting data...")
    grm.plot(args)
    wait_for_key()

    args = grm.args_new("series" => series[2])
    grm.merge(args)  # This call will create a new plot with id `1`
    println("plotting data...")
    grm.switch(1)
    grm.plot()
    wait_for_key()
end

test_hold_append()
grm.finalize()
