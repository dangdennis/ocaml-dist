#!/usr/bin/env bash
# Checks the toolchain that is on PATH: builds, runs and tests a small dune project.
# With --tools, also checks the editor tools.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=versions.env
source "$ROOT/versions.env"

work="$(mktemp -d)"
cd "$work"
mkdir bin test
echo '(lang dune 3.0)' >dune-project
cat >bin/dune <<'DUNE'
(executable
 (name main)
 (libraries str unix))
DUNE
cat >bin/main.ml <<'ML'
let () =
  let matched = Str.string_match (Str.regexp "a+") "aaa" 0 in
  Printf.printf "OCaml %s, str %b, time %b\n" Sys.ocaml_version matched
    (Unix.gettimeofday () > 0.)
ML
cat >test/dune <<'DUNE'
(test
 (name test_hello))
DUNE
echo 'let () = assert (List.fold_left ( + ) 0 [ 1; 2; 3 ] = 6)' >test/test_hello.ml

dune build
dune exec ./bin/main.exe >out.txt
cat out.txt
grep "OCaml $OCAML_VERSION, str true, time true" out.txt >/dev/null
dune test --force
# The script for the toplevels is outside the dune project, which formats its own files.
top="$(mktemp -d)/top.ml"
echo 'print_endline "toplevel ok";;' >"$top"
ocaml "$top" >top.txt
grep "toplevel ok" top.txt >/dev/null
ocamlfind ocamlopt -package str,unix -linkpkg bin/main.ml -o direct.exe
./direct.exe >/dev/null
# The byte-code compiler and runtime too.
ocamlfind ocamlc -package str,unix -linkpkg bin/main.ml -o direct.byte
./direct.byte >/dev/null

if [ "${1:-}" = "--tools" ]; then
  echo "version = $(ocamlformat --version)" >.ocamlformat
  dune build @fmt
  utop "$top" >utop.txt
  grep "toplevel ok" utop.txt >/dev/null
  ocamllsp --version
  odoc --version
fi
echo "verified: OCaml $OCAML_VERSION on $(uname -s) $(uname -m)${1:+ with the editor tools}"
