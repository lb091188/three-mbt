// three.js FileLoader.js 宿主重实现(计划 §2.12 传输层按宿主语义):
// Fetch/XHR 网络面换本地文件同步 IO,load(path) -> Bytes raise。
// manager 接线对照上游:URL = path 前缀 + manager.resolveURL 改写;
// Cache 键 "file:${url}",命中仍走一轮 item_start/item_end(上游
// setTimeout(0) 异步回调在同步语义下即"加载即完成");未命中 item_start
// → 读文件 → 成功 Cache.add + item_end / 失败 item_error + item_end
// (上游 .catch(itemError) + .finally(itemEnd) 同序列)。
// 【裁剪记档】①responseType 四态(arraybuffer/blob/document/json)收窄
// 为 Bytes,消费方自行 decode/parse(规划"Bytes→Object 纯函数底座"口径);
// ②mimeType 保留为承载字段(上游 TextDecoder 字符编码嗅探面不消费);
// ③异步/进度(onProgress/ReadableStream 分块回调)/abort(AbortController)
// /同 URL 并发去重合并回调(loading{} 表)不迁——同步语义无并发窗口,
// 消费方需要时按 moonbitlang/async 扩展(阶段 2 记档)。

///| 文件加载器(three.js FileLoader 的本地文件同步形态)
pub(all) struct FileLoader {
  /// Loader 基座(manager/path/resource_path/cross_origin)
  base : @loaders.Loader
  /// 期望 mime 类型(three.js mimeType;宿主文件 IO 不消费,承载字段)
  mut mime_type : String
}

///| 构造(three.js new FileLoader(manager);缺省 default_loading_manager)
pub fn FileLoader::new(
  manager~ : @loaders.LoadingManager = @loaders.default_loading_manager,
) -> FileLoader {
  { base: @loaders.Loader::new(manager~), mime_type: "" }
}

///| 加载文件(同步语义):path 前缀解析 → manager 改写 → Cache(enabled 时
///| 先查后存)→ 读盘 → 字节返回;IO 失败 raise 且 manager 走
///| item_error + item_end(上游错误路径同序列)
pub fn FileLoader::load(self : FileLoader, url : String) -> Bytes raise {
  // three.js: if (this.path !== undefined) url = this.path + url;
  //           url = this.manager.resolveURL(url);
  let url = self.base.manager.resolve_url(self.base.path + url)
  match @loaders.cache_get("file:" + url) {
    Some(cached) => {
      // 命中:仍上报一轮 item(上游异步回调立即化)
      self.base.manager.item_start(url)
      self.base.manager.item_end(url)
      cached
    }
    None => {
      self.base.manager.item_start(url)
      // 失败序列 = item_error + item_end(上游 .catch(itemError)+.finally(itemEnd))
      errdefer {
        self.base.manager.item_error(url)
        self.base.manager.item_end(url)
      }
      let data = read_bytes(url)
      @loaders.cache_add("file:" + url, data)
      self.base.manager.item_end(url)
      data
    }
  }
}

///| 置期望 mime 类型(three.js setMimeType;返回自身供链式)
pub fn FileLoader::set_mime_type(self : FileLoader, value : String) -> FileLoader {
  self.mime_type = value
  self
}

///| 从文件加载并按 UTF-8 解码为文本(FileLoader responseType=text 的
///| 最小消费面;OBJ/MTL 类文本资产入口)
pub fn FileLoader::load_text(self : FileLoader, url : String) -> String raise {
  let bytes = self.load(url)
  @utf8.decode(bytes) catch {
    _ => raise Failure("file_io: 非 UTF-8 文本: \{url}")
  }
}
