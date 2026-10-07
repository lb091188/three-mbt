// three.js r186 src/extras/core/Shape.js(166 行)直译:2D 形状 = Path +
// holes(孔洞轮廓),extractPoints 按 curveSegments 采样外轮廓与各孔,
// getPointsHoles 只采孔。ShapeGeometry/ExtrudeGeometry 的输入形态。
//
// 【继承取舍记档】Shape 在 r186 extends Path;MoonBit 无继承,本 struct
// 持有一个 Path(字段 path)并转发其构造 API 面(moveTo/lineTo/
// bezierCurveTo/quadraticCurveTo/splineThru/arc/absarc/ellipse/
// absellipse/getPoints…),holes 为 Path 数组。
// 【裁剪记档】r186 Shape 的 uuid/toJSON/fromJSON/copy 序列化面不在本批
// 范围(未迁 ShapeGeometry.toJSON 的 uuid 索引,故不引入 uuid 字段)。
// 【链式 API 取舍记档】r186 构造方法返回 this;这里为 Unit 副作用(见
// path.mbt 记档)。
// 【API 增补记档】extract_all_points 为 r186 ShapeGeometry/ExtrudeGeometry
// 内部"外轮廓 + 孔串接成单一点列"步骤的显式化(等价
// ShapeGeometry.addShape 里 shapeVertices.concat(shapeHole) 的循环),
// 上游未单列此方法,这里补一个便利面。

///| 形状轮廓采样结果(r186 Shape.extractPoints 返回的 {shape, holes})
pub(all) struct ShapePoints {
  ///| 外轮廓采样点(r186 shape)
  shape : Array[@math3d.Vector2]
  ///| 各孔采样点(r186 holes)
  holes : Array[Array[@math3d.Vector2]]
} derive(Debug)

pub extend ShapePoints with Debug::{to_repr}

///| 2D 形状(r186 Shape)
pub(all) struct Shape {
  ///| 外轮廓路径(r186 Shape 的 Path 部分)
  path : Path
  ///| 孔洞轮廓数组(r186 holes;孔洞绕向须与外轮廓相反)
  holes : Array[Path]
} derive(Debug)

pub extend Shape with Debug::{to_repr}

///| 构造空形状(r186 new Shape():currentPoint=(0,0)、holes=[])
pub fn Shape::new() -> Shape {
  { path: Path::new(), holes: [] }
}

///| 从点列构造(r186 new Shape(points):setFromPoints 逐段 lineTo)
pub fn Shape::from_points(
  points : Array[@math3d.Vector2],
) -> Shape {
  { path: Path::from_points(points), holes: [] }
}

///| 从既有曲线段数组构造形状(r186 ShapePath.toShapes 的
///| `shape.curves = entry.subPath.curves` 迁移语义:曲线数组按引用转入)
pub fn Shape::from_curves(curves : Array[Curve2Ref]) -> Shape {
  { path: Path::from_curves(curves), holes: [] }
}

///| 子曲线段数组(r186 Shape.curves,继承自 Path)
pub fn Shape::curves(self : Shape) -> Array[Curve2Ref] {
  self.path.curves()
}

// ---------------------------------------------------------------------------
// Path 构造 API 转发(r186 "Shape extends Path" 的等价公开面)
// ---------------------------------------------------------------------------

///| 从点列生成路径(r186 setFromPoints)
pub fn Shape::set_from_points(
  self : Shape,
  points : Array[@math3d.Vector2],
) -> Unit {
  self.path.set_from_points(points)
}

///| 移动当前点(r186 moveTo)
pub fn Shape::move_to(self : Shape, x : Double, y : Double) -> Unit {
  self.path.move_to(x, y)
}

///| 添加 LineCurve 段(r186 lineTo)
pub fn Shape::line_to(self : Shape, x : Double, y : Double) -> Unit {
  self.path.line_to(x, y)
}

///| 添加 QuadraticBezierCurve 段(r186 quadraticCurveTo)
pub fn Shape::quadratic_curve_to(
  self : Shape,
  a_cpx : Double,
  a_cpy : Double,
  a_x : Double,
  a_y : Double,
) -> Unit {
  self.path.quadratic_curve_to(a_cpx, a_cpy, a_x, a_y)
}

///| 添加 CubicBezierCurve 段(r186 bezierCurveTo)
pub fn Shape::bezier_curve_to(
  self : Shape,
  a_cp1x : Double,
  a_cp1y : Double,
  a_cp2x : Double,
  a_cp2y : Double,
  a_x : Double,
  a_y : Double,
) -> Unit {
  self.path.bezier_curve_to(a_cp1x, a_cp1y, a_cp2x, a_cp2y, a_x, a_y)
}

///| 添加 SplineCurve 段(r186 splineThru)
pub fn Shape::spline_thru(
  self : Shape,
  pts : Array[@math3d.Vector2],
) -> Unit {
  self.path.spline_thru(pts)
}

///| 相对当前点添加圆弧(r186 arc)
pub fn Shape::arc(
  self : Shape,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  a_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
) -> Unit {
  self.path.arc(
    a_x=a_x,
    a_y=a_y,
    a_radius=a_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
  )
}

///| 绝对定位圆弧(r186 absarc)
pub fn Shape::absarc(
  self : Shape,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  a_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
) -> Unit {
  self.path.absarc(
    a_x=a_x,
    a_y=a_y,
    a_radius=a_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
  )
}

///| 相对当前点添加椭圆(r186 ellipse)
pub fn Shape::ellipse(
  self : Shape,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  x_radius~ : Double = 1.0,
  y_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
  a_rotation~ : Double = 0.0,
) -> Unit {
  self.path.ellipse(
    a_x=a_x,
    a_y=a_y,
    x_radius=x_radius,
    y_radius=y_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
    a_rotation=a_rotation,
  )
}

///| 绝对定位椭圆(r186 absellipse)
pub fn Shape::absellipse(
  self : Shape,
  a_x~ : Double = 0.0,
  a_y~ : Double = 0.0,
  x_radius~ : Double = 1.0,
  y_radius~ : Double = 1.0,
  a_start_angle~ : Double = 0.0,
  a_end_angle~ : Double = 6.283185307179586,
  a_clockwise~ : Bool = false,
  a_rotation~ : Double = 0.0,
) -> Unit {
  self.path.absellipse(
    a_x=a_x,
    a_y=a_y,
    x_radius=x_radius,
    y_radius=y_radius,
    a_start_angle=a_start_angle,
    a_end_angle=a_end_angle,
    a_clockwise=a_clockwise,
    a_rotation=a_rotation,
  )
}

// ---------------------------------------------------------------------------
// 轮廓采样(ShapeGeometry/ExtrudeGeometry 消费)
// ---------------------------------------------------------------------------

///| 外轮廓采样点(r186 getPoints,默认 divisions=12 由调用方传入)
pub fn Shape::get_points(
  self : Shape,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  self.path.get_points(divisions)
}

///| 各孔采样点(r186 getPointsHoles:holes[i].getPoints(divisions))
pub fn Shape::get_points_holes(
  self : Shape,
  divisions : Int,
) -> Array[Array[@math3d.Vector2]] {
  let holes_pts : Array[Array[@math3d.Vector2]] = []
  for i in 0..<self.holes.length() {
    holes_pts.push(self.holes[i].get_points(divisions))
  }
  holes_pts
}

///| 外轮廓与孔的轮廓采样(r186 extractPoints:{shape, holes})
pub fn Shape::extract_points(self : Shape, divisions : Int) -> ShapePoints {
  {
    shape: self.get_points(divisions),
    holes: self.get_points_holes(divisions),
  }
}

///| 外轮廓 + 各孔串接成单一点列(r186 ShapeGeometry/ExtrudeGeometry
///| 内部"join vertices of inner and outer paths to a single array"步骤;
///| 外轮廓在前,孔按声明序追加,见 shape.mbt 文件头 API 增补记档)
pub fn Shape::extract_all_points(
  self : Shape,
  divisions : Int,
) -> Array[Array[@math3d.Vector2]] {
  let contours : Array[Array[@math3d.Vector2]] = [self.get_points(divisions)]
  for hole_pts in self.get_points_holes(divisions) {
    contours.push(hole_pts)
  }
  contours
}
