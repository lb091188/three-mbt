// loaders 包既有 GLB 面的路径入口薄糖(计划 §2.12 阶段 1 顺手件):
// file_io 读盘 + loaders 主包既有 load_glb 解析(容器拆包/节点层级/
// Mesh/PBR→Phong/内嵌贴图全链路复用)。manager/Cache 不接线——GLB
// 解析走"Bytes→Object3D"纯函数底座口径;放本包免污染 loaders 主包
// 的 wasm 面(OBJ 的 parse_obj 同口径,调用方 read_bytes + parse 组合)。

///| 从本地文件加载 GLB(glTF 2.0)为场景子树
pub fn load_glb_from_file(path : String) -> @core.Object3D raise {
  @loaders.load_glb(read_bytes(path))
}
