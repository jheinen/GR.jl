# Common definitions of the Julia versions of the C programs in lib/grm/test/public_api/grm of the GR
# repository (https://github.com/sciapp/gr). Run them one by one, e.g. with
#
#     julia --project=GR GR/test/grm/public_api/plot.jl
#
# In the C programs, some arguments still have the names they had before GRM 0.73 (e.g. `nbins` instead of
# `num_bins`), which are rejected by the library. The current names are used here.

using GR
const grm = GR.grm

function wait_for_key()
    println("Press enter to continue...")
    readline()
    return nothing
end

# The random numbers of the C library, to get the same data as the C programs
const RAND_MAX = Sys.iswindows() ? 32767 : 2147483647
c_srand(seed) = ccall(:srand, Cvoid, (Cuint,), seed)
c_rand() = ccall(:rand, Cint, ()) / RAND_MAX

# x values from 0 to 2π (exclusive), as they are used by most of the programs
circle(n) = [i * 2 * π / n for i in 0:n-1]
