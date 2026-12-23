open Helpers

(* A filesystem that cannot lend a hard link was promised a slower copy, and
   the field met that promise broken on 2026-12-23: git died on EXDEV and
   every claim of a worktree answered infrastructure-error. The shim makes a
   clone fail the way that filesystem made it fail; the fallback must still
   build the whole copy, and when no clone can run, the refusal must name the
   clone instead of inventing a verdict. *)

let commit_repo root =
  write root "subject.txt" "expected\n";
  ignore (Process.run ~root "git add subject.txt");
  ignore (Process.run ~root "git -c user.email=copy@local -c user.name=copy commit -qm subject")

let with_git_shim root behaviour f =
  let git = Process.run ~root "command -v git" in
  let git_path = String.trim git.stdout in
  check "git is available" (git.code = 0 && git_path <> "");
  let shim = Io.temp_dir "mathc-v7-clone-shim" in
  Fun.protect ~finally:(fun () -> Io.remove_tree shim) (fun () ->
      let script = Filename.concat shim "git" in
      let out = open_out_bin script in
      output_string out
        (Printf.sprintf
           {|#!/bin/sh
%s
exec %s "$@"
|}
           behaviour (Filename.quote git_path));
      close_out out;
      Unix.chmod script 0o755;
      let previous_path = Unix.getenv "PATH" in
      Fun.protect ~finally:(fun () -> Unix.putenv "PATH" previous_path) (fun () ->
          Unix.putenv "PATH" (shim ^ ":" ^ previous_path);
          f ()))

let () =
  with_repo (fun root ->
      commit_repo root;
      with_git_shim root
        {|if [ "$1" = "clone" ] && [ "$3" = "--no-checkout" ]; then
  echo "simulated: the filesystem cannot lend a link" >&2
  exit 1
fi|}
        (fun () ->
            match
              Isolated_run.with_copy root (fun ~env:_ copy ->
                  check "the fallback carries the whole subject"
                    (Io.read_file (Filename.concat copy "subject.txt") = "expected\n"))
            with
            | Ok () -> ()
            | Error error -> failwith error));
  print_endline "copy-clone-fallback: PASS"

let () =
  with_repo (fun root ->
      commit_repo root;
      with_git_shim root
        {|if [ "$1" = "clone" ]; then
  echo "simulated: no clone can run" >&2
  exit 1
fi|}
        (fun () ->
            match Isolated_run.with_copy root (fun ~env:_ _ -> ()) with
            | Ok _ -> failwith "a tree without a clone ran a check"
            | Error error ->
                check "the refusal names the clone"
                  (contains error "cannot clone the control tree")));
  print_endline "copy-clone-refused: PASS"
