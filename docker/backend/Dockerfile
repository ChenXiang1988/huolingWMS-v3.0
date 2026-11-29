# =============================================================================
# 货灵WMS 后端微服务 多阶段构建 Dockerfile
#
# build context 必须为项目根目录（d:/projrct/HL/code/WMS），以便访问
# docker/maven/settings.xml 与 huoling-wms/java 源码。
#
# 构建参数：
#   MODULE     - 目标 Maven 模块相对路径（默认 base-cloud-module/base-cloud-busin）
#   JAR_NAME   - 产物 jar 名（不含版本号，默认 base-cloud-busin）
#   NACOS_ADDR - Nacos 地址（默认 nacos:8848）
#   DB_HOST    - 数据库主机（默认 mysql）
#
# 用法：
#   docker build -t huolingwms-busin -f docker/backend/Dockerfile \
#     --build-arg MODULE=base-cloud-module/base-cloud-busin \
#     --build-arg JAR_NAME=base-cloud-busin .
# =============================================================================

# ---------- 阶段 1：构建 ----------
FROM maven:3.6.3-jdk-8 AS builder

ARG MODULE=base-cloud-module/base-cloud-busin
ARG JAR_NAME=base-cloud-busin
ARG NACOS_ADDR=nacos:8848
ARG DB_HOST=mysql

WORKDIR /build

# 复制 Maven 配置（阿里云镜像 + jeecg 仓库）
COPY docker/maven/settings.xml /root/.m2/settings.xml

# 复制整个后端源码（多模块）
COPY huoling-wms/java ./

# 构建期配置替换：本地回环地址 -> 容器网络主机名
# 凭据已改为环境变量占位符，需在运行时注入，不再写入镜像
# 仅影响构建产物，不改动仓库内源码文件
RUN find . -type f \( -name '*.yml' -o -name '*.yaml' -o -name '*.properties' \) \
        -exec sed -i \
            -e 's|127\.0\.0\.1:3306|'"${DB_HOST}"':3306|g' \
            -e 's|127\.0\.0\.1|'"${DB_HOST}"'|g' \
        {} +

# 父 pom 中 bootclasspath 为 Windows 路径，在 Linux 下会导致找不到 java.lang
RUN sed -i '/<bootclasspath>/d' pom.xml

# 移除 OpenJDK 8 中不存在的 com.sun.istack.internal.NotNull 注解
RUN sed -i -e '/import com\.sun\.istack\.internal\.NotNull;/d' \
    -e '/^[[:space:]]*@NotNull[[:space:]]*$/d' \
    base-boot-base/base-boot-base-tools/src/main/java/com/base/common/util/CDSUtils.java

RUN mvn clean package -DskipTests -pl ${MODULE} -am \
    -Dconfig.server-addr=${NACOS_ADDR} \
    -Ddiscovery.server-addr=${NACOS_ADDR}

# ---------- 阶段 2：运行 ----------
FROM eclipse-temurin:8-jre

ARG MODULE=base-cloud-module/base-cloud-busin
ARG JAR_NAME=base-cloud-busin

ENV TZ=Asia/Shanghai \
    JAVA_OPTS="-Xms256m -Xmx1024m"

RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

WORKDIR /app
COPY --from=builder /build/${MODULE}/target/${JAR_NAME}-2.4.6.jar /app/app.jar

ENTRYPOINT ["sh", "-c", "java -Dfile.encoding=utf-8 -Djava.security.egd=file:/dev/./urandom $JAVA_OPTS -jar /app/app.jar"]
