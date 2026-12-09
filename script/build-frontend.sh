#!/usr/bin/env bash
# 在项目根目录执行：./script/build-frontend.sh [all|admin-vue3|admin-uniapp|mall-uniapp]
# 使用 Node 容器构建，产物写入 script/docker-compose/web/ 对应目录。
# 可覆盖 NODE_IMAGE、NPM_REGISTRY；SKIP_INSTALL=1 可在依赖已安装时跳过安装。
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSIDE_CONTAINER=false
if [[ "${1:-}" == --inside-container ]]; then
  INSIDE_CONTAINER=true
  shift
fi
TARGET="${1:-all}"
case "$TARGET" in
  all) TARGETS=(admin-vue3 admin-uniapp mall-uniapp) ;;
  admin-vue3|admin-uniapp|mall-uniapp) TARGETS=("$TARGET") ;;
  *) echo "用法：$0 [all|admin-vue3|admin-uniapp|mall-uniapp]" >&2; exit 2 ;;
esac
if [[ $# -gt 1 ]]; then
  echo "只能指定一个构建目标" >&2
  exit 2
fi

if [[ "$INSIDE_CONTAINER" == false ]]; then
  exec docker run --rm --network host \
    -u "$(id -u):$(id -g)" \
    -e HOME=/tmp \
    -e COREPACK_HOME=/workspace/yudao-ui/.cache/corepack \
    -e COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    -e npm_config_cache=/workspace/yudao-ui/.cache/npm \
    -e npm_config_store_dir=/workspace/yudao-ui/.cache/pnpm \
    -e NODE_OPTIONS=--max-old-space-size=8192 \
    -e HUSKY=0 \
    -e "NPM_REGISTRY=${NPM_REGISTRY:-https://registry.npmjs.org}" \
    -e "SKIP_INSTALL=${SKIP_INSTALL:-0}" \
    -e "YUDAO_CAPTCHA_ENABLE=${YUDAO_CAPTCHA_ENABLE:-}" \
    -v "$PROJECT_DIR:/workspace" -w /workspace \
    "${NODE_IMAGE:-node:24.22.2-bookworm}" \
    bash /workspace/script/build-frontend.sh --inside-container "$TARGET"
fi

# 只提取构建需要的验证码开关，不将部署密码传入前端构建。
if [[ -z "${YUDAO_CAPTCHA_ENABLE:-}" ]]; then
  YUDAO_CAPTCHA_ENABLE=true
  if [[ -f "$PROJECT_DIR/script/docker-compose/.env" ]]; then
    CAPTCHA_LINE="$(sed -n 's/^[[:space:]]*YUDAO_CAPTCHA_ENABLE[[:space:]]*=[[:space:]]*//p' "$PROJECT_DIR/script/docker-compose/.env" | tail -n 1)"
    CAPTCHA_LINE="${CAPTCHA_LINE%%#*}"
    CAPTCHA_LINE="${CAPTCHA_LINE//[[:space:]\"\']/}"
    YUDAO_CAPTCHA_ENABLE="${CAPTCHA_LINE:-true}"
  fi
fi
case "$YUDAO_CAPTCHA_ENABLE" in
  true|false) export VITE_APP_CAPTCHA_ENABLE="$YUDAO_CAPTCHA_ENABLE" ;;
  *) echo "YUDAO_CAPTCHA_ENABLE 必须是 true 或 false" >&2; exit 2 ;;
esac

for APP in "${TARGETS[@]}"; do
  APP_DIR="$PROJECT_DIR/yudao-ui/yudao-ui-$APP"
  cd "$APP_DIR"
  echo ">>> 构建 $APP（docker 环境）"
  if [[ "${SKIP_INSTALL:-0}" != 1 ]]; then
    LOCK_OPTION=--frozen-lockfile
    [[ -f pnpm-lock.yaml ]] || LOCK_OPTION=--no-frozen-lockfile
    # 避免上游 prepare 的 git init 在当前项目中创建嵌套仓库。
    # H5 构建所需的基础 JSON 在下方显式生成。
    corepack pnpm install "$LOCK_OPTION" --ignore-scripts --registry "${NPM_REGISTRY:-https://registry.npmjs.org}"
  fi
  case "$APP" in
    admin-vue3)
      corepack pnpm exec vite build --mode docker
      BUILD_DIR=dist-docker
      DEPLOY_DIR=dist
      ;;
    admin-uniapp)
      # 两个 JSON 均由源码配置生成；清理旧文件，避免已删除分包的路由残留。
      rm -f src/pages.json src/manifest.json
      node scripts/create-base-files.js
      corepack pnpm exec uni build -p h5 --mode docker
      BUILD_DIR=dist/build/h5
      DEPLOY_DIR=admin-uniapp
      ;;
    mall-uniapp)
      corepack pnpm run build:h5
      BUILD_DIR=dist/build/h5
      DEPLOY_DIR=mall-uniapp
      ;;
  esac
  [[ -s "$BUILD_DIR/index.html" ]] || { echo "缺少构建入口：$APP_DIR/$BUILD_DIR/index.html" >&2; exit 1; }
  # 构建成功后才替换旧产物；备份保留在同级 .previous 目录。
  OUTPUT_DIR="$PROJECT_DIR/script/docker-compose/web/$DEPLOY_DIR"
  mkdir -p "$(dirname "$OUTPUT_DIR")"
  STAGING_DIR="$(mktemp -d "${OUTPUT_DIR}.tmp.XXXXXX")"
  cp -a "$BUILD_DIR/." "$STAGING_DIR/"
  if [[ -e "$OUTPUT_DIR" ]]; then
    rm -rf "${OUTPUT_DIR}.previous"
    mv "$OUTPUT_DIR" "${OUTPUT_DIR}.previous"
  fi
  mv "$STAGING_DIR" "$OUTPUT_DIR"
  echo ">>> 产物：$OUTPUT_DIR"
done
