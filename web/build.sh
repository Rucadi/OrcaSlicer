#!/usr/bin/env bash
# Run in web/shell.nix. Everything downloaded or generated stays under web/.
set -euo pipefail
cd "$(dirname "$0")"
web=$PWD
export NPROC=${NPROC:-8}

checkout() {
    local dir=".build/$1" repo=$2 rev=$3
    if [[ ! -d "$dir/.git" ]]; then
        git init -q "$dir"
        git -C "$dir" remote add origin "https://github.com/JoshTheDerf/$repo.git"
    fi
    if ! git -C "$dir" rev-parse --verify HEAD >/dev/null 2>&1; then
        git -C "$dir" fetch --depth 1 origin "$rev"
        git -C "$dir" checkout --detach "$rev"
    fi
    if [[ $(git -C "$dir" rev-parse HEAD) != "$rev" ]]; then
        echo "Unexpected dependency revision in $dir. Move it aside and rebuild." >&2
        exit 1
    fi
    if ! git -C "$dir" apply --reverse --check "$web/$1.patch" 2>/dev/null; then
        git -C "$dir" apply "$web/$1.patch"
    fi
}

checkout engine orcaslicer-wasm c857ece6f73c4e86537c95a924b8c3252f2a5a94
checkout ui cubbyslicer 71aab41b63b26c50f5e44af3a2822d2d78c42e08

(
    cd .build/engine
    source ../../env.sh
    # Build the port once with the same pthreads / exception flags as libslic3r.
    # emcc 6.0.9 otherwise passes an invalid boolean to the libpng sub-build.
    embuilder build libpng-mt-legacysjlj libjpeg
    bash toolchain/build-deps.sh cgal
    bash toolchain/build-deps.sh expat
    bash toolchain/build-deps.sh all-mt

    # Apply the bridge's compatibility patch to a copy of this checkout. Only
    # copy changed files to the CMake source directory on incremental builds.
    mkdir -p staged orca
    rsync -a --delete "$web"/../{CMakeLists.txt,version.inc,cmake,deps_src,src,resources,LICENSE.txt} staged/
    git apply --directory=staged patches/orca-wasm.patch
    rsync -ac --no-times --delete staged/ orca/
    emcmake cmake -S wasm -B build-wasm-mt -G Ninja -DCMAKE_BUILD_TYPE=Release -DORCA_WASM_THREADS=ON
    cmake --build build-wasm-mt --target slicer -j "$NPROC" -- -k 8
    node scripts/gen-schema.mjs build-wasm-mt
)
(
    cd .build/ui
    # npm's lockfile uses an SSH URL for the public shared component library.
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=url.https://github.com/.insteadOf \
      GIT_CONFIG_VALUE_0=ssh://git@github.com/ npm ci --no-fund --no-audit
    export ORCA_RESOURCES="$web/../resources"
    ORCA_WASM_BUILD="$web/.build/engine/build-wasm-mt" ORCA_PROFILES_SRC="$ORCA_RESOURCES/profiles" \
      ORCA_SKIP_MT=1 bash scripts/fetch-orca-wasm.sh
    node scripts/stage-calib.mjs
    node scripts/stage-textures.mjs
    node scripts/stage-pyodide.mjs
    VITE_SOURCE_URL=/slicer/source.tar.gz npm run build
)
mkdir -p dist/slicer
rsync -a --delete .build/ui/dist/ dist/slicer/
# Include source for the local web build, including the dependencies we patched.
(
    cd "$web/.."
    {
        git ls-files -z -- CMakeLists.txt cmake version.inc src deps_src resources LICENSE.txt tests/data/test_stl/ASCII/20mmbox-LF.stl
        printf '%s\0' web/{build.sh,env.sh,serve.py,README.md,deps.sha256,engine.patch,ui.patch,shell.nix,.gitignore,smoke.mjs}
        for dep in engine ui; do
            git -C "web/.build/$dep" ls-files -z | sed -z "s|^|web/.build/$dep/|"
        done
    } | tar --no-recursion --null -T - --transform='s|^web/.build/|dependencies/|' -czf web/dist/slicer/source.tar.gz
)
echo "Run python3 web/serve.py from the project root."
