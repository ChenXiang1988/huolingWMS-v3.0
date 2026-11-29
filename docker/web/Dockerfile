# =============================================================================
# 货灵WMS Web 前端 多阶段构建 Dockerfile
# build context 必须为项目根目录
# 用法：docker build -t huolingwms-web -f docker/web/Dockerfile .
# =============================================================================

# ---------- 阶段 1：构建 ----------
FROM node:14-alpine AS builder

# canvas 等依赖需要本地编译
RUN apk add --no-cache python3 make g++ cairo-dev pango-dev jpeg-dev giflib-dev

WORKDIR /build

# 复制前端源码（含 package.json / yarn.lock）
COPY huoling-wms/web/baseWeb ./

# 使用国内 npm 镜像加速
RUN npm config set registry https://registry.npmmirror.com \
    && npm install --no-audit --no-fund

RUN npm run build

# ---------- 阶段 2：运行 ----------
FROM nginx:1.21-alpine

COPY docker/web/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /build/dist /usr/share/nginx/html

EXPOSE 80
