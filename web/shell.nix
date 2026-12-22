{ pkgs ? import <nixpkgs> {} }:
pkgs.mkShell {
  packages = with pkgs; [
    emscripten cmake ninja m4 python3 pkg-config nodejs git curl rsync
  ];
}
