include("common.jl")

# Run custom_sender.jl first
function disk_reader(filename, id)
    message = read(filename, String)
    println(stderr, "Read message from file:\"", message, "\"")
    return message
end

function test_recv()
    print("waiting for data... ")
    handle = grm.open(disk_reader, grm.RECEIVER, "custom_sender.out", 0)
    args = grm.recv(handle)
    args === nothing && error("no data received")

    println("received")
    grm.dump(args)
    println("\njson dump:")
    grm.dump_json(args)
    grm.close(handle)
end

test_recv()
