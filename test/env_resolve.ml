open Domain
open Helpers

(* ADR 2026-12-29-resolve-environment-once: with MATHC_ENV_RESOLVE=once the
   environment prefix is resolved once per run into a sourceable profile and
   every copy command sources it instead of re-invoking the prefix; a control
   that mutates flake.lock forces the plain prefix for the post-control check.
   The fake nix is the toolchain: print-dev-env exports MATHC_PROBE, develop
   runs its command without the probe. *)

let () =
  Io.with_temp_dir (fun directory ->
      let bin = Filename.concat directory "bin" in
      Io.mkdir_p bin;
      let log = Filename.concat directory "nix.log" in
      let fake_nix = Filename.concat bin "nix" in
      Io.write_atomic fake_nix
        (String.concat "\n"
           [ "#!/bin/sh";
             "case \"$1\" in";
             "  print-dev-env)";
             "    echo print-dev-env >> \"$MATHC_FAKE_LOG\"";
             "    echo 'export MATHC_PROBE=inside'";
             "    ;;";
             "  develop)";
             "    echo develop >> \"$MATHC_FAKE_LOG\"";
             "    shift";
             "    [ \"$1\" = \"-c\" ] && shift";
             "    exec \"$@\"";
             "    ;;";
             "  *) echo \"unexpected nix call: $*\" >&2; exit 127 ;;";
             "esac";
             "" ]);
      Unix.chmod fake_nix 0o755;
      let old_path = Unix.getenv "PATH" in
      let old_resolve = Sys.getenv_opt "MATHC_ENV_RESOLVE" in
      let old_log = Sys.getenv_opt "MATHC_FAKE_LOG" in
      let restore () =
        Unix.putenv "PATH" old_path;
        (match old_resolve with
         | Some value -> Unix.putenv "MATHC_ENV_RESOLVE" value
         | None -> Unix.putenv "MATHC_ENV_RESOLVE" "");
        (match old_log with
         | Some value -> Unix.putenv "MATHC_FAKE_LOG" value
         | None -> Unix.putenv "MATHC_FAKE_LOG" "")
      in
      Fun.protect ~finally:restore (fun () ->
          Unix.putenv "PATH" (bin ^ ":" ^ old_path);
          Unix.putenv "MATHC_FAKE_LOG" log;
          let build root =
            expect root "init" 0;
            expect root "goal \"the environment is resolved once\" subject.txt,flake-subject.txt owner" 0;
            write root "subject.txt" "expected\n";
            write root "flake-subject.txt" "expected\n";
            write root "flake.nix" "flake\n";
            write root "flake.lock" "locked\n";
            let probe =
              { claim with
                id = "probe";
                text = "the probe sees the resolved environment";
                scope = [ "subject.txt" ];
                requirements =
                  [ Verifier "test \"$MATHC_PROBE\" = inside && grep -q expected subject.txt" ];
                control = Some "printf broken > subject.txt" }
            in
            let flake_control =
              { claim with
                id = "flake-control";
                text = "a control that mutates the flake is observed";
                scope = [ "flake-subject.txt" ];
                requirements =
                  [ Verifier "test \"$MATHC_PROBE\" = inside && grep -q expected flake-subject.txt" ];
                control = Some "printf '# mutated\n' >> flake.lock" }
            in
            let spec =
              { goal =
                  Some
                    { text = "the environment is resolved once"; scope = [ "subject.txt"; "flake-subject.txt" ];
                      by = "owner"; at = 1; reason = None };
                claims = [ probe; flake_control ];
                environment = Some "nix develop -c";
                claim_budget = None;
                copy_excludes = None }
            in
            write root "spec.json" (Yojson.Safe.pretty_to_string (Spec.to_json spec))
          in
          (* Opt-in: one print-dev-env for the run; the probe holds through the
             profile; the flake-mutating control bypasses the profile. *)
          with_repo (fun root ->
              build root;
              Unix.putenv "MATHC_ENV_RESOLVE" "once";
              let result = run root "run --full" in
              let map = run root "map" in
              let log_text = Io.read_file log in
              check "the probe holds through the resolved profile"
                (contains map.stdout "probe" && contains map.stdout "holds (current)");
              check "the flake-mutating control is inconclusive, not proven"
                (result.code = 3 && contains map.stdout "inconclusive");
              check "the environment is resolved once for the whole run"
                (List.length (String.split_on_char '\n' log_text
                              |> List.filter (fun line -> line = "print-dev-env")) = 1);
              check "a control that mutates flake.lock forces the plain prefix"
                (List.exists (fun line -> line = "develop")
                   (String.split_on_char '\n' log_text));
          );
          with_repo (fun root ->
              Out_channel.with_open_bin log (fun _ -> ());
              build root;
              Unix.putenv "MATHC_ENV_RESOLVE" "";
              let result = run root "run --full" in
              let log_text = Io.read_file log in
              check "without the opt-in no profile is resolved"
                (not (List.exists (fun line -> line = "print-dev-env")
                        (String.split_on_char '\n' log_text)));
              check "without the profile the prefix runs every command"
                (result.code = 1
                 && List.exists (fun line -> line = "develop")
                      (String.split_on_char '\n' log_text))));
      print_endline "env-resolve: PASS")
