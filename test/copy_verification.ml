open Helpers

(* The copy of a claim is read back before a check runs. A checkout that a
   dead sweep or a full disk left shorter than the tree is not a subject: it
   is refused before the check, so the observation never binds to the digest
   of a tree the check never saw. *)

let () =
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      ignore (Process.run ~root "git add subject.txt");
      let files =
        match Git.repository_files root with Ok files -> files | Error error -> failwith error
      in
      let subject =
        match Git.digest_of_scope ~files root ~scope:[ "subject.txt" ] with
        | Some digest -> digest
        | None -> failwith "the fixture has no subject to describe"
      in
      match
        Isolated_run.with_copy ~scope:[ "subject.txt" ] ~subject:(Some subject) root
          (fun ~env:_ copy ->
            let content = Io.read_file (Filename.concat copy "subject.txt") in
            check "the check sees the whole subject" (content = "expected\n"))
      with
      | Ok () -> ()
      | Error error -> failwith error);
  print_endline "copy-verification-whole: PASS"

(* The shim rewrites one file of the copy after the staging step names it, the
   way a concurrent sweep or a lost write would. The check itself is a
   no-op: the fixture proves that with_copy refuses the copy before the
   check can observe anything. *)
let with_rewriting_shim root replacement f =
  let git = Process.run ~root "command -v git" in
  let git_path = String.trim git.stdout in
  check "git is available" (git.code = 0 && git_path <> "");
  let shim = Io.temp_dir "mathc-v7-copy-shim" in
  Fun.protect ~finally:(fun () -> Io.remove_tree shim) (fun () ->
      let script = Filename.concat shim "git" in
      let out = open_out_bin script in
      output_string out
        (Printf.sprintf
           {|#!/bin/sh
if [ "$1" = "add" ]; then
  %s "$@"
  status=$?
  %s
  exit $status
fi
exec %s "$@"
|}
           (Filename.quote git_path) replacement (Filename.quote git_path));
      close_out out;
      Unix.chmod script 0o755;
      let previous_path = Unix.getenv "PATH" in
      Fun.protect ~finally:(fun () -> Unix.putenv "PATH" previous_path) (fun () ->
          Unix.putenv "PATH" (shim ^ ":" ^ previous_path);
          f ()))

let () =
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      ignore (Process.run ~root "git add subject.txt");
      with_rewriting_shim root {|printf 'x' > subject.txt|} (fun () ->
          match Isolated_run.with_copy root (fun ~env:_ _ -> ()) with
          | Ok _ -> failwith "a truncated copy ran a check"
          | Error error ->
              check "the refusal names the truncated file"
                (contains error "the copy truncated subject.txt")));
  print_endline "copy-verification-truncated: PASS"

let () =
  with_repo (fun root ->
      write root "subject.txt" "aaa\n";
      ignore (Process.run ~root "git add subject.txt");
      let files =
        match Git.repository_files root with Ok files -> files | Error error -> failwith error
      in
      let subject =
        match Git.digest_of_scope ~files root ~scope:[ "subject.txt" ] with
        | Some digest -> digest
        | None -> failwith "the fixture has no subject to describe"
      in
      with_rewriting_shim root {|printf 'bbb\n' > subject.txt|} (fun () ->
          match
            Isolated_run.with_copy ~scope:[ "subject.txt" ] ~subject:(Some subject) root
              (fun ~env:_ _ -> ())
          with
          | Ok _ -> failwith "a copy with other bytes ran a check"
          | Error error ->
              check "the refusal names the replaced subject"
                (contains error "the copy describes another subject")));
  print_endline "copy-verification-replaced: PASS"
