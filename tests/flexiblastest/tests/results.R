## Results of level-3 BLAS, LAPACK through Rlapack.dll and complex BLAS,
## printed as R prints them, at n = 3 and at 65 and 129, where OpenBLAS
## starts threads and splits blocks in dgemm.
cat("BLAS:", extSoftVersion()[["BLAS"]], "\nLAPACK:", La_library(), "\n")
for (n in c(3L, 65L, 129L)) {
    set.seed(n)
    A <- crossprod(matrix(rnorm(n * n), n)) + diag(n)
    b <- rnorm(n)
    Z <- matrix(complex(real = rnorm(n * n), imaginary = rnorm(n * n)), n)
    cat("\n== n =", n, "\n")
    print(A %*% A)
    print(solve(A, b))
    print(chol(A))
    print(eigen(A, symmetric = TRUE))
    print(qr(A, LAPACK = TRUE)[c("qr", "qraux", "pivot")])
    print(Z %*% Z)
}
