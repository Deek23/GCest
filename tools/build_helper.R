# build_win.bat から呼ばれる環境確認スクリプト
# 出力は KEY=VALUE 形式（バッチ側で環境変数として取り込む）
#   usage: Rscript build_helper.R <package dir>
args <- commandArgs(trailingOnly = TRUE)
pkg_dir <- if (length(args) >= 1) args[1] else "."

desc <- read.dcf(file.path(pkg_dir, "DESCRIPTION"))
cat("PKGNAME=", desc[1, "Package"], "\n", sep = "")
cat("PKGVER=", desc[1, "Version"], "\n", sep = "")
cat("RVER=", R.version$major, ".", sub("\\..*$", "", R.version$minor), "\n", sep = "")
cat("RFULL=", R.version$major, ".", R.version$minor, "\n", sep = "")
cat("MAKE=", Sys.which("make"), "\n", sep = "")
cat("GXX=", Sys.which("g++"), "\n", sep = "")

# LinkingTo / Imports のうち未インストールのもの
deps <- c(desc[1, intersect(c("Imports", "LinkingTo"), colnames(desc))])
deps <- unique(trimws(sub("\\(.*$", "", unlist(strsplit(deps, ",")))))
deps <- setdiff(deps[deps != ""], c("R", rownames(installed.packages(priority = "base"))))
missing <- deps[!vapply(deps, requireNamespace, logical(1), quietly = TRUE)]
cat("MISSING=", paste(missing, collapse = " "), "\n", sep = "")
