FROM swift:6.2-noble AS authority
WORKDIR /build
COPY Package.swift ./
COPY GameCore ./GameCore
COPY Server/Authority ./Server/Authority
COPY TinyHeistTests ./TinyHeistTests
RUN swift build -c release --product TinyHeistRoomHost

FROM node:24-bookworm-slim AS gateway
WORKDIR /server
COPY Server/package.json Server/package-lock.json ./
RUN npm ci --omit=dev --omit=optional --ignore-scripts

FROM swift:6.2-noble-slim
WORKDIR /app
COPY --from=gateway /usr/local/bin/node /usr/local/bin/node
COPY --from=gateway /server/node_modules ./Server/node_modules
COPY --from=authority /build/.build/release/TinyHeistRoomHost ./bin/TinyHeistRoomHost
COPY Server/server.mjs ./Server/server.mjs
COPY GameData ./GameData
RUN useradd --create-home --uid 10001 tinyheist
USER tinyheist
ENV AUTHORITY_BIN=/app/bin/TinyHeistRoomHost HOST=0.0.0.0 PORT=10000 NODE_ENV=production ROOM_LIMIT=8
EXPOSE 10000
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s CMD node -e "fetch('http://127.0.0.1:'+process.env.PORT+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "Server/server.mjs"]
