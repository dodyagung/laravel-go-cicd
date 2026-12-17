# syntax=docker/dockerfile:1

############################################
# Frontend assets (Vite)
############################################
FROM node:alpine AS assets
WORKDIR /app

COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm \
    npm ci

COPY vite.config.ts tsconfig.json ./
COPY resources ./resources
COPY public ./public
RUN npm run build

############################################
# Go binary
############################################
FROM golang:alpine AS builder
WORKDIR /src
ENV CGO_ENABLED=0

COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod \
    go mod download

COPY . .
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    go build -trimpath -ldflags="-s -w" -o /out/app .

############################################
# Production image
############################################
FROM alpine:latest AS production
RUN apk add --no-cache ca-certificates tzdata && \
    adduser -D -u 10001 app
WORKDIR /app

ENV TZ=Asia/Jakarta \
    APP_ENV=production \
    APP_DEBUG=false \
    LOG_CHANNEL=stderr \
    SERVER_HOST=0.0.0.0 \
    SERVER_PORT=8000 \
    SERVER_SHUTDOWN_TIMEOUT=25

COPY --from=builder --chown=app:app /out/app ./app
COPY --from=assets --chown=app:app /app/public ./public
COPY --chown=app:app storage ./storage

USER app
EXPOSE 8000
CMD ["./app"]
