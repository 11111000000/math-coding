open Helpers

let () =
  let root = in_repo "." in
  let result = Process.run ~root "sh test/agent_failure_kit.sh" in
  check "the agent failure kit covers the declared industry classes"
    (result.code = 0);
  print_endline "agent-failure-kit: PASS"
