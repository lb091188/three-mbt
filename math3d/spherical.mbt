// three.js Spherical 迁移:球坐标(radius/phi/theta),不可变风格。
// phi 为距 +Y(上)轴的极角、theta 为绕 +Y 轴的方位角(atan2(x,z)),
// 均为弧度;set/copy/clone 在不可变风格下由结构字面量复制承担,不单列
// (Box3/Euler 同口径)。r186 公开面为 set/copy/makeSafe/setFromVector3/
// setFromCartesianCoords/clone;equals/to_string 为本批补充面(任务清单
// 列出;equals 按 Vector 系同式,to_string 供控件/相机调试日志)。

///| 球坐标(radius 距原点欧氏距离;phi 距 +Y 轴极角;theta 绕 +Y 轴方位角)
pub(all) struct Spherical {
  radius : Double
  phi : Double
  theta : Double
} derive(Debug)

pub extend Spherical with Debug::{to_repr}

///| 构造(three.js 默认 radius=1、phi=0、theta=0)
pub fn Spherical::new(
  radius : Double,
  phi : Double,
  theta : Double,
) -> Spherical {
  { radius, phi, theta }
}

///| 极角钳进 [0.000001, π-0.000001](three.js makeSafe 同式;
///| 避开两极奇异点的邻域)
pub fn Spherical::make_safe(self : Spherical) -> Spherical {
  {
    radius: self.radius,
    phi: MathUtils::clamp(self.phi, 0.000001, @math.PI - 0.000001),
    theta: self.theta,
  }
}

///| 由直角坐标向量设置(three.js setFromVector3)
pub fn Spherical::set_from_vector3(v : Vector3) -> Spherical {
  Spherical::set_from_cartesian_coords(v.x, v.y, v.z)
}

///| 由直角坐标设置(three.js setFromCartesianCoords 同式:
///| theta=atan2(x,z)、phi=acos(clamp(y/r,-1,1));零向量 phi=theta=0)
pub fn Spherical::set_from_cartesian_coords(
  x : Double,
  y : Double,
  z : Double,
) -> Spherical {
  let radius = (x * x + y * y + z * z).sqrt()
  if radius == 0.0 {
    { radius, phi: 0.0, theta: 0.0 }
  } else {
    {
      radius,
      theta: @math.atan2(x, z),
      phi: @math.acos(MathUtils::clamp(y / radius, -1.0, 1.0)),
    }
  }
}

///| 分量相等(精确;r186 无此面,本批补)
pub fn Spherical::equals(self : Spherical, other : Spherical) -> Bool {
  self.radius == other.radius &&
  self.phi == other.phi &&
  self.theta == other.theta
}

///| 调试输出(r186 无此面,本批补;控件/相机调试日志用)
pub fn Spherical::to_string(self : Spherical) -> String {
  "Spherical(radius: " +
  self.radius.to_string() +
  ", phi: " +
  self.phi.to_string() +
  ", theta: " +
  self.theta.to_string() +
  ")"
}
