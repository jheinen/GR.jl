include("common.jl")

function test_zoom_using_interactions()
    println("filling argument container...")
    x = circle(1000)
    grm.plot(grm.args_new("x" => x, "y" => 2 .* sin.(x)))
    wait_for_key()

    grm.input(grm.args_new("x" => 300, "y" => 225, "factor" => 2.0))
    grm.render()
    wait_for_key()
end

test_zoom_using_interactions()
grm.finalize()
