# Do not create any graphics output on `grm.plot` (dummy output device)
ENV["GKS_WSTYPE"] = "100"
# Suppress debug output (is generated in this function)
ENV["GR_DEBUG"] = "0"

include("common.jl")

function print_args(args)
    println("received")
    println("\npretty dump:")
    grm.dump(args)
    println("\njson dump:")
    grm.dump_json(args)
end

function test_recv()
    print("waiting for data... ")
    handle = grm.open(grm.RECEIVER, "localhost", 8002)

    grm.register(grm.EVENT_REQUEST) do event
        if event.request_string == "graphics_tree"
            print("\nsending requested graphics tree...")
            grm.send(handle, "o(data:s)", grm.base64_encode(grm.dump_graphics_tree_str()))
            println("sent")
        end
    end

    args = grm.recv(handle)
    args === nothing && error("no data received")
    print_args(args)
    grm.plot(args)

    print("\nwaiting for data... ")
    args = grm.recv(handle)
    args === nothing && error("no data received")
    print_args(args)
    grm.merge(args)

    grm.close(handle)
end

test_recv()
grm.finalize()
