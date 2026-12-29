#!/usr/bin/env julia

# Use multiple gksqt windows with independent contents.
#
# Each window can be resized, zoomed (mouse wheel) and panned (left mouse button)
# individually. A double click resets the view.

import GR

function draw(x_max, frequency, color)
    x = range(0, x_max, length=200)
    GR.setlinecolorind(color)
    GR.polyline(x, sin.(frequency .* x))
end

function main()
    # Window 1 is selected by default
    GR.setwindow(0, 10, -1, 1)
    GR.axes(1, 0.25, 0, -1, 2, 2, 0.01)
    draw(10, 1, 2)
    GR.updatews()

    # A new window starts with default settings
    GR.selectwindow(2)
    GR.setwindow(0, 5, -1, 1)
    GR.axes(1, 0.25, 0, -1, 1, 2, 0.01)
    draw(5, 3, 3)
    GR.updatews()

    # Add another curve to the first window, its coordinate system is still valid
    GR.selectwindow(1)
    draw(10, 2, 4)
    GR.updatews()

    println("Press return to exit")
    readline()
end

main()

