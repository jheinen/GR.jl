include("common.jl")

function test_quiver()
    x = [-1.0 + 2.0 * (i / 29) for i in 0:29]
    y = [-1.0 + 2.0 * (i / 19) for i in 0:19]
    u = [x for x in x, y in y]
    v = [y for x in x, y in y]

    println("plot a quiver with x, y and z")
    grm.plot(grm.args_new("x" => x, "y" => y, "u" => vec(u), "v" => vec(v), "kind" => "quiver"))
    wait_for_key()
end

test_quiver()
grm.finalize()
