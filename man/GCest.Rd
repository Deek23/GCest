\name{GCest}
\alias{GCest}
\alias{GCest.parameters}
\title{セルごとの樹高成長曲線パラメータ推定}
\description{
  各林齢の推定樹高をバンドに割り当てたマルチバンドラスタ（Nakao et al. 2022 の樹高推定ラスタなど）から、
  セルごとに樹高成長曲線のパラメータを ceres-solver による非線形最小二乗法（CauchyLoss によるロバスト推定）で推定する。
  計算は OpenMP によりセル単位で並列化される。
}
\usage{
GCest(inputRaster, curveID = 1, initparam = GCest.parameters[[curveID]],
      max_iter = 500, useCUDA = FALSE)

GCest.parameters
}
\arguments{
  \item{inputRaster}{\code{SpatRaster}（terra）。第1バンドが 20 年生、以降 1 年刻みの推定樹高。
    いずれかのバンドが NA のセルは計算から除外される。}
  \item{curveID}{当てはめる樹高成長曲線。
    \code{1}: 対向非直角双曲線 (ONRH)、\code{2}: ミッチャーリッヒ式、\code{3}: ゴンペルツ式、
    \code{4}: リチャーズ式、\code{5}: ロジスティック式。}
  \item{initparam}{パラメータの初期値。既定値は \code{GCest.parameters[[curveID]]}。
    ONRH では内部パラメータ (a, m_, c, n_, p, q) の順で与える。}
  \item{max_iter}{非線形最小二乗法の最大反復回数。}
  \item{useCUDA}{\code{TRUE} で ceres-solver を GPU で実行する（ONRH のみ有効、Linux の CUDA ビルドのみ）。
    CUDA 非対応ビルド（Windows 版を含む）では警告を出して CPU で計算する。}
}
\details{
  各曲線の式（ミッチャーリッヒ式以外は原点を通過するように修正している）:
  \describe{
    \item{ONRH (a, b, c, n, p, q)}{
      \code{(a(x-c) - m_ + sqrt((a(x-c) - m_)^2 + 4a(x-c)m_ p)) / (2p) + b} (x < c)、
      \code{(a(x-c) + n_ - sqrt((a(x-c) + n_)^2 - 4a(x-c)n_ q)) / (2q) + b} (x >= c)。
      内部では a, m_, c, n_, p, q を推定し、出力時に b, n (= n_ + b) へ変換する。}
    \item{ミッチャーリッヒ式 (A, L, k)}{\code{A (1 - L exp(-k x))}}
    \item{ゴンペルツ式 (K, b, c)}{\code{K exp(-b exp(-c x)) - K exp(-b)}}
    \item{リチャーズ式 (a, k, m)}{\code{a (1 - exp(-k x))^(-1/(m - 1))}}
    \item{ロジスティック式 (a, b, m)}{\code{(m + b) / (1 + (m/b) exp(-a x)) - b}}
  }
  \code{GCest.parameters} は各曲線の既定の初期値を収めた名前付きリスト。
}
\value{
  以下の要素を持つリスト。列は NA を含まない有効セルに対応する。
  \item{id}{有効セルの通し番号（1 から）。}
  \item{coordinate}{セル中心座標の行列 (2 × セル数; x, y)。}
  \item{boundary}{推定に用いた林齢範囲の行列 (2 × セル数; init, end)。}
  \item{params}{推定パラメータの行列（パラメータ数 × セル数）。ONRH は 6 行、それ以外は 3 行。}
  \item{convergence}{収束したか否か（1: 収束、0: 未収束）。}
  \item{final_cost}{ceres-solver の最終コスト。\code{sqrt(2 * final_cost / (end - init + 1))} で
    RMSE の近似値が得られる（CauchyLoss 適用後の値のため、通常の RMSE より小さめになる）。}
  また、\code{\link{GCest2rast}} でラスタに戻すための属性 \code{curveID}、\code{cell}（入力ラスタのセル番号）、
  \code{geometry}（入力ラスタの範囲・行列数・CRS）が付加される。
}
\references{
  ceres-solver: \url{https://github.com/ceres-solver/ceres-solver}
}
\author{KABEYA, D.}
\seealso{\code{\link{GCest2rast}}}
\examples{
\dontrun{
library(terra)
r <- rast("raster-small.tif")
res <- GCest(r, curveID = 1)              # 対向非直角双曲線
res2 <- GCest(r, curveID = 2, max_iter = 1000)
out <- GCest2rast(res)                     # SpatRaster に変換
}
}
\keyword{models}
\keyword{nonlinear}
