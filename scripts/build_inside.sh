#!/bin/sh
set -eu
sh /out/scripts/install-go-toolchain.sh /out/scripts/go-toolchain-selected.json
cp -a /upstream /src
cd /src
git apply /out/scripts/patches/0000-security-baseline.patch
printf '%s\n' 'c5ed45ff8d780afada4811dab67804d704c99c6c2cd12f9f74d193a90bd281e2  go.mod' '747a535d69b6fc61e70cc566f67c4259c38a546d44076922e60cbd60484fbb91  go.sum' | sha256sum -c -
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOMAXPROCS=2
test "$(go version | cut -d ' ' -f 3)" = go1.27.5
git apply /out/scripts/patches/0000-approved-prebuilt-profiles.patch
git apply /out/scripts/patches/0001-flowsteward-oracle-safety.patch
cat > cmd/internal/imports.go <<'IMPORTS'
package internal
import (
	_ "github.com/googleapis/mcp-toolbox/internal/sources/oracle"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/oracle/oraclesql"
)
IMPORTS
# Literal registrations: no prompts/resources or unapproved database tools.
test "$(grep -c 'internal/' cmd/internal/imports.go)" = 2
sha256sum go.mod go.sum > /tmp/fs-module-lock
go test -p 1 ./internal/sources/oracle ./internal/tools/oracle/oraclesql -count=1
export SOURCE_DATE_EPOCH=1797561391
for target in linux-amd64 linux-arm64; do
 arch=${target#linux-}
 mkdir -p /out/bin/$target
 CGO_ENABLED=0 GOOS=linux GOARCH=$arch go build -p 1 -trimpath -buildvcs=false -ldflags "-s -w -buildid= -X github.com/googleapis/mcp-toolbox/cmd.buildType=flowsteward.oracle -X github.com/googleapis/mcp-toolbox/cmd.commitSha=546b0a379687e9128fd5016205992b290969e7cf" -o /out/bin/$target/toolbox .
 chmod 0755 /out/bin/$target/toolbox
 echo "[PASS] $target $(stat -c %s /out/bin/$target/toolbox) bytes"
done
sha256sum -c /tmp/fs-module-lock
