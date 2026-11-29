// 
// ceres solver 用の ロジスティックパラメター推定
// 残差関数構造体
// ceres の example を利用して
// 
#pragma once
#include <iostream>
#include <string>
#include <armadillo>

#include <absl/log/initialize.h>
#include <ceres/ceres.h>


// 当てはめたい関数の構造体
struct LogisticResidual {
  // 引数として、x, y を配列で与える
  // x_(x) は型のキャスト（double 型 から const double型に変える）なのかね。
  // armadillo を使って、配列を参照渡しすることにしたので、引数の型を double ポインタに変更しておく。
  // 合わせてキャストへの代入も値にしておく

  // コンストラクタ
  // 引数 x, y を x_, y_ に代入する
  LogisticResidual(double x, double y)
      : x_(x), y_(y) {}

  // 関数式のテンプレート
  template <typename T>
  bool operator()(const T* const p, T* residual) const {
    // ロジスティック式（原点通過型）：  f(x) = (m + b)/(1 + (m/b) * exp(-a*x)) - b
    // a = p[0] : 成長速度
    // b = p[1] : 形状パラメータ（大きいほど変曲点が若齢側に移り、b → ∞ でミッチャーリッヒ型 m(1 - exp(-a*x)) に近づく）
    // m = p[2] : 漸近樹高（x → ∞ で f(x) → m）
    // f(0) = 0、変曲点は x = ln(m/b)/a（b < m のとき）
    // y - f(x) を残差とする
    residual[0] = y_ - ((p[2] + p[1]) / (1.0 + (p[2] / p[1]) * exp(- p[0] * x_)) - p[1]);
    return true;
  }

 private:
  const double x_;
  const double y_;
}; 
