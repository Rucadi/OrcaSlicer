# Use the Emscripten on PATH for both Boost.Build and CMake.
export WASM_THREADS=1
export EMSDK="$PWD/toolchain/emsdk"
mkdir -p "$EMSDK/upstream"
ln -sfn "$(dirname "$(command -v emcc)")" "$EMSDK/upstream/emscripten"
export CMAKE_POLICY_VERSION_MINIMUM=3.5
source toolchain/env.sh
