// three.js r186 src/extras/core/CurvePath.js(297 行)直译:Curve 子类 ——
// 2D 曲线段(LineCurve/Bezier/Ellipse/Arc/Spline)的有序集合,保留 Curve
// 的 API 面(getPoint 按全路径弧长定位子曲线、getCurveLengths 累积表、
// getPoints 逐段分辨率采样、getSpacedPoints 等距采样)。
// 本类是 Path/Shape 的基座(ShapePath.toShapes 亦消费其 curves)。
//
// 【继承取舍记档】MoonBit 无继承:曲线算法以本 struct 落地,Path/Shape
// 以持有一个 CurvePath 组合表达"extends"(转发方法见 path.mbt/shape.mbt)。
// 【异构集合取舍记档】MoonBit trait 不能作类型(trait object 不支持),
// `Array[Curve2]` 无法表达;以封闭枚举 Curve2Ref 承载六种既有 2D 曲线
// 并整体 impl Curve2(逐 variant 转发),新曲线类型进枚举即可入路径
// (与 r186 "任何 Curve 子类都能 add" 的开放世界相比是收敳,记档)。
// 【null 语义记档】r186 getPoint 在 t 越界/空路径时返回 null,这里以
// Option 承载;getPoints/getSpacedPoints/getTangent 遇 null 点按退化
// 语义处理(跳过/沿用上一点/原点),记档。
// 【链式 API 取舍记档】r186 add/closePath/moveTo/lineTo… 返回 this 供
// 链式调用;MoonBit struct 为值语义,返回副本易生歧义,统一改为 Unit 副作用
// (Array 字段为引用,副作用对调用方可见)。

///| 任意 2D 曲线段(r186 "任何 Curve<Vector2> 子类" 的封闭承载:
///| MoonBit trait object 不支持,异构曲线集合以本枚举 + 整体 impl
///| Curve2 表达,各 variant 仅转发被包裹曲线的 trait 方法)
pub(all) enum Curve2Ref {
  ///| LineCurve
  Line(LineCurve)
  ///| QuadraticBezierCurve
  QuadraticBezier(QuadraticBezierCurve)
  ///| CubicBezierCurve
  CubicBezier(CubicBezierCurve)
  ///| EllipseCurve(absellipse/absarc 生成)
  Ellipse(EllipseCurve)
  ///| ArcCurve
  Arc(ArcCurve)
  ///| SplineCurve
  Spline(SplineCurve)
} derive(Debug)

pub extend Curve2Ref with Debug::{to_repr}

pub impl Curve2 for Curve2Ref with fn get_point(
  self,
  t : Double,
) -> @math3d.Vector2 {
  match self {
    Line(c) => c.get_point(t)
    QuadraticBezier(c) => c.get_point(t)
    CubicBezier(c) => c.get_point(t)
    Ellipse(c) => c.get_point(t)
    Arc(c) => c.get_point(t)
    Spline(c) => c.get_point(t)
  }
}

///| 分辨率覆写随 concrete 曲线走(r186 三元组 isEllipseCurve/
///| (isLineCurve||isLineCurve3)/isSplineCurve 分支的等价分发)
pub impl Curve2 for Curve2Ref with fn get_points_resolution(
  self,
  divisions : Int,
) -> Int {
  match self {
    Line(_) => 1
    QuadraticBezier(c) => c.get_points_resolution(divisions)
    CubicBezier(c) => c.get_points_resolution(divisions)
    Ellipse(c) => c.get_points_resolution(divisions)
    Arc(c) => c.get_points_resolution(divisions)
    Spline(c) => c.get_points_resolution(divisions)
  }
}

pub extend Curve2Ref with Curve2::{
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

///| 曲线路径(r186 CurvePath)
pub(all) struct CurvePath {
  ///| 子曲线段数组(r186 curves)
  curves : Array[Curve2Ref]
  ///| 是否自动以线段闭合(r186 autoClose,默认 false;公开可变字段,
  ///| 调用方可按需置位,get_points/get_spaced_points 消费)
  mut auto_close : Bool
} derive(Debug)

pub extend CurvePath with Debug::{to_repr}

///| 构造空曲线路径(r186 new CurvePath():curves=[]、autoClose=false)
pub fn CurvePath::new() -> CurvePath {
  { curves: [], auto_close: false }
}

///| 从已有子曲线段数组构造(r186 `new CurvePath()` 后逐 push 的等价;
///| ShapePath.toShapes 迁移 subPath.curves 用)
pub fn CurvePath::from_curves(curves : Array[Curve2Ref]) -> CurvePath {
  { curves, auto_close: false }
}

///| 添加子曲线段(r186 add)
pub fn CurvePath::add(self : CurvePath, curve : Curve2Ref) -> Unit {
  self.curves.push(curve)
}

///| 以线段闭合路径(r186 closePath:首点与末点不重合时补一条
///| LineCurve(末点→首点);空路径为无操作 —— r186 会越界抛错,这里防御)
pub fn CurvePath::close_path(self : CurvePath) -> Unit {
  if self.curves.length() == 0 {
    return
  }
  let start_point = self.curves[0].get_point(0.0)
  let end_point = self.curves[self.curves.length() - 1].get_point(1.0)
  if !start_point.equals(end_point) {
    self.curves.push(Curve2Ref::Line(LineCurve::new(end_point, start_point)))
  }
}

///| 各子曲线累积弧长表(r186 getCurveLengths:逐段 getLength 累加;
///| 每段 getLength 走 200 段弦长近似,见 extras/curve.mbt 弧长缓存取舍)
pub fn CurvePath::get_curve_lengths(self : CurvePath) -> Array[Double] {
  let lengths : Array[Double] = []
  let mut sums = 0.0
  for curve in self.curves {
    sums += curve.get_length()
    lengths.push(sums)
  }
  lengths
}

///| 全路径总弧长(r186 getLength = getCurveLengths 末元素;
///| 空路径退化为 0 —— r186 为 undefined,这里不造 NaN)
pub fn CurvePath::get_length(self : CurvePath) -> Double {
  let lengths = self.get_curve_lengths()
  if lengths.length() == 0 {
    0.0
  } else {
    lengths[lengths.length() - 1]
  }
}

///| 全路径弧长定位的插值点(r186 CurvePath.getPoint):
///| 1. d = t × 总弧长;2. 在累积弧长表上找首个 ≥ d 的子曲线;
///| 3. 由 diff 与段长折算子曲线局部 u;4. 子曲线 getPointAt(u)。
///| 返回 None = r186 的 null(t 越界或空路径)
pub fn CurvePath::get_point(
  self : CurvePath,
  t : Double,
) -> @math3d.Vector2? {
  let d = t * self.get_length()
  let curve_lengths = self.get_curve_lengths()
  let mut i = 0
  while i < curve_lengths.length() {
    if curve_lengths[i] >= d {
      let diff = curve_lengths[i] - d
      let curve = self.curves[i]
      let segment_length = curve.get_length()
      let u = if segment_length == 0.0 {
        0.0
      } else {
        1.0 - diff / segment_length
      }
      return Some(curve.get_point_at(u))
    }
    i += 1
  }
  None
}

///| 全路径弧长参数化采样(r186 getPointAt:u→t 映射后 get_point)
pub fn CurvePath::get_point_at(
  self : CurvePath,
  u : Double,
) -> @math3d.Vector2? {
  let t = self.get_uto_t_mapping(u, None)
  self.get_point(t)
}

///| 弧长参数化 u→t(r186 getUtoTmapping:弧长表由 Curve.getLengths
///| 全文路径采样得到;distance 语义同 Curve,见 curve.mbt)
pub fn CurvePath::get_uto_t_mapping(
  self : CurvePath,
  u : Double,
  distance : Double?,
) -> Double {
  uto_t_mapping(self.get_lengths(ARC_LENGTH_DIVISIONS), u, distance)
}

///| 按 t 均匀分的累积弧长表(r186 Curve.getLengths:对 get_point 采样
///| divisions+1 个点逐段弦长累加;不可变风格无缓存,见 curve.mbt 记档)
pub fn CurvePath::get_lengths(
  self : CurvePath,
  divisions : Int,
) -> Array[Double] {
  let cache : Array[Double] = [0.0]
  // get_point(t) 越界返 None 时退化(r186 会抛 TypeError)
  let mut last = match self.get_point(0.0) {
    Some(p) => p
    None => @math3d.Vector2::zero()
  }
  let mut sum = 0.0
  for p in 1..=divisions {
    let current = match self.get_point(p.to_double() / divisions.to_double()) {
      Some(q) => q
      None => last
    }
    sum += current.distance_to(last)
    cache.push(sum)
    last = current
  }
  cache
}

///| 逐段分辨率采样(r186 CurvePath.getPoints):
///| 每段按其类型取分辨率(椭圆 divisions×2、直线 1、样条 divisions×点数、
///| 其余 divisions,见 Curve2.get_points_resolution),跨段去连续重复点
///| (r186 `last.equals( point )` 同式);autoClose 时末点≠首点则补首点
pub fn CurvePath::get_points(
  self : CurvePath,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  let points : Array[@math3d.Vector2] = []
  let mut last : @math3d.Vector2? = None
  for curve in self.curves {
    let pts = curve.get_points(curve.get_points_resolution(divisions))
    for point in pts {
      // ensures no consecutive points are duplicates(r186 注释同式):
      // 贪心去重而非跳过后继续,保持与 JS for-in + continue 等价
      let dup = match last {
        Some(l) => l.equals(point)
        None => false
      }
      if !dup {
        points.push(point)
        last = Some(point)
      }
    }
  }
  if self.auto_close &&
    points.length() > 1 &&
    !points[points.length() - 1].equals(points[0]) {
    points.push(points[0])
  }
  points
}

///| 等距采样(r186 CurvePath.getSpacedPoints 覆写:全文路径 getPoint 按
///| i/divisions 取,不走逐段;autoClose 时补首点)
pub fn CurvePath::get_spaced_points(
  self : CurvePath,
  divisions : Int,
) -> Array[@math3d.Vector2] {
  let points : Array[@math3d.Vector2] = []
  for i in 0..=divisions {
    match self.get_point(i.to_double() / divisions.to_double()) {
      Some(p) => points.push(p)
      None => ()
    }
  }
  if self.auto_close && points.length() > 0 {
    points.push(points[0])
  }
  points
}

///| 单位切向(r186 Curve.getTangent:±0.0001 差分近似,封端后归一)
pub fn CurvePath::get_tangent(self : CurvePath, t : Double) -> @math3d.Vector2 {
  let delta = 0.0001
  let mut t1 = t - delta
  let mut t2 = t + delta
  if t1 < 0.0 {
    t1 = 0.0
  }
  if t2 > 1.0 {
    t2 = 1.0
  }
  let pt1 = match self.get_point(t1) {
    Some(p) => p
    None => @math3d.Vector2::zero()
  }
  let pt2 = match self.get_point(t2) {
    Some(p) => p
    None => @math3d.Vector2::zero()
  }
  pt2.sub(pt1).normalize()
}

///| 等距切向(r186 Curve.getTangentAt:u→t 映射后 get_tangent)
pub fn CurvePath::get_tangent_at(self : CurvePath, u : Double) -> @math3d.Vector2 {
  let t = self.get_uto_t_mapping(u, None)
  self.get_tangent(t)
}
