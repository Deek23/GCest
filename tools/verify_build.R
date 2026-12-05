# build_win.bat から呼ばれるビルド済み zip の動作確認スクリプト
#   usage: Rscript verify_build.R <zip> <pkg dir>
# 空の一時ライブラリに zip をインストールし、全曲線で GCest() / GCest2rast() を実行する。
args <- commandArgs(trailingOnly = TRUE)
zip <- normalizePath(args[1], mustWork = TRUE)
pkg_dir <- normalizePath(if (length(args) >= 2) args[2] else ".", mustWork = TRUE)

fail <- function(...) { cat("[VERIFY NG]", ..., "\n"); quit(status = 1) }
pass <- function(...) cat("[VERIFY OK]", ..., "\n")

lib <- tempfile("gcest_verify_lib_")
dir.create(lib)
on.exit(unlink(lib, recursive = TRUE), add = TRUE)

# 1. インストール
suppressWarnings(install.packages(zip, lib = lib, repos = NULL, type = "win.binary", quiet = TRUE))
if (!dir.exists(file.path(lib, "GCest"))) fail("install from zip failed:", zip)
.libPaths(c(lib, .libPaths()))
suppressPackageStartupMessages({ library(terra); library(GCest, lib.loc = lib) })
ver <- as.character(packageVersion("GCest", lib.loc = lib))
built <- packageDescription("GCest", lib.loc = lib)$Built
pass("installed GCest", ver, "| Built:", built)
want <- read.dcf(file.path(pkg_dir, "DESCRIPTION"))[1, "Version"]
if (ver != want) fail("version mismatch: zip =", ver, "/ DESCRIPTION =", want)

# 2. DLL の依存関係（Windows 標準 DLL と R.dll 以外に依存していないか）
dll <- file.path(lib, "GCest", "libs", "x64", "GCest.dll")
objdump <- Sys.which("objdump")
if (nzchar(objdump)) {
  deps <- system2(objdump, c("-p", shQuote(dll)), stdout = TRUE)
  deps <- sub("^\\s*DLL Name:\\s*", "", grep("DLL Name:", deps, value = TRUE))
  extra <- deps[!grepl("^(KERNEL32|USER32|ADVAPI32|SHELL32|WS2_32|msvcrt|ucrtbase|api-ms-win-.*|R)\\.dll$", deps, ignore.case = TRUE)]
  if (length(extra)) fail("GCest.dll depends on non-system DLLs:", paste(extra, collapse = ", "))
  pass("GCest.dll dependencies:", paste(deps, collapse = ", "))
} else {
  cat("[VERIFY --] objdump not found; DLL dependency check skipped\n")
}

# 3. 計算テスト（全曲線）
tif <- file.path(pkg_dir, "raster-small.tif")
if (!file.exists(tif)) {
  cat("[VERIFY --] raster-small.tif not found; calculation test skipped\n")
  quit(status = 0)
}
r <- rast(tif)
for (id in seq_along(GCest.parameters)) {
  invisible(capture.output(res <- GCest(r, curveID = id)))
  if (!all(is.finite(res$params))) fail("non-finite parameters: curveID", id)
  out <- GCest2rast(res)
  if (!compareGeom(out, r, stopOnError = FALSE)) fail("GCest2rast geometry mismatch: curveID", id)
  pass(sprintf("curveID %d %-12s cells=%d converged=%5.1f%% layers=%s",
               id, names(GCest.parameters)[id], length(res$id),
               100 * mean(res$convergence), paste(names(out), collapse = ",")))
}
quit(status = 0)
