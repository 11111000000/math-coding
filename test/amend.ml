open Helpers

let expect = Helpers.expect

(* A claim is edited with an owner and a reason, or it is not edited: a hand
   on spec.json moves the definition digest behind the evidence's back and
   leaves no decision behind. *)

let () =
  with_repo (fun root ->
      expect root "init" 0;
      expect root "goal \"the subject is expected\" subject.txt owner" 0;
      write root "subject.txt" "expected\n";
      expect root
        {|add sample "the subject is expected" subject.txt "not expected" fact --requirement "verifier:grep -q expected subject.txt" --risk low|}
        0;
      expect root "run" 3;
      (* no owner, no reason, no amendment *)
      expect root {|amend sample --text "the subject reads as expected"|} 2;
      expect root {|amend sample --text "the subject reads as expected" --by owner|} 2;
      expect root {|amend absent --text "nothing" --by owner --reason why|} 2;
      (* no named change *)
      expect root {|amend sample --by owner --reason why|} 2;
      (* the values the claim already has *)
      expect root {|amend sample --text "the subject is expected" --by owner --reason why|} 2;
      (* a bad risk *)
      expect root {|amend sample --risk urgent --by owner --reason why|} 2;
      (* a bad semantic risk *)
      expect root
        (Printf.sprintf {|amend sample --risks "bad%slabel" --by owner --reason why|} "\n")
        2;
      (* the amendment itself *)
      expect root {|amend sample --risks false-success,evidence --by owner --reason "the claim now names its industry risk"|} 0;
      expect root {|amend sample --text "the subject reads as expected" --by owner --reason "the wording of the claim was vague"|} 0;
      let spec = Io.read_file (Filename.concat root "spec.json") in
      check "the text of the claim is the amended text"
        (contains spec "the subject reads as expected");
      check "the semantic risks of the claim are amended"
        (contains spec "\"false-success\"" && contains spec "\"evidence\"");
      (* the definition moved, so the evidence is stale *)
      check "the evidence of the amended claim is stale"
        (contains (run root "map").stdout "outdated");
      (* the same values again are not an amendment *)
      expect root {|amend sample --text "the subject reads as expected" --by owner --reason why|} 2;
      (* an archived claim is not amended *)
      expect root {|archive sample --by owner --reason "accepted"|} 0;
      expect root {|amend sample --text "no" --by owner --reason why|} 2;
      print_endline "amend-basics: PASS");
  print_endline "amend: PASS"
