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
