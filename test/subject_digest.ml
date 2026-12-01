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
        match Isolated_run.with_copy root (fun copy -> digest_of copy) with
        | Ok digest -> digest
        | Error error -> failwith error
      in
      check "the tree and its copy describe one subject" (copied = digest_of root));
  print_endline "subject-digest: PASS"
