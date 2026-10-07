// three.js Object3D 迁移:场景图节点(变换层级)。
// local 矩阵按 three.js 约定 compose 为 T * R * S(列主序作用于列向量)。

// 节点唯一 id 发号器(同一性判定与调试用)
let next_node_id : Ref[UInt64] = Ref(0UL)

///| 场景图节点:变换、层级与可见性
pub(all) struct Object3D {
  /// 唯一 id(同一性判定)
  id : UInt64
  /// 平移(局部)
  mut position : @math3d.Vector3
  /// 旋转(四元数,局部)
  mut rotation : @math3d.Quaternion
  /// 缩放(局部)
  mut scale : @math3d.Vector3
  /// 局部矩阵(由 update_matrix 从 position/rotation/scale 重建)
  mut matrix : @math3d.Matrix4
  /// 世界矩阵(由 update_matrix_world 沿层级合成)
  mut matrix_world : @math3d.Matrix4
  mut visible : Bool
  mut name : String
  /// 渲染组件(几何+材质;None=纯组节点)
  mut mesh : Mesh?
  /// 自定义元数据(glTF extras;值统一字符串化 —— 游戏 GLB 用到
  /// type/wheelR/zone/armor 四键,Raycaster 与装配逻辑按此取)
  mut extras : Map[String, String]
  /// 上方向(lookAt 等朝向计算的参考轴;three.js Object3D.DEFAULT_UP
  /// 克隆所得,默认 (0,1,0))
  mut up : @math3d.Vector3
  /// 是否投射阴影(three.js Object3D.castShadow,默认 false;r186/r187dev
  /// Mesh 构造器不覆写该默认值,各类型同为 false)
  mut cast_shadow : Bool
  /// 是否接收阴影(three.js receiveShadow,默认 false,同上)。
  /// 【双字段记档】three.js 全场景图单一 castShadow/receiveShadow;
  /// 本仓渲染层消费 Mesh 渲染组件级同名字段(mesh.mbt,默认 true —— 比
  /// three.js 默认激进的既有设定,阴影管线需要),节点级这两个字段为
  /// Object3D API 对齐(默认 false,与 three.js 逐位同值),互不同步
  mut receive_shadow : Bool
  /// 是否参与视锥剔除(three.js frustumCulled,默认 true)
  mut frustum_culled : Bool
  /// 渲染顺序(three.js renderOrder,默认 0;透明桶内按视深降序、
  /// 同距按 render_order 升序,渲染层消费)
  mut render_order : Int
  /// 世界矩阵自动更新开关(three.js matrixWorldAutoUpdate,默认 true;
  /// false 时 update_matrix_world 跳过自身世界矩阵重算 —— 静态节点
  /// 优化路径,子树仍按 three.js 同式传播)
  mut matrix_world_auto_update : Bool
  /// 层集合(three.js layers;默认层 0 = 掩码 1。拾取过滤语义见
  /// raycaster.mbt 的 layers 门;掩码经方法改,勿整体替换本对象)
  layers : Layers
  /// 自定义用户数据(three.js userData 自由挂载)。【形态取舍记档】
  /// MoonBit 无动态对象,取 HashMap[String, Json] 的最小结构化形态:
  /// number/string/bool/null/array/object 均可承载(与 three.js
  /// JSON 可序列化数据同构),优于 extras 的 String map(丢结构);
  /// glTF extras 仍走 extras 字段(值字符串化,游戏按键取),
  /// copy/clone 深拷贝语义同 three.js JSON 往返意图
  user_data : @hashmap.HashMap[String, Json]
  /// 子节点(数组内容可变;父子互斥由 add/remove 维护)
  children : Array[Object3D]
  mut parent : Object3D?
}

///| 构造(单位变换)
pub fn Object3D::new() -> Object3D {
  next_node_id.val = next_node_id.val + 1UL
  {
    id: next_node_id.val,
    position: @math3d.Vector3::zero(),
    rotation: @math3d.Quaternion::identity(),
    scale: @math3d.Vector3::new(1.0, 1.0, 1.0),
    matrix: @math3d.Matrix4::identity(),
    matrix_world: @math3d.Matrix4::identity(),
    visible: true,
    name: "",
    mesh: None,
    extras: {},
    up: @math3d.Vector3::unit_y(),
    cast_shadow: false,
    receive_shadow: false,
    frustum_culled: true,
    render_order: 0,
    matrix_world_auto_update: true,
    layers: Layers::new(),
    user_data: @hashmap.HashMap([], capacity=8),
    children: [],
    parent: None,
  }
}

///| 从当前 position/rotation/scale 重建局部矩阵(T*R*S)
pub fn Object3D::update_matrix(self : Object3D) -> Unit {
  self.matrix = @math3d.Matrix4::make_translation(
    self.position.x,
    self.position.y,
    self.position.z,
  ).multiply(self.rotation.to_matrix4()).multiply(
    @math3d.Matrix4::make_scale(self.scale.x, self.scale.y, self.scale.z),
  )
}

///| 沿层级合成世界矩阵(父先于子;force 语义与 three.js 一致:
/// force=true 时无条件重算,否则 matrix_needs_update 细粒度标记 W3 再引入,
/// 首版统一重算,正确性优先)。
/// matrix_world_auto_update=false 时按 three.js 同式跳过自身世界矩阵
/// 重算(静态节点:世界矩阵由外部维护),force 向子树的传播不受影响 ——
/// three.js 外层条件(needsUpdate || force)成立即置 force=true,本仓
/// 未迁细粒度标记故外层恒真,force 实参当前为空操作(保留签名对齐,
/// W3 引入 matrixWorldNeedsUpdate 后生效)
pub fn Object3D::update_matrix_world(self : Object3D, force : Bool) -> Unit {
  ignore(force)
  self.update_matrix()
  if self.matrix_world_auto_update {
    match self.parent {
      Some(p) => self.matrix_world = p.matrix_world.multiply(self.matrix)
      None => self.matrix_world = self.matrix
    }
  }
  for child in self.children {
    child.update_matrix_world(true)
  }
}

///| 挂子节点(若已在其他父下(含已是自身子节点)先摘除再追加到末尾,
///| three.js add 的 removeFromParent+push 同语义:重复 add 会移动到
///| children 末尾;加自身为子节点时忽略)
pub fn Object3D::add(self : Object3D, child : Object3D) -> Unit {
  if self.id == child.id {
    return
  }
  match child.parent {
    Some(p) => {
      child.parent = None
      let mut i = 0
      while i < p.children.length() {
        if p.children[i].id == child.id {
          let _ = p.children.remove(i)
          ()
        } else {
          i = i + 1
        }
      }
    }
    None => ()
  }
  child.parent = Some(self)
  self.children.push(child)
}

///| 摘除子节点
pub fn Object3D::remove(self : Object3D, child : Object3D) -> Unit {
  match child.parent {
    Some(p) if p.id == self.id => {
      child.parent = None
      let mut i = 0
      while i < self.children.length() {
        if self.children[i].id == child.id {
          let _ = self.children.remove(i)
          ()
        } else {
          i = i + 1
        }
      }
    }
    _ => ()
  }
}

///| 更新自身世界矩阵(update_parents=true 先沿父链更新,update_children=true
///| 向子树传播;three.js updateWorldMatrix 同语义)
pub fn Object3D::update_world_matrix(
  self : Object3D,
  update_parents : Bool,
  update_children : Bool,
) -> Unit {
  if update_parents {
    match self.parent {
      Some(p) => p.update_world_matrix(true, false)
      None => ()
    }
  }
  self.update_matrix()
  if self.matrix_world_auto_update {
    match self.parent {
      Some(p) => self.matrix_world = p.matrix_world.multiply(self.matrix)
      None => self.matrix_world = self.matrix
    }
  }
  if update_children {
    for child in self.children {
      child.update_world_matrix(false, true)
    }
  }
}

///| 世界坐标(先沿父链更新世界矩阵再取,three.js getWorldPosition 同语义)
pub fn Object3D::world_position(self : Object3D) -> @math3d.Vector3 {
  self.update_world_matrix(true, false)
  self.matrix_world.apply_point(@math3d.Vector3::zero())
}

///| 深度优先遍历(含自身;callback 返回 false 跳过子树)
pub fn Object3D::traverse(
  self : Object3D,
  visit : (Object3D) -> Bool,
) -> Unit {
  if visit(self) {
    for child in self.children {
      child.traverse(visit)
    }
  }
}

// ---------------------------------------------------------------------------
// Object3D API 补全(附加式,全部新增;r186 Object3D.js 对应语义)
// ---------------------------------------------------------------------------

///| Json 深拷贝(user_data 的 copy/clone 用;three.js copy 对 userData 走
///| JSON.parse(JSON.stringify(...)) 深拷,同意图)。Object 持不可变 Map、
///| 标量不可变,共享即安全;仅 Array 需逐元素复制
fn json_deep_clone(j : Json) -> Json {
  match j {
    Array(arr) => {
      let out : Array[Json] = []
      for v in arr {
        out.push(json_deep_clone(v))
      }
      Json::array(out)
    }
    other => other
  }
}

///| 摘除自身出父节点(three.js removeFromParent;无父时无操作)
pub fn Object3D::remove_from_parent(self : Object3D) -> Unit {
  match self.parent {
    Some(p) => p.remove(self)
    None => ()
  }
}

///| 清空全部子节点(three.js clear = remove(...children):逐子摘除、
///| 子的 parent 置空)
pub fn Object3D::clear(self : Object3D) -> Unit {
  for child in self.children {
    child.parent = None
  }
  self.children.clear()
}

///| 挂子节点并保持其世界变换(three.js attach:先按本节点世界矩阵逆
///| 改写子的局部变换,再摘除原父并挂到本节点下;不支持非均匀缩放的
///| 场景图,three.js 同注记)
pub fn Object3D::attach(self : Object3D, object : Object3D) -> Unit {
  self.update_world_matrix(true, false)
  let mut m1 = self.matrix_world.invert()
  match object.parent {
    Some(p) => {
      p.update_world_matrix(true, false)
      m1 = m1.multiply(p.matrix_world)
    }
    None => ()
  }
  object.apply_matrix4(m1)
  object.remove_from_parent()
  object.parent = Some(self)
  self.children.push(object)
  object.update_world_matrix(false, true)
}

///| 按 id 查找(含自身与全部子孙,先序;three.js getObjectById)
pub fn Object3D::get_object_by_id(self : Object3D, id : UInt64) -> Object3D? {
  if self.id == id {
    return Some(self)
  }
  for child in self.children {
    match child.get_object_by_id(id) {
      Some(found) => return Some(found)
      None => ()
    }
  }
  None
}

///| 按 name 查找(含自身与全部子孙,先序;three.js getObjectByName)
pub fn Object3D::get_object_by_name(self : Object3D, name : String) -> Object3D? {
  if self.name == name {
    return Some(self)
  }
  for child in self.children {
    match child.get_object_by_name(name) {
      Some(found) => return Some(found)
      None => ()
    }
  }
  None
}

///| 世界朝向(自身 +Z 轴变换到世界的单位向量;three.js getWorldDirection:
///| matrixWorld 第三列(e[8..10])归一 —— 非均匀缩放下按归一化口径)
pub fn Object3D::get_world_direction(self : Object3D) -> @math3d.Vector3 {
  self.update_world_matrix(true, false)
  let e = self.matrix_world.e
  @math3d.Vector3::new(e[8], e[9], e[10]).normalize()
}

///| 只遍历可见节点(含自身;visible=false 的节点整棵子树跳过,
///| three.js traverseVisible 同语义;回调无返回值 —— 可见性检查
///| 即裁剪条件,无需 traverse 的 Bool 跳过协议)
pub fn Object3D::traverse_visible(
  self : Object3D,
  visit : (Object3D) -> Unit,
) -> Unit {
  if !self.visible {
    return
  }
  visit(self)
  for child in self.children {
    child.traverse_visible(visit)
  }
}

///| 沿父链向上遍历(不含自身;three.js traverseAncestors)
pub fn Object3D::traverse_ancestors(
  self : Object3D,
  visit : (Object3D) -> Unit,
) -> Unit {
  match self.parent {
    Some(p) => {
      visit(p)
      p.traverse_ancestors(visit)
    }
    None => ()
  }
}

///| 局部坐标 → 世界坐标(three.js localToWorld:先沿父链刷新世界矩阵)
pub fn Object3D::local_to_world(
  self : Object3D,
  vector : @math3d.Vector3,
) -> @math3d.Vector3 {
  self.update_world_matrix(true, false)
  self.matrix_world.apply_point(vector)
}

///| 世界坐标 → 局部坐标(three.js worldToLocal:世界矩阵逆变换)
pub fn Object3D::world_to_local(
  self : Object3D,
  vector : @math3d.Vector3,
) -> @math3d.Vector3 {
  self.update_world_matrix(true, false)
  self.matrix_world.invert().apply_point(vector)
}

///| 绕局部轴旋转(three.js rotateOnAxis:quaternion 后乘 q1,即局部
///| 空间旋转;axis 假定已归一)
pub fn Object3D::rotate_on_axis(
  self : Object3D,
  axis : @math3d.Vector3,
  angle : Double,
) -> Unit {
  self.rotation = self.rotation.multiply(
    @math3d.Quaternion::from_axis_angle(axis, angle),
  )
}

///| 绕局部 X 轴旋转(three.js rotateX)
pub fn Object3D::rotate_x(self : Object3D, angle : Double) -> Unit {
  self.rotate_on_axis(@math3d.Vector3::unit_x(), angle)
}

///| 绕局部 Y 轴旋转(three.js rotateY)
pub fn Object3D::rotate_y(self : Object3D, angle : Double) -> Unit {
  self.rotate_on_axis(@math3d.Vector3::unit_y(), angle)
}

///| 绕局部 Z 轴旋转(three.js rotateZ)
pub fn Object3D::rotate_z(self : Object3D, angle : Double) -> Unit {
  self.rotate_on_axis(@math3d.Vector3::unit_z(), angle)
}

///| 沿局部轴平移(three.js translateOnAxis:axis 经自身旋转后按 distance
///| 加权累加进 position;axis 假定已归一)
pub fn Object3D::translate_on_axis(
  self : Object3D,
  axis : @math3d.Vector3,
  distance : Double,
) -> Unit {
  self.position = self.position.add(
    self.rotation.apply(axis).multiply_scalar(distance),
  )
}

///| 沿局部 X 轴平移(three.js translateX)
pub fn Object3D::translate_x(self : Object3D, distance : Double) -> Unit {
  self.translate_on_axis(@math3d.Vector3::unit_x(), distance)
}

///| 沿局部 Y 轴平移(three.js translateY)
pub fn Object3D::translate_y(self : Object3D, distance : Double) -> Unit {
  self.translate_on_axis(@math3d.Vector3::unit_y(), distance)
}

///| 沿局部 Z 轴平移(three.js translateZ)
pub fn Object3D::translate_z(self : Object3D, distance : Double) -> Unit {
  self.translate_on_axis(@math3d.Vector3::unit_z(), distance)
}

///| 施加变换矩阵并分解回 TRS(three.js applyMatrix4:先 updateMatrix,
///| 再 matrix.premultiply(m),最后 decompose 回 position/quaternion/scale)
pub fn Object3D::apply_matrix4(self : Object3D, matrix : @math3d.Matrix4) -> Unit {
  self.update_matrix()
  self.matrix = matrix.multiply(self.matrix)
  let (pos, quat, scl) = self.matrix.decompose()
  self.position = pos
  self.rotation = quat
  self.scale = scl
}

///| 朝向世界目标点(three.js Object3D.lookAt 非相机分支:自身 +Z 轴
///| 对准 target,参考轴为 up;相机/光源的 -Z 分支见 camera.mbt
///| PerspectiveCamera::look_at)。
/// 【与任务简报表述的偏差记档】three.js 非相机分支实况为 +Z 对准
///| target(make_look_at(target, position, up) 交换视点参数使 +Z 列
///| 指向 target;three.cjs 0.186/187dev 实跑验证:Object3D at (0,0,5)
///| lookAt(0,0,0) 得 quaternion (0,1,0,0),getWorldDirection=(0,0,-1)
///| 即 +Z 指向 target),与 helpers/plane.mbt、dir_light.mbt 既有的
///| "+Z 对准"口径一致;相机分支(-Z 对准)由 camera.mbt 承担。
///| 边界与 three.js 同式:position==target 时 make_look_at 回退
///| z=(0,0,1);up 与视线共线时对 z 加 0.0001 微扰后重叉积。
///| 挂在带变换的父节点下时旋转剔除父旋转(世界姿态转局部)
pub fn Object3D::look_at(self : Object3D, target : @math3d.Vector3) -> Unit {
  // three.js:updateWorldMatrix(true,false) 后取世界位置为视点
  self.update_world_matrix(true, false)
  let position = self.matrix_world.apply_point(@math3d.Vector3::zero())
  // 非相机分支:lookAt(target, position, up) —— 与相机分支参数序相反
  let m1 = @math3d.Matrix4::make_look_at(target, position, self.up)
  let mut q = m1.to_quaternion()
  match self.parent {
    Some(p) => {
      // 世界旋转转局部:左乘父世界旋转的逆(three.js extractRotation+
      // premultiply(q1.invert()) 同式;math3d decompose 的旋转分量与
      // extractRotation 同规则,含 det<0 镜像时 sx 取负)
      let (_, pq, _) = p.matrix_world.decompose()
      q = pq.invert().multiply(q)
    }
    None => ()
  }
  self.rotation = q
}

///| 拷贝(three.js Object3D.copy:name/up/TRS/矩阵/状态/层/userData/
///| extras;recursive=true 时子节点深拷贝后 add 追加到既有 children
///| 末尾;mesh 组件随行拷贝 —— 几何/材质按 three.js Mesh.copy 语义
///| 共享引用(结构值拷贝,底层数组/贴图共享)。
///| id 不拷贝(目标保持自身 id);parent 不动(层级由 add/remove 维护)
pub fn Object3D::copy(
  self : Object3D,
  source : Object3D,
  recursive~ : Bool = true,
) -> Unit {
  self.name = source.name
  self.up = source.up
  self.position = source.position
  self.rotation = source.rotation
  self.scale = source.scale
  self.matrix = source.matrix
  self.matrix_world = source.matrix_world
  self.matrix_world_auto_update = source.matrix_world_auto_update
  // 层掩码按值拷入目标自身 Layers 对象(Struct 含 mut 字段即堆对象、
  // 引用语义,整体赋值会与源共享,故只拷 mask)
  self.layers.mask = source.layers.mask
  self.visible = source.visible
  self.cast_shadow = source.cast_shadow
  self.receive_shadow = source.receive_shadow
  self.frustum_culled = source.frustum_culled
  self.render_order = source.render_order
  self.mesh = source.mesh
  // extras:String 不可变,浅拷即深拷(r186 Object3D.copy 不拷 extras,
  // 本仓 extras 为 glTF 消费字段,拷贝随行 —— 记档)
  self.extras.clear()
  for kv in source.extras {
    self.extras[kv.0] = kv.1
  }
  // user_data:Json 深拷贝(three.js JSON 往返同意图)
  self.user_data.clear()
  for kv in source.user_data {
    self.user_data.set(kv.0, json_deep_clone(kv.1))
  }
  if recursive {
    for child in source.children {
      self.add(child.clone())
    }
  }
}

///| 克隆(three.js clone:新节点 + copy;recursive=true 含子树深拷贝。
///| 产出恒为 Object3D 节点 —— 子类形态(Mesh/Line 的构造器面)由各自
///| 构造器承担,mesh 渲染组件随 copy 共享,渲染等价)
pub fn Object3D::clone(self : Object3D, recursive~ : Bool = true) -> Object3D {
  let o = Object3D::new()
  o.copy(self, recursive=recursive)
  o
}
