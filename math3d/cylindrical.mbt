// three.js Cylindrical 迁移:柱坐标(radius/theta/y),不可变风格。
// r186 语义:theta 为绕 +Y 轴、x-z 平面内自 +Z 轴逆时针起算的方位角
// (atan2(x,z);注意不是自 +X 起算,与部分旧文献不同,以 r186 实况为准)。
// set/copy/clone 在不可变风格下由结构字面量复制承担,不单列(Box3/
// Euler 同口径);equals 为本批补充面(r186 无,按 Vector 系同式)。

///| 柱坐标(radius 距 x-z 平面原点的距离;theta 绕 +Y 自 +Z 起算方位角;
///| y 高度)
pub(all) struct Cylindrical {
  radius : Double
  theta : Double
  y : Double
} derive(Debug)

pub extend Cylindrical with Debug::{to_repr}

///| 构造(three.js 默认 radius=1、theta=0、y=0)
pub fn Cylindrical::new(
  radius : Double,
  theta : Double,
  y : Double,
) -> Cylindrical {
  { radius, theta, y }
}

///| 由直角坐标向量设置(three.js setFromVector3)
pub fn Cylindrical::set_from_vector3(v : Vector3) -> Cylindrical {
  Cylindrical::set_from_cartesian_coords(v.x, v.y, v.z)
}

///| 由直角坐标设置(three.js setFromCartesianCoords 同式:
///| radius=√(x²+z²)、theta=atan2(x,z)、y=y)
pub fn Cylindrical::set_from_cartesian_coords(
  x : Double,
  y : Double,
  z : Double,
) -> Cylindrical {
  {
    radius: (x * x + z * z).sqrt(),
    theta: @math.atan2(x, z),
    y,
  }
}

///| 分量相等(精确;r186 无此面,本批补)
pub fn Cylindrical::equals(self : Cylindrical, other : Cylindrical) -> Bool {
  self.radius == other.radius &&
  self.theta == other.theta &&
  self.y == other.y
}
