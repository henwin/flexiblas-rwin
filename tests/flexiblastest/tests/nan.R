## Where NA, NaN and Inf come out of BLAS and LAPACK.  R's NA_real_ is a
## NaN with low word 1954; which payload survives an operation depends on
## the kernel and the hardware (?NA), and R's reference BLAS is patched so
## that x * 0 is not cut short to 0 when x is Inf or NaN.  Non-finite
## values are placed where the other operand is zero, where a BLAS that
## skips zero multiplications loses them.  The sizes are one per regime of
## OpenBLAS 0.3.34 as built for Rtools (below every threshold, threaded,
## without the SkylakeX small-matrix kernel, split packing blocks, all at
## once), of reference LAPACK and of the reference BLAS.
##
## Each result is printed as its entries' classes, row by row and
## run-length coded: "n:c" is n entries of class c, 0 finite, 1 NA, 2 NaN
## (not NA), 3 Inf, 4 -Inf, the real parts and then, for complex results,
## the imaginary parts.  An error is printed as its message, and a warning
## after the result it came with.
cls <- function(x) {
    x <- as.vector(if (is.matrix(x)) t(x) else x)
    x <- c(Re(x), if (is.complex(x)) Im(x))
    k <- integer(length(x))
    k[is.na(x) & !is.nan(x)] <- 1L; k[is.nan(x)] <- 2L
    k[x == Inf & !is.na(x)] <- 3L; k[x == -Inf & !is.na(x)] <- 4L
    r <- rle(k)
    paste0(r$lengths, ":", r$values, collapse = " ")
}
show <- function(what, x)
    cat(what, ": ", if (is.character(x)) x else cls(x),
        if (!is.null(attr(x, "warning"))) paste("; warning:", attr(x, "warning")), "\n", sep = "")
attempt <- function(expr) {
    w <- NULL
    r <- tryCatch(withCallingHandlers(expr, warning = function(c) {
             w <<- c(w, conditionMessage(c))
             invokeRestart("muffleWarning")
         }), error = function(e) paste("error:", conditionMessage(e)))
    attr(r, "warning") <- w
    r
}

cat(R.version.string, "\nBLAS:", extSoftVersion()[["BLAS"]], "\nLAPACK:", La_library(), "\n")
sizes <- list(dgemm = c(3, 65, 101, 129, 193, 385, 1000),
              dgemv = c(3, 679),
              dsyrk = c(3, 77, 129, 193, 385, 1000),
              zgemm = c(3, 33, 129, 193, 257, 1000),
              lapack = c(3, 33, 65, 129, 385, 1000))
## the operands for order n: non-finite values at k positions of A, and
## zeros in the matching rows of the other operand
operands <- function(n) {
    set.seed(n)
    k <- if (n > 10) 6L else 1L
    pos <- cbind(sample(n, k), sample(n, k))
    Z <- matrix(rnorm(n * n), n); Z[pos[, 2], ] <- 0
    put <- function(v) { A <- matrix(rnorm(n * n), n); A[pos] <- v; A }
    v0 <- rnorm(n); v0[pos[, 2]] <- 0
    S <- crossprod(matrix(rnorm(n * n), n)) + diag(n); S[3, 3] <- NaN
    Asol <- diag(n) + 0.01; Asol[2, 1] <- NaN
    list(Z = Z, v0 = v0, S = S, Asol = Asol, A_nan = put(NaN), A_na = put(NA),
         A_inf = put(Inf), A_mix = put(c(NA, NaN, Inf, -Inf, NA, NaN)[seq_len(k)]))
}
## the products of one routine, under matprod = "blas" and under the
## default, which sends a product with a non-finite value to R's own loops
products <- function(r, o) with(o, switch(r,
    dgemm = list("NaN"    = A_nan %*% Z,
                 "NA"     = A_na %*% Z,
                 "Inf"    = A_inf %*% Z,
                 "mixed"  = A_mix %*% Z,
                 "t(A) B" = crossprod(t(A_na), Z),
                 "A t(B)" = tcrossprod(A_na, t(Z))),
    dgemv = list("NA" = A_na %*% v0, "Inf" = A_inf %*% v0),
    dsyrk = list("NA" = crossprod(A_na)),
    zgemm = list("NA" = (A_na + 0i) %*% (Z + 0i))))
for (r in c("dgemm", "dgemv", "dsyrk", "zgemm")) for (n in sizes[[r]]) {
    o <- operands(n)
    for (mp in c("blas", "default")) {
        old <- options(matprod = mp); res <- products(r, o); options(old)
        for (k in names(res)) show(sprintf("%s %s n=%d [%s]", r, k, n, mp), res[[k]])
    }
}
for (n in sizes$lapack) {
    o <- operands(n)
    show(sprintf("dgesv NaN n=%d", n), attempt(solve(o$Asol, rep(1, n))))
    show(sprintf("dpotrf NaN n=%d", n), attempt(chol(o$S)))
    p <- attempt(chol(o$S, pivot = TRUE))
    show(sprintf("dpstrf NaN n=%d", n), p)
    if (!is.character(p))
        cat("rank ", attr(p, "rank"), ", column 3 pivoted to ", match(3L, attr(p, "pivot")), "\n", sep = "")
    show(sprintf("dgeev NaN n=%d", n), attempt(eigen(o$Asol, only.values = TRUE)$values))
}

## chol() of a 4 x 4 SPD matrix with one non-finite entry: chol.default()
## reads the upper triangle and, unlike eigen() and svd(), does not check
## all(is.finite(x)), so whether there is an error is up to dpotrf, which
## in reference LAPACK tests each pivot with disnan().  With pivot = TRUE
## it is up to dpstrf, which picks the largest diagonal: its first search
## starts from A[1,1] and compares with .GT., so a NaN there stops it at
## once with rank 0; after that MAXLOC (in gfortran) skips NaN, so a NaN or
## -Inf column is put off to the end and stops the factorisation there
## with info > 0, and an Inf diagonal makes the tolerance Inf and the rank 1; R warns when info > 0 and, from R 4.6.0, zeroes the trailing
## block after the rank.  A negative diagonal shows a finite input that
## stops it in the same place.
set.seed(1)
S <- crossprod(matrix(rnorm(16), 4)) + diag(4)
put <- function(i, j, v) { S[i, j] <- v; S }
cases <- list("NaN at [1,1]" = put(1, 1, NaN), "NaN at [2,2]" = put(2, 2, NaN),
              "-1 at [2,2]" = put(2, 2, -1), "NaN at [1,3]" = put(1, 3, NaN),
              "NaN at [3,1]" = put(3, 1, NaN), "NA at [2,2]" = put(2, 2, NA),
              "Inf at [2,2]" = put(2, 2, Inf), "Inf at [1,3]" = put(1, 3, Inf))
for (k in names(cases)) {
    cat("chol(),", k, "\n")
    print(attempt(chol(cases[[k]])))
    cat("chol(pivot = TRUE),", k, "\n")
    print(attempt(chol(cases[[k]], pivot = TRUE)))
}
