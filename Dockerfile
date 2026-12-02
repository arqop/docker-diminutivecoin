# syntax=docker/dockerfile:1
FROM debian:bookworm-slim AS build
ARG TARGETARCH
RUN test "$TARGETARCH" = amd64 || { echo "DiminutiveCoin v13.2.1 is supported here on linux/amd64" >&2; exit 1; }
RUN apt-get update && apt-get install -y --no-install-recommends \
      autoconf automake build-essential ca-certificates curl libevent-dev \
      libboost-chrono-dev libboost-filesystem-dev libboost-program-options-dev \
      libboost-random-dev libboost-system-dev libboost-thread-dev libtool perl pkg-config \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
ARG UPSTREAM_COMMIT=dcd5908b3aa7402cf57e13694d6345b75dabb1c2
ARG SOURCE_ARCHIVE_SHA256=d3423d5e96603b6ee10c7715d9a38c8088586b77e6fc755e7b05b3f091828f17
RUN curl --fail --silent --show-error --location --retry 3 \
      "https://codeload.github.com/arqop/DiminutiveCoin/tar.gz/${UPSTREAM_COMMIT}" -o /tmp/diminutivecoin-source.tar.gz \
    && echo "${SOURCE_ARCHIVE_SHA256}  /tmp/diminutivecoin-source.tar.gz" | sha256sum --check --strict \
    && tar -xzf /tmp/diminutivecoin-source.tar.gz --strip-components=1 \
    && rm /tmp/diminutivecoin-source.tar.gz

# Berkeley DB 6.2.38 is the wallet format used by this upstream release.
RUN curl --fail --silent --show-error --location --retry 3 \
      https://source.ipfire.org/source-2.x/db-6.2.38.tar.gz -o /tmp/bdb.tar.gz \
    && echo '99ccd944ffcccc88c0f404b4f3d8cb10747e1e3dfe9ec566f518725f986ca2fd  /tmp/bdb.tar.gz' | sha256sum --check --strict \
    && mkdir /tmp/bdb \
    && tar -xzf /tmp/bdb.tar.gz -C /tmp/bdb --strip-components=1 \
    && cd /tmp/bdb \
    && sed -i 's/atomic_init/atomic_init_db/' src/dbinc/atomic.h src/mp/mp_region.c src/mp/mp_mvcc.c src/mp/mp_fget.c src/mutex/mut_method.c src/mutex/mut_tas.c \
    && cp /src/depends/config.guess /src/depends/config.sub dist/ \
    && cd build_unix \
    && ../dist/configure --prefix=/opt/bdb --enable-cxx --disable-shared --disable-replication --with-pic CXXFLAGS="-O2 -std=c++17" \
    && make -j4 libdb_cxx-6.2.a libdb-6.2.a \
    && make install_include install_lib \
    && rm -rf /tmp/bdb /tmp/bdb.tar.gz

# OpenSSL 1.1.1w is pinned to the checksum in upstream's depends recipe.
RUN curl --fail --silent --show-error --location --retry 3 \
      https://github.com/openssl/openssl/releases/download/OpenSSL_1_1_1w/openssl-1.1.1w.tar.gz -o /tmp/openssl.tar.gz \
    && echo 'cf3098950cb4d853ad95c0841f1f9c6d3dc102dccfcacd521d93925208b76ac8  /tmp/openssl.tar.gz' | sha256sum --check --strict \
    && mkdir /tmp/openssl \
    && tar -xzf /tmp/openssl.tar.gz -C /tmp/openssl --strip-components=1 \
    && cd /tmp/openssl \
    && ./config --prefix=/opt/openssl --libdir=lib no-shared no-tests -fPIC \
    && make -j6 build_libs \
    && make install_dev \
    && rm -rf /tmp/openssl /tmp/openssl.tar.gz

RUN sh autogen.sh \
    && PKG_CONFIG_PATH=/opt/openssl/lib/pkgconfig ./configure \
      --without-gui --without-miniupnpc --enable-wallet --disable-tests --disable-bench \
      BDB_CFLAGS="-I/opt/bdb/include" BDB_LIBS="/opt/bdb/lib/libdb_cxx-6.2.a" CXXFLAGS="-O2" \
    && make -j6 -C src diminutivecoind diminutivecoin-cli \
    && install -s -Dm755 src/diminutivecoind /out/bin/diminutivecoind \
    && install -s -Dm755 src/diminutivecoin-cli /out/bin/diminutivecoin-cli

FROM debian:bookworm-slim
ARG UPSTREAM_COMMIT=dcd5908b3aa7402cf57e13694d6345b75dabb1c2
ARG UPSTREAM_VERSION=13.2.1
LABEL org.opencontainers.image.title="DiminutiveCoin Core" \
      org.opencontainers.image.description="DiminutiveCoin Core built from the pinned upstream source revision" \
      org.opencontainers.image.source="https://github.com/arqop/docker-diminutivecoin" \
      org.opencontainers.image.documentation="https://github.com/MadCatMining/DiminutiveCoin" \
      org.opencontainers.image.revision="${UPSTREAM_COMMIT}" \
      org.opencontainers.image.version="${UPSTREAM_VERSION}"
RUN apt-get update && apt-get install -y --no-install-recommends \
      libboost-chrono1.74.0 libboost-filesystem1.74.0 libboost-program-options1.74.0 \
      libboost-random1.74.0 libboost-system1.74.0 libboost-thread1.74.0 \
      libevent-2.1-7 libevent-pthreads-2.1-7 libstdc++6 \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 diminutivecoin \
    && useradd --system --uid 10001 --gid 10001 --create-home --home-dir /home/diminutivecoin --shell /usr/sbin/nologin diminutivecoin \
    && mkdir -p /home/diminutivecoin/.diminutivecoin \
    && chown -R 10001:10001 /home/diminutivecoin
COPY --from=build /out/bin/ /usr/local/bin/
COPY licenses/upstream-COPYING /usr/share/doc/diminutivecoin/upstream-COPYING
RUN diminutivecoind --version && diminutivecoin-cli --version
ENV HOME=/home/diminutivecoin
WORKDIR /home/diminutivecoin
USER 10001:10001
VOLUME ["/home/diminutivecoin/.diminutivecoin"]
EXPOSE 49577
HEALTHCHECK --interval=30s --timeout=10s --start-period=2m --retries=3 CMD diminutivecoin-cli -datadir=/home/diminutivecoin/.diminutivecoin getblockcount >/dev/null || exit 1
ENTRYPOINT ["diminutivecoind"]
CMD ["-datadir=/home/diminutivecoin/.diminutivecoin", "-daemon=0", "-printtoconsole", "-prune=0"]
