GCest.parameters <- list(
    "ONRH"         = c(1.0, 6.0, 10.0, 30.0, 0.50, 0.90)  # ONRH (a, m_, c, n_, p, q)
  , "Mitscherlich" = c(40.0, 1.0, 0.07)  # Mitscherlich (A, L, k)
  , "Gompertz"     = c(40.0, 2.0, 0.1)  # Gompertz (K, b, c)
  , "Richards"     = c(40.0, 0.7, 0.07)  # Richards (a, k, m)
  , "Logistic"    = c(0.05, 0.1, 40.0)  # Logistic (a, b, m)
)

# 出力パラメータ名（GCest() の params の行に対応。ONRH は出力時に m_ -> b, n_ -> n へ変換済み）
.GCest.paramNames <- list(
    "ONRH"         = c("a", "b", "c", "n", "p", "q")
  , "Mitscherlich" = c("A", "L", "k")
  , "Gompertz"     = c("K", "b", "c")
  , "Richards"     = c("a", "k", "m")
  , "Logistic"     = c("a", "b", "m")
)

GCest <- function(inputRaster, curveID = 1, initparam = GCest.parameters[[curveID]], max_iter = 500, useCUDA = FALSE) {
  if (!inherits(inputRaster, "SpatRaster")) stop(gettextf("data should be SpatRaster"));
  # 推定林齢数
  n.year <- terra::nlyr(inputRaster);
  # 樹高・座標データを作る
  tmp <- t(cbind(terra::as.matrix(inputRaster), terra::crds(inputRaster, na.rm = FALSE)));
  valid <- ! is.na(colSums(tmp));
  tmp <- tmp[, valid, drop = FALSE];
  # 計算
  out <- .Call(C_GCest, tmp[1:n.year, , drop = FALSE], tmp[(n.year + 1):(n.year + 2), , drop = FALSE], initparam, curveID, max_iter, as.integer(useCUDA));
  # GCest2rast() でラスタに戻すための情報を属性として付加
  attr(out, "curveID") <- as.integer(curveID);
  attr(out, "cell") <- which(valid);
  attr(out, "geometry") <- list(
    extent = as.vector(terra::ext(inputRaster)),
    nrows  = terra::nrow(inputRaster),
    ncols  = terra::ncol(inputRaster),
    crs    = terra::crs(inputRaster)
  );
  out
}

# GCest() の出力を SpatRaster に変換する（樹高成長曲線の種類に依らない）
GCest2rast <- function(x, curveID = attr(x, "curveID"), template = NULL, crs = NULL) {
  need <- c("coordinate", "params", "boundary", "convergence", "final_cost");
  if (!is.list(x) || !all(need %in% names(x))) stop("x should be the output of GCest()");

  params <- as.matrix(x$params);
  n.param <- nrow(params);
  n.cell <- ncol(params);

  # パラメータ名
  pnames <- NULL;
  if (!is.null(curveID) && curveID >= 1 && curveID <= length(.GCest.paramNames)) {
    pnames <- .GCest.paramNames[[curveID]];
  } else if (n.param == 6) {
    pnames <- .GCest.paramNames[["ONRH"]];
  }
  if (length(pnames) != n.param) {
    if (!is.null(pnames)) warning("number of parameters does not match curveID; generic names are used");
    pnames <- paste0("p", seq_len(n.param));
  }

  # レイヤ値（列 = レイヤ）
  init <- as.vector(x$boundary[1, ]);
  end  <- as.vector(x$boundary[2, ]);
  final_cost <- as.vector(x$final_cost);
  vals <- cbind(
    t(params),
    init        = init,
    end         = end,
    convergence = as.vector(x$convergence),
    RMSE       = sqrt(2 * final_cost / (end - init + 1))
  );
  colnames(vals)[seq_len(n.param)] <- pnames;
  xy <- t(as.matrix(x$coordinate));

  geom <- attr(x, "geometry");
  if (!is.null(template)) {
    # テンプレートラスタのグリッドに座標で配置
    if (!inherits(template, "SpatRaster")) stop("template should be SpatRaster");
    r <- terra::rast(template, nlyrs = ncol(vals));
    cells <- terra::cellFromXY(r, xy);
  } else if (!is.null(geom)) {
    # GCest() の入力ラスタと同じグリッドを再構成
    r <- terra::rast(nrows = geom$nrows, ncols = geom$ncols,
                     extent = terra::ext(geom$extent), crs = geom$crs, nlyrs = ncol(vals));
    cells <- attr(x, "cell");
    if (is.null(cells) || length(cells) != n.cell) cells <- terra::cellFromXY(r, xy);
  } else {
    # グリッド情報がない場合は座標から推定
    r <- terra::rast(cbind(x = xy[, 1], y = xy[, 2], vals), type = "xyz",
                     crs = if (is.null(crs)) "" else crs);
    return(r);
  }
  if (anyNA(cells)) stop("some coordinates are outside of the raster extent");

  m <- matrix(NA_real_, nrow = terra::ncell(r), ncol = ncol(vals));
  m[cells, ] <- vals;
  terra::values(r) <- m;
  names(r) <- colnames(vals);
  if (!is.null(crs)) terra::crs(r) <- crs;
  r
}
