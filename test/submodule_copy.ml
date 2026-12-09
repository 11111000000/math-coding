open Helpers

let expect = Helpers.expect

(* The fixture is the shape of the repository the owner reported on
   2026-12-09: one file, one submodule. The submodule lives beside the
   repository, the way `git submodule add ../sub vendor` puts it. *)
let with_submodule_repo f =
  Io.with_temp_dir (fun base ->
      let sub = Filename.concat base "sub" in
      let root = Filename.concat base "main" in
      Io.mkdir_p sub;
      Io.mkdir_p root;
      ignore (Process.run ~timeout:30.0 ~root:base "git init -q sub");
      write sub "a" "a\n";
      ignore (Process.run ~timeout:30.0 ~root:sub "git add a");
      ignore
        (Process.run ~timeout:30.0 ~root:sub
           "git -c user.name=t -c user.email=t@t commit -qm i");
      ignore (Process.run ~timeout:30.0 ~root:base "git init -q main");
      write root "f.txt" "hi\n";
      ignore
        (Process.run ~timeout:30.0 ~root:root
           "git -c protocol.file.allow=always submodule add ../sub vendor");
      ignore (Process.run ~timeout:30.0 ~root:root "git add .");
      ignore
        (Process.run ~timeout:30.0 ~root:root
           "git -c user.name=t -c user.email=t@t commit -qm i");
      f root sub)

(* The files of the repository are its regular files. `git ls-files` names
   every entry of the index, and a submodule is an entry of it too: the
   checkout leaves a directory at the path of the gitlink, and the copy that
   treated that entry as a file opened the directory with `open_out_bin` and
   died with Sys_error "Is a directory" -- every claim of the repository
   ended infrastructure-error. *)
let () =
  with_submodule_repo (fun root _sub ->
      match Git.repository_files root with
      | Ok files ->
          check "the file of the repository is listed" (List.mem "f.txt" files);
          check "the gitlink of the submodule is not a file of the repository"
            (not (List.mem "vendor" files))
      | Error error -> failwith error)

(* The copy carries the tree and not the crash. The same walk serves the
   list of the checkout, so the gitlink is neither copied nor removed, and
   the copy keeps the directory that git itself made at the submodule
   path. *)
let () =
  with_submodule_repo (fun root _sub ->
      match Isolated_run.with_copy root (fun ~env:_ copy ->
                check "the copy carries the file of the repository"
                  (Sys.file_exists (Filename.concat copy "f.txt"));
                check "the copy keeps the directory of the submodule"
                  (Sys.is_directory (Filename.concat copy "vendor")))
      with
      | Ok () -> ()
      | Error error ->
          failwith ("the copy of a repository with a submodule failed: " ^ error))

(* The scenario of the owner, whole: the claims of a repository with a
   submodule run and answer green, and none of them ends
   infrastructure-error. *)
let () =
  with_submodule_repo (fun root _sub ->
      expect root "init" 0;
      expect root {|goal t f.txt o|} 0;
      expect root
        {|add c f f.txt x fact --requirement "verifier:grep -q hi f.txt" --control "sed -i s/hi/no/ f.txt"|}
        0;
      expect root "run" 0)

let () = print_endline "submodule-copy: PASS"
