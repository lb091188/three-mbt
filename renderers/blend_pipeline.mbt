// A9 透明排序 + 渲染状态控制(计划 §2.3):blend/depth state 进 pipeline
// 缓存键。每条几何管线按 (family, blending, depth_write, depth_test) 组合
// 惰性建变体;字段→键/状态映射独立成纯函数,wbtest 锁死。
//
// blending→混合式(r186 WebGLState 同式):
//   NoBlending        → 关混合(replace)
//   NormalBlending    → color: SrcAlpha / OneMinusSrcAlpha,alpha: One /
//                       OneMinusSrcAlpha(wgpu_mbt enable_alpha_blend 原生同式)
//   AdditiveBlending  → color/alpha 均 SrcAlpha / One / Add(非预乘加法)
// depth→depth-stencil(three.js material.depthTest/depthWrite 同语义):
//   depth_test=true   → compare=Less,写深=depth_write
//   depth_test=false  → compare=Always 且不写深(GL 关深度测试后 depthMask
//                       不再生效;变体键同规整,免建冗余组合)

///|
/// 管线族标签(pipeline 缓存键组成部分;wbtest 锁数值)
const FAMILY_BASIC : Int = 0

///|
const FAMILY_LIT : Int = 1

///|
const FAMILY_SPRITE : Int = 2

///|
const FAMILY_LINE_STRIP : Int = 3

///|
const FAMILY_LINE_LIST : Int = 4

///|
/// blend/depth 组合 → 64 位 pipeline 缓存键(纯函数,编码 wbtest 锁:
/// bit0=depth_test、bit2=depth_write、bit4-7=blending、bit8+=family)
fn pipeline_cache_key(
  family : Int,
  blending : @core.Blending,
  depth_write : Bool,
  depth_test : Bool,
) -> UInt64 {
  let b : UInt64 = match blending {
    NoBlending => 0UL
    NormalBlending => 1UL
    AdditiveBlending => 2UL
  }
  (Int::to_uint64(family) << 8) |
  (b << 4) |
  (if depth_write { 4UL } else { 0UL }) |
  (if depth_test { 1UL } else { 0UL })
}

///|
/// 材质字段 → pipeline 缓存键(纯函数):blending 取 effective_blending
/// (Normal+不透明 → 无混合,r186 setMaterial 同式),depth_write 在
/// depth_test=false 时规整为关(键与状态一一对应,免冗余变体)
fn material_pipeline_key(family : Int, m : @core.Material) -> UInt64 {
  pipeline_cache_key(
    family,
    m.effective_blending(),
    m.depth_write && m.depth_test,
    m.depth_test,
  )
}

///|
/// 把 blend 与 depth-stencil 状态写入管线描述(变体创建共用;映射见
/// 文件头注释)
fn apply_blend_depth(
  b : @wgpu_mbt.RenderPipelineDescBuilder,
  blending : @core.Blending,
  depth_write : Bool,
  depth_test : Bool,
) -> Unit raise Error {
  match blending {
    NoBlending => b.disable_blend()
    NormalBlending => b.enable_alpha_blend()
    AdditiveBlending =>
      b.set_blend_components(
        @wgpu_mbt.BLEND_FACTOR_SRC_ALPHA,
        @wgpu_mbt.BLEND_FACTOR_ONE,
        @wgpu_mbt.BLEND_OPERATION_ADD,
        @wgpu_mbt.BLEND_FACTOR_SRC_ALPHA,
        @wgpu_mbt.BLEND_FACTOR_ONE,
        @wgpu_mbt.BLEND_OPERATION_ADD,
      )
  }
  let (write, compare) = if depth_test {
    (depth_write, @wgpu_mbt.COMPARE_FUNCTION_LESS)
  } else {
    (false, @wgpu_mbt.COMPARE_FUNCTION_ALWAYS)
  }
  b.set_depth_stencil(
    @wgpu_mbt.TextureFormat::from_u32(@wgpu_mbt.TEXTURE_FORMAT_DEPTH24_PLUS),
    depth_write_enabled=write,
    depth_compare_u32=compare,
  )
}

///|
/// 取或建管线变体:键=材质字段映射(见 material_pipeline_key),缓存
/// 未命中才建(惰性;构造期已把各族默认变体入缓存,首帧热路径免建)。
/// 阴影管线只写深度无色彩输出,不参与混合,不进此缓存
fn WebGPURenderer::ensure_pipeline(
  self : WebGPURenderer,
  family : Int,
  m : @core.Material,
) -> @wgpu_mbt.RenderPipeline raise Error {
  let key = material_pipeline_key(family, m)
  match self.pipeline_cache.get(key) {
    Some(p) => p
    None => {
      let blending = m.effective_blending()
      let depth_write = m.depth_write && m.depth_test
      let depth_test = m.depth_test
      let p = match family {
        f if f == FAMILY_LIT =>
          create_lit_pipeline(
            self.device,
            self.format,
            self.bgl,
            self.tex_bgl,
            self.shadow_bgl,
            blending,
            depth_write,
            depth_test,
          )
        f if f == FAMILY_SPRITE =>
          create_sprite_pipeline(
            self.device,
            self.format,
            self.bgl,
            self.tex_bgl,
            blending,
            depth_write,
            depth_test,
          )
        f if f == FAMILY_LINE_STRIP =>
          create_line_pipeline(
            self.device,
            self.format,
            self.bgl,
            self.tex_bgl,
            @wgpu_mbt.PRIMITIVE_TOPOLOGY_LINE_STRIP,
            blending,
            depth_write,
            depth_test,
          )
        f if f == FAMILY_LINE_LIST =>
          create_line_pipeline(
            self.device,
            self.format,
            self.bgl,
            self.tex_bgl,
            @wgpu_mbt.PRIMITIVE_TOPOLOGY_LINE_LIST,
            blending,
            depth_write,
            depth_test,
          )
        _ =>
          create_basic_pipeline(
            self.device,
            self.format,
            self.bgl,
            self.tex_bgl,
            blending,
            depth_write,
            depth_test,
          )
      }
      self.pipeline_cache.set(key, p)
      p
    }
  }
}

///|
/// 节点视深(纯函数,wbtest 锁):节点世界原点经视图矩阵变换取 -z。
/// 相机看向 -z,视深越大越远;three.js 排序键同源(其用 NDC z,透视
/// 投影下与视深单调等价,正交投影下二者只差仿射,序一致)
fn node_view_depth(view : @math3d.Matrix4, node : @core.Object3D) -> Double {
  let e = node.matrix_world.e
  let p = view.apply_point(@math3d.Vector3::new(e[12], e[13], e[14]))
  -p.z
}

///|
/// 两遍制绘制序列(纯函数,wbtest 锁;A9):不透明桶按视深升序
/// front-to-back(近先画,早 z 剔除省片元),透明桶按视深降序
/// back-to-front(alpha 混合的正确次序);同深按节点 id 升序定序
/// (three.js painter/reversePainterStable 的 id 兜底同口径,结果确定
/// 不依赖排序稳定性)。透明桶内不做逐三角排序 —— three.js 同口径,
/// 桶序即绘制序。入参数组不被修改,返回新数组
fn sort_draw_buckets(
  view : @math3d.Matrix4,
  opaque_nodes : Array[@core.Object3D],
  transparent_nodes : Array[@core.Object3D],
) -> (Array[@core.Object3D], Array[@core.Object3D]) {
  fn keyed(nodes : Array[@core.Object3D]) -> Array[(Double, UInt64, @core.Object3D)] {
    let ks : Array[(Double, UInt64, @core.Object3D)] = []
    for o in nodes {
      ks.push((node_view_depth(view, o), o.id, o))
    }
    ks
  }

  fn cmp(a : (Double, UInt64, @core.Object3D), b : (Double, UInt64, @core.Object3D)) -> Int {
    if a.0 < b.0 {
      -1
    } else if a.0 > b.0 {
      1
    } else if a.1 < b.1 {
      -1
    } else if a.1 > b.1 {
      1
    } else {
      0
    }
  }

  let op = keyed(opaque_nodes)
  op.sort_by(cmp)
  let tr = keyed(transparent_nodes)
  // 透明桶:视深降序,同深仍按 id 升序兜底(r186 reversePainterSortStable
  // 同口径 —— 不能简单取反 cmp,否则 id 兜底也被翻转)
  tr.sort_by(fn(a, b) {
    if a.0 > b.0 {
      -1
    } else if a.0 < b.0 {
      1
    } else if a.1 < b.1 {
      -1
    } else if a.1 > b.1 {
      1
    } else {
      0
    }
  })
  (
    op.map(fn(k) { k.2 }),
    tr.map(fn(k) { k.2 }),
  )
}
