FROM node:22-bookworm-slim AS builder

WORKDIR /app

ENV CI=1
ENV EXPO_NO_TELEMETRY=1
ENV NODE_OPTIONS=--max-old-space-size=1536

COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund --maxsockets=5 \
  && npm cache clean --force

COPY . .

ARG EXPO_PUBLIC_SUPABASE_URL
ARG EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY
ARG EXPO_PUBLIC_FILE_SERVER_URL
ENV EXPO_PUBLIC_SUPABASE_URL=$EXPO_PUBLIC_SUPABASE_URL
ENV EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY=$EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY
ENV EXPO_PUBLIC_FILE_SERVER_URL=$EXPO_PUBLIC_FILE_SERVER_URL

RUN npx expo export --platform web --max-workers 1

FROM node:22-alpine AS runner

WORKDIR /app

ENV NODE_ENV=production
ENV FILE_SERVER_HOST=0.0.0.0
ENV FILE_SERVER_PORT=4000

COPY --from=builder /app/package.json ./package.json
COPY --from=builder /app/server/file-server.mjs ./server/file-server.mjs
COPY --from=builder /app/dist ./dist

RUN mkdir -p /app/server/uploads

EXPOSE 4000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:' + (process.env.PORT || process.env.FILE_SERVER_PORT || 4000) + '/health').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"

CMD ["node", "server/file-server.mjs"]
