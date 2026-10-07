// three.js PolarGridHelper 迁移:XZ 平面极坐标网格(一次性 helper)。
// 扇区线自原点放射(sectors>1 时),环线沿圆周 divisions 段闭合;
// 颜色按扇区/环序号奇偶交替(i&1 → color1,否则 color2)。

///| 极坐标网格指示器标记类型(three.js PolarGridHelper;构造产出 Object3D 节点)
pub(all) struct PolarGridHelper {}

///| 构造极坐标网格(three.js 同式:扇区线 (0,0,0)→(sin v·radius, 0, cos v·radius)
///| v=i/sectors·2π,共 sectors 条(sectors>1 时);环线第 i 环半径
///| r = radius - radius/rings·i,每环 divisions 段首尾相接;
///| 顶点数 = sectors·2 + rings·divisions·2;颜色奇偶交替,hex 默认同 GridHelper)
pub fn PolarGridHelper::new(
  radius~ : Double = 10.0,
  sectors~ : Int = 16,
  rings~ : Int = 8,
  divisions~ : Int = 64,
  color1~ : @math3d.Color = @math3d.Color::from_hex("444444").unwrap(),
  color2~ : @math3d.Color = @math3d.Color::from_hex("888888").unwrap(),
) -> @core.Object3D {
  let positions : Array[Double] = []
  let colors : Array[Double] = []
  // 扇区放射线
  if sectors > 1 {
    for i in 0..<sectors {
      let v = Double::from_int(i) / Double::from_int(sectors) * (@math.PI * 2.0)
      let x = @math.sin(v) * radius
      let z = @math.cos(v) * radius
      positions.push(0.0)
      positions.push(0.0)
      positions.push(0.0)
      positions.push(x)
      positions.push(0.0)
      positions.push(z)
      let color = if (i & 1) == 1 { color1 } else { color2 }
      colors.push(color.r)
      colors.push(color.g)
      colors.push(color.b)
      colors.push(color.r)
      colors.push(color.g)
      colors.push(color.b)
    }
  }
  // 同心环线
  for i in 0..<rings {
    let color = if (i & 1) == 1 { color1 } else { color2 }
    let r = radius - (radius / Double::from_int(rings) * Double::from_int(i))
    for j in 0..<divisions {
      let v1 = Double::from_int(j) / Double::from_int(divisions) * (@math.PI * 2.0)
      let x1 = @math.sin(v1) * r
      let z1 = @math.cos(v1) * r
      let v2 = Double::from_int(j + 1) / Double::from_int(divisions) *
        (@math.PI * 2.0)
      let x2 = @math.sin(v2) * r
      let z2 = @math.cos(v2) * r
      positions.push(x1)
      positions.push(0.0)
      positions.push(z1)
      positions.push(x2)
      positions.push(0.0)
      positions.push(z2)
      colors.push(color.r)
      colors.push(color.g)
      colors.push(color.b)
      colors.push(color.r)
      colors.push(color.g)
      colors.push(color.b)
    }
  }
  let material = @core.Material::line_basic(@math3d.Color::white())
  let o = @core.LineSegments::from_positions(positions, material, colors~)
  o.name = "PolarGridHelper"
  o
}
