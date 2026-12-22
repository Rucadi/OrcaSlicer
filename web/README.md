# OrcaSlicer Web

This unofficial build compiles OrcaSlicer 2.5.4 from the checkout into WebAssembly. A browser worker runs the C++ FFF slicing engine, including its G-code writer. The local HTTP server serves static files. It has no upload or slicing endpoint.

## Run

From the repository root on Linux with Nix and a recent nixpkgs channel, run

```sh
nix-shell web/shell.nix --run ./web/build.sh
python3 web/serve.py
```

Open [the slicer](http://127.0.0.1:8873/slicer/) in desktop Chromium. Choose a printer and filament, or skip setup to try the generic Klipper profile. Import an STL, adjust the process, select **Slice plate**, review the preview and export G-code. Always verify the printer, build plate, material, start and end macros, and toolpaths before printing.

The first build downloads and compiles dependencies. It defaults to eight parallel jobs. Use `NPROC=4 nix-shell web/shell.nix --run ./web/build.sh` on smaller machines. The tested toolchain uses Emscripten 6.0.9, CMake 4.5, Ninja, Node 24 and Python 3. Run the server directly for subsequent launches. Pass an alternate port to `serve.py` if needed.

## Scope

- [orcaslicer-wasm](https://github.com/JoshTheDerf/orcaslicer-wasm/tree/c857ece6f73c4e86537c95a924b8c3252f2a5a94) supplies the Emscripten bridge and compatibility patches. The build stages this checkout in `web/.build/engine/orca`. The bridge does not fetch another copy of OrcaSlicer. The port uses oneTBB, Emscripten pthreads and native Wasm exceptions.
- [CubbySlicer](https://github.com/JoshTheDerf/cubbyslicer/tree/71aab41b63b26c50f5e44af3a2822d2d78c42e08) supplies the interactive editor, profile browser, 3MF project handling and G-code preview. The UI uses Vue and Three.js. This build stages the printer, filament and process library and calibration models from this repository.
- This is a desktop-style browser frontend. It does not compile wxWidgets, the optional OpenCASCADE Design kernel, or the separate OpenCV texture engine. It omits CubbyCAD cloud storage and the alternative preFlight slicer. Desktop file integration, plugin APIs and network printer access differ in browsers. No printer connection is required to export files.
- WebAssembly memory is limited to 4 GiB per engine instance, with lower practical limits on some devices. A secure context with cross-origin isolation is required for threads. For other hosting, serve `web/dist` over HTTPS with the two isolation headers in `serve.py`, use MIME type `application/wasm` for `.wasm` and JavaScript for `.mjs`, and keep the `/slicer/` path. Preserve the AGPL source offer under **Help → Source and licence**.

## Verify

With the server running, use Chromium and the browser automation library installed by the UI build. The smoke test imports the repository's 20 mm cube in a fresh browser, allows only local GET and HEAD requests, slices with the default profile and inspects the downloaded file in `web/.build/cube.gcode`.

```sh
CHROMIUM="$(command -v chromium)" node web/smoke.mjs
cd web/.build/engine
CS_THREADS=4 node tests/cs-slice-test.mjs build-wasm-mt
node tests/cs-tool-test.mjs build-wasm-mt
```

The two dependency commits are pinned in `build.sh`. The local changes live in `engine.patch` and `ui.patch`. Use a fresh `web/.build` directory when changing the toolchain or dependency pins. Build products and downloaded sources are ignored by Git.
