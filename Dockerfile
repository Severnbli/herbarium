# syntax=docker/dockerfile:1

# ---- build: install all dependencies, build the app, then drop dev dependencies ----
FROM node:24-alpine3.25 AS build
RUN apk upgrade --no-cache
WORKDIR /app
COPY package.json package-lock.json .npmrc ./
COPY vendor/picomatch ./vendor/picomatch
RUN npm ci
COPY . .
RUN npm run build && npm prune --omit=dev

# ---- media tools: build the supported FFmpeg release without external network libraries ----
FROM alpine:3.25 AS media-tools
RUN apk add --no-cache build-base nasm x264-dev zlib-dev
WORKDIR /ffmpeg
RUN wget -O /tmp/ffmpeg-9.1.tar.xz https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz \
	&& echo '9f1578270ebe924fad8309d254b6adbef9a710d0d5a8a78628b94ef01ae0f8ce9286a780901d9aa37f663d26c685acffaa8f4c2d6ffce956a06b6a0928d2cf96  /tmp/ffmpeg-9.1.tar.xz' | sha512sum -c - \
	&& tar -xf /tmp/ffmpeg-9.1.tar.xz --strip-components=1 \
	&& ./configure --prefix=/usr/local --disable-autodetect --disable-network \
		--enable-gpl --enable-libx264 --enable-zlib --disable-ffplay --disable-doc --disable-debug \
		--disable-encoders --enable-encoder=libx264,aac,mjpeg,png \
		--disable-demuxers --enable-demuxer=mov,image2,png_pipe,jpeg_pipe \
		--disable-muxers --enable-muxer=mov,mp4,image2pipe,streamhash,null \
		--disable-protocols --enable-protocol=fd,file,pipe \
		--disable-indevs --disable-outdevs --enable-indev=lavfi \
		--disable-filters --enable-filter=scale,format,aformat,aresample,anull,null,trim,atrim,setpts,asetpts,color,sine,transpose,hflip,vflip,rotate,setsar \
	&& make -j4 ffmpeg ffprobe \
	&& strip ffmpeg ffprobe

# ---- runtime: only the built app and production dependencies, running as non-root ----
FROM node:24-alpine3.25 AS runtime

# The package managers are not needed at runtime; removing them shrinks the attack surface.
RUN apk upgrade --no-cache \
	&& apk add --no-cache exiftool libseccomp python3 x264-libs zlib \
	&& rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
	/usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /opt/yarn* \
	/usr/local/bin/yarn /usr/local/bin/yarnpkg \
	&& mkdir -m 700 /data && chown node:node /data
COPY --from=media-tools /ffmpeg/ffmpeg /ffmpeg/ffprobe /usr/local/bin/
COPY --from=media-tools /tmp/ffmpeg-9.1.tar.xz /usr/share/doc/ffmpeg/
# Exercise the compiled tools with the same descriptor-based media I/O as the worker.
RUN ffmpeg -v error -f lavfi -i color=c=blue:s=64x48:r=10 -f lavfi -i sine=440 \
		-t 0.3 -c:v libx264 -c:a aac /tmp/media-check.mp4 \
	&& ffprobe -v error -protocol_whitelist fd -f mov -fd 0 -i fd: \
		-show_entries stream=codec_name -of csv=p=0 < /tmp/media-check.mp4 > /tmp/media-codecs \
	&& grep -Fx h264 /tmp/media-codecs && grep -Fx aac /tmp/media-codecs \
	&& ffmpeg -v error -protocol_whitelist fd -f mov -fd 0 -i fd: -map 0:v:0 \
		-vf scale=32:24 -frames:v 1 -c:v png -f image2pipe -fd 1 fd: \
		< /tmp/media-check.mp4 > /tmp/media-check.png \
	&& test -s /tmp/media-check.png \
	&& rm /tmp/media-check.mp4 /tmp/media-check.png /tmp/media-codecs

ENV NODE_ENV=production \
	HOST=0.0.0.0 \
	PORT=3000 \
	BODY_SIZE_LIMIT=1025M \
	DATA_DIR=/data

WORKDIR /app
# Application files stay owned by root, so the app cannot modify its own code.
COPY --from=build /app/package.json ./
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/build ./build
# SQL migrations, applied by the app itself on startup.
COPY --from=build /app/drizzle ./drizzle
COPY --from=build /app/map-assets ./map-assets

USER node
VOLUME ["/data"]
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
	CMD wget -q -O /dev/null http://127.0.0.1:3000/healthz || exit 1

CMD ["node", "build"]
