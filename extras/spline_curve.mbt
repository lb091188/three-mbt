// three.js r186 src/extras/curves/SplineCurve.js 直译:2D Catmull-Rom
// 样条(uniform 型,经 Interpolations.catmull_rom,tension 固定 0.5 展开)。
// 边界外插取端点段镜像(p0/p3 越界时钳到端点索引,r186 同式)。

///| 2D 样条曲线(r186 SplineCurve:过点列的 Catmull-Rom)
pub(all) struct SplineCurve {
  ///| 定义曲线的 2D 点列
  points : Array[@math3d.Vector2]
} derive(Debug)

pub extend SplineCurve with Debug::{to_repr}

///| 构造(r186 new SplineCurve(points))
pub fn SplineCurve::new(points : Array[@math3d.Vector2]) -> SplineCurve {
  { points, }
}

pub impl Curve2 for SplineCurve with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  let points = self.points
  let p = (points.length() - 1).to_double() * t
  let int_point = p.floor().to_int()
  let weight = p - int_point.to_double()
  // r186 索引镜像:越界钳到端点
  let p0 = points[if int_point == 0 { int_point } else { int_point - 1 }]
  let p1 = points[int_point]
  let p2 = points[
      if int_point > points.length() - 2 {
        points.length() - 1
      } else {
        int_point + 1
      }
    ]
  let p3 = points[
      if int_point > points.length() - 3 {
        points.length() - 1
      } else {
        int_point + 2
      }
    ]
  @math3d.Vector2::new(
    catmull_rom(weight, p0.x, p1.x, p2.x, p3.x),
    catmull_rom(weight, p0.y, p1.y, p2.y, p3.y),
  )
}

///| 样条曲线在 CurvePath 里的采样分辨率 = divisions×点数(r186 三元组
///| isSplineCurve 分支:`divisions * curve.points.length`;
///| Curve2.get_points_resolution 覆写)
pub impl Curve2 for SplineCurve with fn get_points_resolution(
  self,
  divisions : Int,
) -> Int {
  divisions * self.points.length()
}

pub extend SplineCurve with Curve2::{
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
