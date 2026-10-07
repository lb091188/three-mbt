// Object3D API 补全 wbtest:lookAt(三根轴正交+方向锁+退化)、rotate/
// translate 累积序列(四元数乘序)、local_to_world/world_to_local 往返+
// 两层嵌套、apply_matrix4、clone 深拷贝隔离、get_object_by_id/name、
// traverse_visible、get_world_direction、matrix_world_auto_update。
// 基准=threejs-ref build/three.cjs 同输入实跑对拍(见提交信息记档值),
// 手算公式双重核验,非自洽。

///| 四元数近似相等(分量逐一 1e-9)
fn q_close(
  a : @math3d.Quaternion,
  b : @math3d.Quaternion,
) -> Bool {
  (a.x - b.x).abs() < 1.0e-9 && (a.y - b.y).abs() < 1.0e-9 &&
  (a.z - b.z).abs() < 1.0e-9 &&
  (a.w - b.w).abs() < 1.0e-9
}

///| 向量近似相等(分量逐一 1e-9)
fn v_close(a : @math3d.Vector3, b : @math3d.Vector3) -> Bool {
  (a.x - b.x).abs() < 1.0e-9 && (a.y - b.y).abs() < 1.0e-9 &&
  (a.z - b.z).abs() < 1.0e-9
}

///|
test "look_at 基础:位于 (0,0,5) 看向原点(+Z 指向 target)" {
  let o = @core.Object3D::new()
  o.position = @math3d.Vector3::new(0.0, 0.0, 5.0)
  o.look_at(@math3d.Vector3::zero())
  o.update_matrix_world(true)
  // three.cjs 实跑:quaternion (0,1,0,0)(绕 Y 180°)
  debug_inspect(
    q_close(o.rotation, { x: 0.0, y: 1.0, z: 0.0, w: 0.0 }),
    content="true",
  )
  // getWorldDirection(+Z 列)=(0,0,-1):指向 target
  let d = o.get_world_direction()
  debug_inspect(v_close(d, @math3d.Vector3::new(0.0, 0.0, -1.0)), content="true")
  // 三根轴正交且单位(世界矩阵基向量点积)
  let e = o.matrix_world.e
  let ax = @math3d.Vector3::new(e[0], e[1], e[2])
  let ay = @math3d.Vector3::new(e[4], e[5], e[6])
  let az = @math3d.Vector3::new(e[8], e[9], e[10])
  debug_inspect(ax.length2() - 1.0 < 1.0e-9, content="true")
  debug_inspect(ay.length2() - 1.0 < 1.0e-9, content="true")
  debug_inspect(az.length2() - 1.0 < 1.0e-9, content="true")
  debug_inspect(ax.dot(ay).abs() < 1.0e-9, content="true")
  debug_inspect(ax.dot(az).abs() < 1.0e-9, content="true")
  debug_inspect(ay.dot(az).abs() < 1.0e-9, content="true")
  // -Z 背离 target(方向锁:这是 three.js 非相机分支的 +Z 口径)
  let back = @math3d.Vector3::new(e[8], e[9], e[10]).negate()
  debug_inspect(v_close(back, @math3d.Vector3::unit_z()), content="true")
}

///|
test "look_at 一般位姿与 (0,0,0) 近共线退化(three.cjs 对拍)" {
  let o = @core.Object3D::new()
  o.position = @math3d.Vector3::new(2.0, 3.0, 4.0)
  o.look_at(@math3d.Vector3::new(-1.0, 0.5, 2.0))
  o.update_matrix_world(true)
  // three.cjs 实跑:q=(-0.14085516142478105, 0.8414754758275934,
  // -0.26319027659345584, -0.4503440078288866)
  debug_inspect(
    q_close(
      o.rotation,
      {
        x: -0.14085516142478105,
        y: 0.8414754758275934,
        z: -0.26319027659345584,
        w: -0.4503440078288866,
      },
    ),
    content="true",
  )
  // three.cjs getWorldDirection=(-0.6837634587578277,
  // -0.5698028822981899, -0.4558423058385518)
  let d = o.get_world_direction()
  debug_inspect(
    v_close(
      d,
      @math3d.Vector3::new(
        -0.6837634587578277,
        -0.5698028822981899,
        -0.4558423058385518,
      ),
    ),
    content="true",
  )
  // 退化:position == target(0,0,0),make_look_at 回退 z=(0,0,1)
  // three.cjs 实跑:q=(0,0,0,1)(单位旋转)
  let deg = @core.Object3D::new()
  deg.position = @math3d.Vector3::zero()
  deg.look_at(@math3d.Vector3::zero())
  deg.update_matrix_world(true)
  debug_inspect(
    q_close(deg.rotation, @math3d.Quaternion::identity()),
    content="true",
  )
  debug_inspect(
    v_close(deg.get_world_direction(), @math3d.Vector3::unit_z()),
    content="true",
  )
}

///|
test "look_at up 与视线共线的微扰分支(three.cjs 对拍)" {
  let o = @core.Object3D::new()
  o.position = @math3d.Vector3::zero()
  o.up = @math3d.Vector3::new(0.0, 1.0, 0.0)
  // target 在正上方:up 与视线平行,走 z 微扰 0.0001 后重叉积
  o.look_at(@math3d.Vector3::new(0.0, 5.0, 0.0))
  o.update_matrix_world(true)
  // three.cjs 实跑:q=(-0.7070714249637373, 0, 0, 0.7071421356415908)
  debug_inspect(
    q_close(
      o.rotation,
      {
        x: -0.7070714249637373,
        y: 0.0,
        z: 0.0,
        w: 0.7071421356415908,
      },
    ),
    content="true",
  )
  // three.cjs getWorldDirection≈(0, 0.999999995, 0.0001)
  let d = o.get_world_direction()
  debug_inspect((d.x).abs() < 1.0e-9, content="true")
  debug_inspect((d.y - 0.999999995).abs() < 1.0e-8, content="true")
  debug_inspect((d.z - 0.0001).abs() < 1.0e-8, content="true")
}

///|
test "look_at 挂在带旋转父节点下:世界姿态保持(three.cjs 对拍)" {
  let parent = @core.Object3D::new()
  parent.rotation = @math3d.Quaternion::from_axis_angle(
    @math3d.Vector3::unit_z(),
    1.5707963267948966,
  )
  let child = @core.Object3D::new()
  parent.add(child)
  child.position = @math3d.Vector3::new(0.0, 0.0, 5.0)
  child.look_at(@math3d.Vector3::zero())
  parent.update_matrix_world(true)
  // three.cjs 实跑:局部 q=(0.7071067811865475, 0.7071067811865476, 0, 0)
  debug_inspect(
    q_close(
      child.rotation,
      {
        x: 0.7071067811865475,
        y: 0.7071067811865476,
        z: 0.0,
        w: 0.0,
      },
    ),
    content="true",
  )
  // 世界 +Z 朝向仍锁 target:getWorldDirection=(0,0,-1)
  let d = child.get_world_direction()
  debug_inspect(v_close(d, @math3d.Vector3::new(0.0, 0.0, -1.0)), content="true")
}

///|
test "rotate_x/y/z 与 translate 累积序列(四元数乘序,three.cjs 对拍)" {
  let r = @core.Object3D::new()
  r.rotate_y(1.5707963267948966)
  r.rotate_x(0.5235987755982989)
  r.translate_z(2.0)
  // three.cjs 实跑:q=(0.18301270189221935, 0.6830127018922193,
  // -0.18301270189221933, 0.6830127018922194)
  debug_inspect(
    q_close(
      r.rotation,
      {
        x: 0.18301270189221935,
        y: 0.6830127018922193,
        z: -0.18301270189221933,
        w: 0.6830127018922194,
      },
    ),
    content="true",
  )
  // three.cjs position=(1.7320508075688774, -1, 0)(translateZ 沿旋转后
  // 局部 Z 轴:绕 Y 90° 后 Z→X,绕 X 30° 后 y 分量 -sin30=-0.5)
  debug_inspect(
    v_close(
      r.position,
      @math3d.Vector3::new(1.7320508075688774, -1.0, 0.0),
    ),
    content="true",
  )
  // 再叠加 rotate_z 与 translate_x/y(局部轴随旋转走)
  let t = @core.Object3D::new()
  t.rotate_y(1.5707963267948966)
  t.translate_x(1.0)
  t.translate_y(2.0)
  // three.cjs 实跑:position≈(0, 2, -1)(绕 Y 90° 后局部 X→-Z)
  debug_inspect(
    v_close(t.position, @math3d.Vector3::new(0.0, 2.0, -1.0)),
    content="true",
  )
}

///|
test "apply_matrix4 分解回 TRS(three.cjs 对拍)" {
  let a = @core.Object3D::new()
  a.apply_matrix4(
    @math3d.Matrix4::make_rotation_axis(
      @math3d.Vector3::unit_z(),
      0.7,
    ),
  )
  a.apply_matrix4(
    @math3d.Matrix4::make_translation(1.0, 2.0, 3.0),
  )
  // three.cjs 实跑:q=(0,0,0.3428978074554513,0.9393727128473791)
  debug_inspect(
    q_close(
      a.rotation,
      { x: 0.0, y: 0.0, z: 0.3428978074554513, w: 0.9393727128473791 },
    ),
    content="true",
  )
  // three.cjs position=(1,2,3)(premultiply:平移在旋转之前施加)
  debug_inspect(
    v_close(a.position, @math3d.Vector3::new(1.0, 2.0, 3.0)),
    content="true",
  )
  debug_inspect(
    v_close(a.scale, @math3d.Vector3::new(1.0, 1.0, 1.0)),
    content="true",
  )
  // update_matrix 从 TRS 重建的局部矩阵等于施加的复合矩阵
  a.update_matrix()
  let expect = @math3d.Matrix4::make_translation(1.0, 2.0, 3.0).multiply(
    @math3d.Matrix4::make_rotation_axis(@math3d.Vector3::unit_z(), 0.7),
  )
  let mut same = true
  for i in 0..<16 {
    if (a.matrix.e[i] - expect.e[i]).abs() > 1.0e-12 {
      same = false
    }
  }
  debug_inspect(same, content="true")
}

///|
test "local_to_world/world_to_local 往返与两层嵌套(three.cjs 对拍)" {
  let p1 = @core.Object3D::new()
  p1.position = @math3d.Vector3::new(1.0, 2.0, 3.0)
  p1.rotation = @math3d.Quaternion::from_axis_angle(
    @math3d.Vector3::unit_y(),
    0.4,
  )
  let p2 = @core.Object3D::new()
  p1.add(p2)
  p2.position = @math3d.Vector3::new(0.0, 1.0, 0.0)
  p2.rotation = @math3d.Quaternion::from_axis_angle(
    @math3d.Vector3::unit_x(),
    0.3,
  )
  p1.update_matrix_world(true)
  let v = @math3d.Vector3::new(0.5, -0.5, 2.0)
  // three.cjs 实跑:localToWorld=(2.1470411063875776, 1.9312913421145179,
  // 4.4290411137604728)
  debug_inspect(
    v_close(
      p2.local_to_world(v),
      @math3d.Vector3::new(
        2.1470411063875776,
        1.9312913421145179,
        4.4290411137604728,
      ),
    ),
    content="true",
  )
  // three.cjs worldToLocal=(-0.071112154692792195, -3.6734103417334376,
  // -0.031615228937698525)
  debug_inspect(
    v_close(
      p2.world_to_local(v),
      @math3d.Vector3::new(
        -0.0711121546927922,
        -3.6734103417334376,
        -0.0316152289376985,
      ),
    ),
    content="true",
  )
  // 往返回原值(three.cjs roundtrip=(0.5, -0.5, 2) 量级,1e-9)
  debug_inspect(
    v_close(p2.world_to_local(p2.local_to_world(v)), v),
    content="true",
  )
}

///|
test "clone/copy 深拷贝隔离:子节点/extras/user_data(three.cjs 对拍)" {
  let src = @core.Object3D::new()
  src.name = "src"
  src.position = @math3d.Vector3::new(1.0, 1.0, 1.0)
  src.extras["type"] = "tank"
  src.user_data.set("hp", Json::number(3.0))
  src.user_data.set("tags", Json::array([
    Json::string("a"), Json::string("b"),
  ]))
  let kid = @core.Object3D::new()
  kid.name = "kid"
  kid.position = @math3d.Vector3::new(0.0, 5.0, 0.0)
  src.add(kid)
  let cl = src.clone()
  // 深拷贝:子节点位置改动不影响原件(three.cjs 隔离验证同结论)
  cl.children[0].position = @math3d.Vector3::new(99.0, 99.0, 99.0)
  debug_inspect(
    v_close(kid.position, @math3d.Vector3::new(0.0, 5.0, 0.0)),
    content="true",
  )
  debug_inspect(
    v_close(
      cl.children[0].position,
      @math3d.Vector3::new(99.0, 99.0, 99.0),
    ),
    content="true",
  )
  // 新 id(three.js clone ids differ)
  debug_inspect(cl.id != src.id, content="true")
  debug_inspect(cl.children[0].id != kid.id, content="true")
  // 名字/变换拷入
  debug_inspect(cl.name, content="\"src\"")
  debug_inspect(
    v_close(cl.position, @math3d.Vector3::new(1.0, 1.0, 1.0)),
    content="true",
  )
  // extras 随行
  debug_inspect(cl.extras["type"], content="\"tank\"")
  // user_data 深拷贝:改克隆体的 array 不动原件(three.cjs
  // JSON.parse(JSON.stringify()) 同结论)
  match cl.user_data.get("tags") {
    Some(tags) =>
      match tags {
        Array(arr) => arr.push(Json::string("c"))
        _ => ()
      }
    None => ()
  }
  debug_inspect(cl.user_data.length(), content="2")
  debug_inspect(src.user_data.length(), content="2")
  match src.user_data.get("tags") {
    Some(tags) =>
      match tags {
        Array(arr) => debug_inspect(arr.length(), content="2")
        _ => debug_inspect(false, content="true")
      }
    None => debug_inspect(false, content="true")
  }
  match cl.user_data.get("tags") {
    Some(tags) =>
      match tags {
        Array(arr) => debug_inspect(arr.length(), content="3")
        _ => debug_inspect(false, content="true")
      }
    None => debug_inspect(false, content="true")
  }
  // 层掩码按值拷贝(独立 Layers 对象,互不影响)
  src.layers.set(5)
  let cl2 = src.clone()
  debug_inspect(cl2.layers.mask, content="32")
  src.layers.enable(1)
  debug_inspect(cl2.layers.mask, content="32")
}

///|
test "get_object_by_id/get_object_by_name(three.cjs 对拍)" {
  let root = @core.Object3D::new()
  let a = @core.Object3D::new()
  a.name = "alpha"
  let b = @core.Object3D::new()
  b.name = "beta"
  a.add(b)
  root.add(a)
  // three.cjs:getObjectById 按 id 先序命中
  debug_inspect(root.get_object_by_id(b.id).unwrap().name, content="\"beta\"")
  debug_inspect(root.get_object_by_id(b.id).unwrap().id == b.id, content="true")
  // getObjectByName 先序
  debug_inspect(
    root.get_object_by_name("beta").unwrap().name,
    content="\"beta\"",
  )
  debug_inspect(root.get_object_by_name("alpha").unwrap().id == a.id, content="true")
  // 缺失返 None(three.js undefined)
  debug_inspect(root.get_object_by_name("zzz") is None, content="true")
  // 自身也可命中
  debug_inspect(b.get_object_by_name("beta").unwrap().id == b.id, content="true")
}

///|
test "traverse_visible 跳过 invisible 子树 + traverse_ancestors(three.cjs 对拍)" {
  let root = @core.Object3D::new()
  let a = @core.Object3D::new()
  a.name = "alpha"
  let hidden = @core.Object3D::new()
  hidden.name = "hidden"
  hidden.visible = false
  let hk = @core.Object3D::new()
  hk.name = "hidden-kid"
  hidden.add(hk)
  let ok = @core.Object3D::new()
  ok.name = "ok"
  root.add(a)
  root.add(hidden)
  root.add(ok)
  let vis : Array[String] = []
  root.traverse_visible(fn(o) {
    vis.push(o.name)
  })
  // three.cjs 实跑:["", "alpha", "ok"] —— invisible 及其子树跳过
  debug_inspect(vis.length(), content="3")
  debug_inspect(vis[0], content="\"\"")
  debug_inspect(vis[1], content="\"alpha\"")
  debug_inspect(vis[2], content="\"ok\"")
  // traverseAncestors:hk → hidden → root(不含自身)
  let anc : Array[String] = []
  hk.traverse_ancestors(fn(o) {
    anc.push(o.name)
  })
  // three.cjs 实跑:["hidden", ""]
  debug_inspect(anc.length(), content="2")
  debug_inspect(anc[0], content="\"hidden\"")
  debug_inspect(anc[1], content="\"\"")
  // 根节点无祖先:不回调
  let mut root_calls = 0
  root.traverse_ancestors(fn(_o) {
    root_calls += 1
  })
  debug_inspect(root_calls, content="0")
}

///|
test "matrix_world_auto_update=false 冻结世界矩阵(three.cjs 对拍)" {
  let st = @core.Object3D::new()
  st.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  st.matrix_world_auto_update = false
  st.update_matrix_world(false)
  // three.cjs:matrixWorldAutoUpdate=false 时 matrixWorld 不重算,
  // 保持构造时的单位矩阵(平移列 0)
  debug_inspect(st.matrix_world.e[14], content="0")
  st.position = @math3d.Vector3::new(0.0, 0.0, -9.0)
  st.update_matrix_world(false)
  debug_inspect(st.matrix_world.e[14], content="0")
  // force=true 同样不覆盖(three.js 外层条件成立但内层只看
  // matrixWorldAutoUpdate)
  st.update_matrix_world(true)
  debug_inspect(st.matrix_world.e[14], content="0")
  // 恢复开关后重算生效
  st.matrix_world_auto_update = true
  st.update_matrix_world(false)
  debug_inspect(st.matrix_world.e[14], content="-9")
}

///|
test "Object3D 新字段默认值与 three.js 逐位同值" {
  let o = @core.Object3D::new()
  debug_inspect(o.up.equals(@math3d.Vector3::unit_y()), content="true")
  debug_inspect(o.cast_shadow, content="false")
  debug_inspect(o.receive_shadow, content="false")
  debug_inspect(o.frustum_culled, content="true")
  debug_inspect(o.render_order, content="0")
  debug_inspect(o.matrix_world_auto_update, content="true")
  // layers 默认层 0(three.js new Layers() = mask 1)
  debug_inspect(o.layers.mask, content="1")
  debug_inspect(o.user_data.length(), content="0")
  // 默认层节点与默认 Raycaster(全开)test 通过
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::unit_z(),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc.layers.test_layers(o.layers), content="true")
}

///|
test "add/remove/remove_from_parent/clear(既有实现核验,行为不回退)" {
  let a = @core.Object3D::new()
  let b = @core.Object3D::new()
  let c = @core.Object3D::new()
  a.add(b)
  a.add(c)
  debug_inspect(a.children.length(), content="2")
  b.remove_from_parent()
  debug_inspect(a.children.length(), content="1")
  debug_inspect(a.children[0].id == c.id, content="true")
  // 无父节点调用无操作
  b.remove_from_parent()
  debug_inspect(b.parent is None, content="true")
  // clear 摘除全部子节点并置空其 parent
  a.clear()
  debug_inspect(a.children.length(), content="0")
  debug_inspect(c.parent is None, content="true")
  // attach:挂子节点保持世界变换
  let p = @core.Object3D::new()
  p.position = @math3d.Vector3::new(10.0, 0.0, 0.0)
  let q = @core.Object3D::new()
  q.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  p.update_matrix_world(true)
  q.update_matrix_world(true)
  let before = q.world_position()
  p.attach(q)
  let after = q.world_position()
  debug_inspect(v_close(before, after), content="true")
  debug_inspect(q.parent.unwrap().id == p.id, content="true")
}
