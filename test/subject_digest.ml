open Helpers

(* The subject of a claim is the content of its files and the mode the
   repository declares. The twelve bits of the filesystem are not the
   subject: a checkout or a merge rewrites them, and the digest of a subject
   that had not changed moved anyway, and every machine evidence in that
   scope turned outdated for a reason that had nothing to do with the
   subject.

   The check reads the digest of a scope before and after the rights of a
   file change, and it reads the digest of the tree and of its copy: the two
   must be one subject. *)

let scope = [ "subject.txt" ]

let digest_of root = Git.digest_of_scope root ~scope

let () =
  with_repo (fun root ->
      write root "subject.txt" "the subject\n";
      ignore (Process.run ~root "git add subject.txt");
      let before = digest_of root in
      check "the subject has a digest" (before <> None);
      (* A right the repository does not record is not the subject. *)
      Unix.chmod (Filename.concat root "subject.txt") 0o664;
      check "a right the repository does not record does not move the digest"
        (digest_of root = before);
      (* The bit the repository records is the subject. *)
      ignore (Process.run ~root "git update-index --chmod=+x subject.txt");
      check "the bit the repository records moves the digest" (digest_of root <> before);
      (* The tree and its copy describe one subject. *)
      let copied =
        match Isolated_run.with_copy root (fun ~env:_ copy -> digest_of copy) with
        | Ok digest -> digest
        | Error error -> failwith error
      in
      check "the tree and its copy describe one subject" (copied = digest_of root));
  print_endline "subject-digest: PASS"

(* A repository whose modes cannot be read has no subject to describe: the
   digest is refused, and the copy is refused with it. The twelve bits of
   the filesystem never step in for a word the repository did not say. *)
let () =
  with_repo (fun root ->
      write root "subject.txt" "the subject\n";
      ignore (Process.run ~root "git add subject.txt");
      let git = Process.run ~root "command -v git" in
      let git_path = String.trim git.stdout in
      check "git is available" (git.code = 0 && git_path <> "");
      let shim = Io.temp_dir "mathc-v7-git-shim" in
      Fun.protect ~finally:(fun () -> Io.remove_tree shim) (fun () ->
          let script = Filename.concat shim "git" in
          let out = open_out_bin script in
          output_string out
            (Printf.sprintf
               "#!/bin/sh\nif [ \"$1\" = \"ls-files\" ] && [ \"$2\" = \"-s\" ]; then exit 1; fi\nexec %s \"$@\"\n"
               (Filename.quote git_path));
          close_out out;
          Unix.chmod script 0o755;
          let previous_path = Unix.getenv "PATH" in
          Fun.protect
            ~finally:(fun () -> Unix.putenv "PATH" previous_path)
            (fun () ->
              Unix.putenv "PATH" (shim ^ ":" ^ previous_path);
              check "a digest whose modes cannot be read is refused" (digest_of root = None);
              let copied = Isolated_run.with_copy root (fun ~env:_ _ -> ()) in
              check "a copy whose modes cannot be read is refused"
                (match copied with Error _ -> true | Ok _ -> false)));
      (* The refusal was the shim, not the subject: with git answering
         again, the digest of the same tree stands again. *)
      check "the digest returns when git answers again" (digest_of root <> None));
  print_endline "subject-digest-shim: PASS"

(* Git quotes a newline in its human `ls-files` output, but the subject uses
   the real bytes of the path. The index must be read through NUL records, or
   the declared executable bit is silently replaced by the filesystem mode. *)
let () =
  let path = "weird\nname.txt" in
  let scope = [ path ] in
  with_repo (fun root ->
      write root path "the subject\n";
      let add = "git add -- " ^ Filename.quote path in
      ignore (Process.run ~root add);
      let modes =
        match Git.index_modes root with
        | Ok modes -> modes
        | Error error -> failwith error
      in
      check "a newline path enters the index by its real name"
        (List.mem_assoc path modes);
      let before = Git.digest_of_scope root ~scope in
      check "the newline subject has a digest" (before <> None);
      Unix.chmod (Filename.concat root path) 0o664;
      check "an unrecorded right of the newline path does not move the digest"
        (Git.digest_of_scope root ~scope = before);
      ignore (Process.run ~root ("git update-index --chmod=+x -- " ^ Filename.quote path));
      check "the recorded right of the newline path moves the digest"
        (Git.digest_of_scope root ~scope <> before));
  print_endline "subject-digest-newline: PASS"

(* A malformed index record cannot be dropped silently: without its mode the
   digest would quietly describe a different subject. *)
let () =
  with_repo (fun root ->
      write root "subject.txt" "the subject\n";
      ignore (Process.run ~root "git add subject.txt");
      let shim = Io.temp_dir "mathc-v7-index-shim" in
      Fun.protect ~finally:(fun () -> Io.remove_tree shim) (fun () ->
          let script = Filename.concat shim "git" in
          let out = open_out_bin script in
          output_string out
            (Printf.sprintf
               "#!/bin/sh\nif [ \"$1\" = \"ls-files\" ] && [ \"$2\" = \"-s\" ] && [ \"$3\" = \"-z\" ]; then printf 'not an index record\\000'; exit 0; fi\nexec %s \"$@\"\n"
               (Filename.quote (String.trim (Process.run ~root "command -v git").stdout)));
          close_out out;
          Unix.chmod script 0o755;
          let previous_path = Unix.getenv "PATH" in
          Fun.protect
            ~finally:(fun () -> Unix.putenv "PATH" previous_path)
            (fun () ->
              Unix.putenv "PATH" (shim ^ ":" ^ previous_path);
              match Git.index_modes root with
              | Ok _ -> failwith "a malformed index record was accepted"
              | Error error ->
                  check "a malformed index record names itself"
                    (Helpers.contains error "malformed index record")));
      check "the index returns when the shim is gone"
        (match Git.index_modes root with Ok _ -> true | Error _ -> false));
  print_endline "subject-digest-index-record: PASS"
