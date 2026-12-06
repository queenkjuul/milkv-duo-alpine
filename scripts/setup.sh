#!/bin/sh
set -e

if [ "$(id -u)" -ne 0 ]; then
    echo "must be root"
    exit 1
fi

BUILD_DEPS="alpine-base curl wget build-base openssl git \
    autoconf automake genimage fakeroot mtools e2fsprogs"

echo "Installing dependencies..."
apk add $BUILD_DEPS
echo "OK."

echo "Setting up repositories..."
setup-apkrepos -c1
