FROM alpine:3.25.0@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc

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
