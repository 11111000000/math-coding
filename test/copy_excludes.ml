open Helpers

(* The project may exclude heavy paths from its copies: the copy carries its
   subject and never the excluded weight, a scope that names an excluded
   path is refused with its name, and the codec refuses an entry that is not
   a relative project path. *)

let declare_excludes root excludes =
  let path = Filename.concat root "spec.json" in
  match Yojson.Safe.from_string (Io.read_file path) with
  | `Assoc fields ->
      let without = List.filter (fun (name, _) -> name <> "copy_excludes") fields in
      let value =
        match excludes with
        | Some excludes ->
            [ "copy_excludes", `List (List.map (fun entry -> `String entry) excludes) ]
        | None -> []
      in
      Io.write_atomic path (Yojson.Safe.pretty_to_string (`Assoc (value @ without)) ^ "\n")
  | _ -> failwith "the fixture spec is not an object"

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "the copy carries its subject, not the excluded weight" clean.txt owner|} 0;
      write root "clean.txt" "expected\n";
      write root "heavy/big.bin" "heavy bytes\n";
      ignore (Process.run ~root "git add clean.txt heavy/big.bin");
      declare_excludes root (Some [ "heavy/" ]);
      expect root
        {|add carries "the copy carries its subject and not the excluded weight" clean.txt "the copy misses the subject or carries the excluded weight" fact --requirement "verifier:grep -q expected clean.txt && test ! -e heavy/big.bin" --control "printf broken > clean.txt" --risk high|}
        0;
      expect root "run" 0);
  print_endline "copy-excludes-absence: PASS"

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "the scope may not name excluded paths" heavy/big.bin owner|} 0;
      write root "heavy/big.bin" "heavy bytes\n";
      ignore (Process.run ~root "git add heavy/big.bin");
      declare_excludes root (Some [ "heavy/" ]);
      expect root
        {|add interlocked "the scope may not name excluded paths" heavy/big.bin "the claim hides behind an exclusion instead of its subject" fact --requirement "verifier:grep -q heavy heavy/big.bin" --control "printf broken > heavy/big.bin" --risk high|}
        0;
      let result = run root "run" in
      expect root "run" 3;
      check "the refusal names the excluded path"
        (contains result.stdout "the copy excludes heavy/big.bin the scope names"));
  print_endline "copy-excludes-interlock: PASS"

let () =
  with_repo (fun root ->
      expect root "init" 0;
      declare_excludes root (Some [ "/etc/passwd" ]);
      let map = run root "map" in
      check "an absolute exclusion is refused" (map.code <> 0);
      check "the refusal names the rule" (contains map.stderr "relative project paths"));
  print_endline "copy-excludes-invalid: PASS"

(* The exclusion is a checkout rule, not merely cleanup after a full
   checkout. The git shim observes the working tree immediately after the
   real checkout: if the excluded road was ever written, the marker names
   that failure even though the final callback would not see it. *)
let () =
  with_repo (fun root ->
      write root "clean.txt" "expected\n";
      write root "heavy/secret" "heavy bytes\n";
      write root "heavy/other" "other bytes\n";
      ignore
        (Process.run ~root
           "git add clean.txt heavy/secret heavy/other && git -c user.email=test@local -c user.name=test commit -qm subject");
      let marker = Filename.concat root "heavy-was-checked-out" in
      let wrapper = Filename.concat root "git-sparse-shim" in
      let git =
        match Process.run ~root "command -v git" with
        | result when result.code = 0 -> String.trim result.stdout
        | _ -> failwith "git is unavailable"
      in
      let output = open_out_bin wrapper in
      output_string output
        (Printf.sprintf
          {|#!/bin/sh
real=%s
if [ "$1" = checkout ]; then
  "$real" "$@"
  status=$?
  if [ -e heavy/secret ]; then printf seen > %s; fi
  exit $status
fi
exec "$real" "$@"
|}
           (Filename.quote git) (Filename.quote marker));
      close_out output;
      Unix.chmod wrapper 0o755;
      let previous_path = Unix.getenv "PATH" in
      let restore () =
        Unix.putenv "PATH" previous_path;
      in
      Fun.protect ~finally:restore (fun () ->
          Unix.putenv "PATH" (wrapper ^ ":" ^ previous_path);
          match
            Isolated_run.with_copy ~copy_excludes:[ "heavy/secret" ] root (fun ~env:_ copy ->
                check "the excluded road is absent, negated, sibling present and clean present"
                  ((not (Sys.file_exists (Filename.concat copy "heavy/secret")))
                  && contains
                       (Io.read_file (Filename.concat copy ".git/info/sparse-checkout"))
                       "!"
                  && contains
                       (Io.read_file (Filename.concat copy ".git/info/sparse-checkout"))
                       "heavy"
                  && Sys.file_exists (Filename.concat copy "heavy/other")
                  && Sys.file_exists (Filename.concat copy "clean.txt")))
          with
          | Ok () ->
              check "checkout never wrote the excluded path" (not (Sys.file_exists marker))
          | Error error -> failwith error));
  print_endline "copy-excludes-checkout-skip: PASS"

(* The verb replaces hidden JSON edits: paths are validated, add/remove are
   exact, clear removes the optional field, and every change names a reason. *)
let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "the exclusion is a declared gate decision" subject.txt owner|} 0;
      expect root "copy-excludes add heavy/,other --reason 'the build weight is not the subject'" 0;
      let read_excludes () =
        match Spec.parse_string (Io.read_file (Filename.concat root "spec.json")) with
        | Ok spec -> spec.copy_excludes
        | Error error -> failwith error
      in
      check "the verb adds the declared paths"
        (read_excludes () = Some [ "heavy/"; "other" ]);
      expect root "copy-excludes add heavy/ --reason 'a duplicate is not a change'" 2;
      expect root "copy-excludes remove other --reason 'the weight returned to the copy'" 0;
      check "the verb removes one declared path" (read_excludes () = Some [ "heavy/" ]);
      expect root "copy-excludes replace other --reason 'the exclusion boundary moves'" 0;
      check "the verb replaces the whole list" (read_excludes () = Some [ "other" ]);
      expect root "copy-excludes clear --reason 'no path is heavy today'" 0;
      check "clear removes the optional field" (read_excludes () = None);
      expect root "copy-excludes add /etc/passwd --reason 'an absolute road is invalid'" 2;
      expect root "copy-excludes add heavy/ --reason ''" 2);
  print_endline "copy-excludes-verb: PASS"
