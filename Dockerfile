# 用 nginx 1.27 的 alpine 版本作为基础镜像（小巧、稳定、版本固定）
FROM nginx:1.27-alpine

# 把本地的 index.html 复制到 nginx 默认网页目录
# /usr/share/nginx/html 是 nginx 官方镜像默认的网站根目录
COPY index.html /usr/share/nginx/html/index.html

# 声明容器会用到 80 端口（只是说明，真正开放要靠运行时 -p 映射）
EXPOSE 80
