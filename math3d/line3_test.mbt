///|
test "Line3 基本量(get_center/delta/distance/at)" {
  let l = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(2.0, 0.0, 0.0),
  )
  debug_inspect(l.get_center().x == 1.0 && l.get_center().y == 0.0, content="true")
  debug_inspect(
    l.delta().x == 2.0 && l.delta().y == 0.0 && l.delta().z == 0.0,
    content="true",
  )
  debug_inspect(l.distance() == 2.0, content="true")
  debug_inspect(l.distance_sq() == 4.0, content="true")
  debug_inspect(l.at(0.5).x == 1.0 && l.at(0.5).y == 0.0, content="true")
  debug_inspect(l.at(2.0).x == 4.0, content="true") // at 不钳 [0,1]
}

///|
test "Line3 closest_point_to_point(参数/钳制/退化线段)" {
  let l = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(2.0, 0.0, 0.0),
  )
  // 点 (3,1,0):t=(2·3)/4=1.5,钳后 1
  debug_inspect(
    l.closest_point_to_point_parameter(
      @math3d.Vector3::new(3.0, 1.0, 0.0),
      false,
    ) == 1.5,
    content="true",
  )
  debug_inspect(
    l.closest_point_to_point_parameter(
      @math3d.Vector3::new(3.0, 1.0, 0.0),
      true,
    ) == 1.0,
    content="true",
  )
  let cp = l.closest_point_to_point(@math3d.Vector3::new(3.0, 1.0, 0.0), true)
  debug_inspect(cp.x == 2.0 && cp.y == 0.0 && cp.z == 0.0, content="true")
  let cpu = l.closest_point_to_point(@math3d.Vector3::new(3.0, 1.0, 0.0), false)
  debug_inspect(cpu.x == 3.0 && cpu.y == 0.0 && cpu.z == 0.0, content="true")
  // 点在起点后方:t=-0.5,钳到起点
  debug_inspect(
    l.closest_point_to_point_parameter(
      @math3d.Vector3::new(-1.0, 5.0, 0.0),
      true,
    ) == 0.0,
    content="true",
  )
  let back = l.closest_point_to_point(@math3d.Vector3::new(-1.0, 5.0, 0.0), true)
  debug_inspect(
    back.x == 0.0 && back.y == 0.0 && back.z == 0.0,
    content="true",
  )
  // 退化线段(start==end):参数 0、最近点即该点
  let d = @math3d.Line3::new(
    @math3d.Vector3::new(1.0, 1.0, 1.0),
    @math3d.Vector3::new(1.0, 1.0, 1.0),
  )
  debug_inspect(
    d.closest_point_to_point_parameter(@math3d.Vector3::zero(), true) == 0.0,
    content="true",
  )
  let dp = d.closest_point_to_point(@math3d.Vector3::zero(), true)
  debug_inspect(dp.x == 1.0 && dp.y == 1.0 && dp.z == 1.0, content="true")
}

///|
test "Line3 线段-球命中/未命中(最近点组合判定)" {
  // r186 Line3 无 intersectSphere 面(记档):命中/未命中以
  // closest_point_to_point 到球心距离 ≤ 半径 组合
  let l = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(2.0, 0.0, 0.0),
  )
  // 球心 (1,1,0)、r=1:最近点 (1,0,0) 距离 1 ≤ 1 → 命中(相切)
  let hit = l.closest_point_to_point(@math3d.Vector3::new(1.0, 1.0, 0.0), true)
  debug_inspect(
    hit.distance_to(@math3d.Vector3::new(1.0, 1.0, 0.0)) <= 1.0,
    content="true",
  )
  // 球心 (1,3,0)、r=1:最近点距离 3 > 1 → 未命中
  let miss = l.closest_point_to_point(@math3d.Vector3::new(1.0, 3.0, 0.0), true)
  debug_inspect(
    miss.distance_to(@math3d.Vector3::new(1.0, 3.0, 0.0)) > 1.0,
    content="true",
  )
  // 球心 (-3,0,0)、r=1:线段不向负延伸,最近点为起点、距离 3 → 未命中
  // (射线则会命中,线段与射线的差异点)
  let behind = l.closest_point_to_point(
    @math3d.Vector3::new(-3.0, 0.0, 0.0),
    true,
  )
  debug_inspect(
    behind.distance_to(@math3d.Vector3::new(-3.0, 0.0, 0.0)) > 1.0,
    content="true",
  )
}

///|
test "Line3 distance_sq_to_line3(平行/相交/退化/钳制)" {
  let l1 = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(2.0, 0.0, 0.0),
  )
  // 平行偏移 y=1:最近对为两起点,d²=1
  let l2 = @math3d.Line3::new(
    @math3d.Vector3::new(0.0, 1.0, 0.0),
    @math3d.Vector3::new(2.0, 1.0, 0.0),
  )
  let (d, c1, c2) = l1.distance_sq_to_line3_with_points(l2)
  debug_inspect(d == 1.0, content="true")
  debug_inspect(c1.x == 0.0 && c1.y == 0.0, content="true")
  debug_inspect(c2.x == 0.0 && c2.y == 1.0, content="true")
  // 垂直相交于原点:d²=0、两最近点重合
  let l3 = @math3d.Line3::new(
    @math3d.Vector3::new(-1.0, 0.0, 0.0),
    @math3d.Vector3::new(1.0, 0.0, 0.0),
  )
  let l4 = @math3d.Line3::new(
    @math3d.Vector3::new(0.0, -1.0, 0.0),
    @math3d.Vector3::new(0.0, 1.0, 0.0),
  )
  let (d0, i1, i2) = l3.distance_sq_to_line3_with_points(l4)
  debug_inspect(d0 == 0.0, content="true")
  debug_inspect(
    i1.x == 0.0 && i1.y == 0.0 && i2.x == 0.0 && i2.y == 0.0,
    content="true",
  )
  // 首段退化为点:s=0、t=f/e=0.5 → c2=(1,0,0),d²=| (1,1,1)-(1,0,0) |²=2
  let pd = @math3d.Line3::new(
    @math3d.Vector3::new(1.0, 1.0, 1.0),
    @math3d.Vector3::new(1.0, 1.0, 1.0),
  )
  let seg = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(2.0, 0.0, 0.0),
  )
  let (dp, pc1, pc2) = pd.distance_sq_to_line3_with_points(seg)
  debug_inspect(dp == 2.0, content="true")
  debug_inspect(pc1.x == 1.0 && pc1.y == 1.0 && pc1.z == 1.0, content="true")
  debug_inspect(pc2.x == 1.0 && pc2.y == 0.0 && pc2.z == 0.0, content="true")
  // 双退化(两点):d²=|P1P2|²=9+16=25
  let (dpp, _, _) = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::zero(),
  )
  .distance_sq_to_line3_with_points(
    @math3d.Line3::new(
      @math3d.Vector3::new(3.0, 4.0, 0.0),
      @math3d.Vector3::new(3.0, 4.0, 0.0),
    ),
  )
  debug_inspect(dpp == 25.0, content="true")
  // 端点钳制:S1 x∈[0,1]、S2 x=5 竖直段 → s 钳 1、t=0.5,
  // c1=(1,0,0)、c2=(5,0,0)、d²=16
  let la = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::unit_x(),
  )
  let lb = @math3d.Line3::new(
    @math3d.Vector3::new(5.0, -1.0, 0.0),
    @math3d.Vector3::new(5.0, 1.0, 0.0),
  )
  let (dc, cc1, cc2) = la.distance_sq_to_line3_with_points(lb)
  debug_inspect(dc == 16.0, content="true")
  debug_inspect(cc1.x == 1.0 && cc1.y == 0.0, content="true")
  debug_inspect(cc2.x == 5.0 && cc2.y == 0.0, content="true")
  // 纯距离包装
  debug_inspect(l1.distance_sq_to_line3(l2) == 1.0, content="true")
}

///|
test "Line3 apply_matrix4/equals" {
  let l = @math3d.Line3::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::unit_x(),
  )
  let t = l.apply_matrix4(@math3d.Matrix4::make_translation(1.0, 2.0, 3.0))
  debug_inspect(
    t.start.x == 1.0 && t.start.y == 2.0 && t.start.z == 3.0,
    content="true",
  )
  debug_inspect(
    t.end.x == 2.0 && t.end.y == 2.0 && t.end.z == 3.0,
    content="true",
  )
  debug_inspect(
    t.equals(
      @math3d.Line3::new(
        @math3d.Vector3::new(1.0, 2.0, 3.0),
        @math3d.Vector3::new(2.0, 2.0, 3.0),
      ),
    ),
    content="true",
  )
  debug_inspect(t.equals(l), content="false")
}
