// three.js BoxHelper / Box3Helper 迁移:包围盒线框。
// BoxHelper 包住任意 Object3D 的世界轴对齐盒(含子树,随 update 重算);
// Box3Helper 可视化一个 Box3(几何为单位立方体,靠 position/scale 摆放)。
// Box3::set_from_object 依赖 core 层(Object3D),math3d 未迁(three.js 分层
// 同因),按 three.js Box3.setFromObject/expandByObject 语义在 helpers 层实现。

///| Box3 包围 Object3D 子树(three.js Box3.setFromObject 同式:先更新
///| 世界矩阵,遍历子树把每个 mesh 的几何位置经 matrix_world 变换后
///| 逐点 expand;无 mesh/空几何的节点自然跳过)
fn box3_from_object(object : @core.Object3D) -> @math3d.Box3 {
  object.update_matrix_world(false)
  let mut box = @math3d.Box3::empty()
  object.traverse(
    fn(o) {
      match o.mesh {
        Some(m) => {
          let n = m.geometry.vertex_count()
          let mut i = 0
          while i < n {
            let p = o.matrix_world.apply_point(
              @math3d.Vector3::new(
                m.geometry.positions[i * 3],
                m.geometry.positions[i * 3 + 1],
                m.geometry.positions[i * 3 + 2],
              ),
            )
            box = box.expand_by_point(p)
            i += 1
          }
        }
        None => ()
      }
      true
    },
  )
  box
}

///| 盒角点写入顺序(three.js BoxHelper.update 的 0..7 角序:
///| 0..3 为 +Z 面、4..7 为 -Z 面,均自 max.x/max.y 起绕)
fn box_helper_indices() -> Array[UInt] {
  [
    0U, 1U, 1U, 2U, 2U, 3U, 3U, 0U, 4U, 5U, 5U, 6U, 6U, 7U, 7U, 4U, 0U, 4U,
    1U, 5U, 2U, 6U, 3U, 7U,
  ]
}

///| 包围任意 Object3D 的世界轴对齐盒线框(three.js BoxHelper;
///| 8 顶点 + 24 索引的索引化线段对,update 重写 8 角点)
pub(all) struct BoxHelper {
  /// 线段对节点(挂到场景)
  obj : @core.Object3D
  /// 被包围对象(update 时重算其世界盒)
  mut object : @core.Object3D?
}

///| 构造并立即按 object 世界盒写入角点(three.js 默认 color=0xffff00)
pub fn BoxHelper::new(
  object : @core.Object3D,
  color~ : @math3d.Color = @math3d.Color::from_hex("ffff00").unwrap(),
) -> BoxHelper {
  let geometry : @core.BufferGeometry = {
    positions: Array::make(8 * 3, 0.0),
    normals: [],
    uvs: [],
    colors: [],
    indices: box_helper_indices(),
  }
  let obj = @core.LineSegments::new(geometry, @core.Material::line_basic(color))
  obj.name = "BoxHelper"
  let helper : BoxHelper = { obj, object: Some(object) }
  helper.update()
  helper
}

///| 按当前 object 世界盒重写 8 角点(three.js update 同式:空盒提前返回;
///| 角序 0=(max,max,max) 起,逐轴翻转,与 box_helper_indices 配套)
pub fn BoxHelper::update(self : BoxHelper) -> Unit {
  match self.object {
    Some(o) => {
      let box = box3_from_object(o)
      if box.is_empty() {
        return
      }
      let min = box.min
      let max = box.max
      let ps = self.obj.mesh.unwrap().geometry.positions
      // (0..7) → (x,y,z 各取 max/min):000→max 三元组起按位翻转
      let xs = [max.x, min.x, min.x, max.x, max.x, min.x, min.x, max.x]
      let ys = [max.y, max.y, min.y, min.y, max.y, max.y, min.y, min.y]
      let zs = [max.z, max.z, max.z, max.z, min.z, min.z, min.z, min.z]
      for i in 0..<8 {
        ps[i * 3] = xs[i]
        ps[i * 3 + 1] = ys[i]
        ps[i * 3 + 2] = zs[i]
      }
    }
    None => ()
  }
}

///| 换被包围对象并立即更新(three.js setFromObject 同式,返回自身)
pub fn BoxHelper::set_from_object(
  self : BoxHelper,
  object : @core.Object3D,
) -> BoxHelper {
  self.object = Some(object)
  self.update()
  self
}

///| 可视化一个 Box3(three.js Box3Helper:单位立方体几何 ±1,update 按
///| box 中心/半尺寸摆 position/scale;空盒不动)
pub(all) struct Box3Helper {
  /// 线段对节点(挂到场景)
  obj : @core.Object3D
  /// 被可视化的盒(Box3 不可变风格,换盒直接赋值字段后调 update)
  mut box : @math3d.Box3
}

///| 构造(three.js 几何为 ±1 单位立方体 8 顶点 + 24 索引,默认 color=0xffff00;
///| three.js 在 updateMatrixWorld 里摆位,本仓 TRS 重建式节点改为显式 update)
pub fn Box3Helper::new(
  box : @math3d.Box3,
  color~ : @math3d.Color = @math3d.Color::from_hex("ffff00").unwrap(),
) -> Box3Helper {
  let positions : Array[Double] = [
    1.0, 1.0, 1.0, -1.0, 1.0, 1.0, -1.0, -1.0, 1.0, 1.0, -1.0, 1.0, 1.0, 1.0,
    -1.0, -1.0, 1.0, -1.0, -1.0, -1.0, -1.0, 1.0, -1.0, -1.0,
  ]
  let geometry : @core.BufferGeometry = {
    positions,
    normals: [],
    uvs: [],
    colors: [],
    indices: box_helper_indices(),
  }
  let obj = @core.LineSegments::new(geometry, @core.Material::line_basic(color))
  obj.name = "Box3Helper"
  let helper : Box3Helper = { obj, box }
  helper.update()
  helper
}

///| 按盒中心/半尺寸摆位(three.js updateMatrixWorld 同式:position=center、
///| scale=size·0.5;空盒提前返回)
pub fn Box3Helper::update(self : Box3Helper) -> Unit {
  if self.box.is_empty() {
    return
  }
  self.obj.position = self.box.get_center()
  self.obj.scale = self.box.get_size().multiply_scalar(0.5)
  self.obj.update_matrix()
}
