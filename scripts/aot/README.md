# OpenShip API (Bun 1.5 AOT) 部署与更新脚本

本目录提供将自托管 OpenShip 的 `api` 服务切换为 Bun 1.5 AOT 编译镜像（`ghcr.io/yoohop/openship-api:latest`）的一键脚本。相比原版 `bun --smol`，实测可减少约 **151 MB (-48.2%)** 内存占用。

## 首次部署（新服务器 / 首次切换）

确保服务器已完成 OpenShip 安装（存在 `/root/.openship/compose`），且 GitHub Packages 中的 `openship-api` 已设为 **Public** 后，执行：

```bash
curl -fsSL [https://raw.githubusercontent.com/yoohop/openship/main/scripts/aot/openship-update.sh](https://raw.githubusercontent.com/yoohop/openship/main/scripts/aot/openship-update.sh) | bash
