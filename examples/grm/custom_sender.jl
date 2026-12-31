include("common.jl")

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

disk_writer(filename, id, message) = write(filename, message)

function test_send_ref()
    print("writing data...")
    handle = grm.open(disk_writer, grm.SENDER, "custom_sender.out", 0)
    send_plots(handle)
    println("\twritten")
    grm.close(handle)
end

test_send_ref()
