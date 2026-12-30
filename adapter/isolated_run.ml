let with_copy ?(copy_excludes = []) ?(scope = []) ?(scope_subject = None) ?(subject = None) ?(artifact = None) root f =
  let excluded file =
    List.exists
      (fun prefix ->
        prefix = file
        || (String.length file > String.length prefix
            && String.sub file 0 (String.length prefix) = prefix
            && prefix.[String.length prefix - 1] = '/')
        || (String.length prefix > 0
            && String.length file > String.length prefix
            && file.[String.length prefix] = '/'
            && String.sub file 0 (String.length prefix) = prefix))
      copy_excludes
  in
  let ( let* ) result next = match result with Ok value -> next value | Error error -> Error error in
  try
    Io.with_temp_dir (fun directory ->
        let checkout = Filename.concat directory "checkout" in
        Unix.mkdir checkout 0o700;
        (* The copy has a home of its own. A check that writes into the home
           of the user - a build that fills a cache, an installer that touches
           a dot-directory - paid for the whole run and gave the claim no
           verdict: the copy shares the subject of the tree, not the home of
           the user. The home is private to this copy and dies with it. *)
        let home = Filename.concat directory "home" in
        let under name = Filename.concat home name in
        Io.mkdir_p (under ".cache");
        Io.mkdir_p (under ".config");
        Io.mkdir_p (under ".local/share");
        Io.mkdir_p (under ".local/state");
        (* The identity of git travels. A check that commits inside the copy
           must see the identity the tree sees, or the copy is a different
           author. A missing config is a missing identity, and the check says
           so itself - the copy does not invent one. *)
        (* The user configuration of Nix is a fact of the machine's toolchain,
           not the subject: without it the copy cannot call the same flakes the
           original calls. Copy that one file, while writes into the private
           home remain private. *)
        let nix_config_source () =
          let exists path = path <> "" && Sys.file_exists path in
          match Sys.getenv_opt "XDG_CONFIG_HOME" with
          | Some directory ->
              let path = Filename.concat directory "nix/nix.conf" in
              if exists path then Some path else None
          | None ->
              let home = Option.value ~default:"" (Sys.getenv_opt "HOME") in
              let path = Filename.concat home ".config/nix/nix.conf" in
              if exists path then Some path else None
        in
        let user_home = Option.value ~default:"" (Sys.getenv_opt "HOME") in
        if user_home <> "" then (
          let global = Filename.concat user_home ".gitconfig" in
          if Sys.file_exists global then Io.copy_file global (under ".gitconfig");
          let config_git = Filename.concat user_home ".config/git/config" in
          if Sys.file_exists config_git then (
            Io.mkdir_p (under ".config/git");
            Io.copy_file config_git (under ".config/git/config")));
        (match nix_config_source () with
         | Some source ->
             Io.mkdir_p (under ".config/nix");
             Io.copy_file source (under ".config/nix/nix.conf")
         | None -> ());
        (* The evaluation cache of nix is the price of every copy: the copy
           owns its HOME, its cache starts cold, and a cold evaluation of the
           same flake costs tens of seconds for every claim whose environment
           is `nix develop` - measured on 2026-12-24: 40-66 s cold against
           2.8 s with the cache carried over. The runner's nix cache travels
           into the private cache of the copy as copies, never links: the
           writes of the copy stay its own, a torn file costs the cold path,
           and a runner without a cache costs nothing. *)
        let nix_cache_source () =
          let cache =
            match Sys.getenv_opt "XDG_CACHE_HOME" with
            | Some directory when directory <> "" -> directory
            | _ ->
                Filename.concat
                  (Option.value ~default:"" (Sys.getenv_opt "HOME"))
                  ".cache"
          in
          let nix = Filename.concat cache "nix" in
          if Sys.file_exists nix then Some nix else None
        in
        let seed_nix_cache ~source target =
          Io.mkdir_p target;
          let prefix = "eval-cache-v" in
          Sys.readdir source
          |> Array.to_list
          |> List.iter
               (fun name ->
                 if
                   String.length name > String.length prefix
                   && String.sub name 0 (String.length prefix) = prefix
                 then
                   try
                     Io.copy_tree
                       (Filename.concat source name)
                       (Filename.concat target name)
                   with _ -> ());
          (* The write-ahead files of a live database are not copied: the
             database alone carries the entries, and a torn tail costs
             nothing. *)
          let database = Filename.concat source "fetcher-cache-v4.sqlite" in
          if Sys.file_exists database then
            try
              Io.copy_file database
                (Filename.concat target "fetcher-cache-v4.sqlite")
            with _ -> ()
        in
        (match nix_cache_source () with
         | Some source -> seed_nix_cache ~source (under ".cache")
         | None -> ());
        (* The dune cache of the runner travels into the private cache of the
           copy when the project opts in (MATHC_DUNE_CACHE=1): a copy, not a
           link - the copy writes its own entries, and a wrong artifact cannot
           match a different input (ADR 2026-12-29-resolve-environment-once). *)
        let dune_cache_opt_in () =
          match Sys.getenv_opt "MATHC_DUNE_CACHE" with
          | Some value -> (
              match String.trim value with
              | "1" | "true" | "shared" | "enabled" -> true
              | _ -> false)
          | None -> false
        in
        let dune_cache_source () =
          let cache =
            match Sys.getenv_opt "XDG_CACHE_HOME" with
            | Some directory when directory <> "" -> directory
            | _ ->
                Filename.concat
                  (Option.value ~default:"" (Sys.getenv_opt "HOME"))
                  ".cache"
          in
          let dune = Filename.concat cache "dune" in
          if Sys.file_exists dune then Some dune else None
        in
        let dune_cache =
          if dune_cache_opt_in () then (
            (match dune_cache_source () with
             | Some source -> (try Io.copy_tree source (under ".cache/dune") with _ -> ())
             | None -> ());
            true)
          else false
        in
        let copy_env =
          [ "HOME", home;
            "XDG_CACHE_HOME", under ".cache";
            "XDG_CONFIG_HOME", under ".config";
            "XDG_DATA_HOME", under ".local/share";
            "XDG_STATE_HOME", under ".local/state" ]
          @ if dune_cache then [ "DUNE_CACHE", "enabled" ] else []
        in
        let* has_head =
          match Git.head_commit root with
          | Some _ ->
              (* The clone of the tree borrows the objects of the tree instead of
                 copying them. A copy of a hundred megabytes of history took
                 1.8 s, and the battery of the project makes a copy for every
                 claim: the objects were the price of the gate, not the price
                 of the isolation. Git lends the objects as links, never writes
                 into an object that exists and never prunes an object that is
                 lent, so the copy keeps the whole history, the objects it adds
                 are its own, and the tree keeps its own store.

                 A filesystem that cannot lend a link does not get the copy
                 it was promised: git dies on EXDEV instead of falling back
                 (the field met that filesystem on 2026-12-23, where every
                 claim of a worktree answered infrastructure-error). The
                 failed linked clone is swept away and tried once more with
                 --no-hardlinks: git then copies the objects it cannot lend.
                 The second clone is slower, never different. *)
              let clone = Process.run ~timeout:60.0 ~root
                (Printf.sprintf "git clone --local --no-checkout %s %s"
                   (Filename.quote root) (Filename.quote checkout)) in
              let* cloned =
                if clone.code = 0 then Ok clone
                else (
                  Io.remove_tree checkout;
                  Unix.mkdir checkout 0o700;
                  let fallback =
                    Process.run ~timeout:300.0 ~root
                      (Printf.sprintf
                         "git clone --local --no-hardlinks --no-checkout %s %s"
                         (Filename.quote root) (Filename.quote checkout))
                  in
                  if fallback.code = 0 then Ok fallback
                  else
                    Error
                      (Printf.sprintf
                        "cannot clone the control tree: %s (a linked clone failed first: %s)"
                        fallback.stderr clone.stderr))
              in
              (* copy_excludes is a checkout rule, not only a sweep rule. The
                 non-cone patterns include every top-level road and negate the
                 declared paths before the first working-tree byte is written.
                 A full checkout would make the sweep pay the excluded price
                 even though the final copy no longer carries it. *)
              let* () =
                if copy_excludes = [] then Ok ()
                else (
                  let patterns =
                    "/*\n"
                    ^ String.concat ""
                        (List.map
                           (fun prefix ->
                             "!"
                             ^ (if String.contains prefix '/' then prefix else prefix ^ "/")
                             ^ "\n")
                           copy_excludes)
                  in
                  Io.mkdir_p (Filename.concat checkout ".git/info");
                  Io.write_atomic
                    (Filename.concat checkout ".git/info/sparse-checkout")
                    patterns;
                  let config =
                    Process.run ~timeout:10.0 ~root:checkout
                      "git config core.sparseCheckout true && git config core.sparseCheckoutCone false"
                  in
                  if config.code = 0 then Ok ()
                  else Error ("cannot configure the sparse control tree: " ^ config.stderr))
              in
              let checkout_result = Process.run ~timeout:30.0 ~root:checkout "git checkout --detach HEAD" in
                  if checkout_result.code <> 0 then Error ("cannot check out the control tree: " ^ checkout_result.stderr)
                  else Ok true
          | None ->
              let initialized = Process.run ~timeout:10.0 ~root:checkout "git init -q" in
              if initialized.code <> 0 then Error ("cannot initialize the control tree: " ^ initialized.stderr)
              else Ok false
        in
        let* files = Git.repository_files root in
        let* previous_files = Git.repository_files checkout in
        (* The checkout of HEAD wrote even what the project excludes: the
           sweep takes those paths out of the copy before anything observes
           them. The copy never carries them - a check that reads one fails
           on the copy, and the original answers copy-failed, honestly. *)
        List.iter
          (fun prefix ->
            let path = Filename.concat checkout prefix in
            if Sys.file_exists path then Io.remove_tree path)
          copy_excludes;
        List.iter
          (fun file ->
            if not (List.mem file files) then Sys.remove (Filename.concat checkout file))
          previous_files;
        (* The checkout of HEAD has already written every clean tracked file;
           the copy materializes only what stands between the tree and that
           commit. Rewriting 200 MB of a clean file cost 194 ms on this host
           (2026-12-23), and the yeah-mobile tree carries 2.9 GB of clean
           tracked artifacts: the copy paid for every byte of them twice. A
           tree without a commit has nothing checked out, so every file of
           the tree is materialized the way it always was. A read that fails
           ends the copy: the set of files the checkout carries is a fact of
           the subject, not a guess the tool may widen silently. *)
        let* materialized =
          if has_head then Git.materialization_set root else Ok files
        in
        List.iter
          (fun file ->
            if not (excluded file) then (
              let destination = Filename.concat checkout file in
              Io.mkdir_p (Filename.dirname destination);
              Io.copy_file (Filename.concat root file) destination))
          materialized;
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
        (* The artifact is mounted after the snapshot of the repository, so the
           declared external bytes cannot turn into a new repository file. The
           road is private to the copy, and the control that breaks it leaves
           the original untouched. *)
        let artifact_env =
          match artifact with
          | None -> Ok []
          | Some artifact ->
              let mount = Filename.concat checkout ".mathc/claim-artifact" in
              Io.mkdir_p (Filename.dirname mount);
              match Artifact.copy artifact mount with
              | Ok () -> Ok [ ("MATHC_ARTIFACT", mount) ]
              | Error error -> Error error
        in
        let* artifact_env = artifact_env in
        let* () =
          if staged.code <> 0 then Error ("cannot snapshot the control tree: " ^ staged.stderr)
          else (
            (* A copy that is about to carry a check describes the subject, or
               it describes nothing. A sweep of a dead run, a full disk or a
               filesystem that lost a write can leave the checkout shorter
               than the tree, and a check on that copy would bind its
               observation to the digest of a subject it never saw. The size
               of every repository file is read back, and the digest of the
               scope the evidence binds to is read back with it; a copy that
               disagrees is refused before the check starts - an
               infrastructure error, never an observation of the claim. *)
            let size_error file =
              let source = Filename.concat root file in
              let destination = Filename.concat checkout file in
              match Unix.stat source, Unix.stat destination with
              | exception Unix.Unix_error (error, _, _) ->
                  Some
                    (Printf.sprintf "cannot read the copy: %s: %s" file
                       (Unix.error_message error))
              | source_stat, destination_stat ->
                  if source_stat.Unix.st_size <> destination_stat.Unix.st_size then
                    Some
                      (Printf.sprintf
                         "the copy truncated %s: the tree carries %d bytes, the copy carries %d"
                         file source_stat.Unix.st_size destination_stat.Unix.st_size)
                  else None
            in
            let errors =
              List.rev
                (List.fold_left
                   (fun acc file ->
                     match size_error file with Some error -> error :: acc | None -> acc)
                   [] (List.filter (fun file -> not (excluded file)) files))
            in
            match errors with
            | error :: more -> Error (String.concat "; " (error :: more))
            | [] -> (
                let scope_check =
                  match scope_subject, scope with
                  | Some expected, _ :: _ -> (
                    match Git.digest_of_scope ~files checkout ~scope with
                      | Some digest when digest = expected -> Ok ()
                    | Some digest ->
                        Error
                          (Printf.sprintf
                             "the copy describes another subject: the tree says %s, the copy says %s"
                             expected digest)
                    | None -> Error "the copy cannot describe the subject of the claim")
                  | Some _, [] | None, _ -> Ok ()
                in
                let* () = scope_check in
                let artifact_actual =
                  match artifact with
                  | None -> None
                  | Some artifact -> Some artifact.digest
                in
                let actual =
                  match Git.digest_of_scope ~files checkout ~scope with
                  | digest -> Artifact.composite digest artifact_actual
                in
                match subject with
                | Some expected when actual <> Some expected ->
                    Error
                      (Printf.sprintf
                         "the copy describes another subject: the tree says %s, the copy says %s"
                         expected
                         (Option.value ~default:"absent" actual))
                | _ -> Ok ())
          )
        in
        Ok (f ~env:(copy_env @ artifact_env) checkout))
  with exn -> Error (Printexc.to_string exn)
