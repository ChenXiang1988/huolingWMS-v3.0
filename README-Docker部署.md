# 货灵WMS 迁移与 Docker 部署说明

本文档说明从参考代码库迁移到本目录的完整过程、技术栈、复制范围以及 Docker 运行方式。

## 一、迁移概况

| 项 | 内容 |
|---|---|
| 源项目 | JeeWMS（`D:\projrct\参考代码库\JeeWMS`，Gitee `erzhongxmu/JEEWMS`，GPL-3.0） |
| 目标路径 | `D:\projrct\HL\code\WMS` |
| 项目名称 | 货灵WMS（huolingWMS，JeeWMS 改名版） |
| 迁移方式 | 原样复制源码 + 数据库脚本转换 + Docker 化 + 全面改名 |

> 注：用户提到的 `D:\project\参考代码库` 为拼写错误，实际有效路径为 `D:\projrct\参考代码库`。

## 二、技术栈

### 后端（微服务，`huoling-wms/java/`）

| 项 | 技术 |
|---|---|
| 语言 | Java 8 |
| 框架 | Spring Boot 2.3.5 / Spring Cloud Hoxton.SR8 |
| 微服务 | Spring Cloud Alibaba 2.2.3（Nacos 注册/配置中心 + Sentinel + Gateway） |
| 持久层 | MyBatis-Plus 3.4.3 + Druid 动态数据源 |
| 缓存 | Redis + Redisson |
| 权限 | Shiro + JWT |
| 定时任务 | XXL-Job 2.3.0 |
| 接口文档 | Knife4j |

### 前端（`huoling-wms/web/baseWeb/`）

| 项 | 技术 |
|---|---|
| 框架 | Vue 2.6 + Vue Router 3 + Vuex 3 |
| UI | Ant Design Vue 1.7 + vxe-table |
| 构建 | Vue CLI 3 / Webpack |

### 移动端 PDA（`huoling-wms/uniapp/baseuniapp/`）

- UNI-APP（Vue 2）

## 三、微服务模块与端口

| 服务 | 模块 | 端口 | 说明 |
|---|---|---|---|
| nacos | `base-cloud-nacos` | 8848 | Nacos 注册/配置中心 |
| gateway | `base-cloud-gateway` | 9999 | 网关（前端 API 入口） |
| system | `base-cloud-system-start` | 7001 | 系统服务 |
| busin | `base-cloud-busin` | 7003 | WMS 核心业务服务 |
| xxljob | `base-cloud-xxljob` | 9080 | 定时任务调度 |
| web | `web/baseWeb` | 80 | 前端（Nginx） |
| mysql | - | 3306 | 数据库 |
| redis | - | 6379 | 缓存 |

## 四、复制范围

完整复制以下内容（排除 `.git`、`node_modules`）：

```
code/WMS/
├── huoling-wms/
│   ├── java/                # 微服务后端（多模块 Maven）
│   ├── web/baseWeb/         # Vue 前端
│   ├── db/                  # 数据库脚本（已转标准 SQL）
│   ├── dataex/              # 数据交换服务
│   └── uniapp/              # PDA 移动端
├── README.md / README_EN.md # 项目说明
├── docker/                  # 新增：Docker 编排（Dockerfile/settings/init SQL）
├── scripts/                 # 新增：.nb3 转换与初始化脚本
└── docker-compose.yml       # 新增：一键编排
```

## 五、数据库脚本处理

原始备份为 Navicat 的 `.nb3` 格式（tar 内嵌 gzip 的 meta.json + data.sql）。已用 `scripts/convert-nb3.ps1` 转为标准 MySQL SQL，并用 `scripts/prepare-docker-init.ps1` 生成 Docker 初始化脚本。

最终数据库（与代码实际连接的库名一致）：

| 库 | 用途 | 来源 |
|---|---|---|
| `huolingwms_nacos` | Nacos 配置中心 | base-nacos.nb3 |
| `base-boot` | WMS 业务库（370 表 + 94 视图 + 8 存储过程） | huolingwms.nb3 |
| `base-xxl_job` | XXL-Job 调度库 | tables_xxl_job.sql |

## 六、需要调整的配置项（Docker 化）

Docker 构建时自动处理，无需手动修改：

| 配置项 | 原值 | 容器内调整 | 处理方式 |
|---|---|---|---|
| Nacos 自身连库地址 | `127.0.0.1:3306` | `mysql:3306` | 构建期 sed 替换 |
| Nacos 库密码 | `${DB_PASSWORD:root}` | `root` | 构建期 sed 替换 |
| 业务库连接（Nacos 配置中心内） | `127.0.0.1:3306` | `mysql:3306` | 初始化 SQL 替换 |
| Redis 连接 | `127.0.0.1:6379` | `redis:6379` | 初始化 SQL 替换 |
| 微服务 Nacos 地址 | `127.0.0.1:8848` | `nacos:8848` | Maven 构建参数 |
| MySQL root 密码 | root | root | docker-compose 环境变量 |
| 端口 | 8848/9999/7001/7003/9080/80/3306/6379 | 同 | docker-compose ports |

> 说明：`base-cloud-nacos` 的 `application.yml` 中库密码原为 `${DB_PASSWORD:root}`，与 MySQL 容器统一密码 `root` 不一致；构建期通过 sed 统一为 `root`，不改动源码仓库文件。

## 七、运行方式

### 前置条件

- Docker + Docker Compose（本机已安装 Docker 29.9.2 / Compose v5.6.1）
- 端口 3306 / 6379 / 8848 / 9999 / 7001 / 7003 / 9080 / 80 未被占用

### 一键启动

```bash
cd D:\projrct\HL\code\WMS
docker compose up -d --build
```

- 首次构建会拉取 `maven:3.6.3-jdk-8`、`openjdk:8-jre-slim`、`node:14-alpine` 等基础镜像并编译后端/前端，耗时较长（约 10-30 分钟）。
- 启动顺序自动按依赖处理：`mysql → redis → nacos → gateway/system/busin/xxljob → web`。

### 查看日志

```bash
docker compose logs -f nacos        # Nacos
docker compose logs -f busin        # WMS 业务服务
docker compose logs -f gateway
```

### 停止/清理

```bash
docker compose down                 # 停止并移除容器（保留数据卷）
docker compose down -v              # 连同 MySQL 数据卷一起删除
```

## 八、访问入口

| 入口 | 地址 | 说明 |
|---|---|---|
| 前端 Web | http://localhost:80 | WMS 前端 |
| 网关 API | http://localhost:9999 | 微服务统一入口 |
| Nacos 控制台 | http://localhost:8848/nacos | 默认 `nacos/nacos` |
| XXL-Job | http://localhost:9080/xxl-job-admin | 默认 `admin/123456` |

## 九、本地开发（非 Docker）

微服务需 JDK 8 + Maven 3.6 + Node 14：

```bash
# 后端（在 huoling-wms/java 下）
mvn clean package -DskipTests

# 前端（在 huoling-wms/web/baseWeb 下）
npm install && npm run serve
```

## 十、注意事项

1. 后端构建依赖 `maven.jeecg.org` 私有仓库（`org.jeecgframework.*` 等依赖），构建机需能访问该仓库；已配置阿里云镜像加速。
2. `base-cloud-busin` 依赖金蝶 `k3cloud-webapi-sdk`（system scope 本地 jar，位于模块 `lib/` 目录），已随源码复制。
3. 移动端 PDA（uniapp）本次不做 Docker 化，仅作为源码保留。
4. 前端 `public/index.html` 中网关地址写死为 `http://127.0.0.1:9999`，本机 Docker 部署时恰好匹配（网关映射宿主机 9999）。
