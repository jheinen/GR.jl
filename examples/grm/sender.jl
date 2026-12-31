include("common.jl")

# Start receiver.jl first

const plots = [([0.0, 0.5, 1.0], [0.1, 0.25, 0.9]), ([0.0, 0.5, 1.0], [0.2, 0.75, 0.95])]
const labels = ["plot 1", "plot 2"]

function send_plots(handle)
    grm.send_ref(handle, "series", 'O', "[", length(plots))
    for (i, (x, y)) in enumerate(plots)
        i > 1 && grm.send_ref(handle, nothing, 'O', ",")
        grm.send_ref(handle, "x", 'D', x)
        grm.send_ref(handle, "y", 'D', y)
    end
    grm.send_ref(handle, nothing, 'O', "]")
    grm.send_ref(handle, "labels", 'S', labels)
    grm.send_ref(handle, "kind", 's', "line")
    grm.send_ref(handle)
end

function test_send_ref()
    print("sending data... ")
    handle = grm.open(grm.SENDER, "localhost", 8002)
    send_plots(handle)
    println("sent")

    print("request graphics tree... ")
    grm.send(handle, grm.args_new("request" => "graphics_tree"))
    println("sent")

    response = grm.recv(handle)
    println("\nreceived graphics tree (JSON object):")
    grm.dump(stderr, response)
    println("\nreceived graphics tree (decoded):")
    println(String(grm.base64_decode(response["data"])))

    grm.close(handle)
end

test_send_ref()
grm.finalize()
