# Docker Compose 部署（单体版）

目标：用 Docker Compose V2 快速搭建一套可登录的体验环境，了解各组件之间的依赖关系。

包含：`yudao-server` 后端、前端 Nginx、MySQL、Redis。仅用于入门体验与测试，不是生产高可用方案。

## 文件列表

```text
script/docker-compose
├── README.md
├── docker-compose.yml       <-- 编排文件，相对路径均相对于本目录
├── .env.example             <-- 环境变量示例，复制为 .env 后修改
├── .gitignore               <-- 忽略 .env、web/dist/
├── nginx
│   └── default.conf         <-- 三个站点、history 回退、/admin-api、/app-api、/infra/ws 反向代理
└── web
    ├── dist                 <-- Vue3 管理后台产物
    ├── admin-uniapp         <-- 移动管理端 H5 产物
    └── mall-uniapp          <-- 商城 H5 产物
```

| 服务 | 镜像 | 说明 |
| --- | --- | --- |
| `mysql` | `mysql:8.4` | 首次启动导入 `sql/mysql/ruoyi-vue-pro.sql`、`sql/mysql/quartz.sql`，数据卷 `yudao-boot_mysql-data` |
| `redis` | `redis:7.4-alpine` | 开启密码与 AOF，数据卷 `yudao-boot_redis-data` |
| `yudao-server` | `yudao-server:${IMAGE_TAG}` | 由 `yudao-server/Dockerfile` 构建，端口 48080，只在 Compose 网络内访问 |
| `web` | `nginx:1.30.8` | 对宿主机开放管理后台 8080、移动管理端 8081、商城 8082，可通过 `.env` 调整 |

容器之间通过服务名（`mysql`、`redis`、`yudao-server`）访问。MySQL、Redis、后端默认不映射到宿主机，不会与本机已有的 3306、6379、48080 冲突；需要时取消 `docker-compose.yml` 中对应 `ports` 的注释。

## 前置条件

- Docker Engine + Docker Compose V2.20.2 及以上（`docker compose version` 可查看）
- 使用 `script/build.sh`、`script/build-frontend.sh` 容器化构建，无需本机安装 JDK、Maven、Node 或 pnpm
- 首次构建需要下载依赖，前端构建默认使用 `node:24.22.2-bookworm`

## 1. 打包后端

在**源码根目录**执行：

```shell
./script/build.sh
```

产物为 `yudao-server/target/yudao-server.jar`，`docker compose build` 时由 `yudao-server/Dockerfile` 复制进镜像。

## 2. 准备前端产物

三个前端的 GitHub 源码已放入 `yudao-ui/` 对应目录，来源和提交版本记录在 `yudao-ui/frontend-sources.json`，以普通源码纳入当前项目，不创建嵌套 Git 仓库。已有 README 和 Vue3 业务文件保留。

两个管理端已配套裁剪 ERP、CRM、MES、WMS、HRM、FMS、PMS、OA、AI（含 ai1/ai2）、IoT 的页面、API、路由、菜单、字典和专用代码。BPM、商城、会员、支付、公众号、报表、IM 等未列入本次裁剪范围；BPM 请假示例和 infra 主子表 ERP 演示继续保留。商城 H5 未引用本次裁剪模块，保留原有功能。

先按第 3 节准备 `.env`，然后在**源码根目录**执行：

```shell
# 安装锁定版本的依赖，构建三个前端并复制产物到 web/ 对应目录
./script/build-frontend.sh

# 也可单独构建一个前端
./script/build-frontend.sh admin-vue3
./script/build-frontend.sh admin-uniapp
./script/build-frontend.sh mall-uniapp
```

| 前端源码 | 构建产物 | Compose 挂载目录 | 默认访问地址 |
| --- | --- | --- | --- |
| `yudao-ui/yudao-ui-admin-vue3` | `dist-docker/` | `web/dist/` | http://localhost:8080 |
| `yudao-ui/yudao-ui-admin-uniapp` | `dist/build/h5/` | `web/admin-uniapp/` | http://localhost:8081 |
| `yudao-ui/yudao-ui-mall-uniapp` | `dist/build/h5/` | `web/mall-uniapp/` | http://localhost:8082 |

两个 uni-app 构建目标都是 H5 网页，不是小程序或原生 App。三个站点都部署在各自端口的根路径，避免静态资源和前端路由冲突；Nginx 统一代理 `/admin-api/`、`/app-api/`、`/infra/ws` 到后端。

- 脚本使用各项目的 Docker 环境配置：管理后台和商城为 `.env.docker`，移动管理端为 `env/.env.docker`，原有开发配置不变。
- API 加密开关设为 `false`，与当前后端配置一致；如果后端开启加密，需同步修改两个管理端的配置并重建。
- 验证码开关优先使用构建命令的 `YUDAO_CAPTCHA_ENABLE`，其次读取 Compose `.env` 中的同名变量，默认 `true`；修改后需重新构建前端。
- `NODE_IMAGE` 可覆盖构建镜像，`NPM_REGISTRY` 可覆盖依赖源，默认 `https://registry.npmjs.org`；依赖已安装时可用 `SKIP_INSTALL=1` 跳过安装。
- 构建成功后才替换部署目录，上一份产物保留为同级的 `*.previous/`；所有产物和依赖缓存均不纳入版本管理。重新构建后需重建 `web` 容器，使目录挂载指向新产物。
- 当前后端启用 system、infra、member、pay，以及商城的商品、营销、交易、统计模块。BPM、公众号、报表、IM 等后端仍未启用。
- 本地支付默认仅启用模拟支付与余额支付，原始脚本中的微信、支付宝演示渠道被 `mall-docker.sql` 停用。真实支付需要配置商户参数、可访问的通知地址；短信与门店地图、物流查询服务也需按需配置。

## 3. 配置环境变量

```shell
cd script/docker-compose
cp .env.example .env
```

按需修改 `.env`，至少替换 `MYSQL_ROOT_PASSWORD`、`MYSQL_PASSWORD`、`REDIS_PASSWORD` 三个示例密码。

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `WEB_PORT` | `8080` | 前端访问端口 |
| `ADMIN_UNIAPP_PORT` | `8081` | 移动管理端 H5 访问端口 |
| `MALL_UNIAPP_PORT` | `8082` | 商城 H5 访问端口 |
| `IMAGE_TAG` | `local` | 后端镜像 tag |
| `MYSQL_DATABASE` | `ruoyi-vue-pro` | 数据库名 |
| `MYSQL_ROOT_PASSWORD` | 示例值 | MySQL root 密码，仅供初始化与运维使用 |
| `MYSQL_USER` / `MYSQL_PASSWORD` | `yudao` / 示例值 | 应用使用的账号，只拥有 `MYSQL_DATABASE` 库权限 |
| `REDIS_PASSWORD` | 示例值 | Redis 密码 |
| `SPRING_PROFILES_ACTIVE` | `docker` | 后端 profile |
| `PAY_NOTIFY_BASE_URL` | `http://yudao-server:48080` | 支付渠道通知地址根路径，真实渠道需改为公网地址，不带末尾斜杠 |
| `TENCENT_LBS_KEY` | 空 | 门店地图的腾讯位置服务密钥 |
| `JAVA_OPTS` | `-Xms512m -Xmx512m ...` | JVM 参数 |
| `YUDAO_CAPTCHA_ENABLE` | `true` | 是否开启登录验证码 |

后端的数据库（主库 `master`、从库 `slave`）、Redis 连接，由 `docker-compose.yml` 通过环境变量覆盖；其余配置使用 `application.yaml`、`application-docker.yaml`。本地模拟支付的业务回调通过 Compose 服务名访问后端。

## 4. 构建并启动

以下命令均在 `script/docker-compose` 目录执行：

```shell
# 检查配置（变量缺失会直接报错）
docker compose config

# 构建后端镜像并启动
docker compose up -d --build

# 查看状态与日志
docker compose ps
docker compose logs -f yudao-server
```

首次启动时 MySQL 需要导入 SQL，`yudao-server` 会等到 MySQL、Redis 健康检查通过后再启动。日志出现 `Started YudaoServerApplication` 后访问：

- 管理后台：http://localhost:8080 （`WEB_PORT`）
- 移动管理端 H5：http://localhost:8081 （`ADMIN_UNIAPP_PORT`）
- 商城 H5：http://localhost:8082 （`MALL_UNIAPP_PORT`）

## 5. 更新

```shell
# 后端：回到源码根目录重新打包，再回到本目录重建、重启
cd ../..
./script/build.sh
cd script/docker-compose
docker compose up -d --build yudao-server

# 前端：回到源码根目录重新打包，再重建 web 容器以刷新目录挂载
cd ../..
./script/build-frontend.sh
cd script/docker-compose
docker compose up -d --no-deps --force-recreate web
```

如需回滚，可在打包前修改 `.env` 的 `IMAGE_TAG`，保留旧 tag 的镜像。

## 6. 停止与数据

```shell
# 停止并删除容器，保留数据卷
docker compose down
```

**不要执行 `docker compose down -v`**，它会删除 `yudao-boot_mysql-data`、`yudao-boot_redis-data` 数据卷，数据库内容将全部丢失。

## 数据库初始化说明

- MySQL 新卷按文件名顺序导入：基础 `ruoyi-vue-pro.sql`、`quartz.sql`、`member-2026-11-28.sql`、`pay-2026-04-18.sql`、`mall-2026-04-18.sql`，最后执行 `mall-docker.sql` 适配支付回调与本地渠道。现有环境已增量导入 11 张会员表、14 张支付表、49 张商城表，共 133 张表（含 11 张 Quartz 表）。
- 用户提供的三份业务初始化脚本带 `DROP TABLE`，仅用于首次初始化；已有库追加功能应先备份、确认目标表不存在，再单独导入。不要为重新导入这些脚本删除现有数据卷。
- `sql/mysql/ruoyi-vue-pro.sql` 已清理上述裁剪模块的 1448 条菜单、282 类字典及 1280 条字典数据、16 条定时任务、276 条菜单授权，并同步移除租户套餐中的相关菜单编号；48 张表的结构及其他初始化数据保持不变。原 SQL 中另有 32 条授权引用已不存在的其他菜单，本次未扩大范围修改。
- SQL 只在 `mysql-data` 数据卷为空（首次启动）时执行一次；之后修改 SQL 文件、`.env` 中的 `MYSQL_*` 账号密码，都不会作用于已有数据库。
- 首次导入中途失败（例如容器被强制停止），数据卷会处于半初始化状态，需要确认数据可丢弃后执行 `docker compose down`、`docker volume rm yudao-boot_mysql-data` 再重新启动。
- 已有数据卷升级到新版本时，SQL 不会自动执行。请先备份，再手动执行对应的升级 SQL，例如：

```shell
docker compose exec -T mysql sh -c 'exec mysql -uroot -p"$MYSQL_ROOT_PASSWORD" "$MYSQL_DATABASE"' < /path/to/upgrade.sql
```

- 使用外部 MySQL 时：自行导入 `sql/mysql/ruoyi-vue-pro.sql`、`sql/mysql/quartz.sql`，删除 `docker-compose.yml` 中的 `mysql` 服务及 `yudao-server` 对它的 `depends_on`，并把 `SPRING_DATASOURCE_DYNAMIC_DATASOURCE_MASTER_*`、`SLAVE_*` 改为外部地址；容器内的 `127.0.0.1` 指向容器自身，不是宿主机。

## 其他分支同步替换点

本目录按 JDK 25 + Spring Boot 4.x 分支编写（`yudao-server/Dockerfile` 基础镜像 `eclipse-temurin:25-jre`，Redis 使用 `SPRING_DATA_REDIS_*`）。与其他分支同步时，只需替换：

| 分支 | 后端 Dockerfile 基础镜像 | Redis 环境变量前缀 |
| --- | --- | --- |
| JDK 8 + Spring Boot 2.x | `eclipse-temurin:8-jre` | `SPRING_REDIS_*`（`spring.redis.*`） |
| JDK 17 + Spring Boot 3.x | `eclipse-temurin:17-jre` | `SPRING_DATA_REDIS_*`（`spring.data.redis.*`） |
| JDK 25 + Spring Boot 4.x | `eclipse-temurin:25-jre` | `SPRING_DATA_REDIS_*`（`spring.data.redis.*`） |

并核对该分支 `yudao-server/src/main/resources/application-*.yaml` 的数据源、Redis 配置项与 `sql/mysql` 下的 SQL 文件名。
