// three.js r186 src/extras/curves/QuadraticBezierCurve.js /
// QuadraticBezierCurve3.js / CubicBezierCurve.js / CubicBezierCurve3.js 直译。
// 伯恩斯坦基展开经 Interpolations 的 quadratic_bezier / cubic_bezier
// (v1/v2 一维辅助同式),逐分量求值。

///| 2D 二次 Bézier 曲线(r186 QuadraticBezierCurve:v0/v1 控制/v2)
pub(all) struct QuadraticBezierCurve {
  ///| 起点
  v0 : @math3d.Vector2
  ///| 控制点
  v1 : @math3d.Vector2
  ///| 终点
  v2 : @math3d.Vector2
} derive(Debug)

pub extend QuadraticBezierCurve with Debug::{to_repr}

///| 构造(r186 new QuadraticBezierCurve(v0, v1, v2))
pub fn QuadraticBezierCurve::new(
  v0 : @math3d.Vector2,
  v1 : @math3d.Vector2,
  v2 : @math3d.Vector2,
) -> QuadraticBezierCurve {
  { v0, v1, v2 }
}

pub impl Curve2 for QuadraticBezierCurve with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  @math3d.Vector2::new(
    quadratic_bezier(t, self.v0.x, self.v1.x, self.v2.x),
    quadratic_bezier(t, self.v0.y, self.v1.y, self.v2.y),
  )
}

pub extend QuadraticBezierCurve with Curve2::{
  get_point,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_point_at,
  get_points,
  get_spaced_points,
  get_tangent,
  get_tangent_at,
  get_points_resolution,
}

///| 3D 二次 Bézier 曲线(r186 QuadraticBezierCurve3)
pub(all) struct QuadraticBezierCurve3 {
  ///| 起点
  v0 : @math3d.Vector3
  ///| 控制点
  v1 : @math3d.Vector3
  ///| 终点
  v2 : @math3d.Vector3
} derive(Debug)

pub extend QuadraticBezierCurve3 with Debug::{to_repr}

///| 构造(r186 new QuadraticBezierCurve3(v0, v1, v2))
pub fn QuadraticBezierCurve3::new(
  v0 : @math3d.Vector3,
  v1 : @math3d.Vector3,
  v2 : @math3d.Vector3,
) -> QuadraticBezierCurve3 {
  { v0, v1, v2 }
}

pub impl Curve3 for QuadraticBezierCurve3 with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector3 {
  @math3d.Vector3::new(
    quadratic_bezier(t, self.v0.x, self.v1.x, self.v2.x),
    quadratic_bezier(t, self.v0.y, self.v1.y, self.v2.y),
    quadratic_bezier(t, self.v0.z, self.v1.z, self.v2.z),
  )
}

pub extend QuadraticBezierCurve3 with Curve3::{
  get_point,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_point_at,
  get_points,
  get_spaced_points,
  get_tangent,
  get_tangent_at,
  compute_frenet_frames,
  is_catmull_rom_curve3,
  is_closed,
}

///| 2D 三次 Bézier 曲线(r186 CubicBezierCurve:v0/v1/v2 控制/v3)
pub(all) struct CubicBezierCurve {
  ///| 起点
  v0 : @math3d.Vector2
  ///| 第一控制点
  v1 : @math3d.Vector2
  ///| 第二控制点
  v2 : @math3d.Vector2
  ///| 终点
  v3 : @math3d.Vector2
} derive(Debug)

pub extend CubicBezierCurve with Debug::{to_repr}

///| 构造(r186 new CubicBezierCurve(v0, v1, v2, v3))
pub fn CubicBezierCurve::new(
  v0 : @math3d.Vector2,
  v1 : @math3d.Vector2,
  v2 : @math3d.Vector2,
  v3 : @math3d.Vector2,
) -> CubicBezierCurve {
  { v0, v1, v2, v3 }
}

pub impl Curve2 for CubicBezierCurve with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  @math3d.Vector2::new(
    cubic_bezier(t, self.v0.x, self.v1.x, self.v2.x, self.v3.x),
    cubic_bezier(t, self.v0.y, self.v1.y, self.v2.y, self.v3.y),
  )
}

pub extend CubicBezierCurve with Curve2::{
  get_point,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_point_at,
  get_points,
  get_spaced_points,
  get_tangent,
  get_tangent_at,
  get_points_resolution,
}

///| 3D 三次 Bézier 曲线(r186 CubicBezierCurve3)
pub(all) struct CubicBezierCurve3 {
  ///| 起点
  v0 : @math3d.Vector3
  ///| 第一控制点
  v1 : @math3d.Vector3
  ///| 第二控制点
  v2 : @math3d.Vector3
  ///| 终点
  v3 : @math3d.Vector3
} derive(Debug)

pub extend CubicBezierCurve3 with Debug::{to_repr}

///| 构造(r186 new CubicBezierCurve3(v0, v1, v2, v3))
pub fn CubicBezierCurve3::new(
  v0 : @math3d.Vector3,
  v1 : @math3d.Vector3,
  v2 : @math3d.Vector3,
  v3 : @math3d.Vector3,
) -> CubicBezierCurve3 {
  { v0, v1, v2, v3 }
}

pub impl Curve3 for CubicBezierCurve3 with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector3 {
  @math3d.Vector3::new(
    cubic_bezier(t, self.v0.x, self.v1.x, self.v2.x, self.v3.x),
    cubic_bezier(t, self.v0.y, self.v1.y, self.v2.y, self.v3.y),
    cubic_bezier(t, self.v0.z, self.v1.z, self.v2.z, self.v3.z),
  )
}

pub extend CubicBezierCurve3 with Curve3::{
  get_point,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_point_at,
  get_points,
  get_spaced_points,
  get_tangent,
  get_tangent_at,
  compute_frenet_frames,
  is_catmull_rom_curve3,
  is_closed,
}
