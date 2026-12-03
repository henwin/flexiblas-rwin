## Under FlexiBLAS, which BLAS and LAPACK routines chol() and solve() of an
## SPD matrix reach, from FlexiBLAS's profile hook in a child R: when
## Rlapack.dll passes LAPACK to FlexiBLAS, dpotrf and dgesv appear, with
## the dsyrk of crossprod() and the dlange and dgecon of solve()'s
## condition check.  Under the OpenBLAS backends that is all; under NETLIB
## the fallback LAPACK calls the BLAS through FlexiBLAS, so the level-1 and
## level-3 BLAS inside it are counted too.  FlexiBLAS 3.5.0 counts i?amax
## but leaves it out of the profile.  Each routine called is printed with
## its number of calls (the profile's times are left out).  Without
## FlexiBLAS it says so.
fb <- requireNamespace("flexiblas", quietly = TRUE) && flexiblas::flexiblas_avail()
if (!fb) {
    cat("R's BLAS is not FlexiBLAS\n")
} else {
    writeLines(c("set.seed(1)", "B <- matrix(rnorm(500^2), 500)", "S <- crossprod(B) + diag(500)",
                 "invisible(chol(S))", "invisible(solve(S, rnorm(500)))"), "child.R")
    ## the hook writes the profile as libflexiblas.dll unloads, after R on
    ## Windows has changed to R_HOME to remove its temporary directory, so
    ## the path is absolute; the hook's message names it, run directory and all
    Sys.setenv(FLEXIBLAS_HOOK = "PROFILE", FLEXIBLAS_PROFILE_FILE = file.path(getwd(), "profile.txt"))
    system2(file.path(R.home("bin"), "Rscript"), "child.R")
    Sys.unsetenv(c("FLEXIBLAS_HOOK", "FLEXIBLAS_PROFILE_FILE"))
    p <- strsplit(trimws(grep("^[^#]", readLines("profile.txt"), value = TRUE)), "[[:space:]]+")
    for (x in p) if (length(x) > 1L && x[2] != "0") cat(x[1], x[2], "\n")
}
