// renderers 包白盒测试:textures 基座批 version 失效判定。
// 锁 ensure_gpu_texture 缓存路径的纯逻辑判定核心 tex_cache_current:
// version 快照一致 → 缓存命中不重传;不一致(set_rgba/needs_update 后
// version+1)→ 走重上传分支(GPU 侧 device 不可入测试,实际重传由
// ensure_gpu_texture 调用本判定锁定,断言覆盖真实 @core.Texture 变更面)。

///|
test "tex_cache_current:version 不变命中/自增后失效(核心包真实变更面)" {
  let t = @core.Texture::from_rgba(2, 2, Bytes::makei(16, _ => b'\xff'))
  // 上传时快照 version=0:未变更 → 命中路径(不重传)
  debug_inspect(tex_cache_current(t, 0), content="true")
  // set_rgba:version+1 → 快照 0 失效(走重上传分支)
  t.set_rgba(2, 2, Bytes::makei(16, _ => b'\x80'))
  debug_inspect(tex_cache_current(t, 0), content="false")
  // 重上传后以新快照 1 记录 → 再次命中
  debug_inspect(tex_cache_current(t, 1), content="true")
  // needs_update:version 再 +1 → 快照 1 失效
  t.needs_update()
  debug_inspect(tex_cache_current(t, 1), content="false")
  debug_inspect(tex_cache_current(t, 2), content="true")
  // invalidate_texture 语义等价:缓存项直接清除,命中判定无从谈起
  // (get 返回 None,ensure 走上传分支记录当前 version)——以快照对齐
  // 断言等价结果
  debug_inspect(t.source.unwrap().version, content="2")
}

///|
test "tex_cache_current:无源纹理恒失效(防御面)" {
  let t = @core.Texture::new()
  debug_inspect(tex_cache_current(t, 0), content="false")
  debug_inspect(tex_cache_current(t, 1), content="false")
}
