FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04
RUN apt-get update && apt-get install -y --no-install-recommends python3 \
    && rm -rf /var/lib/apt/lists/* \
    && /usr/bin/python3 -I -c "import json,pathlib,hashlib,io,os,re,stat,zipfile,zlib,socket,collections,sys"
