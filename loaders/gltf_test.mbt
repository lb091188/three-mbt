// GLB 加载器单测:手工构造最小合法 GLB(单三角 + extras + 顶点色),
// 校验容器拆包/accessor 解码/节点树/材质映射全链路。

///| 浮点转 f32 小端 4 字节
fn f32b(v : Double) -> Bytes {
  let bits = Float::from_double(v).reinterpret_as_uint()
  Bytes::makei(
    4,
    i => ((bits >> (i * 8)) & 0xFFU).to_byte(),
  )
}

///| u32 小端
fn u32b(v : UInt) -> Bytes {
  Bytes::makei(4, i => ((v >> (i * 8)) & 0xFFU).to_byte())
}

///| u16 小端
fn u16b(v : UInt) -> Bytes {
  Bytes::makei(2, i => ((v >> (i * 8)) & 0xFFU).to_byte())
}

///| 拼接字节串
fn cat(parts : Array[Bytes]) -> Bytes {
  let n = parts.fold(init=0, fn(a, p) { a + p.length() })
  let out : FixedArray[Byte] = FixedArray::make(n, b'\x00')
  let mut off = 0
  for p in parts {
    for i in 0..<p.length() {
      out.set(off + i, p[i])
    }
    off += p.length()
  }
  Bytes::from_array(out[:])
}

test "load_glb:最小三角全链路" {
  // BIN:positions(3×VEC3) + normals(3×VEC3) + colors(3×VEC3) + indices(3×u16)
  let bin = cat([
      f32b(0.0) + f32b(0.0) + f32b(0.0) + f32b(1.0) + f32b(0.0) +
      f32b(0.0) +
      f32b(0.5) + f32b(1.0) + f32b(0.0), // positions
      f32b(0.0) + f32b(0.0) + f32b(1.0) + f32b(0.0) + f32b(0.0) +
      f32b(1.0) +
      f32b(0.0) + f32b(0.0) + f32b(1.0), // normals
      f32b(1.0) + f32b(0.0) + f32b(0.0) + f32b(0.0) + f32b(1.0) +
      f32b(0.0) +
      f32b(0.0) + f32b(0.0) + f32b(1.0), // colors
      u16b(0U) + u16b(1U) + u16b(2U), // indices
    ])
  let json_str = "{\"scene\":0,\"scenes\":[{\"nodes\":[0]}],\"nodes\":[{\"name\":\"tri\",\"mesh\":0,\"translation\":[1.0,2.0,3.0],\"extras\":{\"zone\":\"hull\",\"armor\":30,\"wheelR\":0.4}}],\"meshes\":[{\"primitives\":[{\"attributes\":{\"POSITION\":0,\"NORMAL\":1,\"COLOR_0\":2},\"indices\":3,\"material\":0}]}],\"materials\":[{\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.2,0.4,0.6,1.0]}}],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":1,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":2,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":3,\"componentType\":5123,\"count\":3,\"type\":\"SCALAR\"}],\"bufferViews\":[{\"byteOffset\":0,\"byteLength\":36},{\"byteOffset\":36,\"byteLength\":36},{\"byteOffset\":72,\"byteLength\":36},{\"byteOffset\":108,\"byteLength\":6}],\"buffers\":[{\"byteLength\":114}]}"
  // JSON 块空格补齐到 4 字节倍数
  let json_bytes_raw = @utf8.encode(json_str)
  let pad = (4 - json_bytes_raw.length() % 4) % 4
  let json_bytes = cat([json_bytes_raw, Bytes::makei(pad, _ => b' ')])
  let bin_pad = (4 - bin.length() % 4) % 4
  let bin_padded = cat([bin, Bytes::makei(bin_pad, _ => b'\x00')])
  let total = 12 + 8 + json_bytes.length() + 8 + bin_padded.length()
  let glb = cat([
      u32b(0x46546C67U) + u32b(2U) + u32b(total.reinterpret_as_uint()),
      u32b(json_bytes.length().reinterpret_as_uint()) + u32b(0x4E4F534AU),
      json_bytes,
      u32b(bin_padded.length().reinterpret_as_uint()) + u32b(0x004E4942U),
      bin_padded,
    ])
  let root = load_glb(glb)
  let tri = find_node_by_name(root, "tri")
  debug_inspect(tri is Some(_), content="true")
  let n = tri.unwrap()
  // TRS translation
  debug_inspect(n.position.x, content="1")
  debug_inspect(n.position.y, content="2")
  debug_inspect(n.position.z, content="3")
  // extras(字符串化)
  debug_inspect(n.extras.get("zone"), content="Some(\"hull\")")  // Map[] 返回 V?
  debug_inspect(n.extras.get("armor"), content="Some(\"30\")")
  debug_inspect(n.extras.get("wheelR"), content="Some(\"0.4\")")
  // 几何
  let m = n.mesh.unwrap()
  debug_inspect(m.geometry.positions.length(), content="9")
  debug_inspect(m.geometry.positions[3], content="1")
  debug_inspect(m.geometry.positions[5], content="0")
  debug_inspect(m.geometry.colors.length(), content="9")
  debug_inspect(m.geometry.colors[0], content="1")
  debug_inspect(m.geometry.indices.length(), content="3")
  debug_inspect(m.geometry.indices[2], content="2")
  // 材质:baseColorFactor + 顶点色开关
  debug_inspect(m.material.color.r, content="0.2")
  debug_inspect(m.material.color.g, content="0.4")
  debug_inspect(m.material.vertex_colors, content="true")
}

test "load_glb:坏 magic 报错" {
  let bad = Bytes::makei(32, _ => b'\x00')
  try {
    let _ = load_glb(bad)
    fail("预期报错但成功")
  } catch {
    _ => ()
  }
}

///| 用指定 materials[0] JSON 构造最小三角 GLB(positions/normals/indices)
///| 并加载,返回其材质 —— A3 PBR→Phong 降级三例共用
fn load_mat_from_glb(mat_json : String) -> @core.Material raise Error {
  let bin = cat([
      f32b(0.0) + f32b(0.0) + f32b(0.0) + f32b(1.0) + f32b(0.0) +
      f32b(0.0) +
      f32b(0.5) + f32b(1.0) + f32b(0.0), // positions
      f32b(0.0) + f32b(0.0) + f32b(1.0) + f32b(0.0) + f32b(0.0) +
      f32b(1.0) +
      f32b(0.0) + f32b(0.0) + f32b(1.0), // normals
      u16b(0U) + u16b(1U) + u16b(2U), // indices
    ])
  let json_str = "{\"scene\":0,\"scenes\":[{\"nodes\":[0]}],\"nodes\":[{\"name\":\"tri\",\"mesh\":0}],\"meshes\":[{\"primitives\":[{\"attributes\":{\"POSITION\":0,\"NORMAL\":1},\"indices\":2,\"material\":0}]}],\"materials\":[" + mat_json + "],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":1,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":2,\"componentType\":5123,\"count\":3,\"type\":\"SCALAR\"}],\"bufferViews\":[{\"byteOffset\":0,\"byteLength\":36},{\"byteOffset\":36,\"byteLength\":36},{\"byteOffset\":72,\"byteLength\":6}],\"buffers\":[{\"byteLength\":78}]}"
  let json_bytes_raw = @utf8.encode(json_str)
  let pad = (4 - json_bytes_raw.length() % 4) % 4
  let json_bytes = cat([json_bytes_raw, Bytes::makei(pad, _ => b' ')])
  let bin_pad = (4 - bin.length() % 4) % 4
  let bin_padded = cat([bin, Bytes::makei(bin_pad, _ => b'\x00')])
  let total = 12 + 8 + json_bytes.length() + 8 + bin_padded.length()
  let glb = cat([
      u32b(0x46546C67U) + u32b(2U) + u32b(total.reinterpret_as_uint()),
      u32b(json_bytes.length().reinterpret_as_uint()) + u32b(0x4E4F534AU),
      json_bytes,
      u32b(bin_padded.length().reinterpret_as_uint()) + u32b(0x004E4942U),
      bin_padded,
    ])
  let root = load_glb(glb)
  let n = find_node_by_name(root, "tri").unwrap()
  n.mesh.unwrap().material
}

test "load_glb:pbr(metallic=0.9,roughness=0.2) 降级 Phong" {
  let m = load_mat_from_glb(
      "{\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.25,0.5,0.75,1.0],\"metallicFactor\":0.9,\"roughnessFactor\":0.2},\"emissiveFactor\":[0.1,0.2,0.3]}",
    )
  debug_inspect(m.is_phong(), content="true")
  // 高光灰度 s = clamp(0.04+0.96*metallic) ≈ 0.904,三通道同值
  let s_expected = 0.04 + 0.96 * 0.9
  debug_inspect((m.specular.r - s_expected).abs() < 0.000000000001, content="true")
  debug_inspect((m.specular.g - s_expected).abs() < 0.000000000001, content="true")
  debug_inspect((m.specular.b - s_expected).abs() < 0.000000000001, content="true")
  debug_inspect((m.specular.r - 0.904).abs() < 0.000000001, content="true")
  // shininess = clamp((1-0.2)^2*250+5) ≈ 165
  let shin_expected = (1.0 - 0.2) * (1.0 - 0.2) * 250.0 + 5.0
  debug_inspect((m.shininess - shin_expected).abs() < 0.000000000001, content="true")
  debug_inspect((m.shininess - 165.0).abs() < 0.000000001, content="true")
  // baseColorFactor / emissiveFactor 透传
  debug_inspect((m.color.r - 0.25).abs() < 0.000000001, content="true")
  debug_inspect((m.color.b - 0.75).abs() < 0.000000001, content="true")
  debug_inspect((m.emissive.r - 0.1).abs() < 0.000000001, content="true")
  debug_inspect((m.emissive.g - 0.2).abs() < 0.000000001, content="true")
}

test "load_glb:无 pbr 块维持 Lambert" {
  let m = load_mat_from_glb("{\"name\":\"plain\"}")
  debug_inspect(m.is_lambert(), content="true")
  debug_inspect(m.specular.r == 0.0, content="true")
  debug_inspect(m.specular.g == 0.0, content="true")
  debug_inspect(m.emissive.b == 0.0, content="true")
  // 无 baseColorFactor 默认白
  debug_inspect(m.color.r == 1.0, content="true")
}

test "load_glb:pbr(metallic=0.0,roughness=1.0) 粗糙维持 Lambert" {
  let m = load_mat_from_glb(
      "{\"pbrMetallicRoughness\":{\"metallicFactor\":0.0,\"roughnessFactor\":1.0,\"baseColorFactor\":[0.3,0.3,0.3,1.0]}}",
    )
  debug_inspect(m.is_lambert(), content="true")
  debug_inspect(m.specular.r == 0.0, content="true")
  debug_inspect((m.color.g - 0.3).abs() < 0.000000001, content="true")
  // Lambert 默认 shininess=30(构造器默认,非 PBR 换算)
  debug_inspect(m.shininess == 30.0, content="true")
}

test "load_glb:pbr 默认参数(缺 metallic/roughness 因子)也维持 Lambert" {
  // 129 个坦克 GLB 的典型形态:pbr 块只有 baseColorFactor,
  // 缺省 metallic=1.0/roughness=1.0(glTF 规范默认)→ 不升 Phong
  let m = load_mat_from_glb(
      "{\"pbrMetallicRoughness\":{\"baseColorFactor\":[0.2,0.4,0.6,1.0]}}",
    )
  debug_inspect(m.is_lambert(), content="true")
  debug_inspect(m.specular.r == 0.0, content="true")
}

// ---------------------------------------------------------------------------
// dataURI 内嵌贴图(计划 §2.1):最小 dataURI GLB 全链路像素断言 + 非法路径。
// 夹具图均经 PIL 解码验证:PNG 像素精确;JPEG quality=95 纯色回环精确
// (仍按 ±8 容差断言,不依赖特定 JPEG 解码器实现)。

///| 夹具 PNG:1×2 RGB,上像素橙 (255,128,0) / 下像素蓝 (0,64,255)
let b64png : String =
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAACCAIAAAAW4yFwAAAAEElEQVR42mP438DAwODwHwALgAK/tH87SwAAAABJRU5ErkJggg=="

///| 夹具 JPEG:2×2 纯色 (200,100,50)
let b64jpg : String =
  "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDAsKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wAARCAACAAIDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDPooor+Vz+2D//2Q=="

///| 用指定 images[0] JSON 构造带 baseColorTexture 的最小三角 GLB 容器字节。
///| bin_extra 追加在几何 BIN 之后(offset 78),供 bufferView 贴图路径用
fn build_textured_glb(images_json : String, bin_extra : Bytes) -> Bytes {
  let bin = cat([
      f32b(0.0) + f32b(0.0) + f32b(0.0) + f32b(1.0) + f32b(0.0) +
      f32b(0.0) +
      f32b(0.5) + f32b(1.0) + f32b(0.0), // positions
      f32b(0.0) + f32b(0.0) + f32b(1.0) + f32b(0.0) + f32b(0.0) +
      f32b(1.0) +
      f32b(0.0) + f32b(0.0) + f32b(1.0), // normals
      u16b(0U) + u16b(1U) + u16b(2U), // indices
      bin_extra,
    ])
  let extra_len = bin_extra.length()
  let json_str = "{\"scene\":0,\"scenes\":[{\"nodes\":[0]}],\"nodes\":[{\"name\":\"tri\",\"mesh\":0}],\"meshes\":[{\"primitives\":[{\"attributes\":{\"POSITION\":0,\"NORMAL\":1},\"indices\":2,\"material\":0}]}],\"materials\":[{\"pbrMetallicRoughness\":{\"baseColorTexture\":{\"index\":0}}}],\"textures\":[{\"source\":0}],\"images\":[" + images_json + "],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":1,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},{\"bufferView\":2,\"componentType\":5123,\"count\":3,\"type\":\"SCALAR\"}],\"bufferViews\":[{\"byteOffset\":0,\"byteLength\":36},{\"byteOffset\":36,\"byteLength\":36},{\"byteOffset\":72,\"byteLength\":6},{\"byteOffset\":78,\"byteLength\":" + extra_len.to_string() + "}],\"buffers\":[{\"byteLength\":" + (78 + extra_len).to_string() + "}]}"
  let json_bytes_raw = @utf8.encode(json_str)
  let pad = (4 - json_bytes_raw.length() % 4) % 4
  let json_bytes = cat([json_bytes_raw, Bytes::makei(pad, _ => b' ')])
  let bin_pad = (4 - bin.length() % 4) % 4
  let bin_padded = cat([bin, Bytes::makei(bin_pad, _ => b'\x00')])
  let total = 12 + 8 + json_bytes.length() + 8 + bin_padded.length()
  cat([
      u32b(0x46546C67U) + u32b(2U) + u32b(total.reinterpret_as_uint()),
      u32b(json_bytes.length().reinterpret_as_uint()) + u32b(0x4E4F534AU),
      json_bytes,
      u32b(bin_padded.length().reinterpret_as_uint()) + u32b(0x004E4942U),
      bin_padded,
    ])
}

///| 构造并加载,返回材质(dataURI 贴图断言共用入口)
fn load_textured_mat_from_glb(
  images_json : String,
  bin_extra : Bytes,
) -> @core.Material raise Error {
  // 本包 pub 函数用限定调用(编译器建议),不加新警告
  let root = @loaders.load_glb(build_textured_glb(images_json, bin_extra))
  @loaders.find_node_by_name(root, "tri").unwrap().mesh.unwrap().material
}

test "load_glb:dataURI PNG 贴图像素断言" {
  let m = load_textured_mat_from_glb(
      "{\"uri\":\"data:image/png;base64," + b64png + "\"}",
      Bytes::makei(0, _ => b'\x00'),
    )
  let t = m.map.unwrap()
  // glTF 默认 wrap=REPEAT、image.mbt 出口标 SRGB(两路汇合后的公共语义)
  debug_inspect(t.wrap_s is @core.Wrapping::Repeat, content="true")
  debug_inspect(t.wrap_t is @core.Wrapping::Repeat, content="true")
  debug_inspect(t.color_space is @core.ColorSpace::SRGB, content="true")
  let src = t.source.unwrap()
  debug_inspect(src.width, content="1")
  debug_inspect(src.height, content="2")
  debug_inspect(src.mips.length(), content="2")
  debug_inspect(src.mips[0].length(), content="8")
  // mip0 逐字节:橙 (255,128,0,255) + 蓝 (0,64,255,255)
  let expect : Array[Int] = [255, 128, 0, 255, 0, 64, 255, 255]
  for i in 0..<8 {
    debug_inspect(
      src.mips[0][i].to_int() & 0xFF,
      content=expect[i].to_string(),
    )
  }
  // mip1(1×1):y 向两行盒式平均 → (128,96,128,255)
  debug_inspect(src.mips[1].length(), content="4")
  debug_inspect((src.mips[1][0].to_int() & 0xFF), content="128")
  debug_inspect((src.mips[1][1].to_int() & 0xFF), content="96")
  debug_inspect((src.mips[1][2].to_int() & 0xFF), content="128")
  debug_inspect((src.mips[1][3].to_int() & 0xFF), content="255")
}

test "load_glb:dataURI JPEG 贴图加载与像素容差" {
  let m = load_textured_mat_from_glb(
      "{\"uri\":\"data:image/jpeg;base64," + b64jpg + "\"}",
      Bytes::makei(0, _ => b'\x00'),
    )
  let src = m.map.unwrap().source.unwrap()
  debug_inspect(src.width, content="2")
  debug_inspect(src.height, content="2")
  debug_inspect(src.mips.length(), content="2")
  debug_inspect(src.mips[0].length(), content="16")
  // 纯色 (200,100,50),四像素同值;JPEG 有损按 ±8 容差,alpha 恒 255
  for p in 0..<4 {
    let r = src.mips[0][p * 4].to_int() & 0xFF
    let g = src.mips[0][p * 4 + 1].to_int() & 0xFF
    let b = src.mips[0][p * 4 + 2].to_int() & 0xFF
    let a = src.mips[0][p * 4 + 3].to_int() & 0xFF
    debug_inspect((r - 200).abs() <= 8, content="true")
    debug_inspect((g - 100).abs() <= 8, content="true")
    debug_inspect((b - 50).abs() <= 8, content="true")
    debug_inspect(a, content="255")
  }
}

test "load_glb:bufferView 贴图路径回归(与 dataURI 汇合同一解码出口)" {
  // 同一 PNG 夹具放 BIN 块走 bufferView+mimeType,像素须与 dataURI 路径一致
  let png_bytes = @base64.decode(b64png)
  let m = load_textured_mat_from_glb(
      "{\"bufferView\":3,\"mimeType\":\"image/png\"}",
      png_bytes,
    )
  let src = m.map.unwrap().source.unwrap()
  debug_inspect(src.width, content="1")
  debug_inspect(src.height, content="2")
  debug_inspect(src.mips[0].length(), content="8")
  debug_inspect((src.mips[0][0].to_int() & 0xFF), content="255")
  debug_inspect((src.mips[0][1].to_int() & 0xFF), content="128")
  debug_inspect((src.mips[0][4].to_int() & 0xFF), content="0")
  debug_inspect((src.mips[0][6].to_int() & 0xFF), content="255")
}

test "load_glb:dataURI 非法前缀报错" {
  let empty = Bytes::makei(0, _ => b'\x00')
  // 非 image/png|jpeg 的 mime、外部 http/相对引用、缺 ;base64 编码标注
  let cases = [
    "{\"uri\":\"data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7\"}",
    "{\"uri\":\"http://example.com/tex.png\"}",
    "{\"uri\":\"textures/hull.png\"}",
    "{\"uri\":\"data:image/png,notbase64payload\"}",
    "{\"uri\":\"data:;base64,AAAA\"}",
  ]
  for c in cases {
    let caught = try {
      let _ = load_textured_mat_from_glb(c, empty)
      false
    } catch {
      _ => true
    }
    debug_inspect(caught, content="true")
  }
}

test "load_glb:坏 base64 报错(非法字符/填充错位/空 payload)" {
  let empty = Bytes::makei(0, _ => b'\x00')
  let cases = [
    "data:image/png;base64,!!!!", // 非法字符 → Malformed
    "data:image/png;base64,=AAA", // 填充不在末尾 → Malformed
    "data:image/png;base64,QQ=Q", // 填充居中 → Malformed
    "data:image/png;base64,", // 空 payload → 解码成功但 PNG 解码失败
  ]
  for c in cases {
    let caught = try {
      let _ = load_textured_mat_from_glb(
          "{\"uri\":\"" + c + "\"}",
          empty,
        )
      false
    } catch {
      _ => true
    }
    debug_inspect(caught, content="true")
  }
}

test "load_glb:images 既无 bufferView 也无 uri 报错" {
  let empty = Bytes::makei(0, _ => b'\x00')
  let caught = try {
    let _ = load_textured_mat_from_glb("{}", empty)
    false
  } catch {
    _ => true
  }
  debug_inspect(caught, content="true")
}

test "load_glb:images.uri 非字符串报错" {
  let empty = Bytes::makei(0, _ => b'\x00')
  let caught = try {
    let _ = load_textured_mat_from_glb("{\"uri\":123}", empty)
    false
  } catch {
    _ => true
  }
  debug_inspect(caught, content="true")
}
