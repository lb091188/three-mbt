// three.js r187dev src/extras/core/ShapePath.js(357 行)直译:子路径序列
// (moveTo/lineTo/quadraticCurveTo/bezierCurveTo/splineThru)→ toShapes
// 的三元组分离(外轮廓 outer / 孔洞 hole / 排除 exclude),用于字体与 SVG
// 轮廓解析。
//
// 区域归属用 winding number(区域计数):entry 按 absArea 降序处理,每个
// entry 从已处理的更小面积 entry 里找最近的容器并累加容器绕向,使最终
// winding 等于该 entry 内部点处的绕数;按 fill rule(nonzero 默认)判定
// 是否落在填充区内,跨边界不翻转 inside 的重叠子路径判 exclude 去重;
// 容器为 hole 的实体(孔中岛)成为新的顶层 outer。
//
// 【与 r15x 旧版 API 的差异记档】对照源码为 r187dev:toShapes() 无
// isCCW 形参(r15x 旧版 `toShapes( isCCW )` 按调用方给定绕向归一,该职责
// 已由 winding number 从实际带号面积推导取代);任务简报所列 is_ccw/
// absarc/absellipse/ellipse/arc 亦非本版 ShapePath 的 API(r187dev
// ShapePath 只有 moveTo/lineTo/quadraticCurveTo/bezierCurveTo/
// splineThru/toShapes;曲线构造仍请用 r186 语义的 Path/Shape)。
// 按直译纪律以对照源码为准,两种绕向的孔洞行为由测试覆盖(内部点绕数
// 对 CW/CCW 孔都判定为填充区)。
// 【裁剪记档】color(Color)/userData(style.fillRule 载体)未迁:toShapes
// 只用 userData.style.fillRule 决定 isInside,r187dev 默认 'nonzero',
// 未迁 userData 时恒 nonzero(上游对未知值的 warn 回退同此路径);
// userData 供 SVGLoader 挂样式,本批无消费方。
// 【null 语义记档】r186 currentPath 初始 null,未 moveTo 就 lineTo 会
// 抛 TypeError;这里 None 时构造方法为无操作(防御,记档)。

///| 子路径角色(r186 toShapes 内部 entry.role 的
///| 'outer'|'hole'|null(未分类)三态)
priv enum ShapePathRole {
  ///| 未分类(r186 role=null;容器已 exclude 时可达,等价按 'hole' 判)
  Unassigned
  ///| 外轮廓
  Outer
  ///| 孔洞
  Hole
}

///| ShapePath 子路径(r186 ShapePath)
pub(all) struct ShapePath {
  ///| 已生成的子路径(r186 subPaths)
  sub_paths : Array[Path]
  ///| 当前正在生成的子路径(r186 currentPath;null = 尚未 moveTo)
  mut current_path : Path?
} derive(Debug)

pub extend ShapePath with Debug::{to_repr}

///| 构造(r186 new ShapePath():subPaths=[]、currentPath=null)
pub fn ShapePath::new() -> ShapePath {
  { sub_paths: [], current_path: None }
}

///| 新建子路径并移动当前点(r186 moveTo)
pub fn ShapePath::move_to(self : ShapePath, x : Double, y : Double) -> Unit {
  let path = Path::new()
  self.sub_paths.push(path)
  self.current_path = Some(path)
  path.move_to(x, y)
}

///| 向当前子路径添加 LineCurve 段(r186 lineTo;未 moveTo 时为无操作)
pub fn ShapePath::line_to(self : ShapePath, x : Double, y : Double) -> Unit {
  match self.current_path {
    Some(p) => p.line_to(x, y)
    None => ()
  }
}

///| 向当前子路径添加 QuadraticBezierCurve 段(r186 quadraticCurveTo)
pub fn ShapePath::quadratic_curve_to(
  self : ShapePath,
  a_cpx : Double,
  a_cpy : Double,
  a_x : Double,
  a_y : Double,
) -> Unit {
  match self.current_path {
    Some(p) => p.quadratic_curve_to(a_cpx, a_cpy, a_x, a_y)
    None => ()
  }
}

///| 向当前子路径添加 CubicBezierCurve 段(r186 bezierCurveTo)
pub fn ShapePath::bezier_curve_to(
  self : ShapePath,
  a_cp1x : Double,
  a_cp1y : Double,
  a_cp2x : Double,
  a_cp2y : Double,
  a_x : Double,
  a_y : Double,
) -> Unit {
  match self.current_path {
    Some(p) => p.bezier_curve_to(a_cp1x, a_cp1y, a_cp2x, a_cp2y, a_x, a_y)
    None => ()
  }
}

///| 向当前子路径添加 SplineCurve 段(r186 splineThru)
pub fn ShapePath::spline_thru(
  self : ShapePath,
  pts : Array[@math3d.Vector2],
) -> Unit {
  match self.current_path {
    Some(p) => p.spline_thru(pts)
    None => ()
  }
}

///| 子路径转形状数组(r186 toShapes:见文件头三元组分离逻辑)
pub fn ShapePath::to_shapes(self : ShapePath) -> Array[Shape] {
  // --- 1. 构建 entry(可用子路径:点数 ≥3 且带号面积 ≠0) ---
  let entries : Array[ShapePathEntry] = []
  for sub_path in self.sub_paths {
    // r186 subPath.getPoints():Path.getPoints() 默认 divisions=12
    let points = sub_path.get_points(12)
    if points.length() < 3 {
      continue
    }
    let area = area(points)
    if area == 0.0 {
      continue
    }
    let bounding_box = @math3d.Box2::set_from_points(points)
    entries.push({
      sub_path,
      points,
      bounding_box,
      interior_point: get_interior_point(points, bounding_box),
      abs_area: area.abs(),
      winding: if area < 0.0 { -1 } else { 1 },
      container: None,
      exclude: false,
      role: Unassigned,
    })
  }
  // --- 2. 按 absArea 降序(面积大者在前;插入排序严格小于才换位 → 稳定,
  //         r186 entries.sort( ( a, b ) => b.absArea - a.absArea )
  //         ES2019 起稳定的顺序一致) ---
  let order = sort_entry_indices(entries)
  // --- 3. winding 累加 + fill rule 排除判定(r186 同序两轮) ---
  // isInside:nonezero → w !== 0(r187dev 默认 fillRule;userData 未迁)
  for pos in 0..<order.length() {
    let i = order[pos]
    let mut container_winding = 0
    let mut jn = pos - 1
    while jn >= 0 {
      let j = order[jn]
      let candidate = entries[j]
      let mut hit = true
      if !candidate.bounding_box.contains_box(entries[i].bounding_box) {
        hit = false
      }
      if hit && !point_in_polygon(entries[i].interior_point, candidate.points) {
        hit = false
      }
      if hit {
        // 容器已排除时沿其容器链上溯(r186 三元表达式同式)
        entries[i].container = if candidate.exclude {
          candidate.container
        } else {
          Some(j)
        }
        container_winding = candidate.winding
        entries[i].winding = entries[i].winding + container_winding
        break
      }
      jn -= 1
    }
    if is_inside_nonzero(entries[i].winding) == is_inside_nonzero(container_winding) {
      entries[i].exclude = true
    }
  }
  // --- 4. 角色分类(容器为 hole 的实体成为新顶层 outer) ---
  for pos in 0..<order.length() {
    let i = order[pos]
    if entries[i].exclude {
      continue
    }
    entries[i].role = match entries[i].container {
      None => Outer
      Some(j) =>
        if role_is_hole(entries[j].role) {
          Outer
        } else {
          Hole
        }
    }
  }
  // --- 5. 先建 outer 的 Shape,再把 hole 挂到其容器的 Shape.holes ---
  let shapes : Array[Shape] = []
  let shape_of : Array[Int] = Array::make(entries.length(), -1)
  for pos in 0..<order.length() {
    let i = order[pos]
    let e = entries[i]
    if e.exclude || !role_is_outer(e.role) {
      continue
    }
    shapes.push(Shape::from_curves(e.sub_path.curves()))
    shape_of[i] = shapes.length() - 1
  }
  for pos in 0..<order.length() {
    let i = order[pos]
    let e = entries[i]
    if e.exclude || !role_is_hole(e.role) {
      continue
    }
    // r186 shapeByEntry.get( entry.container );容器不在 outer 集合时跳过
    match e.container {
      None => ()
      Some(j) => {
        let si = shape_of[j]
        if si >= 0 {
          shapes[si].holes.push(Path::from_curves(e.sub_path.curves()))
        }
      }
    }
  }
  shapes
}

///| toShapes 的 entry(r186 toShapes 内的匿名 entry 对象;
///| container 存 entries 下标代替 JS 引用)
priv struct ShapePathEntry {
  ///| 子路径(r186 subPath)
  sub_path : Path
  ///| 子路径采样点(r186 points)
  points : Array[@math3d.Vector2]
  ///| 采样点包围盒(r186 boundingBox)
  bounding_box : @math3d.Box2
  ///| 保证严格在多边形内部的点(r186 interiorPoint)
  interior_point : @math3d.Vector2
  ///| 带号面积绝对值(r186 absArea)
  abs_area : Double
  ///| 该 entry 内部点处的绕向累加值(r186 winding,初值 ±1)
  mut winding : Int
  ///| 最近容器 entry 下标(r186 container;None = 无容器)
  mut container : Int?
  ///| 是否为冗余重叠(r186 exclude)
  mut exclude : Bool
  ///| 角色(外轮廓/孔洞/未分类)
  mut role : ShapePathRole
}

///| role 是否为 hole
fn role_is_hole(r : ShapePathRole) -> Bool {
  match r {
    Hole => true
    _ => false
  }
}

///| role 是否为 outer
fn role_is_outer(r : ShapePathRole) -> Bool {
  match r {
    Outer => true
    _ => false
  }
}

///| nonzero 填充规则的 inside 判定(r186 `w => w !== 0`)
fn is_inside_nonzero(w : Int) -> Bool {
  w != 0
}

///| 射线奇偶法点在多边形内判定(r186 pointInPolygon:even-odd
///| ray-casting,只对简单多边形有效 —— r186 注释同式)
fn point_in_polygon(
  p : @math3d.Vector2,
  polygon : Array[@math3d.Vector2],
) -> Bool {
  let mut inside = false
  let n = polygon.length()
  let mut i = 0
  let mut j = n - 1
  while i < n {
    let a = polygon[i]
    let b = polygon[j]
    if (a.y > p.y) != (b.y > p.y) &&
      p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x {
      inside = !inside
    }
    j = i
    i += 1
  }
  inside
}

///| 取严格位于多边形内部的点(r186 getInteriorPoint:先试包围盒中心,
///| 不在内部则取中心高度上首两个排序交点的中点;半开跨越规则每个顶点
///| 只计一次并跳过水平边。paper.js Path#getInteriorPoint 的移植)
fn get_interior_point(
  polygon : Array[@math3d.Vector2],
  bounding_box : @math3d.Box2,
) -> @math3d.Vector2 {
  let mut point = bounding_box.get_center()
  if point_in_polygon(point, polygon) {
    return point
  }
  let y = point.y
  let intercepts : Array[Double] = []
  let n = polygon.length()
  for i in 0..<n {
    let a = polygon[i]
    let b = polygon[(i + 1) % n]
    if (a.y > y) != (b.y > y) {
      intercepts.push(a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
    }
  }
  if intercepts.length() > 1 {
    sort_asc(intercepts)
    point = @math3d.Vector2::new((intercepts[0] + intercepts[1]) / 2.0, y)
  }
  point
}

///| entry 下标按 absArea 降序(r186 entries.sort( b.absArea - a.absArea ),
///| 面积大者在前:任何可能容纳 entries[i] 的子路径已先行处理);
///| 严格小于才换位的插入排序 → 与 JS ES2019 稳定排序同序
fn sort_entry_indices(entries : Array[ShapePathEntry]) -> Array[Int] {
  let order : Array[Int] = []
  for i in 0..<entries.length() {
    order.push(i)
  }
  let n = order.length()
  for i in 1..<n {
    let key = order[i]
    let key_area = entries[key].abs_area
    let mut j = i - 1
    while j >= 0 && entries[order[j]].abs_area < key_area {
      order[j + 1] = order[j]
      j -= 1
    }
    order[j + 1] = key
  }
  order
}

///| 升序插入排序(r186 intercepts.sort( ( a, b ) => a - b );交点个数少,
///| 插入排序即精确有序)
fn sort_asc(values : Array[Double]) -> Unit {
  let n = values.length()
  for i in 1..<n {
    let key = values[i]
    let mut j = i - 1
    while j >= 0 && values[j] > key {
      values[j + 1] = values[j]
      j -= 1
    }
    values[j + 1] = key
  }
}
