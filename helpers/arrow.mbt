// three.js ArrowHelper 迁移:方向箭头 = Line 杆 + ConeGeometry 箭头 Mesh,
// 组合为 Object3D 根节点(struct 形态持引用,方向/长度/颜色可更新)。
// three.js 里 ArrowHelper 是 Object3D 子类;line/cone 两个子节点
// matrixAutoUpdate=false + 显式 updateMatrix;本仓 Object3D 的局部矩阵
// 恒由 update_matrix 从 TRS 重建,等价落在"set_length 后调 update_matrix"。

///| 方向箭头(three.js ArrowHelper):root 为纯组节点,position=origin、
///| rotation=setDirection 结果;杆与箭头为子节点
pub(all) struct ArrowHelper {
  /// 根节点(挂到场景;position 即箭头起点)
  obj : @core.Object3D
  /// 杆(three.js this.line:单位折线 (0,0,0)→(0,1,0),靠 scale.y 伸缩)
  line : @core.Object3D
  /// 箭头(three.js this.cone:ConeGeometry(0.5,1,5,1) 下移 0.5 后靠
  /// scale/headLength 与 position.y=length 定位,锥尖恒在箭头末端)
  cone : @core.Object3D
}

///| 构造(three.js 默认:dir=(0,0,1)、origin=(0,0,0)、length=1、color=0xffff00、
///| headLength=length·0.2、headWidth=headLength·0.2;后两者默认值依赖前置参数,
///| 以可选参数 None 表达"未给出")
pub fn ArrowHelper::new(
  dir~ : @math3d.Vector3 = @math3d.Vector3::unit_z(),
  origin~ : @math3d.Vector3 = @math3d.Vector3::zero(),
  length~ : Double = 1.0,
  color~ : @math3d.Color = @math3d.Color::from_hex("ffff00").unwrap(),
  head_length? : Double,
  head_width? : Double,
) -> ArrowHelper {
  let obj = @core.Object3D::new()
  obj.name = "ArrowHelper"
  obj.position = origin
  // 杆:单位折线,长度由 scale.y 承担
  let line_material = @core.Material::line_basic(color)
  let line = @core.Line::from_positions(
    [0.0, 0.0, 0.0, 0.0, 1.0, 0.0],
    line_material,
  )
  obj.add(line)
  // 箭头:ConeGeometry(0.5,1,5,1) 整体下移 0.5(锥体占 y∈[-1,0]、尖在原点),
  // 靠 scale=(headWidth,headLength,headWidth) 与 position.y=length 定位
  let cone_geometry = @geometries.cone(
    0.5, 1.0, 5, 1, false, 0.0, 2.0 * @math.PI,
  )
  for i in 0..<cone_geometry.vertex_count() {
    cone_geometry.positions[i * 3 + 1] = cone_geometry.positions[i * 3 + 1] -
      0.5
  }
  let cone_material = @core.Material::basic(color)
  let cone = @core.Mesh::new(cone_geometry, cone_material)
  // three.js Mesh.castShadow 默认 false,本仓 Mesh::new 默认 true,这里改回
  cone.mesh.unwrap().cast_shadow = false
  cone.mesh.unwrap().receive_shadow = false
  obj.add(cone)
  let helper : ArrowHelper = { obj, line, cone }
  helper.set_direction(dir)
  let hl = match head_length {
    Some(v) => v
    None => length * 0.2
  }
  let hw = match head_width {
    Some(v) => v
    None => hl * 0.2
  }
  arrow_helper_set_length_values(helper, length, hl, hw)
  helper
}

///| 设方向(three.js setDirection 同式:dir 应已归一;近 ±Y 特判单位/绕 X 翻转
///| 四元数,其余按轴 (dir.z,0,-dir.x) 归一后 acos(dir.y) 旋转)
pub fn ArrowHelper::set_direction(
  self : ArrowHelper,
  dir : @math3d.Vector3,
) -> Unit {
  self.obj.rotation = if dir.y > 0.99999 {
    @math3d.Quaternion::identity()
  } else if dir.y < -0.99999 {
    // three.js quaternion.set(1,0,0,0):绕 X 转 180°
    { x: 1.0, y: 0.0, z: 0.0, w: 0.0 }
  } else {
    let axis = @math3d.Vector3::new(dir.z, 0.0, -dir.x).normalize()
    let radians = @math.acos(dir.y)
    @math3d.Quaternion::from_axis_angle(axis, radians)
  }
  self.obj.update_matrix()
}

///| 设长度(three.js setLength 同式:杆 scale.y = max(0.0001, length-headLength)
///| 见 three.js #17458;锥 scale=(headWidth,headLength,headWidth)、锥 position.y=length;
///| 两头部参数缺省时取 length·0.2 / headLength·0.2)
pub fn ArrowHelper::set_length(
  self : ArrowHelper,
  length : Double,
  head_length? : Double,
  head_width? : Double,
) -> Unit {
  let hl = match head_length {
    Some(v) => v
    None => length * 0.2
  }
  let hw = match head_width {
    Some(v) => v
    None => hl * 0.2
  }
  arrow_helper_set_length_values(self, length, hl, hw)
}

///| set_length 内部:已解析的三值直写
fn arrow_helper_set_length_values(
  helper : ArrowHelper,
  length : Double,
  head_length : Double,
  head_width : Double,
) -> Unit {
  let self = helper
  self.line.scale = @math3d.Vector3::new(
    1.0,
    if length - head_length > 0.0001 {
      length - head_length
    } else {
      0.0001
    },
    1.0,
  )
  self.line.update_matrix()
  self.cone.scale = @math3d.Vector3::new(head_width, head_length, head_width)
  self.cone.position = @math3d.Vector3::new(0.0, length, 0.0)
  self.cone.update_matrix()
}

///| 设颜色(杆与锥两个材质同色,three.js setColor 同式)
pub fn ArrowHelper::set_color(self : ArrowHelper, color : @math3d.Color) -> Unit {
  self.line.mesh.unwrap().material.color = color
  self.cone.mesh.unwrap().material.color = color
}
