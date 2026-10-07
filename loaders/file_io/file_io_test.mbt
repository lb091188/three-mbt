// file_io 子包黑盒测试(native-only):libc 文件 IO 五面 + FileLoader 宿主
// 重实现的 manager/Cache 接线 + ImageLoader/TextureLoader 解码出口 +
// GLB 路径入口薄糖。夹具全写 /tmp,唯一前缀避免与并行进程互踩。

///| 夹具 PNG 字节(1×2 RGB:上橙 (255,128,0)/下蓝 (0,64,255);
///| 与 loaders 包 gltf_test 的 b64png 同一文件,PIL 解码验证过像素精确)
let fixture_png : Bytes = b"\x89\x50\x4e\x47\x0d\x0a\x1a\x0a\x00\x00\x00\x0d\x49\x48\x44\x52\x00\x00\x00\x01\x00\x00\x00\x02\x08\x02\x00\x00\x00\x16\xe3\x21\x70\x00\x00\x00\x10\x49\x44\x41\x54\x78\xda\x63\xf8\xdf\xc0\xc0\xc0\xe0\xf0\x1f\x00\x0b\x80\x02\xbf\xb4\x7f\x3b\x4b\x00\x00\x00\x00\x49\x45\x4e\x44\xae\x42\x60\x82"

///| 确定性字节图案(无随机源)
fn pattern_bytes(n : Int) -> Bytes {
  Bytes::makei(n, i => ((i * 7 + 13) % 251).to_byte())
}

///| 逐字节相等断言内容(返回布尔供 debug_inspect)
fn bytes_equal(a : Bytes, b : Bytes) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

///| manager 计数夹具(与 loaders 包 framework_test 同结构,黑盒不共享)
struct FioCounts {
  start : Ref[Int]
  end_ : Ref[Int]
  error : Ref[Int]
  load : Ref[Int]
}

///| 装配带计数的 manager
fn fio_counting_manager() -> (@loaders.LoadingManager, FioCounts) {
  let c : FioCounts = { start: Ref(0), end_: Ref(0), error: Ref(0), load: Ref(0) }
  let m = @loaders.LoadingManager::new()
  m.on_start = Some(fn(_u, _l, _t) { c.start.val = c.start.val + 1 })
  m.on_progress = Some(fn(_u, _l, _t) { c.end_.val = c.end_.val + 1 })
  m.on_error = Some(fn(_u) { c.error.val = c.error.val + 1 })
  m.on_load = Some(fn() { c.load.val = c.load.val + 1 })
  (m, c)
}

test "file_io:write→read 往返逐字节相等" {
  let path = "/tmp/three_native_file_io_roundtrip.bin"
  let src = pattern_bytes(1000)
  @file_io.write_bytes(path, src)
  let got = @file_io.read_bytes(path)
  debug_inspect(bytes_equal(src, got), content="true")
  ignore(@file_io.remove(path))
}

test "file_io:200KB(>3×64KB 块)分块读完整" {
  let path = "/tmp/three_native_file_io_big.bin"
  let src = pattern_bytes(200000)
  @file_io.write_bytes(path, src)
  debug_inspect(@file_io.exists(path), content="true")
  debug_inspect(@file_io.file_size(path), content="200000")
  let got = @file_io.read_bytes(path)
  debug_inspect(got.length(), content="200000")
  debug_inspect(bytes_equal(src, got), content="true") // 跨块边界逐字节
  // 边界值抽查(64KB=65536 块边):65535/65536/65537/131072/199999
  debug_inspect(got[65535] == src[65535], content="true")
  debug_inspect(got[65536] == src[65536], content="true")
  debug_inspect(got[131072] == src[131072], content="true")
  ignore(@file_io.remove(path))
}

test "file_io:exists/file_size/remove 与缺失文件 raise" {
  let path = "/tmp/three_native_file_io_stat.bin"
  debug_inspect(@file_io.exists(path), content="false") // 未写前不存在
  @file_io.write_bytes(path, b"\x01\x02\x03")
  debug_inspect(@file_io.exists(path), content="true")
  debug_inspect(@file_io.file_size(path), content="3")
  @file_io.remove(path)
  debug_inspect(@file_io.exists(path), content="false") // remove 后不存在
  // 缺失文件:read_bytes/file_size/remove 均 raise
  let missing = "/tmp/three_native_file_io_missing_1597.bin"
  let r1 = try {
    let _ = @file_io.read_bytes(missing)
    false
  } catch {
    _ => true
  }
  debug_inspect(r1, content="true")
  let r2 = try {
    let _ = @file_io.file_size(missing)
    false
  } catch {
    _ => true
  }
  debug_inspect(r2, content="true")
  let r3 = try {
    @file_io.remove(missing)
    false
  } catch {
    _ => true
  }
  debug_inspect(r3, content="true")
}

test "FileLoader:manager 计数接线 + Cache 命中(二次 load 同路径各恰一轮 item)" {
  let path = "/tmp/three_native_file_io_fl.bin"
  @file_io.write_bytes(path, b"\xAA\xBB\xCC")
  @loaders.cache_clear()
  @loaders.cache_set_enabled(true)
  let (m, c) = fio_counting_manager()
  let fl = @file_io.FileLoader::new(manager=m)
  let d1 = fl.load(path)
  debug_inspect(d1.length(), content="3")
  debug_inspect(c.start.val, content="1") // 第一次:一轮 item
  debug_inspect(c.end_.val, content="1")
  debug_inspect(c.error.val, content="0")
  debug_inspect(c.load.val, content="1") // 1/1 追平 → onLoad
  debug_inspect(@loaders.cache_files_count(), content="1") // 入缓存
  // 第二次同路径:Cache 命中,仍恰一轮 item(上游 setTimeout(0) 立即化)
  let d2 = fl.load(path)
  debug_inspect(bytes_equal(d1, d2), content="true")
  debug_inspect(c.start.val, content="2") // +1 轮,不多不少
  debug_inspect(c.end_.val, content="2")
  debug_inspect(c.error.val, content="0")
  debug_inspect(c.load.val, content="2") // 命中轮同样追平触发
  debug_inspect(@loaders.cache_files_count(), content="1") // 不重复入缓存
  @loaders.cache_set_enabled(false)
  @loaders.cache_clear()
  ignore(@file_io.remove(path))
}

test "FileLoader:失败路径 item_error + item_end(上游 catch+finally 序列)" {
  let (m, c) = fio_counting_manager()
  let fl = @file_io.FileLoader::new(manager=m)
  let raised = try {
    let _ = fl.load("/tmp/three_native_file_io_absent_1597.bin")
    false
  } catch {
    _ => true
  }
  debug_inspect(raised, content="true")
  debug_inspect(c.error.val, content="1") // item_error 上报
  debug_inspect(c.end_.val, content="1") // finally item_end 补一轮
  debug_inspect(c.load.val, content="1") // 1/1 追平,onLoad 仍触发(上游同)
}

test "FileLoader:path 前缀 + manager url_modifier 改写" {
  @loaders.cache_clear()
  @loaders.cache_set_enabled(false)
  @file_io.write_bytes("/tmp/three_native_file_io_pfx-x.bin", b"\x55")
  let (m, _c) = fio_counting_manager()
  // url_modifier:虚拟前缀重定向到 /tmp 实路径(zip 内资产/data URI 同机制)
  ignore(
      m.set_url_modifier(fn(url) {
        if url.has_prefix("VIRT/") {
          "/tmp/three_native_file_io_" + url["VIRT/".length():].to_owned()
        } else {
          url
        }
      }),
    )
  let fl = @file_io.FileLoader::new(manager=m)
  // path 前缀拼接在前,manager 改写在后(上游 url = path + url → resolveURL)
  ignore(fl.base.set_path("VIRT/"))
  let d = fl.load("pfx-x.bin")
  debug_inspect(d.length(), content="1")
  debug_inspect(d[0] == b'\x55', content="true")
  // 无 VIRT/ 前缀的绝对路径原样通过改写器
  let d2 = @file_io.FileLoader::new(manager=m).load(
      "/tmp/three_native_file_io_pfx-x.bin",
    )
  debug_inspect(d2[0] == b'\x55', content="true")
  ignore(@file_io.remove("/tmp/three_native_file_io_pfx-x.bin"))
}

test "FileLoader:load_text UTF-8 往返" {
  let path = "/tmp/three_native_file_io_text2.txt"
  @file_io.write_bytes(path, @utf8.encode("坦克 hull 装甲\n"))
  let (m, _c) = fio_counting_manager()
  let t = @file_io.FileLoader::new(manager=m).load_text(path)
  debug_inspect(t, content="\"坦克 hull 装甲\\n\"")
  ignore(@file_io.remove(path))
}

test "ImageLoader/TextureLoader:PNG 夹具解码成 Texture 断言尺寸 + Cache" {
  let path = "/tmp/three_native_file_io_tex.png"
  @file_io.write_bytes(path, fixture_png)
  @loaders.cache_clear()
  @loaders.cache_set_enabled(true)
  let (m, c) = fio_counting_manager()
  let tl = @file_io.TextureLoader::new(manager=m)
  let t = tl.load(path)
  let src = t.source.unwrap()
  debug_inspect(src.width, content="1") // 夹具 1×2
  debug_inspect(src.height, content="2")
  debug_inspect(src.mips.length(), content="2") // 1×2 → mip 链 2 层
  debug_inspect(src.mips[0].length(), content="8") // 1*2*4
  debug_inspect(t.color_space is @core.ColorSpace::SRGB, content="true")
  debug_inspect(c.start.val, content="1") // TextureLoader→ImageLoader 委托一轮
  debug_inspect(c.load.val, content="1")
  debug_inspect(@loaders.cache_files_count(), content="1") // image: 键入缓存
  // 二次 load 同路径:字节级 Cache 命中,仍一轮 item,尺寸一致
  let t2 = tl.load(path)
  debug_inspect(t2.source.unwrap().width, content="1")
  debug_inspect(t2.source.unwrap().height, content="2")
  debug_inspect(c.start.val, content="2")
  debug_inspect(@loaders.cache_files_count(), content="1")
  // 薄糖入口(默认 manager)与纯函数底座
  let t3 = @file_io.load_texture(path)
  debug_inspect(t3.source.unwrap().height, content="2")
  let t4 = @file_io.load_image(path)
  debug_inspect(t4.source.unwrap().mips.length(), content="2")
  @loaders.cache_set_enabled(false)
  @loaders.cache_clear()
  ignore(@file_io.remove(path))
}

test "load_glb_from_file:最小 GLB 节点树薄糖" {
  // 最小合法 GLB:JSON(单场景单具名节点)+ 空 BIN 块(load_glb 要求有 BIN)
  let json = @utf8.encode(
      "{\"scene\":0,\"scenes\":[{\"nodes\":[0]}],\"nodes\":[{\"name\":\"n\"}]}",
    )
  let pad = (4 - json.length() % 4) % 4
  let json_padded = json + Bytes::make(pad, b' ')
  let total = 12 + 8 + json_padded.length() + 8
  fn u32b(v : Int) -> Bytes {
    Bytes::from_array([
        (v & 0xFF).to_byte(),
        ((v >> 8) & 0xFF).to_byte(),
        ((v >> 16) & 0xFF).to_byte(),
        ((v >> 24) & 0xFF).to_byte(),
      ][:])
  }
  let glb = u32b(0x46546C67) +
    u32b(2) +
    u32b(total) +
    u32b(json_padded.length()) +
    u32b(0x4E4F534A) +
    json_padded +
    u32b(0) +
    u32b(0x004E4942)
  let path = "/tmp/three_native_file_io_min.glb"
  @file_io.write_bytes(path, glb)
  let root = @file_io.load_glb_from_file(path)
  debug_inspect(root.name, content="\"glb_root\"")
  debug_inspect(root.children.length(), content="1")
  debug_inspect(
    @loaders.find_node_by_name(root, "n") is Some(_),
    content="true",
  )
  ignore(@file_io.remove(path))
}
