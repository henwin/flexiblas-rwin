## dgemm and dpotrf called with an invalid first argument from compiled
## code linked as a package is: each must end in R's error "BLAS/LAPACK
## routine 'DGEMM ' gave error code -1" from R's xerbla, not in a process
## exit or a message R never sees.  Under FlexiBLAS for every backend.
library(flexiblastest)
fb <- requireNamespace("flexiblas", quietly = TRUE) && flexiblas::flexiblas_avail()
for (be in if (fb) flexiblas::flexiblas_list() else "R's own") {
    if (fb) flexiblas::flexiblas_switch(flexiblas::flexiblas_load_backend(be))
    cat(be, "\n")
    for (r in c("bad_dgemm", "bad_dpotrf"))
        print(tryCatch(.Call(r, PACKAGE = "flexiblastest"), error = conditionMessage))
}
