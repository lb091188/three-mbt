///|
test "Box2 空盒语义(empty/make_empty/is_empty/退化点盒)" {
  let e = @math3d.Box2::empty()
  debug_inspect(e.is_empty(), content="true")
  debug_inspect(e.get_center().x == 0.0 && e.get_center().y == 0.0, content="true")
  debug_inspect(e.get_size().x == 0.0 && e.get_size().y == 0.0, content="true")
  debug_inspect(@math3d.Box2::make_empty().is_empty(), content="true")
  // 相等上下界仍含一点(共享的那点),不算空(three.js isEmpty 注释同语义)
  let point = @math3d.Box2::new(
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(1.0, 1.0),
  )
  debug_inspect(point.is_empty(), content="false")
  debug_inspect(point.contains_point(@math3d.Vector2::new(1.0, 1.0)), content="true")
}

///|
test "Box2 set_from_points/set_from_center_and_size" {
  let pts = [
    @math3d.Vector2::new(1.0, 2.0),
    @math3d.Vector2::new(3.0, 4.0),
    @math3d.Vector2::new(0.0, 5.0),
  ]
  let b = @math3d.Box2::set_from_points(pts)
  debug_inspect(b.min.x == 0.0 && b.min.y == 2.0, content="true")
  debug_inspect(b.max.x == 3.0 && b.max.y == 5.0, content="true")
  // 空数组:空盒
  debug_inspect(@math3d.Box2::set_from_points([]).is_empty(), content="true")
  // 中心 (1,1) 尺寸 (4,2):min=(-1,0)、max=(3,2)
  let c = @math3d.Box2::set_from_center_and_size(
    @math3d.Vector2::new(1.0, 1.0),
    @math3d.Vector2::new(4.0, 2.0),
  )
  debug_inspect(c.min.x == -1.0 && c.min.y == 0.0, content="true")
  debug_inspect(c.max.x == 3.0 && c.max.y == 2.0, content="true")
  debug_inspect(c.get_center().x == 1.0 && c.get_center().y == 1.0, content="true")
  debug_inspect(c.get_size().x == 4.0 && c.get_size().y == 2.0, content="true")
}

///|
test "Box2 expand_by_point/expand_by_vector/expand_by_scalar" {
  // 空盒收入一点:退化为该点
  let p = @math3d.Box2::empty().expand_by_point(@math3d.Vector2::new(2.0, 3.0))
  debug_inspect(
    p.min.x == 2.0 && p.min.y == 3.0 && p.max.x == 2.0 && p.max.y == 3.0,
    content="true",
  )
  // 已有盒收外点
  let b = @math3d.Box2::new(
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(2.0, 2.0),
  )
  let b2 = b.expand_by_point(@math3d.Vector2::new(-1.0, 5.0))
  debug_inspect(b2.min.x == -1.0 && b2.min.y == 0.0, content="true")
  debug_inspect(b2.max.x == 2.0 && b2.max.y == 5.0, content="true")
  // 向量外扩(宽各加 2*1、高各加 2*0.5)
  let b3 = b.expand_by_vector(@math3d.Vector2::new(1.0, 0.5))
  debug_inspect(b3.min.x == -1.0 && b3.min.y == -0.5, content="true")
  debug_inspect(b3.max.x == 3.0 && b3.max.y == 2.5, content="true")
  // 标量外扩/负值收缩
  let b4 = b.expand_by_scalar(1.0)
  debug_inspect(
    b4.min.x == -1.0 && b4.min.y == -1.0 && b4.max.x == 3.0 && b4.max.y == 3.0,
    content="true",
  )
  let b5 = b.expand_by_scalar(-0.5)
  debug_inspect(b5.min.x == 0.5 && b5.max.x == 1.5, content="true")
}

///|
test "Box2 contains_point/contains_box/intersects_box" {
  let b = @math3d.Box2::new(
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(4.0, 4.0),
  )
  debug_inspect(b.contains_point(@math3d.Vector2::new(1.0, 3.0)), content="true")
  debug_inspect(b.contains_point(@math3d.Vector2::new(4.0, 4.0)), content="true") // 边界含于内
  debug_inspect(b.contains_point(@math3d.Vector2::new(4.5, 2.0)), content="false")
  debug_inspect(
    b.contains_box(
      @math3d.Box2::new(
        @math3d.Vector2::new(1.0, 1.0),
        @math3d.Vector2::new(2.0, 2.0),
      ),
    ),
    content="true",
  )
  debug_inspect(
    b.contains_box(
      @math3d.Box2::new(
        @math3d.Vector2::new(1.0, 1.0),
        @math3d.Vector2::new(5.0, 2.0),
      ),
    ),
    content="false",
  )
  // 重叠 / 分离 / 接触(接触算相交)
  debug_inspect(
    b.intersects_box(
      @math3d.Box2::new(
        @math3d.Vector2::new(1.0, 1.0),
        @math3d.Vector2::new(3.0, 3.0),
      ),
    ),
    content="true",
  )
  debug_inspect(
    b.intersects_box(
      @math3d.Box2::new(
        @math3d.Vector2::new(5.0, 5.0),
        @math3d.Vector2::new(6.0, 6.0),
      ),
    ),
    content="false",
  )
  debug_inspect(
    b.intersects_box(
      @math3d.Box2::new(
        @math3d.Vector2::new(4.0, 0.0),
        @math3d.Vector2::new(6.0, 1.0),
      ),
    ),
    content="true",
  )
}

///|
test "Box2 get_parameter/clamp_point/distance_to_point" {
  let b = @math3d.Box2::new(
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(2.0, 4.0),
  )
  let u = b.get_parameter(@math3d.Vector2::new(1.0, 2.0))
  debug_inspect(u.x == 0.5 && u.y == 0.5, content="true")
  let cp = b.clamp_point(@math3d.Vector2::new(3.0, -1.0))
  debug_inspect(cp.x == 2.0 && cp.y == 0.0, content="true")
  debug_inspect(b.distance_to_point(@math3d.Vector2::new(5.0, 2.0)) == 3.0, content="true")
  debug_inspect(b.distance_to_point(@math3d.Vector2::new(1.0, 2.0)) == 0.0, content="true") // 盒内为 0
  // 角外一点:钳到角 (2,4),距离 √2
  debug_inspect(
    b.distance_to_point(@math3d.Vector2::new(3.0, 5.0)) == 1.4142135623730951,
    content="true",
  )
}

///|
test "Box2 intersect/union/translate/equals" {
  let a = @math3d.Box2::new(
    @math3d.Vector2::new(0.0, 0.0),
    @math3d.Vector2::new(2.0, 2.0),
  )
  let i = a.intersect(
    @math3d.Box2::new(
      @math3d.Vector2::new(1.0, 1.0),
      @math3d.Vector2::new(3.0, 3.0),
    ),
  )
  debug_inspect(
    i.min.x == 1.0 && i.min.y == 1.0 && i.max.x == 2.0 && i.max.y == 2.0,
    content="true",
  )
  // 无重叠:置为完全空盒
  let none = a.intersect(
    @math3d.Box2::new(
      @math3d.Vector2::new(3.0, 3.0),
      @math3d.Vector2::new(4.0, 4.0),
    ),
  )
  debug_inspect(none.is_empty(), content="true")
  let u = a.union(
    @math3d.Box2::new(
      @math3d.Vector2::new(2.0, 2.0),
      @math3d.Vector2::new(3.0, 4.0),
    ),
  )
  debug_inspect(
    u.min.x == 0.0 && u.min.y == 0.0 && u.max.x == 3.0 && u.max.y == 4.0,
    content="true",
  )
  let t = a.translate(@math3d.Vector2::new(1.0, 2.0))
  debug_inspect(
    t.min.x == 1.0 && t.min.y == 2.0 && t.max.x == 3.0 && t.max.y == 4.0,
    content="true",
  )
  debug_inspect(
    a.equals(
      @math3d.Box2::new(
        @math3d.Vector2::new(0.0, 0.0),
        @math3d.Vector2::new(2.0, 2.0),
      ),
    ),
    content="true",
  )
  debug_inspect(a.equals(t), content="false")
}
