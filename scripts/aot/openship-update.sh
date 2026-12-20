#!/usr/bin/env bash
set -euo pipefail

SCRIPT_VERSION="2026-12-20-dashboard-aot-v4"
COMPOSE_DIR="${COMPOSE_DIR:-/root/.openship/compose}"
OVERRIDE_FILE="${COMPOSE_DIR}/docker-compose.override.yml"
API_IMAGE="${OPENSHIP_API_AOT_IMAGE:-ghcr.io/yoohop/openship-api:latest}"
DASHBOARD_IMAGE="${OPENSHIP_DASHBOARD_AOT_IMAGE:-ghcr.io/yoohop/openship-dashboard:latest}"
INSTALL_PATH="/usr/local/bin/openship-update"
SCRIPT_RAW_URL="https://cdn.jsdelivr.net/gh/yoohop/openship@main/scripts/aot/openship-update.sh"

if [ ! -d "$COMPOSE_DIR" ]; then
  echo "错误: 未找到 OpenShip compose 目录: $COMPOSE_DIR"
  echo "请确认 OpenShip 已安装，或通过 COMPOSE_DIR=/path/to/compose 指定路径。"
  exit 1
fi

DESIRED_OVERRIDE="services:
  api:
    image: ${API_IMAGE}
    mem_reservation: 128m
    mem_limit: 512m
    environment:
      BUN_OPTIONS: \"--smol\"
    healthcheck:
      test: [\"CMD-SHELL\", \"curl -sf http://127.0.0.1:\$\${PORT:-4000}/api/health > /dev/null || exit 1\"]
      interval: 10s
      timeout: 5s
      retries: 12
      start_period: 40s
  dashboard:
    image: ${DASHBOARD_IMAGE}
    healthcheck:
      test: [\"CMD-SHELL\", \"curl -sf http://127.0.0.1:\$\${PORT:-3001}/login > /dev/null || exit 1\"]
      interval: 15s
      timeout: 5s
      retries: 8
      start_period: 20s
  postgres:
    command:
      - postgres
      - -c
      - shared_buffers=64MB
      - -c
      - work_mem=2MB
      - -c
      - maintenance_work_mem=16MB
      - -c
      - effective_cache_size=256MB
      - -c
      - max_connections=40"

echo "[1/4] 检查并写入 docker-compose.override.yml..."
if [ -f "$OVERRIDE_FILE" ]; then
  CURRENT_OVERRIDE="$(cat "$OVERRIDE_FILE")"
  if [ "$CURRENT_OVERRIDE" != "$DESIRED_OVERRIDE" ]; then
    BACKUP_FILE="${OVERRIDE_FILE}.bak.$(date +%Y%m%d%H%M%S)"
    cp "$OVERRIDE_FILE" "$BACKUP_FILE"
    echo "      已备份原有 override 文件至: $BACKUP_FILE"
    printf '%s\n' "$DESIRED_OVERRIDE" > "$OVERRIDE_FILE"
    echo "      已更新为 API + Dashboard AOT + Postgres 低内存配置。"
  else
    echo "      docker-compose.override.yml 已是最新配置，跳过写入。"
  fi
else
  printf '%s\n' "$DESIRED_OVERRIDE" > "$OVERRIDE_FILE"
  echo "      已创建 docker-compose.override.yml"
fi

# 首次通过 curl | bash 运行或脚本版本更新时，自动安装/更新本地命令
if [ ! -x "$INSTALL_PATH" ] || ! grep -q "SCRIPT_VERSION=\"${SCRIPT_VERSION}\"" "$INSTALL_PATH" 2>/dev/null; then
  echo "[额外] 安装/更新本地命令至 $INSTALL_PATH ..."
  if [ -f "${BASH_SOURCE[0]:-}" ] && [ "$(realpath "${BASH_SOURCE[0]}")" != "$INSTALL_PATH" ]; then
    cp "${BASH_SOURCE[0]}" "$INSTALL_PATH"
  else
    curl -fsSL "$SCRIPT_RAW_URL" -o "$INSTALL_PATH"
  fi
  chmod +x "$INSTALL_PATH"
fi

cd "$COMPOSE_DIR"

echo "[2/4] 拉取最新 OpenShip API + Dashboard (Bun AOT) 镜像..."
docker compose pull api dashboard

echo "[3/4] 重建并启动 api、dashboard 和 postgres 容器..."
docker compose up -d --no-deps api dashboard postgres

echo "[4/4] 清理旧的无用镜像..."
docker image prune -f

echo ""
echo "更新完成！当前容器内存占用："
docker stats --no-stream openship-api-1 openship-dashboard-1 openship-postgres-1 || true
