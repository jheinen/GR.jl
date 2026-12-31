include("common.jl")

new_plot_callback(event) = println(stderr, "Got new plot event, plot_id: ", event.plot_id)
size_callback(event) = println(stderr, "Got size event, size: (", event.width, ", ", event.height, ")")

function test_line()
    println("filling argument container...")
    x = circle(1000)
    series = [grm.args_new("x" => x, "y" => f.(x)) for f in (sin, cos)]
    args = grm.args_new("series" => series, "labels" => ["sin", "cos"], "kind" => "line")

    grm.register(new_plot_callback, grm.EVENT_NEW_PLOT)
    grm.register(size_callback, grm.EVENT_SIZE)

    println("plotting data...")
    grm.plot(args)
    wait_for_key()

    args["size"] = (1000.0, 1000.0)
    println("plotting data...")
    grm.plot(args)
    wait_for_key()

    args["size"] = (1000.0, 1000.0)
    println("plotting data...")
    grm.switch(1)
    grm.plot(args)
    wait_for_key()
end

test_line()
grm.finalize()
