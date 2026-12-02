let with_copy root f =
  let ( let* ) result next = match result with Ok value -> next value | Error error -> Error error in
  try
    Io.with_temp_dir (fun directory ->
        let checkout = Filename.concat directory "checkout" in
        Unix.mkdir checkout 0o700;
        let* () =
          match Git.head_commit root with
          | Some _ ->
              (* The clone of the tree borrows the objects of the tree instead of
                 copying them. A copy of a hundred megabytes of history took
                 1.8 s, and the battery of the project makes a copy for every
                 claim: the objects were the price of the gate, not the price
                 of the isolation. Git lends the objects as links, never writes
                 into an object that exists and never prunes an object that is
                 lent, so the copy keeps the whole history, the objects it adds
                 are its own, and the tree keeps its own store. A filesystem
                 that cannot lend a link falls back to a copy of its own: the
                 copy is then slower, never different. *)
              let clone = Process.run ~timeout:60.0 ~root
                (Printf.sprintf "git clone --local --no-checkout %s %s"
                   (Filename.quote root) (Filename.quote checkout)) in
              if clone.code <> 0 then Error ("cannot clone the control tree: " ^ clone.stderr)
              else
                let checkout_result = Process.run ~timeout:30.0 ~root:checkout "git checkout --detach HEAD" in
                if checkout_result.code <> 0 then Error ("cannot check out the control tree: " ^ checkout_result.stderr)
                else Ok ()
          | None ->
              let initialized = Process.run ~timeout:10.0 ~root:checkout "git init -q" in
              if initialized.code <> 0 then Error ("cannot initialize the control tree: " ^ initialized.stderr)
              else Ok ()
        in
        let* files = Git.repository_files root in
        let* previous_files = Git.repository_files checkout in
        List.iter
          (fun file ->
            if not (List.mem file files) then Sys.remove (Filename.concat checkout file))
          previous_files;
        List.iter
          (fun file ->
            let destination = Filename.concat checkout file in
            Io.mkdir_p (Filename.dirname destination);
            Io.copy_file (Filename.concat root file) destination)
          files;
        (* The copy carries the mode the repository declares. A checkout and
           a merge write the files with the mode of the index, and the digest
           of the subject is read from the index: the copy and the tree must
           describe one subject, or the check of a claim observes something
           else than the map names. *)
        (* And it can only carry them when the repository says what the modes
           are: a read that fails ends the copy, because a check on a copy
           whose subject cannot be described observes nothing. *)
        let* () =
          match Git.index_modes root with
          | Ok modes ->
              List.iter
                (fun file ->
                  match List.assoc_opt file modes with
                  | Some mode ->
                      let path = Filename.concat checkout file in
                      if Sys.file_exists path then
                        (try Unix.chmod path (if mode = "100755" then 0o755 else 0o644) with _ -> ())
                  | None -> ())
                files;
              Ok ()
          | Error error -> Error ("cannot read the modes of the index: " ^ error)
        in
        (* The evidence trail travels with the copy. A check that reads the
           journal of the run reads the same records it would have read in
           the tree, because the journal is where the run writes what it has
           proven so far. The trail is the state of the run, not the content
           of the tree: it is ignored by git, it never enters a digest, and
           what the check writes into its own copy dies with the copy. *)
        let source_math = Filename.concat root ".math" in
        if Sys.file_exists source_math then
          Io.copy_tree source_math (Filename.concat checkout ".math");
        let staged = Process.run ~timeout:30.0 ~root:checkout "git add -A -- ." in
        if staged.code <> 0 then Error ("cannot snapshot the control tree: " ^ staged.stderr)
        else Ok (f checkout))
  with exn -> Error (Printexc.to_string exn)
