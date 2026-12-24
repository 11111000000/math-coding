open Helpers

(* The specification names its environment through a verb. The run honours
   it for every claim that does not name its own, the claim that names its
   own keeps it, and the verb refuses an empty value, a line break and a
   replacement without a reason. *)

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "the environment reaches the check" subject.txt owner|} 0;
      write root "subject.txt" "expected\n";
      expect root
        {|add inherits "the check reads the environment of the specification" subject.txt "the check does not see the environment" fact --requirement "verifier:grep -q expected subject.txt && test \"\$MATHC_TEST_ENV\" = inherited" --control "printf broken > subject.txt" --risk high|}
        0;
      expect root {|environment "env MATHC_TEST_ENV=inherited"|} 0;
      let text = Io.read_file (Filename.concat root "spec.json") in
      check "the specification carries the environment"
        (contains text {|"environment": "env MATHC_TEST_ENV=inherited"|});
      expect root "run" 0);
  print_endline "environment-verb-inherits: PASS"

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "the claim keeps its own environment" subject.txt owner|} 0;
      write root "subject.txt" "expected\n";
      expect root {|environment "env MATHC_TEST_ENV=wrong"|} 0;
      expect root
        {|add own "the claim keeps its own environment" subject.txt "the check reads the environment of the claim" fact --requirement "verifier:grep -q expected subject.txt && test \"\$MATHC_TEST_ENV\" = own" --control "printf broken > subject.txt" --risk high --environment "env MATHC_TEST_ENV=own"|}
        0;
      expect root "run" 0);
  print_endline "environment-verb-own-wins: PASS"

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root "environment" 2;
      expect root {|environment ""|} 2;
      expect root "environment \"env X\nY\"" 2;
      expect root {|environment "env MATHC_TEST_ENV=first"|} 0;
      expect root {|environment "env MATHC_TEST_ENV=second"|} 2;
      expect root {|environment "env MATHC_TEST_ENV=second" --reason "the toolchain moved"|} 0);
  print_endline "environment-verb-refusals: PASS"

(* A check that calls a tool the check environment does not carry answers
   not-run, and the map names the declaration instead of a bare "could not
   start" - the diagnosis the yeah agent had to dig out by hand. The
   high-risk claim closes through its own arm, the medium one through the
   reason's own words. *)
let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "a missing tool is named where it hides" subject.txt owner|} 0;
      write root "subject.txt" "expected\n";
      expect root
        {|add ghost "the check calls a tool the check environment carries" subject.txt "the tool the check calls is missing" fact --requirement "verifier:mathc-no-such-tool-xyz subject.txt" --control "printf broken > subject.txt" --risk high|}
        0;
      expect root "run" 3;
      let next = run root "next" in
      check "next closes the high-risk claim" (contains next.stdout "close the high-risk claim ghost");
      check "next names the environment declaration"
        (contains next.stdout "declare the environment the check needs (mathc environment ENV)"));
  print_endline "environment-verb-not-run-high: PASS"

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root {|goal "a missing tool is named where it hides" subject.txt owner|} 0;
      write root "subject.txt" "expected\n";
      expect root
        {|add ghost-medium "the check calls a tool the check environment carries" subject.txt "the tool the check calls is missing" fact --requirement "verifier:mathc-no-such-tool-xyz subject.txt" --control "printf broken > subject.txt"|}
        0;
      expect root "run" 3;
      let next = run root "next" in
      check "next names the not-run" (contains next.stdout "could not start");
      check "next names the environment declaration"
        (contains next.stdout "declare the environment the check needs (mathc environment ENV)"));
  print_endline "environment-verb-not-run-medium: PASS"
