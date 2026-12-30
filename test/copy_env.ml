open Domain
open Helpers

let expect = Helpers.expect
let expect_ok = function Ok () -> () | Error error -> failwith error

(* The copy of a claim is a subject of its own: it carries the content of the
   tree, a home of its own and the cause of its own failures. A check that
   fails on the unchanged copy is not a refutation until the original subject
   fails too - §7 asks the original for the cause. *)

let probe_of_home env =
  let home = List.assoc "HOME" env in
  check "the copy carries a home of its own" (home <> Unix.getenv "HOME");
  check "the home of the copy exists" (Sys.file_exists home);
  check "the cache of the copy exists" (Sys.file_exists (List.assoc "XDG_CACHE_HOME" env));
  check "the data of the copy exists" (Sys.file_exists (List.assoc "XDG_DATA_HOME" env));
  let probe = Process.run ~env ~root:"." {|printf probe > "$HOME/probe.txt"|} in
  check "a check writes into its own home" (probe.code = 0)

(* The configuration of Nix is not the subject. A private home without the
   machine's nix.conf cannot run the same flake commands as the original, so
   the copy carries that one narrow file. *)
let () =
  Io.with_temp_dir (fun directory ->
      let fake_home = Filename.concat directory "fake-home" in
      Io.mkdir_p (Filename.concat fake_home ".config/nix");
      let config = Filename.concat fake_home ".config/nix/nix.conf" in
      let output = open_out config in
      output_string output "experimental-features = nix-command flakes\n";
      close_out output;
      (* The fixture pins XDG_CONFIG_HOME as well: a runner sets it, and the
         copy reads the configuration from XDG before it falls back to HOME,
         so a fixture that moves only HOME is not the machine it simulates. *)
      let original_home = Unix.getenv "HOME" in
      let original_xdg = Sys.getenv_opt "XDG_CONFIG_HOME" in
      let restore () =
        Unix.putenv "HOME" original_home;
        (match original_xdg with
         | Some value -> Unix.putenv "XDG_CONFIG_HOME" value
         | None -> Unix.putenv "XDG_CONFIG_HOME" "")
      in
      Fun.protect ~finally:restore (fun () ->
          Unix.putenv "HOME" fake_home;
          Unix.putenv "XDG_CONFIG_HOME" (Filename.concat fake_home ".config");
          with_repo (fun root ->
              expect_ok
                (Isolated_run.with_copy root (fun ~env _copy ->
                     let config_home = List.assoc "XDG_CONFIG_HOME" env in
                     let copy_config = Filename.concat config_home "nix/nix.conf" in
                     check "the copy carries the nix toolchain configuration"
                       (Sys.file_exists copy_config);
                     let input = open_in copy_config in
                     let line = input_line input in
                     close_in input;
                     check "the nix configuration is not invented"
                       (line = "experimental-features = nix-command flakes"))))))

let () =
  (* The home of the copy is private: a check writes there, not into the home
     of the user. *)
  with_repo (fun root ->
      write root "subject.txt" "expected\n";
      expect_ok
        (Isolated_run.with_copy root (fun ~env copy ->
             probe_of_home env;
             check "the probe is in the home of the copy"
               (Sys.file_exists (Filename.concat (List.assoc "HOME" env) "probe.txt"));
             check "the home of the user has no probe"
               (not (Sys.file_exists (Filename.concat (Unix.getenv "HOME") "probe.txt"))))));
  (* The environment a run passes reaches the process. *)
  with_repo (fun root ->
      let command = {|test "$MATHC_TEST_NAME" = copy|} in
      let result = Process.run ~env:[ "MATHC_TEST_NAME", "copy" ] ~root:root command in
      check "the process carries the environment it was given" (result.code = 0));
  (* A check that fails only in the copy is copy-failed: inconclusive, not a
     refutation. The original subject passes where it stands, so the cause is
     the copy - a file the copy does not carry, because git ignores it. *)
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the check runs where its file is\" .gitignore,subject.txt owner" 0;
      write root ".gitignore" "private.env\n";
      write root "subject.txt" "expected\n";
      write root "private.env" "present\n";
      expect root
        {|add needs-env "the check runs where its file is" .gitignore,subject.txt "the subject is not expected" fact --requirement "verifier:test -f private.env && grep -q expected subject.txt" --control "printf broken > subject.txt" --risk high|}
        0;
      expect root "run" 3;
      let map = run root "map" in
      check "a check that fails only in the copy is inconclusive" (contains map.stdout "inconclusive");
      check "the map names copy-failed" (contains map.stdout "copy failed");
      check "a copy-failed claim is not refuted" (not (contains map.stdout "refuted")));
  (* A subject that fails where it stands is refuted: the copy is faithful,
     and the original answers with the same refusal. *)
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      write root "subject.txt" "broken\n";
      expect root
        {|add honest "the subject is expected" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --risk low|}
        0;
      expect root "run" 1;
      check "a subject that fails where it stands is refuted" (contains (run root "map").stdout "refuted"));
  (* The evaluation cache of the runner travels into the private cache of the
     copy as copies, not links: a warm evaluation instead of a cold one, and
     the writes of the copy stay its own. A source the copy cannot read costs
     the cold path, not the copy. *)
  Io.with_temp_dir (fun directory ->
      let fake_home = Filename.concat directory "fake-home" in
      let cache = Filename.concat fake_home ".cache/nix" in
      let eval = Filename.concat cache "eval-cache-v6" in
      Io.mkdir_p eval;
      let entry = Filename.concat eval "0123abcd.sqlite" in
      Out_channel.with_open_bin entry (fun channel -> output_string channel "cache-entry-bytes");
      Out_channel.with_open_bin
        (Filename.concat cache "fetcher-cache-v4.sqlite")
        (fun channel -> output_string channel "fetcher-bytes");
      let unreadable = Filename.concat cache "eval-cache-v9" in
      Io.mkdir_p unreadable;
      Out_channel.with_open_bin (Filename.concat unreadable "x.sqlite") (fun channel ->
          output_string channel "unreadable-entry");
      Unix.chmod unreadable 0o000;
      let original_home = Unix.getenv "HOME" in
      let original_xdg = Sys.getenv_opt "XDG_CACHE_HOME" in
      let restore () =
        Unix.putenv "HOME" original_home;
        (match original_xdg with
         | Some value -> Unix.putenv "XDG_CACHE_HOME" value
         | None -> Unix.putenv "XDG_CACHE_HOME" "")
      in
      let unlock () =
        restore ();
        (* The fixture unlocks what it locked before anything walks the tree:
           a directory left at 000 breaks the removal of the sandbox itself,
           and that error is not a finding. *)
        try Unix.chmod unreadable 0o755 with _ -> ()
      in
      Fun.protect ~finally:unlock (fun () ->
          Unix.putenv "HOME" fake_home;
          Unix.putenv "XDG_CACHE_HOME" (Filename.concat fake_home ".cache");
          with_repo (fun root ->
              expect_ok
                (Isolated_run.with_copy root (fun ~env _copy ->
                     let copy_cache = List.assoc "XDG_CACHE_HOME" env in
                     let copied =
                       Filename.concat (Filename.concat copy_cache "eval-cache-v6") "0123abcd.sqlite"
                     in
                     check "the evaluation cache travels into the copy" (Sys.file_exists copied);
                     let source_stat = Unix.stat entry in
                     let copy_stat = Unix.stat copied in
                     check "the seeded cache is a copy, not a link"
                       (source_stat.Unix.st_dev <> copy_stat.Unix.st_dev
                        || source_stat.Unix.st_ino <> copy_stat.Unix.st_ino);
                     Out_channel.with_open_bin copied (fun channel -> output_string channel "appended");
                     check "the writes of the copy stay in the copy"
                       ((Unix.stat entry).Unix.st_size = source_stat.Unix.st_size);
                     check "a source the copy cannot read costs the cold path"
                       (let outside = Filename.concat copy_cache "eval-cache-v9" in
                        not (Sys.file_exists (Filename.concat outside "x.sqlite")));
                     (()))))));
  print_endline "copy-env: PASS"

(* The dune cache of the runner travels into the private cache of the copy
   when the project opts in (MATHC_DUNE_CACHE=1): a copy, not a link, and the
   copy enables its own dune cache. *)
let () =
  Io.with_temp_dir (fun directory ->
      let fake_home = Filename.concat directory "fake-home" in
      let dune_cache = Filename.concat fake_home ".cache/dune" in
      Io.mkdir_p dune_cache;
      let marker = Filename.concat dune_cache "marker" in
      Out_channel.with_open_bin marker (fun channel -> output_string channel "dune-cache-bytes");
      let original_home = Unix.getenv "HOME" in
      let original_xdg = Sys.getenv_opt "XDG_CACHE_HOME" in
      let original_opt = Sys.getenv_opt "MATHC_DUNE_CACHE" in
      let restore () =
        Unix.putenv "HOME" original_home;
        (match original_xdg with
         | Some value -> Unix.putenv "XDG_CACHE_HOME" value
         | None -> Unix.putenv "XDG_CACHE_HOME" "");
        (match original_opt with
         | Some value -> Unix.putenv "MATHC_DUNE_CACHE" value
         | None -> Unix.putenv "MATHC_DUNE_CACHE" "")
      in
      Fun.protect ~finally:restore (fun () ->
          Unix.putenv "HOME" fake_home;
          Unix.putenv "XDG_CACHE_HOME" (Filename.concat fake_home ".cache");
          Unix.putenv "MATHC_DUNE_CACHE" "1";
          with_repo (fun root ->
              expect_ok
                (Isolated_run.with_copy root (fun ~env _copy ->
                     let copy_cache = List.assoc "XDG_CACHE_HOME" env in
                     let copied = Filename.concat (Filename.concat copy_cache "dune") "marker" in
                     check "the dune cache travels into the copy" (Sys.file_exists copied);
                     let source_stat = Unix.stat marker in
                     let copy_stat = Unix.stat copied in
                     check "the dune seed is a copy, not a link"
                       (source_stat.Unix.st_dev <> copy_stat.Unix.st_dev
                        || source_stat.Unix.st_ino <> copy_stat.Unix.st_ino);
                     check "the copy enables the dune cache"
                       (List.assoc "DUNE_CACHE" env = "enabled")))));
      print_endline "dune-cache: PASS")
