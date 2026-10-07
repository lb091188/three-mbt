// three.js HemisphereLightHelper 迁移:半球光指示器 = 八面体双色线框。
// three.js 用 OctahedronGeometry + MeshBasicMaterial({wireframe:true,
// vertexColors:true});本仓渲染器无 wireframe 网格管线(不改渲染器),
// 按 three.js wireframe 渲染语义(逐三角输出三条边,共享边随两侧面各画一次)
// 展开为 LineSegments + LineBasic 顶点色 —— 线管线既有顶点色通道承接。
// 上/下半色:three.js 按 soup 顶点序前半=sky、后半=ground(即前 4 面/后 4 面),
// 逐面展开时同式保留。

///| 共享:几何逐三角边展开(three.js material.wireframe=true 渲染语义:
///| 每个三角出 (a,b)(b,c)(c,a) 三条边;索引化按索引三元组、非索引化按
///| 顶点三连取三角)。positions 输出 xyz 连续;face_of_vertex 给出时同步
///| 记录每个输出顶点所属三角序(供按面上色)
fn helper_edge_positions(
  geometry : @core.BufferGeometry,
  positions : Array[Double],
  face_of_vertex : Array[Int]?,
) -> Unit {
  let indexed = geometry.indices.length() > 0
  let tri_count = if indexed {
    geometry.indices.length() / 3
  } else {
    geometry.vertex_count() / 3
  }
  fn vertex_at(i : Int) -> @math3d.Vector3 {
    let src = if indexed {
      geometry.indices[i].reinterpret_as_int()
    } else {
      i
    }
    @math3d.Vector3::new(
      geometry.positions[src * 3],
      geometry.positions[src * 3 + 1],
      geometry.positions[src * 3 + 2],
    )
  }
  fn push(v : @math3d.Vector3, face : Int) -> Unit {
    positions.push(v.x)
    positions.push(v.y)
    positions.push(v.z)
    match face_of_vertex {
      Some(arr) => arr.push(face)
      None => ()
    }
  }
  for f in 0..<tri_count {
    let a = vertex_at(f * 3)
    let b = vertex_at(f * 3 + 1)
    let c = vertex_at(f * 3 + 2)
    push(a, f)
    push(b, f)
    push(b, f)
    push(c, f)
    push(c, f)
    push(a, f)
  }
}

///| 半球光指示器(three.js HemisphereLightHelper)
pub(all) struct HemisphereLightHelper {
  /// 根节点(挂到场景;TRS 跟随光源世界矩阵,需直挂场景根)
  obj : @core.Object3D
  /// 被可视化的光源
  light : @lights.HemisphereLight
  /// 八面体双色线框(展开后的 LineSegments 子节点)
  mesh : @core.Object3D
  /// 显式颜色(None=上/下按光源 sky/ground 双色顶点色)
  color : @math3d.Color?
}

///| 构造(three.js 同式:OctahedronGeometry(size) 先绕 Y 转 90°(色序不随
/// 旋转变化),再挂线框子节点;color 未给出时材质 vertex_colors=true)
pub fn HemisphereLightHelper::new(
  light : @lights.HemisphereLight,
  size~ : Double = 1.0,
  color? : @math3d.Color,
) -> HemisphereLightHelper {
  let obj = @core.Object3D::new()
  obj.name = "HemisphereLightHelper"
  let geometry = @geometries.octahedron(size, 0)
  // rotateY(π/2):(x,z) → (x·cos+z·sin, -x·sin+z·cos)
  let c = @math.cos(@math.PI * 0.5)
  let s = @math.sin(@math.PI * 0.5)
  for i in 0..<geometry.vertex_count() {
    let x = geometry.positions[i * 3]
    let z = geometry.positions[i * 3 + 2]
    geometry.positions[i * 3] = x * c + z * s
    geometry.positions[i * 3 + 2] = -x * s + z * c
  }
  // 逐面边展开(8 面 × 3 边 × 2 端点 = 48 顶点),face 序供双色分配
  let edge_positions : Array[Double] = []
  let edge_faces : Array[Int] = []
  helper_edge_positions(geometry, edge_positions, Some(edge_faces))
  let edge_geometry = @core.BufferGeometry::from_positions(edge_positions)
  let edge_colors = Array::make(edge_positions.length(), 0.0)
  edge_geometry.set_colors(edge_colors)
  let material = @core.Material::line_basic(@math3d.Color::white())
  material.fog = false
  match color {
    Some(_) => ()
    None => material.vertex_colors = true
  }
  let mesh = @core.LineSegments::new(edge_geometry, material)
  obj.add(mesh)
  let helper : HemisphereLightHelper = { obj, light, mesh, color }
  helper.update()
  helper
}

///| 更新(three.js update 同式:color 未给出时按 soup 序前半 sky/后半
///| ground 逐面写顶点色;根 TRS 跟随光源世界矩阵;线框 lookAt 光源位置
///| 的反向(three.js mesh.lookAt(-lightPos)))
pub fn HemisphereLightHelper::update(
  self : HemisphereLightHelper,
) -> Unit {
  match self.color {
    Some(c) => self.mesh.mesh.unwrap().material.color = c
    None => {
      self.light.obj.update_world_matrix(true, false)
      let sky = self.light.color
      let ground = self.light.ground_color
      let m = self.mesh.mesh.unwrap()
      let face_count = m.geometry.vertex_count() / 6
      for f in 0..<face_count {
        // 前 half 面 = sky(与 three.js soup 顶点前半同式)
        let color = if f < face_count / 2 { sky } else { ground }
        for k in 0..<6 {
          m.geometry.colors[(f * 6 + k) * 3] = color.r
          m.geometry.colors[(f * 6 + k) * 3 + 1] = color.g
          m.geometry.colors[(f * 6 + k) * 3 + 2] = color.b
        }
      }
    }
  }
  // 根 TRS = 光源世界矩阵 + 线框 lookAt(-光源世界位置)
  self.light.obj.update_world_matrix(true, false)
  let (p, q, s) = self.light.obj.matrix_world.decompose()
  self.obj.position = p
  self.obj.rotation = q
  self.obj.scale = s
  self.obj.update_world_matrix(true, false)
  let light_pos = self.light.obj.matrix_world.apply_point(
    @math3d.Vector3::zero(),
  )
  let q_world = helper_look_at_quat(light_pos, light_pos.negate())
  self.mesh.rotation = helper_world_to_local_quat(
    self.obj.matrix_world,
    q_world,
  )
  self.mesh.update_matrix()
}
