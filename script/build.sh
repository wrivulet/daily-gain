#!/usr/bin/env bash
# 使用 Maven 容器编译后端项目，无需本地安装 JDK / Maven。
#
# 用法：
#   ./script/build.sh                      # 默认：clean package -DskipTests
#   ./script/build.sh clean install        # 自定义 Maven 参数
#   ./script/build.sh -pl yudao-server -am package -DskipTests
#   ./script/build.sh test                 # 跑单元测试
#
# 可通过环境变量覆盖：
#   MAVEN_IMAGE     容器镜像（默认 maven:3.10-eclipse-temurin-25-resolute）
#   MAVEN_SETTINGS  Maven settings.xml（默认 ~/.m2/settings.xml，存在则挂载进容器，复用代理等配置）
#   M2_REPO         本地依赖仓库（默认读取 settings.xml 的 <localRepository>，否则 ~/.m2/repository）
#
# 说明：
#   - 使用 --network host，使 settings.xml 中 127.0.0.1 的代理在容器内同样可用；
#   - 以当前用户身份运行，避免 target/ 与本地仓库产生 root 权限文件；
#   - 本地仓库挂载到容器内相同路径，与宿主机 Maven 共用缓存。
#
# 产物：yudao-server/target/yudao-server.jar
set -euo pipefail

MAVEN_IMAGE="${MAVEN_IMAGE:-maven:3.10-eclipse-temurin-25-resolute}"
MAVEN_SETTINGS="${MAVEN_SETTINGS:-$HOME/.m2/settings.xml}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 解析本地仓库路径
if [ -z "${M2_REPO:-}" ]; then
  if [ -f "$MAVEN_SETTINGS" ]; then
    M2_REPO="$(sed -n 's:.*<localRepository>\(.*\)</localRepository>.*:\1:p' "$MAVEN_SETTINGS" | head -n1)"
  fi
  M2_REPO="${M2_REPO:-$HOME/.m2/repository}"
fi
M2_REPO="${M2_REPO/#\~/$HOME}"
mkdir -p "$M2_REPO"

if [ "$#" -eq 0 ]; then
  set -- clean package -DskipTests
fi

DOCKER_ARGS=(
  --rm
  --network host
  -u "$(id -u):$(id -g)"
  -e HOME=/tmp
  -e MAVEN_CONFIG=/tmp/.m2
  -v "$PROJECT_DIR":/workspace
  -v "$M2_REPO":"$M2_REPO"
  -w /workspace
)
MVN_ARGS=(-B -Dmaven.repo.local="$M2_REPO")

if [ -f "$MAVEN_SETTINGS" ]; then
  DOCKER_ARGS+=(-v "$MAVEN_SETTINGS":/tmp/settings.xml:ro)
  MVN_ARGS+=(-s /tmp/settings.xml)
fi

# 交互终端下支持 Ctrl+C
if [ -t 1 ]; then
  DOCKER_ARGS+=(-it)
fi

echo ">>> 镜像:     $MAVEN_IMAGE"
echo ">>> 项目:     $PROJECT_DIR"
echo ">>> 本地仓库: $M2_REPO"
echo ">>> settings: $([ -f "$MAVEN_SETTINGS" ] && echo "$MAVEN_SETTINGS" || echo '(无)')"
echo ">>> 命令:     mvn $*"

exec docker run "${DOCKER_ARGS[@]}" "$MAVEN_IMAGE" mvn "${MVN_ARGS[@]}" "$@"
