/**
 * PC 端业务表单路径 -> 移动端路径映射
 * - key: PC 端路径 (formCustomCreatePath / formCustomViewPath)，已归一化（去掉 .vue 与多余的 /index）
 * - value: 移动端路径
 * 原因是：目前暂时没有 mobile 端的自定义表单字段，所以暂时需要硬编码映射关系
 *
 * 保留 BPM 自带的请假示例，详情组件位于同分包，直接静态 import 内嵌。
 * 已裁剪业务模块的路径不再提供映射，未匹配时返回 undefined。
 */
const PC_TO_MOBILE_PATH_MAP: Record<string, string> = {
  // OA 请假（同分包，内嵌）
  '/bpm/oa/leave/create': '/pages-bpm/oa/leave/create/index',
  '/bpm/oa/leave/detail': '/pages-bpm/oa/leave/detail/index',
}

/**
 * 归一化 PC 端路径：去首尾空白、去 .vue 后缀与多余的 /index，并补全前导斜杠
 * 兼容后端存储的不同格式，例如 /bpm/oa/leave/detail/index.vue 和 bpm/oa/leave/detail
 */
function normalizePcPath(pcPath: string): string {
  const p = pcPath
    .trim()
    .replace(/\.vue$/, '')
    .replace(/\/index$/, '')
  return p.startsWith('/') ? p : `/${p}`
}

/**
 * 根据 PC 端路径获取移动端的跳转路径
 * @param pcPath PC 端的表单路径
 * @returns 移动端的跳转路径，如果没有映射则返回 undefined
 */
export function getMobileFormCustomPath(pcPath: string | undefined): string | undefined {
  if (!pcPath) {
    return undefined
  }
  return PC_TO_MOBILE_PATH_MAP[normalizePcPath(pcPath)]
}

export * from './form-create'
