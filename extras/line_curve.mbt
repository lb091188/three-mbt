// three.js r186 src/extras/curves/LineCurve.js / LineCurve3.js 直译。
// 直线曲线线性,故覆写 get_point_at/get_tangent/get_tangent_at 跳过弧长
// 映射(r186 注释:Line curve is linear, so we can overwrite default
// getPointAt/getTangentAt)。

///| 2D 线段曲线(r186 LineCurve:v1→v2)
pub(all) struct LineCurve {
  ///| 起点
  v1 : @math3d.Vector2
  ///| 终点
  v2 : @math3d.Vector2
} derive(Debug)

pub extend LineCurve with Debug::{to_repr}

///| 构造(r186 new LineCurve(v1, v2))
pub fn LineCurve::new(
  v1 : @math3d.Vector2,
  v2 : @math3d.Vector2,
) -> LineCurve {
  { v1, v2 }
}

pub impl Curve2 for LineCurve with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  if t == 1.0 {
    self.v2
  } else {
    // r186:point.copy(v2).sub(v1).multiplyScalar(t).add(v1)
    self.v2.sub(self.v1).multiply_scalar(t).add(self.v1)
  }
}

///| 直线弧长参数化恒等,覆写默认映射(r186 LineCurve.getPointAt)
pub impl Curve2 for LineCurve with fn get_point_at(
  self,
  u : Double,
) -> @math3d.Vector2 {
  self.get_point(u)
}

///| 切向恒为 v2-v1 方向(r186 LineCurve.getTangent)
pub impl Curve2 for LineCurve with fn get_tangent(
  self,
  _t : Double,
) -> @math3d.Vector2 {
  self.v2.sub(self.v1).normalize()
}

///| 同 get_tangent(r186 LineCurve.getTangentAt)
pub impl Curve2 for LineCurve with fn get_tangent_at(
  self,
  u : Double,
) -> @math3d.Vector2 {
  self.get_tangent(u)
}

///| 直线曲线在 CurvePath 里的采样分辨率 = 1(r186 三元组 isLineCurve
///| 分支:每段只出端点;Curve2.get_points_resolution 覆写)
pub impl Curve2 for LineCurve with fn get_points_resolution(
  _self : LineCurve,
  _divisions : Int,
) -> Int {
  1
}

pub extend LineCurve with Curve2::{
  get_point,
  get_point_at,
  get_tangent,
  get_tangent_at,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_points,
  get_spaced_points,
  get_points_resolution,
}

///| 3D 线段曲线(r186 LineCurve3:v1→v2)
pub(all) struct LineCurve3 {
  ///| 起点
  v1 : @math3d.Vector3
  ///| 终点
  v2 : @math3d.Vector3
} derive(Debug)

pub extend LineCurve3 with Debug::{to_repr}

///| 构造(r186 new LineCurve3(v1, v2))
pub fn LineCurve3::new(
  v1 : @math3d.Vector3,
  v2 : @math3d.Vector3,
) -> LineCurve3 {
  { v1, v2 }
}

pub impl Curve3 for LineCurve3 with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector3 {
  if t == 1.0 {
    self.v2
  } else {
    self.v2.sub(self.v1).multiply_scalar(t).add(self.v1)
  }
}

///| 直线弧长参数化恒等,覆写默认映射(r186 LineCurve3.getPointAt)
pub impl Curve3 for LineCurve3 with fn get_point_at(
  self,
  u : Double,
) -> @math3d.Vector3 {
  self.get_point(u)
}

///| 切向恒为 v2-v1 方向(r186 LineCurve3.getTangent)
pub impl Curve3 for LineCurve3 with fn get_tangent(
  self,
  _t : Double,
) -> @math3d.Vector3 {
  self.v2.sub(self.v1).normalize()
}

///| 同 get_tangent(r186 LineCurve3.getTangentAt)
pub impl Curve3 for LineCurve3 with fn get_tangent_at(
  self,
  u : Double,
) -> @math3d.Vector3 {
  self.get_tangent(u)
}

pub extend LineCurve3 with Curve3::{
  get_point,
  get_point_at,
  get_tangent,
  get_tangent_at,
  get_lengths,
  get_length,
  get_uto_t_mapping,
  get_points,
  get_spaced_points,
  compute_frenet_frames,
  is_catmull_rom_curve3,
  is_closed,
}
