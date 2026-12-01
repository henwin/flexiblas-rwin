## Under FlexiBLAS: the version, the backends, the one in use (FLEXIBLAS),
## a switch to each backend with a product after it, and the thread count
## each OpenBLAS backend reports after a product and a factorisation with
## the count set to 1, 2, 4 and 8.  OMP_THREAD_LIMIT, when set, caps the
## OpenMP build; the pthreads build has no OpenMP runtime and is outside
## it.  Without FlexiBLAS it says so.  The CPU and core count are printed,
## and OpenBLAS prints the kernel set it picks ("Core: ...") as it loads.
cat("CPU:", Sys.getenv("PROCESSOR_IDENTIFIER"), "\ncores:", parallel::detectCores(), "\n")
Sys.setenv(OPENBLAS_VERBOSE = "2")
fb <- requireNamespace("flexiblas", quietly = TRUE) && flexiblas::flexiblas_avail()
if (!fb) {
    cat("R's BLAS is not FlexiBLAS\n")
} else {
    cat("FlexiBLAS", format(flexiblas::flexiblas_version()), "\n")
    cat("OMP_THREAD_LIMIT:", Sys.getenv("OMP_THREAD_LIMIT", "(unset)"), "\n")
    print(flexiblas::flexiblas_list())
    print(flexiblas::flexiblas_current_backend())
    set.seed(1)
    A <- matrix(rnorm(9), 3)
    B <- matrix(rnorm(1000^2), 1000)
    S <- crossprod(B) + diag(1000)
    for (be in flexiblas::flexiblas_list()) {
        flexiblas::flexiblas_switch(flexiblas::flexiblas_load_backend(be))
        print(flexiblas::flexiblas_current_backend())
        print(A %*% A)
        if (!grepl("^OPENBLAS", be)) next
        for (k in c(1L, 2L, 4L, 8L)) {
            flexiblas::flexiblas_set_num_threads(k)
            invisible(B %*% B)
            invisible(chol(S))
            cat(k, "thread(s) set,", flexiblas::flexiblas_get_num_threads(),
                "reported after B %*% B and chol(S)\n")
        }
    }
}
