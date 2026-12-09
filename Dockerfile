FROM ghcr.io/linuxserver/baseimage-kasmvnc:debianbookworm

# set version label
ARG BUILD_DATE
ARG VERSION
LABEL build_version="Metatrader Docker:- ${VERSION} Build-date:- ${BUILD_DATE}"
LABEL maintainer="gmartin"

ENV TITLE=Metatrader5
ENV WINEPREFIX="/config/.wine"
ENV WINEDEBUG=-all

# Wine 11.0 (winehq-stable) trips MetaTrader's anti-debugger check ("A debugger has been
# found running in your system"); the development branch from 11.6 on does not. The
# version is pinned so a new devel release whose i386 half is not published yet does
# not break the build.
ARG WINE_BRANCH=devel
ARG WINE_VERSION=11.10~bookworm-1

# Install all packages in a single layer to reduce image size
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-venv \
    wget \
    curl \
    gnupg2 \
    software-properties-common \
    ca-certificates \
    p7zip-full \
    && mkdir -pm755 /etc/apt/keyrings \
    && wget -O /etc/apt/keyrings/winehq-archive.key https://dl.winehq.org/wine-builds/winehq.key \
    && wget -NP /etc/apt/sources.list.d/ https://dl.winehq.org/wine-builds/debian/dists/bookworm/winehq-bookworm.sources \
    && dpkg --add-architecture i386 \
    && apt-get update \
    && apt-get upgrade -y \
    && apt-get install --install-recommends -y \
       winehq-${WINE_BRANCH}=${WINE_VERSION} wine-${WINE_BRANCH}=${WINE_VERSION} \
       wine-${WINE_BRANCH}-amd64=${WINE_VERSION} wine-${WINE_BRANCH}-i386:i386=${WINE_VERSION} \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* /etc/apt/keyrings/winehq-archive.key


COPY /Metatrader /Metatrader
RUN chmod +x /Metatrader/start.sh
COPY /root /

EXPOSE 3000 8001
VOLUME /config
