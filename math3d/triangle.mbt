// three.js Triangle 迁移:空间三角形(法线/重心坐标/面积),不可变风格。
// 静态形式与 three.js Triangle 静态方法同名同式(getNormal/getBarycoord/
// containsPoint/isFrontFacing),供 Raycaster 的 face 求值与几何工具复用;
// instance 便捷方法取不与静态重名的语义名(get_area/get_midpoint/get_plane)。

///| 空间三角形(三顶点按绕序;a→b→c 逆时针时法线朝观察者)
pub(all) struct Triangle {
  a : Vector3
  b : Vector3
  c : Vector3
} derive(Debug)

pub extend Triangle with Debug::{to_repr}

///| 构造
pub fn Triangle::new(a : Vector3, b : Vector3, c : Vector3) -> Triangle {
  { a, b, c }
}

///| 从点数组与三下标构造(three.js setFromPointsAndIndices)
pub fn Triangle::from_points_and_indices(
  points : Array[Vector3],
  i0 : Int,
  i1 : Int,
  i2 : Int,
) -> Triangle {
  { a: points[i0], b: points[i1], c: points[i2] }
}

///| 三角形法线((c-b)×(a-b) 归一;退化三角形(共线/重合)返回零向量,
///| three.js Triangle.getNormal 同式)
pub fn Triangle::get_normal(a : Vector3, b : Vector3, c : Vector3) -> Vector3 {
  let target = c.sub(b)
  let v0 = a.sub(b)
  let n = target.cross(v0)
  let len2 = n.length2()
  if len2 > 0.0 {
    n.multiply_scalar(1.0 / len2.sqrt())
  } else {
    Vector3::zero()
  }
}

///| 点的重心坐标(返回对 a/b/c 三顶点的权重 (wa,wb,wc),和恒为 1;
///| 退化三角形返回 None,three.js Triangle.getBarycoord 同式)
pub fn Triangle::get_barycoord(
  point : Vector3,
  a : Vector3,
  b : Vector3,
  c : Vector3,
) -> Vector3? {
  let v0 = c.sub(a)
  let v1 = b.sub(a)
  let v2 = point.sub(a)
  let dot00 = v0.dot(v0)
  let dot01 = v0.dot(v1)
  let dot02 = v0.dot(v2)
  let dot11 = v1.dot(v1)
  let dot12 = v1.dot(v2)
  let denom = dot00 * dot11 - dot01 * dot01
  // 共线或奇异三角形
  if denom == 0.0 {
    return None
  }
  let inv_denom = 1.0 / denom
  let u = (dot11 * dot02 - dot01 * dot12) * inv_denom
  let v = (dot00 * dot12 - dot01 * dot02) * inv_denom
  // 重心坐标恒和为 1:(1-u-v, v, u) = (wa, wb, wc)
  Some(Vector3::new(1.0 - u - v, v, u))
}

///| 点投影到三角形平面后是否落在三角形内(含边界;退化三角形不含任何点,
///| three.js Triangle.containsPoint 同式)
pub fn Triangle::contains_point(
  point : Vector3,
  a : Vector3,
  b : Vector3,
  c : Vector3,
) -> Bool {
  match Triangle::get_barycoord(point, a, b, c) {
    // (wa, wb, wc) 中 wa>=0、wb>=0、wa+wb<=1 即 wc>=0:三点权重全非负
    Some(bc) => bc.x >= 0.0 && bc.y >= 0.0 && (bc.x + bc.y) <= 1.0
    None => false
  }
}

///| 三角形是否朝向 direction(单位方向向量;严格正面判定:叉积点积 < 0,
///| three.js Triangle.isFrontFacing 同式)
pub fn Triangle::is_front_facing(
  a : Vector3,
  b : Vector3,
  c : Vector3,
  direction : Vector3,
) -> Bool {
  let v0 = c.sub(b)
  let v1 = a.sub(b)
  // 严格正面
  v0.cross(v1).dot(direction) < 0.0
}

///| 面积(three.js Triangle.getArea 同式)
pub fn Triangle::get_area(self : Triangle) -> Double {
  self.c.sub(self.b).cross(self.a.sub(self.b)).length() * 0.5
}

///| 三顶点中点(three.js Triangle.getMidpoint 同式)
pub fn Triangle::get_midpoint(self : Triangle) -> Vector3 {
  self.a.add(self.b).add(self.c).multiply_scalar(1.0 / 3.0)
}

///| 三角形所在平面(three.js Triangle.getPlane → setFromCoplanarPoints 同式;
///| 共线三点得退化平面,与 three.js 行为一致)
pub fn Triangle::get_plane(self : Triangle) -> Plane {
  Plane::set_from_coplanar_points(self.a, self.b, self.c)
}

///| 分量相等(精确)
pub fn Triangle::equals(self : Triangle, other : Triangle) -> Bool {
  self.a.equals(other.a) && self.b.equals(other.b) && self.c.equals(other.c)
}
