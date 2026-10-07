// three.js Box2 迁移:2D 轴对齐包围盒(min ≤ max),不可变风格(对照
// math3d/box3.mbt 同式)。裁剪记档(经 r186 Box2.js 源码逐法核):
// r186 Box2 公开面无 intersectsTriangle/unionDistanceTo/intersectsSphere/
// intersectsPlane 等面(Box3 的面板,Box2 实况只有 intersectsBox),
// 任务清单所列缺失项按 r186 实况不迁;set/copy/clone 在不可变风格下由
// 结构字面量复制承担,不单列(Box3/Sphere 同口径)。

///| 2D 轴对齐包围盒(min ≤ max;空盒 min=+∞、max=-∞)
pub(all) struct Box2 {
  min : Vector2
  max : Vector2
} derive(Debug)

pub extend Box2 with Debug::{to_repr}

///| 构造
pub fn Box2::new(min : Vector2, max : Vector2) -> Box2 {
  { min, max }
}

///| 空盒(min=+∞、max=-∞;three.js 构造默认)
pub fn Box2::empty() -> Box2 {
  {
    min: Vector2::new(1.0 / 0.0, 1.0 / 0.0),
    max: Vector2::new(-1.0 / 0.0, -1.0 / 0.0),
  }
}

///| 置为空盒(three.js makeEmpty;不可变风格下等价 Box2::empty)
pub fn Box2::make_empty() -> Box2 {
  Box2::empty()
}

///| 是否空盒(任一轴 max < min 即空;比体积判空更稳)
pub fn Box2::is_empty(self : Box2) -> Bool {
  self.max.x < self.min.x || self.max.y < self.min.y
}

///| 包住一组点(three.js setFromPoints;空数组得空盒)
pub fn Box2::set_from_points(points : Array[Vector2]) -> Box2 {
  let mut b = Box2::empty()
  for i in 0..<points.length() {
    b = b.expand_by_point(points[i])
  }
  b
}

///| 以中心与尺寸构造(min=center-size/2、max=center+size/2)
pub fn Box2::set_from_center_and_size(
  center : Vector2,
  size : Vector2,
) -> Box2 {
  let half_size = size.multiply_scalar(0.5)
  { min: center.sub(half_size), max: center.add(half_size) }
}

///| 中心点(空盒返回零向量)
pub fn Box2::get_center(self : Box2) -> Vector2 {
  if self.is_empty() {
    return Vector2::zero()
  }
  self.min.add(self.max).multiply_scalar(0.5)
}

///| 尺寸(空盒返回零向量)
pub fn Box2::get_size(self : Box2) -> Vector2 {
  if self.is_empty() {
    return Vector2::zero()
  }
  self.max.sub(self.min)
}

///| 扩展以包含一点(min/max 逐分量取小/取大)
pub fn Box2::expand_by_point(self : Box2, point : Vector2) -> Box2 {
  {
    min: Vector2::new(
      min_double(self.min.x, point.x),
      min_double(self.min.y, point.y),
    ),
    max: Vector2::new(
      max_double(self.max.x, point.x),
      max_double(self.max.y, point.y),
    ),
  }
}

///| 逐轴向外扩 v(宽各加 2*v.x、高各加 2*v.y)
pub fn Box2::expand_by_vector(self : Box2, vector : Vector2) -> Box2 {
  { min: self.min.sub(vector), max: self.max.add(vector) }
}

///| 各轴向外扩标量 s(负值收缩)
pub fn Box2::expand_by_scalar(self : Box2, scalar : Double) -> Box2 {
  {
    min: Vector2::new(self.min.x + -scalar, self.min.y + -scalar),
    max: Vector2::new(self.max.x + scalar, self.max.y + scalar),
  }
}

///| 是否包含点(含边界)
pub fn Box2::contains_point(self : Box2, point : Vector2) -> Bool {
  point.x >= self.min.x &&
  point.x <= self.max.x &&
  point.y >= self.min.y &&
  point.y <= self.max.y
}

///| 是否完整包含另一盒(相等也返回 true)
pub fn Box2::contains_box(self : Box2, box : Box2) -> Bool {
  self.min.x <= box.min.x &&
  box.max.x <= self.max.x &&
  self.min.y <= box.min.y &&
  box.max.y <= self.max.y
}

///| 点在盒上的比例坐标(各轴 (p-min)/(max-min);零尺寸轴除零,
///| three.js getParameter 同样不设防)
pub fn Box2::get_parameter(self : Box2, point : Vector2) -> Vector2 {
  Vector2::new(
    (point.x - self.min.x) / (self.max.x - self.min.x),
    (point.y - self.min.y) / (self.max.y - self.min.y),
  )
}

///| 与另一盒相交测试(四分割面排除;接触算相交)
pub fn Box2::intersects_box(self : Box2, box : Box2) -> Bool {
  box.max.x >= self.min.x &&
  box.min.x <= self.max.x &&
  box.max.y >= self.min.y &&
  box.min.y <= self.max.y
}

///| 把点夹进盒内(逐分量 Math.max(min, Math.min(max, x)))
pub fn Box2::clamp_point(self : Box2, point : Vector2) -> Vector2 {
  Vector2::new(
    max_double(self.min.x, min_double(self.max.x, point.x)),
    max_double(self.min.y, min_double(self.max.y, point.y)),
  )
}

///| 盒边到点的欧氏距离(点在盒内为 0)
pub fn Box2::distance_to_point(self : Box2, point : Vector2) -> Double {
  self.clamp_point(point).distance_to(point)
}

///| 与另一盒求交(无重叠则置为完全空盒,three.js 同式)
pub fn Box2::intersect(self : Box2, box : Box2) -> Box2 {
  let r : Box2 = {
    min: Vector2::new(
      max_double(self.min.x, box.min.x),
      max_double(self.min.y, box.min.y),
    ),
    max: Vector2::new(
      min_double(self.max.x, box.max.x),
      min_double(self.max.y, box.max.y),
    ),
  }
  if r.is_empty() {
    Box2::empty()
  } else {
    r
  }
}

///| 与另一盒求并
pub fn Box2::union(self : Box2, box : Box2) -> Box2 {
  {
    min: Vector2::new(
      min_double(self.min.x, box.min.x),
      min_double(self.min.y, box.min.y),
    ),
    max: Vector2::new(
      max_double(self.max.x, box.max.x),
      max_double(self.max.y, box.max.y),
    ),
  }
}

///| 平移
pub fn Box2::translate(self : Box2, offset : Vector2) -> Box2 {
  { min: self.min.add(offset), max: self.max.add(offset) }
}

///| 分量相等(精确)
pub fn Box2::equals(self : Box2, other : Box2) -> Bool {
  self.min.equals(other.min) && self.max.equals(other.max)
}
