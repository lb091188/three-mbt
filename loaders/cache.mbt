// three.js Cache.js 迁移(计划 §2.12 loaders 框架层):静态单例 → 模块级
// 全局状态(enabled 开关 + files 表),供 FileLoader/ImageLoader 宿主实现
// 与未来异步加载层共用;纯逻辑 wasm 友好。
// 【裁剪记档】①缓存值收窄为 Bytes(宿主重实现的载荷形态;上游 Object
// 承载 arraybuffer/blob/document/json 四 responseType,本仓消费方自行
// decode/parse;解码后 Texture 的缓存不在全局 Cache,见 file_io 包头注);
// ②blob: URL 排除简化为前缀判断(上游 new URL 解析,差异仅在
// "data:text/plain,blob:..." 类病态键,宿主文件 IO 无此形态);
// ③remove/clear 与 enabled 无关(上游同语义,盲删);add/get 在
// enabled=false 时为 no-op/get 恒 None。

///| 全局缓存开关(three.js Cache.enabled,默认 false)
let cache_enabled : Ref[Bool] = Ref(false)

///| 全局缓存表(three.js Cache.files;键为加载器侧带前缀 URL,
///| 如 "file:assets/a.glb"、"image:assets/t.jpg")
let cache_files : Ref[Map[String, Bytes]] = Ref(Map([]))

///| 置缓存开关(three.js Cache.enabled = true/false;应用启动时设一次)
pub fn cache_set_enabled(enabled : Bool) -> Unit {
  cache_enabled.val = enabled
}

///| 读缓存开关
pub fn cache_is_enabled() -> Bool {
  cache_enabled.val
}

///| blob: URL 排除(上游 isBlobURL 的前缀简化;blob URL 属浏览器对象 URL,
///| 不可跨会话缓存)
fn cache_is_blob_url(key : String) -> Bool {
  key.has_prefix("blob:")
}

///| 添加缓存项(three.js Cache.add):未启用或 blob: 键时 no-op;
///| 同键覆盖
pub fn cache_add(key : String, file : Bytes) -> Unit {
  if !(cache_enabled.val) {
    return
  }
  if cache_is_blob_url(key) {
    return
  }
  cache_files.val[key] = file
}

///| 取缓存项(three.js Cache.get):未启用/blob: 键/键不存在均返回 None
pub fn cache_get(key : String) -> Bytes? {
  if !(cache_enabled.val) {
    return None
  }
  if cache_is_blob_url(key) {
    return None
  }
  cache_files.val.get(key)
}

///| 移除缓存项(three.js Cache.remove;与 enabled 无关,盲删)
pub fn cache_remove(key : String) -> Unit {
  cache_files.val.remove(key)
}

///| 清空全部缓存项(three.js Cache.clear)
pub fn cache_clear() -> Unit {
  cache_files.val = Map([])
}

///| 当前缓存项数(three.js Object.keys(Cache.files).length 惯用面)
pub fn cache_files_count() -> Int {
  cache_files.val.length()
}
