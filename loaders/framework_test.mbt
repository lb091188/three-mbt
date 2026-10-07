// loaders 框架层黑盒测试:LoadingManager 计数状态机 / Cache / LoaderUtils /
// Loader 基座,语义对照 three.js LoadingManager.js/Cache.js/LoaderUtils.js
// (node + three.cjs 0.186.0 同序列人工核对:3 item start/end → onLoad 恰一次;
// 裸 itemError 不推进计数,onLoad 不触发)。

///| 计数夹具:onLoad/onProgress/onError/onStart 触发次数 + 最近一次入参
struct ManagerCounts {
  load : Ref[Int]
  progress : Ref[Int]
  error : Ref[Int]
  start : Ref[Int]
  last_progress : Ref[String]
}

///| 装配带计数的 manager
fn counting_manager() -> (@loaders.LoadingManager, ManagerCounts) {
  let c : ManagerCounts = {
    load: Ref(0),
    progress: Ref(0),
    error: Ref(0),
    start: Ref(0),
    last_progress: Ref(""),
  }
  let m = @loaders.LoadingManager::new()
  m.on_load = Some(fn() { c.load.val = c.load.val + 1 })
  m.on_progress = Some(
      fn(url, loaded, total) {
        c.progress.val = c.progress.val + 1
        c.last_progress.val = "\{url}:\{loaded}/\{total}"
      },
    )
  m.on_error = Some(fn(_url) { c.error.val = c.error.val + 1 })
  m.on_start = Some(fn(_url, _loaded, _total) { c.start.val = c.start.val + 1 })
  (m, c)
}

test "LoadingManager:3 item start/end → onLoad 恰一次,onStart 恰一次" {
  let (m, c) = counting_manager()
  m.item_start("a.glb")
  m.item_start("b.glb")
  m.item_start("c.glb")
  debug_inspect(c.start.val, content="1") // 首个 item_start 触发(isLoading=false → true)
  debug_inspect(m.items_total, content="3")
  debug_inspect(m.is_loading, content="true")
  m.item_end("a.glb")
  debug_inspect(c.load.val, content="0") // 1/3 未追平
  debug_inspect(c.last_progress.val, content="\"a.glb:1/3\"")
  m.item_end("b.glb")
  debug_inspect(c.load.val, content="0") // 2/3 未追平
  m.item_end("c.glb")
  debug_inspect(c.load.val, content="1") // 3/3 追平,onLoad 恰一次
  debug_inspect(c.progress.val, content="3")
  debug_inspect(m.items_loaded, content="3")
  debug_inspect(m.is_loading, content="false")
}

test "LoadingManager:item_error → onError 且不触发 onLoad(裸上报不推进计数)" {
  let (m, c) = counting_manager()
  m.item_start("a.glb")
  m.item_start("bad.glb")
  m.item_error("bad.glb")
  debug_inspect(c.error.val, content="1")
  debug_inspect(c.load.val, content="0") // 计数未追平,onLoad 不触发
  m.item_end("a.glb")
  debug_inspect(c.load.val, content="0") // 1/2 永不追平(error 项不 item_end)
  debug_inspect(m.is_loading, content="true")
}

test "LoadingManager:新一轮(追平后再 item_start)onStart 再触发" {
  let (m, c) = counting_manager()
  m.item_start("a")
  m.item_end("a")
  m.item_start("b")
  debug_inspect(c.start.val, content="2") // 空闲→忙再发生
  m.item_end("b")
  debug_inspect(c.load.val, content="2") // 两轮各一次
}

test "LoadingManager:resolveURL + setURLModifier 覆盖式改写" {
  let m = @loaders.LoadingManager::new()
  debug_inspect(m.resolve_url("assets/t.glb"), content="\"assets/t.glb\"") // 未设改写器原样
  ignore(
      m.set_url_modifier(fn(url) { "zip://" + url }),
    )
  debug_inspect(m.resolve_url("assets/t.glb"), content="\"zip://assets/t.glb\"")
  // 覆盖式:再设一次替换(上游单槽语义)
  ignore(
      m.set_url_modifier(fn(url) { if url.has_prefix("assets/") {
        "pack/" + url["assets/".length():].to_owned()
      } else {
        url
      } }),
    )
  debug_inspect(m.resolve_url("assets/t.glb"), content="\"pack/t.glb\"")
  debug_inspect(m.resolve_url("other.bin"), content="\"other.bin\"")
}

test "Cache:enabled 开关 + add/get/remove/clear" {
  @loaders.cache_set_enabled(false)
  @loaders.cache_add("file:a.glb", b"\x01\x02")
  debug_inspect(@loaders.cache_get("file:a.glb") is None, content="true") // 关闭态 get 恒 None
  debug_inspect(@loaders.cache_files_count(), content="0") // 关闭态 add 为 no-op
  @loaders.cache_set_enabled(true)
  @loaders.cache_add("file:a.glb", b"\x01\x02")
  debug_inspect(@loaders.cache_files_count(), content="1")
  let got = @loaders.cache_get("file:a.glb").unwrap()
  debug_inspect(got.length(), content="2")
  debug_inspect(got[1] == b'\x02', content="true")
  @loaders.cache_add("file:a.glb", b"\x03") // 同键覆盖
  debug_inspect(@loaders.cache_get("file:a.glb").unwrap().length(), content="1")
  debug_inspect(@loaders.cache_files_count(), content="1")
  @loaders.cache_remove("file:a.glb")
  debug_inspect(@loaders.cache_get("file:a.glb") is None, content="true")
  debug_inspect(@loaders.cache_files_count(), content="0")
  @loaders.cache_add("file:b.glb", b"\x01")
  @loaders.cache_add("file:c.glb", b"\x01")
  debug_inspect(@loaders.cache_files_count(), content="2")
  @loaders.cache_clear()
  debug_inspect(@loaders.cache_files_count(), content="0")
  @loaders.cache_set_enabled(false) // 还原全局态,不污染他测
}

test "LoaderUtils:extractUrlBase 两形态" {
  debug_inspect(@loaders.extract_url_base("textures/land.jpg"), content="\"textures/\"")
  debug_inspect(@loaders.extract_url_base("a/b/c.png"), content="\"a/b/\"")
  debug_inspect(@loaders.extract_url_base("land.jpg"), content="\"./\"") // 无分隔符
  debug_inspect(@loaders.extract_url_base(""), content="\"./\"")
}

test "LoaderUtils:resolveUrl 六形态(相对/绝对/协议相对/data/blob/宿主相对)" {
  // 相对:拼基路径
  debug_inspect(
    @loaders.resolve_url("t.glb", "models/"),
    content="\"models/t.glb\"",
  )
  // 绝对 http(s) 与协议相对 //:原样
  debug_inspect(
    @loaders.resolve_url("http://x/t.glb", "models/"),
    content="\"http://x/t.glb\"",
  )
  debug_inspect(
    @loaders.resolve_url("HTTPS://x/t.glb", "models/"),
    content="\"HTTPS://x/t.glb\"",
  )
  debug_inspect(@loaders.resolve_url("//cdn/x.png", "models/"), content="\"//cdn/x.png\"")
  // data URI / blob:原样
  debug_inspect(
    @loaders.resolve_url("data:image/png;base64,AAAA", "models/"),
    content="\"data:image/png;base64,AAAA\"",
  )
  debug_inspect(@loaders.resolve_url("blob:urn", "models/"), content="\"blob:urn\"")
  // 宿主相对:url 以 / 开头且基路径为 http(s) → 基路径截到主机根再拼
  debug_inspect(
    @loaders.resolve_url("/t.glb", "http://host/models/"),
    content="\"http://host/t.glb\"",
  )
  debug_inspect(
    @loaders.resolve_url("/t.glb", "https://host/a/b/c"),
    content="\"https://host/t.glb\"",
  )
  // 空无效 URL → 空串
  debug_inspect(@loaders.resolve_url("", "models/"), content="\"\"")
}

test "Loader 基座:默认 manager 与 path/resource_path/cross_origin 链式设置" {
  let l = @loaders.Loader::new()
  // 缺省 manager 即 default_loading_manager 单例:其上设改写器,l 共享生效
  ignore(@loaders.default_loading_manager.set_url_modifier(fn(u) { "p/" + u }))
  debug_inspect(l.manager.resolve_url("a.glb"), content="\"p/a.glb\"")
  ignore(@loaders.default_loading_manager.set_url_modifier(fn(u) { u })) // 还原
  debug_inspect(l.cross_origin, content="\"anonymous\"")
  debug_inspect(l.path, content="\"\"")
  ignore(l.set_path("assets/").set_resource_path("res/").set_cross_origin("use-credentials"))
  debug_inspect(l.path, content="\"assets/\"")
  debug_inspect(l.resource_path, content="\"res/\"")
  debug_inspect(l.cross_origin, content="\"use-credentials\"")
  // 显式 manager 注入(独立计数不串默认单例)
  let (m, c) = counting_manager()
  let l2 = @loaders.Loader::new(manager=m)
  l2.manager.item_start("x")
  l2.manager.item_end("x")
  debug_inspect(c.load.val, content="1")
  debug_inspect(@loaders.LOADER_DEFAULT_MATERIAL_NAME, content="\"__DEFAULT\"")
}
