open Helpers

(* The checkout of HEAD has already written every clean tracked file. The
   copy materializes only what that checkout does not carry: the changed
   files and the untracked files. The decision is a fact of the tree, so a
   read that fails refuses the copy instead of widening the set by guess. *)

let committed root =
  write root "clean.txt" "clean\n";
  write root "changed.txt" "committed\n";
  ignore (Process.run ~root "git add clean.txt changed.txt");
  ignore
    (Process.run ~root "git -c user.email=skip@local -c user.name=skip commit -qm subject");
  write root "changed.txt" "changed\n"

let () =
  with_repo (fun root ->
      committed root;
      write root "untracked.txt" "untracked\n";
      write root "staged.txt" "staged\n";
      ignore (Process.run ~root "git add staged.txt");
      match Git.materialization_set root with
      | Error error -> failwith error
      | Ok materialized ->
          check "the clean tracked file is not materialized again"
            (not (List.mem "clean.txt" materialized));
          check "the changed file is materialized" (List.mem "changed.txt" materialized);
          check "the untracked file is materialized" (List.mem "untracked.txt" materialized);
          check "the staged file is materialized" (List.mem "staged.txt" materialized));
  print_endline "copy-skip-decision: PASS"

let () =
  with_repo (fun root ->
      committed root;
      write root "untracked.txt" "untracked\n";
      let files =
        match Git.repository_files root with Ok files -> files | Error error -> failwith error
      in
      let scope = [ "clean.txt"; "changed.txt"; "untracked.txt" ] in
      let subject =
        match Git.digest_of_scope ~files root ~scope with
        | Some digest -> digest
        | None -> failwith "the fixture has no subject to describe"
      in
      match
        Isolated_run.with_copy root (fun ~env:_ copy ->
            check "the clean file stands in the copy"
              (Io.read_file (Filename.concat copy "clean.txt") = "clean\n");
            check "the changed file carries the working tree"
              (Io.read_file (Filename.concat copy "changed.txt") = "changed\n");
            check "the untracked file carries the working tree"
              (Io.read_file (Filename.concat copy "untracked.txt") = "untracked\n");
            check "the copy describes the same subject"
              (Git.digest_of_scope ~files copy ~scope = Some subject))
      with
      | Ok () -> ()
      | Error error -> failwith error);
  print_endline "copy-skip-whole: PASS"

(* A tree without a commit has nothing checked out, so every file of the tree
   is materialized the way it always was. *)
let () =
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      match
        Isolated_run.with_copy root (fun ~env:_ copy ->
            check "the whole tree is materialized without a commit"
              (Io.read_file (Filename.concat copy "subject.txt") = "expected\n"))
      with
      | Ok () -> ()
      | Error error -> failwith error);
  print_endline "copy-skip-without-head: PASS"

(* The read of the decision is a fact of the subject: when git cannot name
   the files that differ, the copy is refused instead of widening the set. *)
let () =
  with_repo (fun root ->
      committed root;
      let git = Process.run ~root "command -v git" in
      let git_path = String.trim git.stdout in
      check "git is available" (git.code = 0 && git_path <> "");
      let shim = Io.temp_dir "mathc-v7-skip-shim" in
      Fun.protect ~finally:(fun () -> Io.remove_tree shim) (fun () ->
          let script = Filename.concat shim "git" in
          let out = open_out_bin script in
          output_string out
            (Printf.sprintf
               {|#!/bin/sh
if [ "$1" = "diff" ]; then
  echo "simulated: the tree cannot be read" >&2
  exit 1
fi
exec %s "$@"
|}
               (Filename.quote git_path));
          close_out out;
          Unix.chmod script 0o755;
          let previous_path = Unix.getenv "PATH" in
          Fun.protect ~finally:(fun () -> Unix.putenv "PATH" previous_path) (fun () ->
              Unix.putenv "PATH" (shim ^ ":" ^ previous_path);
              match Isolated_run.with_copy root (fun ~env:_ _ -> ()) with
              | Ok _ -> failwith "a tree whose changes cannot be read ran a check"
              | Error error ->
                  check "the refusal names the read"
                    (contains error "git diff --name-only"))));
  print_endline "copy-skip-refused: PASS"
