// three.js r186 src/extras/core/Interpolations.js(r187dev 已移至
// src/extras/core/,r186 为 src/extras/Interpolations.js,内容一致)直译:
// 曲线类内部使用的 Catmull-Rom 与 Bézier 插值。
// Bézier 公式来自 https://en.wikipedia.org/wiki/Bézier_curve

///| Catmull-Rom 样条插值(r186 CatmullRom;uniform 型,tension 固定 0.5
///| 展开式,SplineCurve 用)
pub fn catmull_rom(
  t : Double,
  p0 : Double,
  p1 : Double,
  p2 : Double,
  p3 : Double,
) -> Double {
  let v0 = (p2 - p0) * 0.5
  let v1 = (p3 - p1) * 0.5
  let t2 = t * t
  let t3 = t * t2
  (2 * p1 - 2 * p2 + v0 + v1) * t3 +
  (-3 * p1 + 3 * p2 - 2 * v0 - v1) * t2 +
  v0 * t +
  p1
}

///| 二次 Bézier 基函数 P0 分量(r186 QuadraticBezierP0)
fn quadratic_bezier_p0(t : Double, p : Double) -> Double {
  let k = 1.0 - t
  k * k * p
}

///| 二次 Bézier 基函数 P1 分量(r186 QuadraticBezierP1)
fn quadratic_bezier_p1(t : Double, p : Double) -> Double {
  2.0 * (1.0 - t) * t * p
}

///| 二次 Bézier 基函数 P2 分量(r186 QuadraticBezierP2)
fn quadratic_bezier_p2(t : Double, p : Double) -> Double {
  t * t * p
}

///| 二次 Bézier 插值(r186 QuadraticBezier)
pub fn quadratic_bezier(
  t : Double,
  p0 : Double,
  p1 : Double,
  p2 : Double,
) -> Double {
  quadratic_bezier_p0(t, p0) +
  quadratic_bezier_p1(t, p1) +
  quadratic_bezier_p2(t, p2)
}

///| 三次 Bézier 基函数 P0 分量(r186 CubicBezierP0)
fn cubic_bezier_p0(t : Double, p : Double) -> Double {
  let k = 1.0 - t
  k * k * k * p
}

///| 三次 Bézier 基函数 P1 分量(r186 CubicBezierP1)
fn cubic_bezier_p1(t : Double, p : Double) -> Double {
  let k = 1.0 - t
  3.0 * k * k * t * p
}

///| 三次 Bézier 基函数 P2 分量(r186 CubicBezierP2)
fn cubic_bezier_p2(t : Double, p : Double) -> Double {
  3.0 * (1.0 - t) * t * t * p
}

///| 三次 Bézier 基函数 P3 分量(r186 CubicBezierP3)
fn cubic_bezier_p3(t : Double, p : Double) -> Double {
  t * t * t * p
}

///| 三次 Bézier 插值(r186 CubicBezier)
pub fn cubic_bezier(
  t : Double,
  p0 : Double,
  p1 : Double,
  p2 : Double,
  p3 : Double,
) -> Double {
  cubic_bezier_p0(t, p0) +
  cubic_bezier_p1(t, p1) +
  cubic_bezier_p2(t, p2) +
  cubic_bezier_p3(t, p3)
}
