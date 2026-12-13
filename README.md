# 个人主页 Docker 部署实践

一个纯 HTML 个人简介页，用 Docker 部署，包含单容器运行和 Compose 双容器（web + proxy 反向代理）两种方案。

## 项目结构

```
.
├── index.html           # 个人简介页
├── Dockerfile           # 构建 web 镜像
├── docker-compose.yml   # 定义 web + proxy 两个服务
├── nginx-proxy.conf     # proxy 的反向代理配置
└── README.md            # 本文档
```

## 运行方式

### 方式一：单容器

```bash
docker build -t my-homepage:1.0 .
docker run -d --name homepage -p 12312:80 my-homepage:1.0
```

浏览器打开 http://localhost:12312 即可看到页面。

### 方式二：Compose 双容器

```bash
docker compose up -d
```

浏览器打开 http://localhost:12312，请求先到 proxy，再由 proxy 转发到 web。

停止：

```bash
docker compose down
```

> **关于端口**：作业原文写的 `localhost:123456` 实际上不可用。TCP 端口号范围是 1–65535，123456 远超上限，浏览器和 Docker 都无法使用。本项目按要求改用有效端口 **12312**，功能与作业要求完全一致。

---

## 任务三：Dockerfile 与镜像

### 1. Dockerfile 里有哪些指令？每行做什么？

本项目用了三条指令：

| 指令 | 作用 |
|---|---|
| `FROM nginx:1.27-alpine` | 指定基础镜像，后面所有操作都基于它。相当于"在一个已经装好 nginx 的系统上继续加工"。 |
| `COPY index.html /usr/share/nginx/html/index.html` | 把宿主机当前目录的 `index.html` 复制进镜像的 nginx 网站根目录。 |
| `EXPOSE 80` | 声明这个容器打算使用 80 端口，只起说明/文档作用，不会真正开放端口。 |

常见的其他指令还有 `RUN`（构建时执行命令，比如装软件）、`ENV`（设置环境变量）、`CMD` / `ENTRYPOINT`（容器启动后默认执行的命令）、`WORKDIR`（设定工作目录）。

### 2. 为什么选 nginx？页面放进哪个目录？

nginx 是一个轻量、高性能的 Web 服务器，特别擅长托管静态网页（HTML/CSS/JS），配置简单、资源占用小，是最常见的静态站点服务器。

nginx 官方镜像的默认网站根目录是 `/usr/share/nginx/html`，所以把 `index.html` 放到这个目录，访问时 nginx 就会自动返回它。

### 3. EXPOSE 声明的端口 vs 运行时端口映射，区别是什么？

- `EXPOSE 80` 只是**声明/注释**，告诉别人这个容器用到 80 端口，本身不会让外部访问到。
- `docker run -p 12312:80` 才是真正**建立映射**：把宿主机的 12312 端口和容器的 80 端口连起来。这样访问宿主机的 12312 端口，流量才会被送进容器。

简单说：EXPOSE 是"我说我用这个端口"，-p 是"我真的把这个端口开给你"。

### 4. 修改页面后为什么要重新构建镜像？只重启容器行不行？

不行。Docker 镜像是**分层、只读**的，`COPY index.html` 是在**构建时**把当时那份文件写进镜像层。镜像一旦构建完成，里面的文件内容就固定了。

- 只重启容器：容器还是用旧镜像里那份旧的 `index.html`，改动不会出现。
- 正确做法：改完 `index.html` 后重新 `docker build`，生成包含新文件的新镜像，再用新镜像启动容器。

（如果不想每次都重新构建，可以用数据卷 `-v` 把宿主机目录挂载进容器，改宿主机文件即时生效——但这是另一种做法，作业要求的是重新构建。）

### 5. ENV 是什么？如何指定环境变量？什么时候需要？

`ENV` 用来在镜像里设置**环境变量**（key=value 形式的配置值），容器内运行的程序可以读取它。

两种指定方式：

- 构建时写进 Dockerfile：`ENV APP_ENV=production`
- 运行时临时传入：`docker run -e APP_ENV=dev ...`

什么时候需要：当程序需要一些**会变化的配置**时，比如数据库地址、端口、运行模式、密钥等。把这些做成环境变量，就可以不改代码、不改镜像，只在启动时传不同值来切换配置，也让敏感信息不必写死在镜像里。

---

## 任务四：镜像仓库、命名空间与版本

### 1. `nginx:1.27-alpine` 和 `nginx:latest` 有什么区别？

- `nginx:latest` 中的 `latest` 是一个**浮动标签**，始终指向当前最新版。今天拉下来的和一个月后拉下来的可能是不同版本，结果不可预测、不可复现。
- `nginx:1.27-alpine` 指定了**具体版本**，每次拉取都是同一套内容，稳定可复现，适合作业和生产。

后缀含义：

- `alpine`：基于 Alpine Linux，体积极小（约几十 MB），但用的是 musl libc，个别软件兼容性略有差异。
- `slim`：基于 Debian 的精简版，体积适中，兼容性比 alpine 好。
- `bookworm`：基于 Debian 12 完整版，体积最大，软件最全。

本项目选择 `nginx:1.27-alpine`：版本固定、体积小、对纯静态页面完全够用。

### 2. `library/nginx` 和 `bitnami/nginx` 有什么区别？

- `library/nginx` 是 **Docker 官方维护**的镜像（`library` 是官方命名空间，写 `nginx` 时默认就是它），内容精简、贴近上游原版，社区使用最广。
- `bitnami/nginx` 是 **Bitnami 团队**维护的镜像，通常预配置更多、默认以非 root 用户运行、更偏向开箱即用的生产场景，但体积和默认行为与官方镜像不同。

本项目选择官方的 `library/nginx`（即直接写 `nginx:1.27-alpine`）：来源权威、文档最多、最适合学习。

---

## 任务五：Compose 双容器与网络

### 1. docker-compose 是什么？有什么好处？

Compose 是用一个 `docker-compose.yml` 文件来**定义和管理多个容器**的工具。相比手动一个个 `docker run`：

- 一条 `docker compose up -d` 就能按配置启动全部服务；
- 配置写在文件里，可版本控制、可复现、易分享；
- 自动为这些容器创建同一个网络，服务之间可以用**服务名**互相访问；
- 一条 `docker compose down` 统一清理。

### 2. Compose 文件里怎么定义两个服务？哪个要发布端口？

在 `services:` 下定义两个服务：

- `web`：用 `build: .` 根据本目录的 Dockerfile 构建，跑页面。它用 `expose: 80` 只在内部网络开放端口，**不发布到宿主机**。
- `proxy`：用 `image: nginx:1.27-alpine`，通过 `ports: "12312:80"` 把端口发布到宿主机，是**唯一需要发布端口**的服务。

因为外界只需要访问 proxy，由它转发，web 不需要直接暴露给宿主机。

### 3. proxy 如何用服务名访问 web？为什么 web 不需要发布端口？

proxy 的配置里写的是 `proxy_pass http://web:80;`，其中 `web` 是 compose 里的**服务名**。Docker Compose 会为项目创建一个内部网络，并内置 DNS，把服务名 `web` 自动解析成 web 容器的 IP。所以 proxy 用服务名就能找到 web，无需知道具体 IP。

web 不需要发布端口，是因为**只有 proxy 需要访问它**，而两者在同一个内部网络里，可以直接通信。发布端口（`ports`）的作用是让**宿主机/外部浏览器**访问容器；web 不需要被外部直接访问，所以只 `expose`（内部可见）即可。这样也更安全——外界看不到 web，只能通过 proxy 进来。

### 4. 两个容器默认在什么网络？服务名怎么解析成 IP？

Compose 会为该项目自动创建一个**自定义的 bridge 网桥网络**，两个容器都加入它。在这个网络里，Docker 内置 DNS 服务维护一张"服务名 → 容器 IP"的映射表：容器 A 想访问服务名 `web` 时，DNS 把它解析成 web 容器的 IP，于是请求就能送达。这也是为什么换 IP 也不用改配置——只要服务名不变即可。

### 5. depends_on 能保证 web 已经准备好接收请求吗？

**不能。** `depends_on` 只保证**启动顺序**——先启动 web，再启动 proxy，它并不等待 web "真正就绪"（比如 nginx 已完成初始化、可以响应请求）。

如果 proxy 启动后立刻转发，而 web 还没准备好，就可能报 502。要真正等待就绪，需要：

- 给 web 配置 `healthcheck`（健康检查），并让 proxy 用 `depends_on` 的 `condition: service_healthy` 等待；
- 或在 proxy 侧做失败重试。

本项目页面很简单，启动极快，实践中通常没问题；但严格来说 `depends_on` 不等于"就绪保证"。

---

## 验证

访问 http://localhost:12312 的截图：

![页面验证截图](screenshot.png)
