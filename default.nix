{ lib ? (import <nixpkgs> { }).lib }:
import ./lib.nix { inherit lib; }
