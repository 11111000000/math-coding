open Helpers

let () =
  let root = in_repo "." in
  let result = Process.run ~root "sh test/pr_gate.sh" in
  check "the PR evidence gate and guards behave as declared"
    (result.code = 0);
  print_endline "pr-gate: PASS"
