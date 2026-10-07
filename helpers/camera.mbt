// three.js CameraHelper 迁移:透视相机视锥线段对(struct 形态持 update)。
// 顶点按投影矩阵逆变换(透视除法)解到相机局部空间:三个.js Vector3.unproject
// 在 matrixWorld=单位 时即 P⁻¹·p;helper 根节点 TRS 取自相机世界矩阵,
// 场景中与相机姿态同步。
// 坐标系分支坍缩记档:three.js r186 按 camera.coordinateSystem 取
// nearZ/farZ(WebGL:-1/1;WebGPU:0/1),本仓渲染器与 make_perspective 自始
// 为 WebGPU 裁剪域 z∈[0,1],按 WebGPUCoordinateSystem 单路径取 nearZ=0、farZ=1
// (reversedDepth 分支同样坍缩,不迁)。

///| 透视相机视锥指示器(three.js CameraHelper):25 条线段 50 顶点,
///| point_map 记录各命名点(n1..n4/f1..f4/u1..u3/c/t/p/cn/cf 族)
///| 到顶点索引的映射(update 时按投影矩阵逆重写)
pub(all) struct CameraHelper {
  /// 线段对节点(挂到场景)
  obj : @core.Object3D
  /// 被可视化的相机
  camera : @core.PerspectiveCamera
  /// 命名点 → 顶点索引列表(three.js this.pointMap)
  point_map : Map[String, Array[Int]]
}

///| CameraHelper 内部:按 three.js 构造序登记一条线段(addLine/addPoint 同式,
///| 顶点先置 0,索引记入 point_map)
fn camera_helper_add_line(
  positions : Array[Double],
  colors : Array[Double],
  point_map : Map[String, Array[Int]],
  a : String,
  b : String,
) -> Unit {
  camera_helper_add_point(positions, colors, point_map, a)
  camera_helper_add_point(positions, colors, point_map, b)
}

fn camera_helper_add_point(
  positions : Array[Double],
  colors : Array[Double],
  point_map : Map[String, Array[Int]],
  id : String,
) -> Unit {
  positions.push(0.0)
  positions.push(0.0)
  positions.push(0.0)
  colors.push(0.0)
  colors.push(0.0)
  colors.push(0.0)
  let entry = match point_map.get(id) {
    Some(arr) => arr
    None => {
      let arr : Array[Int] = []
      point_map[id] = arr
      arr
    }
  }
  entry.push(positions.length() / 3 - 1)
}

///| 构造(three.js 同参序:先建几何骨架,再 update 解投影,最后按
///| frustum=0xffaa00/cone=0xff0000/up=0x00aaff/target=0xffffff/cross=0x333333 上色)
pub fn CameraHelper::new(
  camera : @core.PerspectiveCamera,
) -> CameraHelper {
  let positions : Array[Double] = []
  let colors : Array[Double] = []
  let point_map : Map[String, Array[Int]] = Map([])
  // near
  camera_helper_add_line(positions, colors, point_map, "n1", "n2")
  camera_helper_add_line(positions, colors, point_map, "n2", "n4")
  camera_helper_add_line(positions, colors, point_map, "n4", "n3")
  camera_helper_add_line(positions, colors, point_map, "n3", "n1")
  // far
  camera_helper_add_line(positions, colors, point_map, "f1", "f2")
  camera_helper_add_line(positions, colors, point_map, "f2", "f4")
  camera_helper_add_line(positions, colors, point_map, "f4", "f3")
  camera_helper_add_line(positions, colors, point_map, "f3", "f1")
  // sides
  camera_helper_add_line(positions, colors, point_map, "n1", "f1")
  camera_helper_add_line(positions, colors, point_map, "n2", "f2")
  camera_helper_add_line(positions, colors, point_map, "n3", "f3")
  camera_helper_add_line(positions, colors, point_map, "n4", "f4")
  // cone
  camera_helper_add_line(positions, colors, point_map, "p", "n1")
  camera_helper_add_line(positions, colors, point_map, "p", "n2")
  camera_helper_add_line(positions, colors, point_map, "p", "n3")
  camera_helper_add_line(positions, colors, point_map, "p", "n4")
  // up
  camera_helper_add_line(positions, colors, point_map, "u1", "u2")
  camera_helper_add_line(positions, colors, point_map, "u2", "u3")
  camera_helper_add_line(positions, colors, point_map, "u3", "u1")
  // target
  camera_helper_add_line(positions, colors, point_map, "c", "t")
  camera_helper_add_line(positions, colors, point_map, "p", "c")
  // cross
  camera_helper_add_line(positions, colors, point_map, "cn1", "cn2")
  camera_helper_add_line(positions, colors, point_map, "cn3", "cn4")
  camera_helper_add_line(positions, colors, point_map, "cf1", "cf2")
  camera_helper_add_line(positions, colors, point_map, "cf3", "cf4")
  let geometry = @core.BufferGeometry::from_positions(positions)
  geometry.set_colors(colors)
  let material = @core.Material::line_basic(@math3d.Color::white())
  material.vertex_colors = true
  let obj = @core.LineSegments::new(geometry, material)
  obj.name = "CameraHelper"
  let helper : CameraHelper = { obj, camera, point_map }
  // three.js 构造先刷新相机投影矩阵再 update;set_colors 返回自身,构造内忽略
  camera.update_projection_matrix()
  helper.update()
  ignore(
    helper.set_colors(
      @math3d.Color::from_hex("ffaa00").unwrap(),
      @math3d.Color::from_hex("ff0000").unwrap(),
      @math3d.Color::from_hex("00aaff").unwrap(),
      @math3d.Color::white(),
      @math3d.Color::from_hex("333333").unwrap(),
    ),
  )
  helper
}

///| 五组配色(three.js setColors 同式:按顶点序 0..23 视锥、24..31 锥线、
///| 32..37 up、38..39 target、40..49 cross 分段填色)
pub fn CameraHelper::set_colors(
  self : CameraHelper,
  frustum : @math3d.Color,
  cone : @math3d.Color,
  up : @math3d.Color,
  target : @math3d.Color,
  cross : @math3d.Color,
) -> CameraHelper {
  let cs = self.obj.mesh.unwrap().geometry.colors
  for i in 0..<50 {
    let c = if i < 24 {
      frustum
    } else if i < 32 {
      cone
    } else if i < 38 {
      up
    } else if i < 40 {
      target
    } else {
      cross
    }
    cs[i * 3] = c.r
    cs[i * 3 + 1] = c.g
    cs[i * 3 + 2] = c.b
  }
  self
}

///| 按相机投影矩阵逆解算各命名点(three.js update 同式:w=h=1,NDC 点经
///| P⁻¹·p(含透视除法)得相机局部坐标;WebGPU 裁剪域 nearZ=0/farZ=1;
///| 根节点 TRS 同步相机世界矩阵)
pub fn CameraHelper::update(self : CameraHelper) -> Unit {
  let projection_inverse = self.camera.projection_matrix.invert()
  self.camera.obj.update_world_matrix(true, false)
  let (pos, quat, scale) = self.camera.obj.matrix_world.decompose()
  self.obj.position = pos
  self.obj.rotation = quat
  self.obj.scale = scale
  self.obj.update_matrix()
  let near_z = 0.0
  let far_z = 1.0
  let w = 1.0
  let h = 1.0
  fn set_point(
    self_ : CameraHelper,
    proj_inv : @math3d.Matrix4,
    point : String,
    x : Double,
    y : Double,
    z : Double,
  ) -> Unit {
    let v = proj_inv.apply_point(@math3d.Vector3::new(x, y, z))
    match self_.point_map.get(point) {
      Some(points) => {
        let ps = self_.obj.mesh.unwrap().geometry.positions
        for i in points {
          ps[i * 3] = v.x
          ps[i * 3 + 1] = v.y
          ps[i * 3 + 2] = v.z
        }
      }
      None => ()
    }
  }
  // center / target
  set_point(self, projection_inverse, "c", 0.0, 0.0, near_z)
  set_point(self, projection_inverse, "t", 0.0, 0.0, far_z)
  // near
  set_point(self, projection_inverse, "n1", -w, -h, near_z)
  set_point(self, projection_inverse, "n2", w, -h, near_z)
  set_point(self, projection_inverse, "n3", -w, h, near_z)
  set_point(self, projection_inverse, "n4", w, h, near_z)
  // far
  set_point(self, projection_inverse, "f1", -w, -h, far_z)
  set_point(self, projection_inverse, "f2", w, -h, far_z)
  set_point(self, projection_inverse, "f3", -w, h, far_z)
  set_point(self, projection_inverse, "f4", w, h, far_z)
  // up
  set_point(self, projection_inverse, "u1", w * 0.7, h * 1.1, near_z)
  set_point(self, projection_inverse, "u2", -w * 0.7, h * 1.1, near_z)
  set_point(self, projection_inverse, "u3", 0.0, h * 2.0, near_z)
  // cross
  set_point(self, projection_inverse, "cf1", -w, 0.0, far_z)
  set_point(self, projection_inverse, "cf2", w, 0.0, far_z)
  set_point(self, projection_inverse, "cf3", 0.0, -h, far_z)
  set_point(self, projection_inverse, "cf4", 0.0, h, far_z)
  set_point(self, projection_inverse, "cn1", -w, 0.0, near_z)
  set_point(self, projection_inverse, "cn2", w, 0.0, near_z)
  set_point(self, projection_inverse, "cn3", 0.0, -h, near_z)
  set_point(self, projection_inverse, "cn4", 0.0, h, near_z)
}
