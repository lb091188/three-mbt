///|
test "Triangle get_normal(含退化零向量)" {
  // XY 平面逆时针三角形:法线 +Z
  let a = @math3d.Vector3::new(-1.0, -1.0, 0.0)
  let b = @math3d.Vector3::new(1.0, -1.0, 0.0)
  let c = @math3d.Vector3::new(0.0, 1.0, 0.0)
  let n = @math3d.Triangle::get_normal(a, b, c)
  debug_inspect(
    n.x.abs() < 1.0e-12 && n.y.abs() < 1.0e-12 && n.z == 1.0,
    content="true",
  )
  // 顺时针绕序:法线 -Z
  let n_back = @math3d.Triangle::get_normal(a, c, b)
  debug_inspect(n_back.z, content="-1")
  // 共线三点:退化返回零向量
  let d = @math3d.Triangle::get_normal(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(1.0, 1.0, 1.0),
    @math3d.Vector3::new(2.0, 2.0, 2.0),
  )
  debug_inspect(
    d.x == 0.0 && d.y == 0.0 && d.z == 0.0,
    content="true",
  )
}

///|
test "Triangle get_barycoord(顶点/内部/外部/退化)" {
  let a = @math3d.Vector3::new(-1.0, -1.0, 0.0)
  let b = @math3d.Vector3::new(1.0, -1.0, 0.0)
  let c = @math3d.Vector3::new(0.0, 1.0, 0.0)
  // 三顶点:单位权重
  let ba = @math3d.Triangle::get_barycoord(a, a, b, c).unwrap()
  debug_inspect(
    ba.x == 1.0 && ba.y == 0.0 && ba.z == 0.0,
    content="true",
  )
  let bb = @math3d.Triangle::get_barycoord(b, a, b, c).unwrap()
  debug_inspect(
    bb.x == 0.0 && bb.y == 1.0 && bb.z == 0.0,
    content="true",
  )
  let bc = @math3d.Triangle::get_barycoord(c, a, b, c).unwrap()
  debug_inspect(
    bc.x == 0.0 && bc.y == 0.0 && bc.z == 1.0,
    content="true",
  )
  // 内部点 (0,0,0):重心坐标 (0.25, 0.25, 0.5)
  let bmid = @math3d.Triangle::get_barycoord(
    @math3d.Vector3::zero(),
    a,
    b,
    c,
  ).unwrap()
  debug_inspect(bmid.x, content="0.25")
  debug_inspect(bmid.y, content="0.25")
  debug_inspect(bmid.z, content="0.5")
  // 权重回插值还原点(重心坐标定义校验)
  let restored = a.multiply_scalar(bmid.x).add(
      b.multiply_scalar(bmid.y),
    ).add(c.multiply_scalar(bmid.z))
  debug_inspect(restored.x, content="0")
  debug_inspect(restored.y, content="0")
  // 外部点:某权重为负
  let bout = @math3d.Triangle::get_barycoord(
    @math3d.Vector3::new(0.0, 3.0, 0.0),
    a,
    b,
    c,
  ).unwrap()
  debug_inspect(
    bout.x < 0.0 && bout.y < 0.0 && bout.z > 1.0,
    content="true",
  )
  // 退化三角形:None
  debug_inspect(
    @math3d.Triangle::get_barycoord(
      @math3d.Vector3::zero(),
      @math3d.Vector3::zero(),
      @math3d.Vector3::new(1.0, 1.0, 1.0),
      @math3d.Vector3::new(2.0, 2.0, 2.0),
    ) is None,
    content="true",
  )
}

///|
test "Triangle contains_point/is_front_facing" {
  let a = @math3d.Vector3::new(-1.0, -1.0, 0.0)
  let b = @math3d.Vector3::new(1.0, -1.0, 0.0)
  let c = @math3d.Vector3::new(0.0, 1.0, 0.0)
  // 内部/边界/外部(边界含于内)
  debug_inspect(
    @math3d.Triangle::contains_point(@math3d.Vector3::zero(), a, b, c),
    content="true",
  )
  debug_inspect(
    @math3d.Triangle::contains_point(
      @math3d.Vector3::new(0.0, -1.0, 0.0),
      a,
      b,
      c,
    ),
    content="true",
  )
  debug_inspect(
    @math3d.Triangle::contains_point(
      @math3d.Vector3::new(2.0, 2.0, 0.0),
      a,
      b,
      c,
    ),
    content="false",
  )
  // 退化三角形不含任何点
  debug_inspect(
    @math3d.Triangle::contains_point(
      @math3d.Vector3::zero(),
      @math3d.Vector3::zero(),
      @math3d.Vector3::new(1.0, 0.0, 0.0),
      @math3d.Vector3::new(2.0, 0.0, 0.0),
    ),
    content="false",
  )
  // 自 +Z 观察 CCW:朝 -Z 方向为正面
  debug_inspect(
    @math3d.Triangle::is_front_facing(
      a,
      b,
      c,
      @math3d.Vector3::new(0.0, 0.0, -1.0),
    ),
    content="true",
  )
  debug_inspect(
    @math3d.Triangle::is_front_facing(
      a,
      b,
      c,
      @math3d.Vector3::new(0.0, 0.0, 1.0),
    ),
    content="false",
  )
}

///|
test "Triangle get_area/get_midpoint/get_plane/equals/from_points_and_indices" {
  let points = [
    @math3d.Vector3::new(-1.0, -1.0, 3.0),
    @math3d.Vector3::new(1.0, -1.0, 3.0),
    @math3d.Vector3::new(0.0, 1.0, 3.0),
  ]
  let t = @math3d.Triangle::from_points_and_indices(points, 0, 1, 2)
  // 底 2 × 高 2 / 2 = 2
  debug_inspect(t.get_area(), content="2")
  let m = t.get_midpoint()
  debug_inspect(
    m.x == 0.0 && m.y == -0.3333333333333333 && m.z == 3.0,
    content="true",
  )
  // 所在平面:法线 +Z、z=3
  let plane = t.get_plane()
  debug_inspect(
    plane.normal.x.abs() < 1.0e-12 &&
    plane.normal.y.abs() < 1.0e-12 &&
    plane.normal.z == 1.0,
    content="true",
  )
  debug_inspect(plane.constant, content="-3")
  debug_inspect(
    plane.distance_to_point(@math3d.Vector3::new(7.0, 8.0, 9.0)),
    content="6",
  )
  debug_inspect(t.equals(@math3d.Triangle::new(points[0], points[1], points[2])), content="true")
  debug_inspect(
    t.equals(@math3d.Triangle::new(points[0], points[2], points[1])),
    content="false",
  )
}
