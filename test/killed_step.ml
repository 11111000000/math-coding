open Helpers

let () =
  let root = in_repo "." in
  let result = Process.run ~root "sh test/killed_step.sh" in
  check "a killed step leaves the claim unknown and not refuted" (result.code = 0);
  print_endline "killed-step: PASS"
