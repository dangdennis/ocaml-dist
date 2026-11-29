#!/usr/bin/env bash
# Checks an installed toolchain: builds, runs, tests and formats a small dune project,
# and starts each tool once.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=versions.env
source "$ROOT/versions.env"

work="$(mktemp -d)"
cd "$work"
dune init project hello . >/dev/null
echo "version = $(ocamlformat --version)" >.ocamlformat
cat >bin/main.ml <<'ML'
let () =
  let matched = Str.string_match (Str.regexp "a+") "aaa" 0 in
  Printf.printf "OCaml %s, str %b, time %b\n" Sys.ocaml_version matched
    (Unix.gettimeofday () > 0.)
ML
sed -i 's/(libraries hello)/(libraries hello str unix)/' bin/dune
echo 'let () = assert (List.fold_left ( + ) 0 [ 1; 2; 3 ] = 6)' >test/test_hello.ml

dune build
dune exec hello | tee out.txt
grep -q "OCaml $OCAML_VERSION, str true, time true" out.txt
dune test --force
dune build @fmt
echo 'print_endline "toplevel ok";;' >top.ml
ocaml top.ml | grep -q "toplevel ok"
utop top.ml | grep -q "toplevel ok"
ocamllsp --version
odoc --version
ocamlfind list >/dev/null
opam list --installed --short >/dev/null
echo "verified: OCaml $OCAML_VERSION toolchain works"
