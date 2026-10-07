// three.js Line3 迁移:3D 解析线段(起点/终点),不可变风格(对照
// math3d/ray.mbt 同式)。裁剪记档(经 r186 Line3.js 源码逐法核):
// 任务清单所列 intersectSphere/applyQuaternion 在 r186 Line3 公开面
// 不存在,不迁 —— 线段对球的命中/未命中以 closest_point_to_point
// (到球心的最近点距离 ≤ 半径)组合即可覆盖,测试内有示范;
// set/copy/clone 由不可变结构字面量复制承担,不单列(Box3/Ray 同口径);
// distanceSqToLine3 的可选出参 c1/c2 拆为 _with_points 变体
// (Ray::distance_sq_to_segment 同口径)。

///| 3D 解析线段(start 起点、end 终点)
pub(all) struct Line3 {
  start : Vector3
  end : Vector3
} derive(Debug)

pub extend Line3 with Debug::{to_repr}

///| 构造(three.js 默认两端 (0,0,0))
pub fn Line3::new(start : Vector3, end : Vector3) -> Line3 {
  { start, end }
}

///| 线段中心 ((start+end)/2)
pub fn Line3::get_center(self : Line3) -> Vector3 {
  self.start.add(self.end).multiply_scalar(0.5)
}

///| 增量向量(end-start)
pub fn Line3::delta(self : Line3) -> Vector3 {
  self.end.sub(self.start)
}

///| 起终点欧氏距离平方
pub fn Line3::distance_sq(self : Line3) -> Double {
  self.start.distance_to_squared(self.end)
}

///| 起终点欧氏距离
pub fn Line3::distance(self : Line3) -> Double {
  self.start.distance_to(self.end)
}

///| 线上参数点(start+t*(end-start);t 不钳 [0,1])
pub fn Line3::at(self : Line3, t : Double) -> Vector3 {
  self.delta().multiply_scalar(t).add(self.start)
}

///| 点到线段最近点的参数(closestPointToPointParameter 同式;
///| 退化线段(start==end)返回 0)
pub fn Line3::closest_point_to_point_parameter(
  self : Line3,
  point : Vector3,
  clamp_to_line : Bool,
) -> Double {
  let start_p = point.sub(self.start)
  let start_end = self.end.sub(self.start)
  let start_end2 = start_end.dot(start_end)
  if start_end2 == 0.0 {
    return 0.0
  }
  let t = start_end.dot(start_p) / start_end2
  if clamp_to_line {
    MathUtils::clamp(t, 0.0, 1.0)
  } else {
    t
  }
}

///| 点到线段的最近点(closestPointToPoint 同式)
pub fn Line3::closest_point_to_point(
  self : Line3,
  point : Vector3,
  clamp_to_line : Bool,
) -> Vector3 {
  let t = self.closest_point_to_point_parameter(point, clamp_to_line)
  self.delta().multiply_scalar(t).add(self.start)
}

///| 到另一线段的最小距离平方(three.js distanceSqToLine3)
pub fn Line3::distance_sq_to_line3(self : Line3, line : Line3) -> Double {
  let (d, _, _) = self.distance_sq_to_line3_with_points(line)
  d
}

///| 到另一线段的最小距离平方与两线段上各自的最近点
///| (three.js distanceSqToLine3 的 c1/c2 出参变体;
///| Real-Time Collision Detection 5.1.9 同式,EPSILON=1e-16
///| 按平方长度量级比较)
pub fn Line3::distance_sq_to_line3_with_points(
  self : Line3,
  line : Line3,
) -> (Double, Vector3, Vector3) {
  let epsilon = 1.0e-8 * 1.0e-8
  let p1 = self.start
  let q1 = self.end
  let p2 = line.start
  let q2 = line.end
  let d1 = q1.sub(p1) // S1 方向向量
  let d2 = q2.sub(p2) // S2 方向向量
  let r = p1.sub(p2)
  let a = d1.dot(d1) // S1 长度平方,恒非负
  let e = d2.dot(d2) // S2 长度平方,恒非负
  let f = d2.dot(r)
  // 双退化(皆成点):直接两点距离
  if a <= epsilon && e <= epsilon {
    return (p1.distance_to_squared(p2), p1, p2)
  }
  let (s, t) = if a <= epsilon {
    // S1 退化为点:s=0 ⇒ t=f/e,钳 [0,1]
    (0.0, MathUtils::clamp(f / e, 0.0, 1.0))
  } else {
    let c = d1.dot(r)
    if e <= epsilon {
      // S2 退化为点:t=0 ⇒ s=-c/a,钳 [0,1]
      (MathUtils::clamp(-c / a, 0.0, 1.0), 0.0)
    } else {
      let b = d1.dot(d2)
      let denom = a * e - b * b // 恒非负
      // 不平行:取 L1 上离 L2 最近的点钳到 S1;平行取 s=0
      let s0 = if denom != 0.0 {
        MathUtils::clamp((b * f - c * e) / denom, 0.0, 1.0)
      } else {
        0.0
      }
      // t=(b*s+f)/e;出 [0,1] 则钳后回代 s 并再钳
      let mut t0 = (b * s0 + f) / e
      let s1 = if t0 < 0.0 {
        t0 = 0.0
        MathUtils::clamp(-c / a, 0.0, 1.0)
      } else if t0 > 1.0 {
        t0 = 1.0
        MathUtils::clamp((b - c) / a, 0.0, 1.0)
      } else {
        s0
      }
      (s1, t0)
    }
  }
  let c1 = vec3_add_scaled(p1, d1, s)
  let c2 = vec3_add_scaled(p2, d2, t)
  (c1.distance_to_squared(c2), c1, c2)
}

///| 施加 4x4 变换(两端点按点变换)
pub fn Line3::apply_matrix4(self : Line3, matrix : Matrix4) -> Line3 {
  { start: matrix.apply_point(self.start), end: matrix.apply_point(self.end) }
}

///| 分量相等(精确)
pub fn Line3::equals(self : Line3, other : Line3) -> Bool {
  self.start.equals(other.start) && self.end.equals(other.end)
}
