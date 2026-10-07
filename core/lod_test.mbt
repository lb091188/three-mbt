// core 包黑盒测试:LOD 三层切层(r186 LOD 直译,three.cjs 0.186.0
// 实跑对拍:層距 10/50/100、hysteresis、zoom 参与、乱序插入排序)。

///| 造一层物体
fn lod_mk_object(name : String) -> @core.Object3D {
  let o = @core.Object3D::new()
  o.name = name
  o
}

///| 层可见性串(1=visible,按 levels 序)
fn lod_vis_string(lod : @core.LOD) -> String {
  let s = StringBuilder()
  for level in lod.levels {
    if level.object.visible {
      s.write_char('1')
    } else {
      s.write_char('0')
    }
  }
  s.to_string()
}

///|
test "LOD add_level 乱序插入按距离升序(r186 splice 同式)" {
  let lod = @core.LOD::new()
  lod.add_level(lod_mk_object("far"), distance=100.0)
  lod.add_level(lod_mk_object("near"), distance=10.0)
  // three.cjs 实跑:levels 距离序 [10,100](插入到首个大于位)
  debug_inspect(lod.levels.length(), content="2")
  debug_inspect(lod.levels[0].distance == 10.0, content="true")
  debug_inspect(lod.levels[1].distance == 100.0, content="true")
  // 负距离取绝对值(r186 Math.abs)
  lod.add_level(lod_mk_object("zero"), distance=-0.0)
  debug_inspect(lod.levels[0].distance == 0.0, content="true")
  // 层物体挂为 LOD 节点子节点(r186 addLevel → this.add)
  debug_inspect(lod.obj.children.length(), content="3")
}

///|
test "LOD update:三层切层边界与 current_level(three.cjs 实跑同值)" {
  let lod = @core.LOD::new()
  lod.add_level(lod_mk_object("near"), distance=10.0)
  lod.add_level(lod_mk_object("mid"), distance=50.0)
  lod.add_level(lod_mk_object("far"), distance=100.0)
  let cam = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 500.0)
  lod.obj.update_matrix_world(true)
  // three.cjs 实跑(dist=视距,层距 10/50/100):
  //   0/9.999/10/49.9 → "100" level0;50/99.9 → "010" level1;
  //   100/500 → "001" level2(distance >= 阈值即切入,含等号)
  for pair in [
    (0.0, "100", 0),
    (9.999, "100", 0),
    (10.0, "100", 0),
    (49.9, "100", 0),
    (50.0, "010", 1),
    (99.9, "010", 1),
    (100.0, "001", 2),
    (500.0, "001", 2),
  ] {
    let (d, vis, level) = pair
    cam.obj.position = @math3d.Vector3::new(0.0, 0.0, d)
    cam.obj.update_matrix()
    cam.obj.update_matrix_world(true)
    lod.update(cam)
    debug_inspect(lod_vis_string(lod) == vis, content="true")
    debug_inspect(lod.get_current_level() == level, content="true")
  }
  // getObjectForDistance(three.cjs 实跑:距离 25 → near 层)
  debug_inspect(
    lod.get_object_for_distance(25.0).unwrap().name == "near",
    content="true",
  )
  debug_inspect(
    lod.get_object_for_distance(60.0).unwrap().name == "mid",
    content="true",
  )
}

///|
test "LOD update:zoom 参与 + 正交相机入口" {
  let lod = @core.LOD::new()
  lod.add_level(lod_mk_object("near"), distance=10.0)
  lod.add_level(lod_mk_object("mid"), distance=50.0)
  lod.add_level(lod_mk_object("far"), distance=100.0)
  let cam = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 500.0)
  cam.obj.position = @math3d.Vector3::new(0.0, 0.0, 25.0)
  cam.obj.update_matrix()
  cam.obj.update_matrix_world(true)
  // three.cjs 实跑:zoom=0.5、dist=25 → currentLevel=1(距离除以 zoom=50)
  cam.zoom = 0.5
  lod.update(cam)
  debug_inspect(lod.get_current_level(), content="1")
  // 正交相机入口同式(zoom=1、dist=60 → level 1)
  cam.zoom = 1.0
  let oc = @core.OrthographicCamera::new(-2.0, 2.0, 2.0, -2.0, 0.1, 500.0)
  oc.obj.position = @math3d.Vector3::new(0.0, 0.0, 60.0)
  oc.obj.update_matrix()
  oc.obj.update_matrix_world(true)
  lod.update_orthographic(oc)
  debug_inspect(lod.get_current_level(), content="1")
}

///|
test "LOD hysteresis:层可见时阈值收窄(three.cjs 实跑同值)" {
  let lod = @core.LOD::new()
  lod.add_level(lod_mk_object("a"), distance=10.0)
  lod.add_level(lod_mk_object("b"), distance=100.0, hysteresis=0.5)
  let cam = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 500.0)
  lod.obj.update_matrix_world(true)
  // three.cjs 实跑:dist=45 → level0;dist=55 → 仍 level0 —— 切上取
  // 全阈值 100(hysteresis 只对"已可见层"收窄回切阈值:当前 b 不可见,
  // 阈值保持 100);dist=100 → level1;回落 dist=60(b 可见 → 阈值 50)
  // 仍 level1;dist=40 → 回落 level0
  for pair in [
    (45.0, 0),
    (55.0, 0),
    (100.0, 1),
    (60.0, 1),
    (40.0, 0),
  ] {
    let (d, level) = pair
    cam.obj.position = @math3d.Vector3::new(0.0, 0.0, d)
    cam.obj.update_matrix()
    cam.obj.update_matrix_world(true)
    lod.update(cam)
    debug_inspect(lod.get_current_level(), content=level.to_string())
  }
}

///|
test "LOD remove_level:按距离删除并摘节点(r186 removeLevel 同式)" {
  let lod = @core.LOD::new()
  lod.add_level(lod_mk_object("a"), distance=10.0)
  lod.add_level(lod_mk_object("b"), distance=100.0)
  // three.cjs 实跑:removeLevel(100)=true 后余 [10];removeLevel(999)=false
  debug_inspect(lod.remove_level(100.0), content="true")
  debug_inspect(lod.levels.length(), content="1")
  debug_inspect(lod.obj.children.length(), content="1")
  debug_inspect(lod.remove_level(999.0), content="false")
  // 单层/空层:update 不改可见性(r186 levels.length>1 门)
  let cam = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 500.0)
  cam.obj.update_matrix_world(true)
  lod.update(cam)
  debug_inspect(lod.levels[0].object.visible, content="true")
  debug_inspect(lod.get_current_level(), content="0")
}
