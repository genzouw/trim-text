FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

LABEL maintainer "genzouw <genzouw@gmail.com>"
# GHCR はこのラベルで、公開したイメージのパッケージをリポジトリへ紐づける。
LABEL org.opencontainers.image.source="https://github.com/genzouw/trim-text"

RUN apk upgrade --no-cache \
  && apk add --no-cache \
    bash \
  ;

# 非 root ユーザーで実行することでコンテナエスケープのリスクを低減する (Trivy DS-0002)。
# UID / GID を固定し、USER も数値で指定する。名前指定だとホスト側で解決できず、
# Kubernetes の runAsNonRoot が非 root を検証できないため (hadolint DL3066)。
RUN addgroup -S -g 10001 trim && adduser -S -u 10001 -G trim trim

WORKDIR /app
COPY --chown=root:root --chmod=0555 ./tt /app/tt
USER 10001:10001
ENTRYPOINT ["/app/tt"]
