# 开发协作要求

目标：以最少的必要沟通、上下文读取和检查，准确完成每次指令。

## 1. 先确认，再开发

- 开发前仅做必要的只读查看，简要说明需求理解、实施方案及关键待确认事项，等待用户确认后再修改文件或执行变更。
- 将需要确认的问题一次性集中提出；常规实现细节自行判断，避免逐项询问。
- 用户已明确方案或要求直接执行时，按授权范围开展工作，无需重复确认；出现影响功能、兼容性或工作范围的重要变化时再确认。

## 2. 回答简洁，聚焦目标

- 默认使用简体中文，先给结论或结果，再补充必要说明。
- 只提供有助于当前目标的信息，不重复需求、已确认方案和已有结论。
- 简单任务直接给结果；复杂任务仅在有实质进展、阻碍或重要变化时简短汇报。
- 完成后简要说明修改内容、验证结果及尚未解决的问题，无需罗列全部操作过程。

## 3. 按需读取，适度验证

- 优先定向搜索和读取相关文件，避免无目的遍历、整库读取及重复读取未变化的内容。
- 根据改动范围和风险选择必要检查：小改动做针对性验证，涉及关键逻辑、公共接口或跨模块影响时扩大验证。
- 验证通过且没有新增改动或疑点后停止检查；仅在失败、代码再次变更或仍存在具体风险时补充验证。
- 遵守项目规定的必要检查，不为形式增加与改动无关或仅重复实现的测试。
- 无法执行必要验证时明确说明，不将未验证表述为通过。

## 4. 项目背景与框架文档

- 本项目以芋道 `ruoyi-vue-pro` 为基础框架，采用 Maven 多模块结构；当前使用 JDK 25、Spring Boot 4.x，准确版本以根目录 `pom.xml` 为准。
- 用户已配置框架文档 MCP 服务 `yudao-boot-doc`。遇到框架使用、配置、扩展方式等问题时，优先查询该服务，并结合本地实现判断；当前会话未暴露该服务时，应如实说明，不能声称已经查询。
- 项目已裁剪并重新启用商城。当前后端包含 system、infra、member、pay，以及 mall 下的 product、promotion、trade、statistics；模块是否启用应同时查看根目录和 `yudao-server/pom.xml`。
- 根目录 README 保留了上游完整项目介绍，不能据此认定所有模块仍存在或已启用；不要擅自恢复已裁剪模块。
- 保留用户和其他 Agent 的现有改动，不覆盖、不回退与当前任务无关的修改。
- 两个管理端及 MySQL 初始化数据已配套裁剪 ERP、CRM、MES、WMS、HRM、FMS、PMS、OA、AI（含 ai1/ai2）、IoT；不要恢复这些模块的页面、菜单、字典或依赖。BPM 自带的请假示例、infra 的主子表 ERP 演示属于保留模块，不按名称误删。

## 5. 目录与开发约定

- `yudao-server/`：后端启动模块和环境配置。
- `yudao-framework/`：公共工具和 Spring Boot Starter；修改前评估对业务模块的影响。
- `yudao-module-system/`、`yudao-module-infra/`：当前启用的业务模块；遵循邻近代码的分层、命名、响应和异常处理方式。
- `yudao-module-member/`、`yudao-module-pay/`、`yudao-module-mall/`：已启用的会员、支付和商城后端；Docker 本地体验使用模拟支付与余额支付，真实支付渠道、短信及物流服务按需配置。
- `yudao-ui/`：前端相关目录，修改前确认目标子项目及实际源码是否存在。
- `sql/`：按数据库类型组织的 SQL；`script/`：编译、部署等脚本。
- 配置按 `application.yaml` 和 `application-{profile}.yaml` 组织；Docker 使用 `application-docker.yaml`，启用方式为 `SPRING_PROFILES_ACTIVE=docker`。
- Docker 服务连接地址以 `script/docker-compose/docker-compose.yml` 为准，容器之间使用服务名；密码等部署信息通过环境变量注入。

## 6. 构建与验证

在项目根目录优先使用现有脚本 `script/build.sh`，通过 Maven 容器构建，无需本机安装 JDK 和 Maven：

```bash
# 默认 clean package -DskipTests，产物为 yudao-server/target/yudao-server.jar
./script/build.sh

# 按需构建启动模块及其依赖
./script/build.sh -pl yudao-server -am package -DskipTests

# 需要验证后端逻辑时运行相关测试，或按需执行全部单元测试
./script/build.sh test
```

- 脚本支持 `MAVEN_IMAGE`、`MAVEN_SETTINGS`、`M2_REPO`，具体行为以脚本为准。
- 跳过测试的打包成功只代表编译和打包通过，不能表述为测试通过。
- Compose 部署说明见 `script/docker-compose/README.md`；默认 profile 为 `docker`。MySQL 新卷按序导入基础、Quartz、会员、支付、商城和 `mall-docker.sql`，已有库不得重复导入带 DROP TABLE 的原始脚本。
- 仅修改文档或 YAML 配置时，优先检查内容、YAML 语法及配置一致性；无需重复全量编译。容器启动或连接未实测时应明确说明。
- 前端源码位于 `yudao-ui/yudao-ui-admin-vue3`、`yudao-ui/yudao-ui-admin-uniapp`、`yudao-ui/yudao-ui-mall-uniapp`，GitHub 来源与提交版本见 `yudao-ui/frontend-sources.json`。
- 前端容器化构建使用 `./script/build-frontend.sh [all|admin-vue3|admin-uniapp|mall-uniapp]`；两个 uni-app 目标为 H5，三个站点默认端口分别为 8080、8081、8082。打包产物自动放入 `script/docker-compose/web/`，详见同目录部署说明。
