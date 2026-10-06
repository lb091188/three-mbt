// renderers 包白盒测试:A9 透明排序 + 渲染状态控制。
// 锁两件事:①材质字段 → pipeline 缓存键映射(键编码与 effective_blending/
// depth 规整);②两遍制绘制序列(不透明视深升序 / 透明视深降序,同深 id 兜底)。
// 另锁 opacity 进 basic/lit uniform 的编码偏移。

///|
/// 从字节序列按小端读回 f32
fn read_blend_f32_at(bs : Bytes, off : Int) -> Double {
  let bits = bs[off].to_uint() |
    (bs[off + 1].to_uint() << 8) |
    (bs[off + 2].to_uint() << 16) |
    (bs[off + 3].to_uint() << 24)
  Float::reinterpret_from_uint(bits).to_double()
}

///|
test "pipeline_cache_key:位编码锁(bit0=depth_test bit2=depth_write bit4+7=blending bit8+族)" {
  debug_inspect(FAMILY_BASIC == 0 && FAMILY_LIT == 1, content="true")
  debug_inspect(
    FAMILY_SPRITE == 2 && FAMILY_LINE_STRIP == 3 && FAMILY_LINE_LIST == 4,
    content="true",
  )
  // 无混合+写深+测深(basic/lit/line 默认)= 0b101 = 5
  debug_inspect(
    pipeline_cache_key(0, @core.NoBlending, true, true) == 5UL,
    content="true",
  )
  debug_inspect(
    pipeline_cache_key(1, @core.NoBlending, true, true) == 261UL,
    content="true",
  )
  debug_inspect(
    pipeline_cache_key(3, @core.NoBlending, true, true) == 773UL,
    content="true",
  )
  // Normal 混合+写关+测深(sprite 默认)= 0b1_0001 <<8 族2 → 529
  debug_inspect(
    pipeline_cache_key(2, @core.NormalBlending, false, true) == 529UL,
    content="true",
  )
  // 加法混合+写关+测深 = 0b10_0001 = 33
  debug_inspect(
    pipeline_cache_key(0, @core.AdditiveBlending, false, true) == 33UL,
    content="true",
  )
  // 测深关(写位规整后恒 0)+ 无混合 = 0
  debug_inspect(
    pipeline_cache_key(0, @core.NoBlending, false, false) == 0UL,
    content="true",
  )
}

///|
test "material_pipeline_key:六构造器默认值映射" {
  // Basic/LineBasic/Lambert:不透明 + Normal → 生效无混合,写深测深
  let basic = @core.Material::basic(@math3d.Color::red())
  debug_inspect(
    material_pipeline_key(FAMILY_BASIC, basic) == 5UL,
    content="true",
  )
  let line = @core.Material::line_basic(@math3d.Color::white())
  debug_inspect(
    material_pipeline_key(FAMILY_LINE_STRIP, line) == 773UL,
    content="true",
  )
  let lambert = @core.Material::lambert(
    @math3d.Color::white(),
    @math3d.Color::black(),
  )
  debug_inspect(
    material_pipeline_key(FAMILY_LIT, lambert) == 261UL,
    content="true",
  )
  // Sprite/Particle:transparent=true + Normal + 写关 + 测深(A8 既有行为)
  let sprite = @core.Material::sprite(@math3d.Color::white())
  debug_inspect(
    material_pipeline_key(FAMILY_SPRITE, sprite) == 529UL,
    content="true",
  )
  let particle = @core.Material::particle(@math3d.Color::white())
  debug_inspect(
    material_pipeline_key(FAMILY_SPRITE, particle) == 529UL,
    content="true",
  )
}

///|
test "material_pipeline_key:transparent/blending/depth 字段驱动" {
  // transparent=true + Normal → 生效 Normal、写深仍开(three.js 同:透明
  // 不隐含关写深,Sprite 材质类才默认关)
  let glass = @core.Material::basic(@math3d.Color::blue())
  glass.transparent = true
  debug_inspect(
    material_pipeline_key(FAMILY_BASIC, glass) == 21UL,
    content="true",
  )
  // AdditiveBlending 不论 transparent 与否都生效(three.js setMaterial:
  // 只有 Normal+不透明 才折叠成无混合);Basic 默认写深开 → 键含写深位
  let add1 = @core.Material::basic(@math3d.Color::new(1.0, 1.0, 0.0))
  add1.blending = AdditiveBlending
  let add2 = @core.Material::basic(@math3d.Color::new(1.0, 1.0, 0.0))
  add2.transparent = true
  add2.blending = AdditiveBlending
  debug_inspect(
    material_pipeline_key(FAMILY_BASIC, add1) == 37UL,
    content="true",
  )
  debug_inspect(
    material_pipeline_key(FAMILY_BASIC, add2) == 37UL,
    content="true",
  )
  debug_inspect(
    add1.effective_blending() is AdditiveBlending,
    content="true",
  )
  // depth_test=false 规整写关:同键复用(compare=Always 且不写深)
  let nodepth = @core.Material::basic(@math3d.Color::green())
  nodepth.depth_test = false
  debug_inspect(
    material_pipeline_key(FAMILY_BASIC, nodepth) == 0UL,
    content="true",
  )
  // depth_write=false 单独关:测深保持,写关(compare=Less+写关)
  let nowrite = @core.Material::basic(@math3d.Color::green())
  nowrite.depth_write = false
  debug_inspect(
    material_pipeline_key(FAMILY_BASIC, nowrite) == 1UL,
    content="true",
  )
  // 精灵加法(three.js AdditiveBlending 粒子常用):Normal 覆盖为加法
  let add_sprite = @core.Material::sprite(@math3d.Color::white())
  add_sprite.blending = AdditiveBlending
  debug_inspect(
    material_pipeline_key(FAMILY_SPRITE, add_sprite) == 545UL,
    content="true",
  )
}

///|
test "uniform_bytes:alpha 槽写材质不透明度(偏移 76)" {
  let identity = @math3d.Matrix4::identity()
  let ub = uniform_bytes(
    identity,
    @math3d.Color::new(0.25, 0.5, 0.75),
    0.35,
  )
  debug_inspect(ub.length() == 80, content="true")
  debug_inspect(read_blend_f32_at(ub, 64) == 0.25, content="true")
  debug_inspect(read_blend_f32_at(ub, 72) == 0.75, content="true")
  debug_inspect(
    (read_blend_f32_at(ub, 76) - 0.35).abs() < 0.000001,
    content="true",
  )
}

///|
test "lit_uniform_bytes:漫反射 alpha 槽 = 材质 opacity(偏移 220)" {
  let identity = @math3d.Matrix4::identity()
  let material = @core.Material::lambert(
    @math3d.Color::red(),
    @math3d.Color::black(),
  )
  // 默认 opacity=1 与旧行为逐位一致
  let ub1 = lit_uniform_bytes(
    identity,
    identity,
    identity,
    identity,
    @math3d.Vector3::zero(),
    material,
    @core.SceneLights::empty(),
    None,
    identity,
    false,
  )
  debug_inspect(read_blend_f32_at(ub1, 220) == 1.0, content="true")
  // 半透明 Lambert:alpha 跟随 opacity
  material.opacity = 0.35
  let ub2 = lit_uniform_bytes(
    identity,
    identity,
    identity,
    identity,
    @math3d.Vector3::zero(),
    material,
    @core.SceneLights::empty(),
    None,
    identity,
    false,
  )
  debug_inspect(
    (read_blend_f32_at(ub2, 220) - 0.35).abs() < 0.000001,
    content="true",
  )
}

///|
test "node_view_depth:视深 = 视图空间 -z,越大越远" {
  // 恒等视图(相机在原点看向 -z):节点在 z=-1/-5/-10 → 视深 1/5/10
  let view = @math3d.Matrix4::identity()
  let node_a = @core.Mesh::new(
    @core.BufferGeometry::from_positions([
      -1.0, -1.0, -1.0, 1.0, -1.0, -1.0, 0.0, 1.0, -1.0,
    ]),
    @core.Material::basic(@math3d.Color::red()),
  )
  node_a.position = @math3d.Vector3::new(0.0, 0.0, -1.0)
  node_a.update_matrix_world(true)
  debug_inspect(
    (node_view_depth(view, node_a) - 1.0).abs() < 0.000000001,
    content="true",
  )
  let node_b = @core.Mesh::new(
    @core.BufferGeometry::from_positions([
      -1.0, -1.0, -1.0, 1.0, -1.0, -1.0, 0.0, 1.0, -1.0,
    ]),
    @core.Material::basic(@math3d.Color::red()),
  )
  node_b.position = @math3d.Vector3::new(0.0, 0.0, -10.0)
  node_b.update_matrix_world(true)
  debug_inspect(
    (node_view_depth(view, node_b) - 10.0).abs() < 0.000000001,
    content="true",
  )
  // 相机在 (0,0,5)(视图平移 -5):z=-10 的节点视深 15、z=0 的视深 5
  let cam = @core.PerspectiveCamera::new(60.0, 1.5, 0.1, 100.0)
  cam.obj.position = @math3d.Vector3::new(0.0, 0.0, 5.0)
  let view5 = cam.view_matrix()
  debug_inspect(
    (node_view_depth(view5, node_b) - 15.0).abs() < 0.000000001,
    content="true",
  )
  node_a.position = @math3d.Vector3::new(0.0, 0.0, 0.0)
  node_a.update_matrix_world(true)
  debug_inspect(
    (node_view_depth(view5, node_a) - 5.0).abs() < 0.000000001,
    content="true",
  )
  // 相机身后节点:视深为负(排序上先于一切正视深 = 相机最近处)
  node_a.position = @math3d.Vector3::new(0.0, 0.0, 8.0)
  node_a.update_matrix_world(true)
  debug_inspect(
    (node_view_depth(view5, node_a) + 3.0).abs() < 0.000000001,
    content="true",
  )
}

///|
test "sort_draw_buckets:不透明升序 F2B、透明降序 B2F、同深 id 兜底" {
  let view = @math3d.Matrix4::identity()
  fn box_at(
    z : Double,
    transparent : Bool,
  ) -> @core.Object3D {
    let m = @core.Material::basic(@math3d.Color::red())
    m.transparent = transparent
    let o = @core.Mesh::new(
      @core.BufferGeometry::from_positions([
        -1.0, -1.0, -1.0, 1.0, -1.0, -1.0, 0.0, 1.0, -1.0,
      ]),
      m,
    )
    o.position = @math3d.Vector3::new(0.0, 0.0, z)
    o.update_matrix_world(true)
    o
  }

  // 不透明:z=-10(深10)/-5(深5)/-1(深1)→ 升序 [-1,-5,-10]
  let op1 = box_at(-10.0, false)
  let op2 = box_at(-5.0, false)
  let op3 = box_at(-1.0, false)
  // 透明:同三深度 → 降序 [-10,-5,-1]
  let tr1 = box_at(-10.0, true)
  let tr2 = box_at(-5.0, true)
  let tr3 = box_at(-1.0, true)
  let (op, tr) = sort_draw_buckets(view, [op1, op2, op3], [tr1, tr2, tr3])
  debug_inspect(
    op[0].id == op3.id && op[1].id == op2.id && op[2].id == op1.id,
    content="true",
  )
  debug_inspect(
    tr[0].id == tr1.id && tr[1].id == tr2.id && tr[2].id == tr3.id,
    content="true",
  )
  // 同视深:两桶均按节点 id 升序兜底(结果确定,不依赖排序稳定性)
  let a = box_at(-7.0, false)
  let b = box_at(-7.0, false)
  let c = box_at(-7.0, true)
  let d = box_at(-7.0, true)
  let (op2b, tr2b) = sort_draw_buckets(view, [b, a], [d, c])
  debug_inspect(op2b[0].id == a.id && op2b[1].id == b.id, content="true")
  debug_inspect(tr2b[0].id == c.id && tr2b[1].id == d.id, content="true")
  // 输出规模与入参一致
  debug_inspect(op.length() == 3 && tr.length() == 3, content="true")
}
