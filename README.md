# GCest
## [summary]
Nakao et al (2022) で得られる樹高推定ラスタ（任意の林齢幅における推定樹高を各バンドに当てはめた geotiffファイル）をもとに、さまざまな樹高成長曲線（対向非直角双曲線、ミッチャーリッヒ、ゴンペルツ、リチャーズ、ロジスティック）のパラメータを推定する R ライブラリです。
非線形最小二乗法の計算に ceres-solver <https://github.com/ceres-solver/ceres-solver> を用いて、CPU だけでなく GPU 計算も可能にしていますが、現時点では速度の向上は達成できていません。
また、cmake-rcpp-template <https://github.com/jmaerte/cmake-rcpp-template> を利用して C++ + CMake での R ライブラリ作りにチャレンジしています。
WSL2 (Linux) 上および Windows ネイティブ (R 4.6 + Rtools45) での動作を確認しています（Windows 版は CPU 計算のみ）。

## [install]
### Windows（バイナリパッケージ）
[Releases](https://github.com/Deek23/GCest/releases) から、お使いの R のマイナーバージョンに対応する `GCest_<version>.zip` をダウンロードします（例: R 4.6.x 用）。
依存パッケージ（Rcpp, RcppArmadillo, terra）をインストールしたうえで、zip をインストールします。
Rtools や ceres-solver などの追加インストールは不要です（ceres-solver / boost_timer は `GCest.dll` に静的リンク済み）。
```r
install.packages(c("Rcpp", "RcppArmadillo", "terra"))
install.packages("GCest_0.4.2.zip", repos = NULL, type = "win.binary")
```
※ バイナリパッケージの互換性が保証されるのは、作成に用いた R と同じマイナーバージョン（4.6.0〜4.6.x など）の間のみです。

### Windows（ソースからビルド）
Windows では CMake は使わず、`src/Makevars.win` でバックエンドのソースを `GCest.dll` に直接コンパイルし、ceres-solver を静的リンクします。
ceres-solver と Eigen はリポジトリに含めていないため、`src/backend/win/` に配置してからビルドします（Linux ビルドでシステムの ceres-solver / Eigen より優先されないよう、Windows 専用フォルダに分けています）。

必要なもの:
-   R (>= 4.4.0) と、対応する Rtools（R 4.5 / 4.6 なら Rtools45）
-   ceres-solver 2.2.0 の静的ライブラリとヘッダ（Rtools でビルドしたもの）
-   Eigen 3.4.0 のヘッダ
-   boost_timer は Rtools 同梱のもの (`libboost_timer-mt-x64.a`) を利用します

配置後のフォルダ構成:
```
src/backend/win/
├── include/
│   ├── ceres/      … ceres-solver のヘッダ
│   └── eigen3/     … Eigen のヘッダ（eigen3/Eigen/Core などがある状態）
└── lib/
    └── libceres.a
```

#### 1. ceres-solver と Eigen の準備
次の A・B のいずれかで準備します。

**A. ビルドスクリプトで作成する（推奨）**

cmd.exe で次を実行すると、ceres-solver 2.2.0 と Eigen 3.4.0 のソースをダウンロード（SHA256 を照合）し、Rtools で ceres-solver をビルドして `src/backend/win/` に配置します（数分〜十数分かかります）。
あわせて、Releases 用のアーカイブ `dist\ceres-2.2.0-win-x86_64-gcc<version>.zip` も作成します。
```bat
tools\build_ceres_win.bat [RTOOLS_HOME] [WORK_DIR]
rem 例: tools\build_ceres_win.bat C:\rtools45
```
ceres-solver は `MINIGLOG=ON`, `EIGENSPARSE=OFF`, `SUITESPARSE=OFF`, `LAPACK=OFF`, `-DEIGEN_MPL2_ONLY` でビルドします（GCest は DENSE_QR ソルバのみを使用するため、疎行列ソルバは不要です）。

**B. ダウンロードして配置する**

1.  [Releases](https://github.com/Deek23/GCest/releases) から `ceres-2.2.0-win-x86_64-gcc<version>.zip` をダウンロードして展開し、
    `include\ceres` を `src\backend\win\include\ceres` に、`lib\libceres.a` を `src\backend\win\lib\libceres.a` にコピーします。
    （Rtools の gcc のバージョンが大きく異なる場合は、A の方法でビルドし直してください）
2.  Eigen 3.4.0 を入手します。
    -   入手先: <https://eigen.tuxfamily.org/> （ソース: <https://gitlab.com/libeigen/eigen/-/releases/3.4.0>）
    -   アーカイブ: <https://gitlab.com/libeigen/eigen/-/archive/3.4.0/eigen-3.4.0.tar.gz>
        （SHA256: `8586084f71f9bde545ee7fa6d00288b264a2b7ac3607b974e54d13e7162c1c72`）
3.  展開した `eigen-3.4.0` フォルダ内の `Eigen` と `unsupported` を `src\backend\win\include\eigen3\` にコピーします。
    ```bat
    tar -xzf eigen-3.4.0.tar.gz
    robocopy eigen-3.4.0\Eigen       src\backend\win\include\eigen3\Eigen /E
    robocopy eigen-3.4.0\unsupported src\backend\win\include\eigen3\unsupported /E
    ```

#### 2. GCest のビルド
配布用バイナリは、ビルド用バッチ `tools\build_win.bat` で作成します（cmd.exe から実行）。
```bat
rem PATH 上の R（または環境変数 GCEST_R_HOME）を使う場合
tools\build_win.bat
rem R / Rtools のフォルダを明示する場合（Rtools は R が自動で見つけられない場合のみ必要）
tools\build_win.bat C:\path\to\R C:\path\to\rtools45
```
バッチは次の処理を行い、`dist\R-<x.y>\GCest_<version>.zip`（とビルドログ `build.log`）を出力します。
1.  環境確認（R のバージョン、make / g++、依存パッケージ、`src/backend/win` の ceres-solver / Eigen）
2.  `R CMD INSTALL --build` によるバイナリパッケージの作成
3.  作成した zip を空の一時ライブラリにインストールし、`GCest.dll` が Windows 標準 DLL と `R.dll` 以外に依存していないこと、および `raster-small.tif` で全曲線の `GCest()` / `GCest2rast()` が動作することを確認
4.  `src\` に残る中間ファイル（`.o`, `.dll`）の削除

R のマイナーバージョン（4.6 → 4.7 など）が上がった場合は、新しい R と対応する Rtools をインストールしてこのバッチを実行し直してください（Rtools の世代が変わった場合は、手順 1-A で ceres-solver もビルドし直してください）。

開発中にインストールだけ行う場合は、Rtools に PATH が通った cmd.exe で次を実行します。
```bat
cd /d <GCest>\dist
R CMD INSTALL --preclean --clean --no-multiarch ..
```

#### 3. Releases への登録（メンテナ向け）
GitHub の Releases に、次のファイルを添付して公開します（いずれも `dist\` に作成され、リポジトリには含めません）。
-   `dist\R-<x.y>\GCest_<version>.zip` … R のマイナーバージョンごとの Windows バイナリパッケージ
-   `dist\ceres-2.2.0-win-x86_64-gcc<version>.zip` … ソースからビルドする利用者向けの ceres-solver（ヘッダ・`libceres.a`・ライセンス文書・NOTICE を同梱）

### Linux / WSL2
`configure` から CMake でバックエンド (`libBACKEND.so`) をビルドします。ceres-solver, Eigen3, Boost (timer) を事前にインストールしてください。
環境変数 `GCEST_WITH_CUDA=ON` を指定すると CUDA 版をビルドします（ceres-solver 本体も `-DUSE_CUDA=ON` でビルドされている必要があります）。
```sh
R CMD INSTALL .
```

## [usage]
terra ライブラリの rast コマンドでラスタファイルを読み込み、当ライブラリをインポートしたうえで
```
  GCest(raster_object, [curveID = 1], [initparam = GCest.parameters[[curveID]]], [max_iter = 500], [useCUDA = FALSE])
```
で計算が実行されます。
ラスタオブジェクト名のみが必要な入力値で、それ以外のパラメータ（デフォルト値設定）は、
-   curveID:  樹高成長曲線（後述）
-   initparam: パラメータの初期値
-   max_iter: 非線形最小二乗法推定の最大試行回数
-   useCUDA: ceres-solver を GPU で実行するか
    -  ※ 注意： 現時点では ONRH でのみ有効です（CPU より 1.5倍程度は高速になります）。
    -  ※ Windows 版は CUDA 非対応です。TRUE を指定しても警告を出して CPU で計算します。
となります。

## [output]
出力はリスト形式で、
-  id: 計算対象セル（NA を含まないセル）の通し番号
-  coordinate[x, y]: ラスタオブジェクトの座標値
-  boundary[init, end]: パラメータ推定に用いられた林齢範囲
-  params[3 or 6 values]: 推定された樹高成長曲線パラメータ（ONRH は 6 個、それ以外は 3 個）
-  convergence[1/0]: 非線形最小二乗回帰が収束したか否か（1: 収束完了、0: 収束失敗）
-  final_cost: ceres-solver の出力値（model RMSE = sqrt(2 * final_cost / N) ） * N = boundary$end - boundary$init + 1
    - ※ 推定には外れ値対策の CauchyLoss(0.5) を用いているため、final_cost はロス関数適用後の値です。上式の RMSE は残差二乗和から求める RMSE より小さめの近似値になります。

です。また、ラスタへの変換用に属性 `curveID`、`cell`（入力ラスタのセル番号）、`geometry`（入力ラスタの範囲・行列数・CRS）が付加されます。

## [convert to raster]
```
  GCest2rast(GCest_output, [curveID = attr(x, "curveID")], [template = NULL], [crs = NULL])
```
で、GCest の出力を樹高成長曲線の種類に依らず terra の SpatRaster に変換します。
入力ラスタと同じグリッド（範囲・解像度・CRS）で出力され、計算対象外のセルは NA になります。
レイヤは、曲線ごとのパラメータ（下記 [height growth function] の出力パラメータ名）に続いて
`init`, `end`, `convergence`, `RMSE`（final_cost から上式で算出）の順です。
```r
library(terra)
library(GCest)
r   <- rast("raster-small.tif")
res <- GCest(r, curveID = 3)     # ゴンペルツ式
out <- GCest2rast(res)
names(out)  # "K" "b" "c" "init" "end" "convergence" "RMSE"
writeRaster(out, "gompertz_params.tif")
```
属性を持たない出力（旧バージョンの出力など）は、`template`（元のラスタ）を指定するとそのグリッドに配置し、
指定しない場合は座標からグリッドを推定します（このとき CRS は `crs` で指定）。

## [height growth function]
このライブラリで用いている樹高成長曲線は、ミッチャーリッヒ式以外は
いずれも原点を通過するように修正しています。

### curveID: 1 （対向非直角双曲線、出力パラメータ：a, b, c, n, p, q）
    (a * (x - c) - m_ + sqrt((a * (x - c) - m_)^2 + 4 * a * (x - c) * m_ * p)) / (2 * p) + b     (x < c)
    (a * (x - c) + n_ - sqrt((a * (x - c) + n_)^2 - 4 * a * (x - c) * n_ * q)) / (2 * q) + b     (x >= c)
      ※ b = (-sqrt((m_+a*c)^2-4*a*c*m_*p)+m_+a*c)/(2*p)  
         n = b + n_
         a: 最大成長速度、c: 中点の林齢、p: 加速曲率、q: 減速曲率
         （内部では a, m_, c, n_, p, q を推定し、出力時に b, n へ変換）

### curveID: 2 （ミッチャーリッヒ式、出力パラメータ：A, L, k）
    A * (1 - L * exp(-k * x))

### curveID: 3 （ゴンペルツ式、出力パラメータ：K, b, c）
    K * exp(- b * exp(-c * x)) - K * exp(-b)

### curveID: 4 （リチャーズ式、出力パラメータ：a, k, m）
    a * (1 - exp(-k * x)) ^ (-1/(m - 1))

### curveID: 5 （ロジスティック式、出力パラメータ：a, b, m）
    (m + b)/(1 + (m/b) * exp(-a * x)) - b
      ※ a: 成長速度、b: 形状パラメータ、m: 漸近樹高
         変曲点は x = ln(m/b)/a（b < m のとき）。b が大きいほどミッチャーリッヒ式に近づく

---
## License
GCest は MIT ライセンスとしています。詳細は LICENSE をご覧ください。

Windows バイナリパッケージ（`GCest_<version>.zip`）および Releases の ceres-solver アーカイブには、次のサードパーティ・ソフトウェアが静的リンク（またはヘッダからコンパイル）されています。
各ライセンスの全文はパッケージ内の `licenses` フォルダ（`system.file("licenses", package = "GCest")`、ソースでは `inst/licenses/`）に、一覧は `inst/COPYRIGHTS` に収録しています。

| ソフトウェア | ライセンス | 入手先 |
|---|---|---|
| ceres-solver 2.2.0 | BSD-3-Clause（一部 Apache-2.0） | <https://github.com/ceres-solver/ceres-solver> |
| Eigen 3.4.0 | MPL-2.0（`EIGEN_MPL2_ONLY` により LGPL 部分は不使用） | <https://gitlab.com/libeigen/eigen> |
| Armadillo（RcppArmadillo 経由） | Apache-2.0 | <https://arma.sourceforge.net/> |
| Rcpp / RcppArmadillo | GPL (>= 2) | <https://cran.r-project.org/package=Rcpp> |
| Boost.Timer / Chrono（Rtools 同梱） | BSL-1.0 | <https://www.boost.org/> |
| GCC ランタイム / mingw-w64 ランタイム（Rtools） | GPL-3.0 + GCC Runtime Library Exception / ZPL | <https://gcc.gnu.org/>, <https://www.mingw-w64.org/> |
