// three.js r186 src/extras/curves/EllipseCurve.js(258 行)与 ArcCurve.js
// (39 行,薄壳)直译。deltaAngle 归一化到 (0, 2π]、aClockwise 翻转取负、
// aRotation 绕椭圆中心旋转,均按 r186 原式(Number.EPSILON 以
// 2.220446049250313e-16 字面值同值)。
//
// ArcCurve 在 r186 是 EllipseCurve 子类(仅 xRadius=yRadius=aRadius 的
// 特化构造 + 类型标记);MoonBit 无继承,以持有一个 EllipseCurve 的包装
// struct + Curve2 全量转发表达,r186 的 isArcCurve 类型标记以独立类型自证。

///| 椭圆曲线(r186 EllipseCurve)
pub(all) struct EllipseCurve {
  ///| 椭圆中心 X
  a_x : Double
  ///| 椭圆中心 Y
  a_y : Double
  ///| X 半径(等于 y_radius 时为圆)
  x_radius : Double
  ///| Y 半径
  y_radius : Double
  ///| 起始角(弧度,自 +X 轴起)
  a_start_angle : Double
  ///| 终止角(弧度;默认 2π)
  a_end_angle : Double
  ///| 是否顺时针绘制
  a_clockwise : Bool
  ///| 椭圆旋转角(弧度,自 +X 轴逆时针)
  a_rotation : Double
} derive(Debug)

pub extend EllipseCurve with Debug::{to_repr}

///| 构造(r186 new EllipseCurve(aX=0, aY=0, xRadius=1, yRadius=1,
///| aStartAngle=0, aEndAngle=2π, aClockwise=false, aRotation=0);
///| 2π = 6.283185307179586 为 Math.PI*2 的精确双精度值)
pub fn EllipseCurve::new(
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  x_radius~ : Double = 1.0,
  y_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
  a_rotation~ : Double = 0.0,
) -> EllipseCurve {
  {
    a_x,
    a_y,
    x_radius,
    y_radius,
    a_start_angle,
    a_end_angle,
    a_clockwise,
    a_rotation,
  }
}

pub impl Curve2 for EllipseCurve with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  let two_pi = 6.283185307179586
  let mut delta_angle = self.a_end_angle - self.a_start_angle
  let same_points = delta_angle.abs() < 2.220446049250313e-16
  // Number.EPSILON
  // deltaAngle 归一到 0..2π
  while delta_angle < 0.0 {
    delta_angle += two_pi
  }
  while delta_angle > two_pi {
    delta_angle -= two_pi
  }
  if delta_angle < 2.220446049250313e-16 {
    if same_points {
      delta_angle = 0.0
    } else {
      delta_angle = two_pi
    }
  }
  // 顺时针且首尾不同点:翻转扫向(整周取 −2π,否则移一周)
  if self.a_clockwise && !(same_points) {
    if delta_angle == two_pi {
      delta_angle = -two_pi
    } else {
      delta_angle = delta_angle - two_pi
    }
  }
  let angle = self.a_start_angle + t * delta_angle
  let mut x = self.a_x + self.x_radius * @math.cos(angle)
  let mut y = self.a_y + self.y_radius * @math.sin(angle)
  if self.a_rotation != 0.0 {
    let cos = @math.cos(self.a_rotation)
    let sin = @math.sin(self.a_rotation)
    let tx = x - self.a_x
    let ty = y - self.a_y
    // 绕椭圆中心旋转
    x = tx * cos - ty * sin + self.a_x
    y = tx * sin + ty * cos + self.a_y
  }
  @math3d.Vector2::new(x, y)
}

///| 椭圆曲线在 CurvePath 里的采样分辨率 = divisions×2(r186 三元组
///| isEllipseCurve 分支;Curve2.get_points_resolution 覆写)
pub impl Curve2 for EllipseCurve with fn get_points_resolution(
  _self : EllipseCurve,
  divisions : Int,
) -> Int {
  divisions * 2
}

pub extend EllipseCurve with Curve2::{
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

///| 圆弧曲线(r186 ArcCurve:EllipseCurve 的 xRadius=yRadius 特化薄壳)
pub(all) struct ArcCurve {
  ///| 被特化的椭圆曲线(半径统一)
  ellipse : EllipseCurve
} derive(Debug)

pub extend ArcCurve with Debug::{to_repr}

///| 构造(r186 new ArcCurve(aX, aY, aRadius, aStartAngle, aEndAngle,
///| aClockwise);缺省同 EllipseCurve)
pub fn ArcCurve::new(
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  a_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
) -> ArcCurve {
  {
    ellipse: EllipseCurve::new(
      a_x=a_x,
      a_y=a_y,
      x_radius=a_radius,
      y_radius=a_radius,
      a_start_angle=a_start_angle,
      a_end_angle=a_end_angle,
      a_clockwise=a_clockwise,
    ),
  }
}

pub impl Curve2 for ArcCurve with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  self.ellipse.get_point(t)
}

///| r186 ArcCurve 是 EllipseCurve 子类,isEllipseCurve 为真 →
///| 采样分辨率同为 divisions×2(Curve2.get_points_resolution 覆写)
pub impl Curve2 for ArcCurve with fn get_points_resolution(
  _self : ArcCurve,
  divisions : Int,
) -> Int {
  divisions * 2
}

pub extend ArcCurve with Curve2::{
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
