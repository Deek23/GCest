\name{GCest2rast}
\alias{GCest2rast}
\title{GCest の出力を SpatRaster に変換}
\description{
  \code{\link{GCest}} の出力（リスト）を、樹高成長曲線の種類に依らず terra の \code{SpatRaster} に変換する。
  推定パラメータ・推定林齢範囲・収束判定・RMSE を各レイヤに格納する。
}
\usage{
GCest2rast(x, curveID = attr(x, "curveID"), template = NULL, crs = NULL)
}
\arguments{
  \item{x}{\code{GCest()} の出力。}
  \item{curveID}{パラメータのレイヤ名を決めるための曲線 ID（1 から 5）。
    既定では \code{x} の属性から取得する。属性がなく 6 パラメータの場合は ONRH とみなし、
    それ以外は \code{p1, p2, ...} とする。}
  \item{template}{出力グリッドとして用いる \code{SpatRaster}（任意）。指定した場合は座標によりセルを配置する。}
  \item{crs}{出力に設定する座標参照系（任意）。指定すると \code{x} の属性や \code{template} の CRS を上書きする。}
}
\details{
  出力グリッドは次の優先順で決まる。
  \enumerate{
    \item \code{template} を指定した場合はそのグリッド。
    \item \code{x} に \code{GCest()} が付加した \code{geometry} 属性がある場合は、入力ラスタと同じグリッド
      （範囲・解像度・CRS が一致し、計算対象外のセルは NA）。
    \item いずれもない場合（属性を持たない旧版の出力など）は、セル座標から
      \code{terra::rast(type = "xyz")} によりグリッドを推定する。CRS は \code{crs} で指定する。
  }
}
\value{
  \code{SpatRaster}。レイヤは以下の順。
  \item{パラメータ}{曲線ごとのパラメータ（ONRH: a, b, c, n, p, q / ミッチャーリッヒ: A, L, k /
    ゴンペルツ: K, b, c / リチャーズ: a, k, m / ロジスティック: a, b, m）。}
  \item{init, end}{推定に用いた林齢範囲。}
  \item{convergence}{収束したか否か（1: 収束、0: 未収束）。}
  \item{RMSE}{ceres-solver の最終コストから求めた \code{sqrt(2 * final_cost / (end - init + 1))}
    （CauchyLoss 適用後のコストからの近似値）。}
}
\author{KABEYA, D.}
\seealso{\code{\link{GCest}}}
\examples{
\dontrun{
library(terra)
r <- rast("raster-small.tif")
res <- GCest(r, curveID = 3)        # ゴンペルツ式
out <- GCest2rast(res)
names(out)                          # "K" "b" "c" "init" "end" "convergence" "RMSE"
plot(out[["K"]])
writeRaster(out, "gompertz_params.tif")

# 属性を持たない出力の場合はテンプレートか CRS を指定
out2 <- GCest2rast(unclass(res[1:6]), curveID = 3, template = r)
}
}
\keyword{spatial}
