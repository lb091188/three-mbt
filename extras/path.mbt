// three.js r186 src/extras/core/Path.js(330 行)直译:2D 路径(Canvas 风格
// 的 moveTo/lineTo/bezierCurveTo/quadraticCurveTo/splineThru/arc/
// absarc/ellipse/absellipse),由 LineCurve/QuadraticBezierCurve/
// CubicBezierCurve/SplineCurve/EllipseCurve 组合生成,currentPoint 记录
// 每段起点。arc/absarc 委托 absellipse(等半径),与 r186 同。
//
// 【继承取舍记档】Path 在 r186 extends CurvePath;MoonBit 无继承,本 struct
// 持有一个 CurvePath(字段 path)并转发其全 API 面(get_point/get_points/
// get_length/get_curve_lengths/add/close_path/get_tangent…),Path 自身
// 方法操作 currentPoint 与 path.curves。
// 【链式 API 取舍记档】r186 各构造方法返回 this;这里改为 Unit 副作用
// (struct 值语义,返回副本易生歧义),记档。

///| 2D 路径(r186 Path)
pub(all) struct Path {
  ///| 基座曲线路径(r186 CurvePath 部分:curves/autoClose + 弧长算法)
  path : CurvePath
  ///| 当前点,此后新曲线从这里起(r186 currentPoint;构造过程可变)
  mut current_point : @math3d.Vector2
} derive(Debug)

pub extend Path with Debug::{to_repr}

///| 构造空路径(r186 new Path():currentPoint=(0,0))
pub fn Path::new() -> Path {
  { path: CurvePath::new(), current_point: @math3d.Vector2::zero() }
}

///| 从点列构造(r186 new Path(points):setFromPoints 逐段 lineTo)
pub fn Path::from_points(
  points : Array[@math3d.Vector2],
) -> Path {
  let path = Path::new()
  path.set_from_points(points)
  path
}

///| 从既有子曲线段数组构造路径(r186 `p.curves = arr` 迁移语义:
///| 曲线数组按引用转入,currentPoint 归零 —— 仅供 toShapes 类内部
///| 轮廓转接使用,一般路径请用构造方法逐段生成)
pub fn Path::from_curves(curves : Array[Curve2Ref]) -> Path {
  {
    path: CurvePath::from_curves(curves),
    current_point: @math3d.Vector2::zero(),
  }
}

///| 从点列生成路径(r186 setFromPoints:首点 moveTo,其余逐段 lineTo)
pub fn Path::set_from_points(
  self : Path,
  points : Array[@math3d.Vector2],
) -> Unit {
  self.move_to(points[0].x, points[0].y)
  for i in 1..<points.length() {
    self.line_to(points[i].x, points[i].y)
  }
}

///| 移动当前点(r186 moveTo)
pub fn Path::move_to(self : Path, x : Double, y : Double) -> Unit {
  self.current_point = @math3d.Vector2::new(x, y)
}

///| 添加 LineCurve 段并从当前点连到 (x,y)(r186 lineTo)
pub fn Path::line_to(self : Path, x : Double, y : Double) -> Unit {
  let curve = Curve2Ref::Line(
    LineCurve::new(
      @math3d.Vector2::new(self.current_point.x, self.current_point.y),
      @math3d.Vector2::new(x, y),
    ),
  )
  self.path.curves.push(curve)
  self.current_point = @math3d.Vector2::new(x, y)
}

///| 添加 QuadraticBezierCurve 段(r186 quadraticCurveTo)
pub fn Path::quadratic_curve_to(
  self : Path,
  a_cpx : Double,
  a_cpy : Double,
  a_x : Double,
  a_y : Double,
) -> Unit {
  let curve = Curve2Ref::QuadraticBezier(
    QuadraticBezierCurve::new(
      @math3d.Vector2::new(self.current_point.x, self.current_point.y),
      @math3d.Vector2::new(a_cpx, a_cpy),
      @math3d.Vector2::new(a_x, a_y),
    ),
  )
  self.path.curves.push(curve)
  self.current_point = @math3d.Vector2::new(a_x, a_y)
}

///| 添加 CubicBezierCurve 段(r186 bezierCurveTo)
pub fn Path::bezier_curve_to(
  self : Path,
  a_cp1x : Double,
  a_cp1y : Double,
  a_cp2x : Double,
  a_cp2y : Double,
  a_x : Double,
  a_y : Double,
) -> Unit {
  let curve = Curve2Ref::CubicBezier(
    CubicBezierCurve::new(
      @math3d.Vector2::new(self.current_point.x, self.current_point.y),
      @math3d.Vector2::new(a_cp1x, a_cp1y),
      @math3d.Vector2::new(a_cp2x, a_cp2y),
      @math3d.Vector2::new(a_x, a_y),
    ),
  )
  self.path.curves.push(curve)
  self.current_point = @math3d.Vector2::new(a_x, a_y)
}

///| 添加 SplineCurve 段过给定点列(r186 splineThru:点列前拼当前点)
pub fn Path::spline_thru(
  self : Path,
  pts : Array[@math3d.Vector2],
) -> Unit {
  let npts : Array[@math3d.Vector2] = [
    @math3d.Vector2::new(self.current_point.x, self.current_point.y),
  ]
  for p in pts {
    npts.push(p)
  }
  self.path.curves.push(Curve2Ref::Spline(SplineCurve::new(npts)))
  self.current_point = npts[npts.length() - 1]
}

///| 相对当前点添加圆弧(r186 arc:中心相对 currentPoint 偏移后走 absarc)
pub fn Path::arc(
  self : Path,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  a_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
) -> Unit {
  let x0 = self.current_point.x
  let y0 = self.current_point.y
  self.absarc(
    a_x=a_x + x0,
    a_y=a_y + y0,
    a_radius=a_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
  )
}

///| 绝对定位圆弧(r186 absarc:等半径椭圆,委托 absellipse)
pub fn Path::absarc(
  self : Path,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  a_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
) -> Unit {
  self.absellipse(
    a_x=a_x,
    a_y=a_y,
    x_radius=a_radius,
    y_radius=a_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
  )
}

///| 相对当前点添加椭圆(r186 ellipse:中心相对 currentPoint 偏移后走
///| absellipse)
pub fn Path::ellipse(
  self : Path,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  x_radius~ : Double = 1.0,
  y_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
  a_rotation~ : Double = 0.0,
) -> Unit {
  let x0 = self.current_point.x
  let y0 = self.current_point.y
  self.absellipse(
    a_x=a_x + x0,
    a_y=a_y + y0,
    x_radius=x_radius,
    y_radius=y_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
    a_rotation=a_rotation,
  )
}

///| 绝对定位椭圆(r186 absellipse:已有曲线时先用线段把当前点接到椭圆
///| 起点(firstPoint≠currentPoint 时 lineTo),再 push EllipseCurve,
///| currentPoint 取椭圆末点)
pub fn Path::absellipse(
  self : Path,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  x_radius~ : Double = 1.0,
  y_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
  a_rotation~ : Double = 0.0,
) -> Unit {
  let curve = EllipseCurve::new(
    a_x=a_x,
    a_y=a_y,
    x_radius=x_radius,
    y_radius=y_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
    a_rotation=a_rotation,
  )
  if self.path.curves.length() > 0 {
    // if a previous curve is present, attempt to join(r186 注释同式)
    let first_point = curve.get_point(0.0)
    if !first_point.equals(self.current_point) {
      self.line_to(first_point.x, first_point.y)
    }
  }
  self.path.curves.push(Curve2Ref::Ellipse(curve))
  let last_point = curve.get_point(1.0)
  self.current_point = last_point
}

// ---------------------------------------------------------------------------
// CurvePath API 转发(r186 "Path extends CurvePath" 的等价公开面)
// ---------------------------------------------------------------------------

///| 子曲线段数组(r186 Path.curves,继承自 CurvePath)
pub fn Path::curves(self : Path) -> Array[Curve2Ref] {
  self.path.curves
}

///| 添加子曲线段(r186 add)
pub fn Path::add(self : Path, curve : Curve2Ref) -> Unit {
  self.path.add(curve)
}

///| 以线段闭合路径(r186 closePath)
pub fn Path::close_path(self : Path) -> Unit {
  self.path.close_path()
}

///| 各子曲线累积弧长表(r186 getCurveLengths)
pub fn Path::get_curve_lengths(self : Path) -> Array[Double] {
  self.path.get_curve_lengths()
}

///| 全路径总弧长(r186 getLength)
pub fn Path::get_length(self : Path) -> Double {
  self.path.get_length()
}

///| 全路径弧长定位插值点(r186 getPoint)
pub fn Path::get_point(self : Path, t : Double) -> @math3d.Vector2? {
  self.path.get_point(t)
}

///| 全路径弧长参数化采样(r186 getPointAt)
pub fn Path::get_point_at(self : Path, u : Double) -> @math3d.Vector2? {
  self.path.get_point_at(u)
}

///| 弧长参数化 u→t(r186 getUtoTmapping)
pub fn Path::get_uto_t_mapping(
  self : Path,
  u : Double,
  distance : Double?,
) -> Double {
  self.path.get_uto_t_mapping(u, distance)
}

///| 按 t 均匀分的累积弧长表(r186 getLengths)
pub fn Path::get_lengths(self : Path, divisions : Int) -> Array[Double] {
  self.path.get_lengths(divisions)
}

///| 逐段分辨率采样(r186 getPoints,默认 divisions=12 由调用方传入)
pub fn Path::get_points(
  self : Path,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  self.path.get_points(divisions)
}

///| 等距采样(r186 getSpacedPoints)
pub fn Path::get_spaced_points(
  self : Path,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  self.path.get_spaced_points(divisions)
}

///| 单位切向(r186 getTangent)
pub fn Path::get_tangent(self : Path, t : Double) -> @math3d.Vector2 {
  self.path.get_tangent(t)
}

///| 等距切向(r186 getTangentAt)
pub fn Path::get_tangent_at(self : Path, u : Double) -> @math3d.Vector2 {
  self.path.get_tangent_at(u)
}
