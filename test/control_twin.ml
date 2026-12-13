open Domain
open Helpers

let expect = Helpers.expect
let work = "/tmp/mathc-control-twin-test"

let json_of_file root path =
  Yojson.Safe.from_string (Io.read_file (Filename.concat root path))

let latest_record root =
  let lines =
    String.split_on_char '\n'
      (Io.read_file (Filename.concat root ".math/v7/evidence.jsonl"))
    |> List.filter (fun line -> line <> "")
  in
  Yojson.Safe.from_string (List.nth lines (List.length lines - 1))

let () =
  (try Io.remove_tree work with _ -> ());
  Io.mkdir_p work;
  ignore (Process.run ~root:work "git init -q");
  write work "subject.txt" "safe\nexpected\n";
  expect work "init" 0;
  expect work {|goal "the subject is safe" subject.txt owner|} 0;
  expect work
    {|add expected "the verifier catches the expected-marker class" subject.txt "expected marker is present" fact --requirement "verifier:grep -q expected subject.txt" --control "sed -i '/safe/d' subject.txt" --catches "expected marker appears" --control-twin "printf expected > subject.txt" --risk high|}
    0;
  expect work
    {|add safe "the verifier catches the safe-to-unexpectedly-changed class" subject.txt "safe is no longer present" fact --requirement "verifier:grep -q safe subject.txt" --control "sed -i '/safe/d' subject.txt" --catches "safe becomes unexpectedly changed" --control-twin "printf safe\nexpected > subject.txt" --risk high|}
    0;
  let run_result = run work "run" in
  Printf.eprintf "DEBUG work=%s code=%d\n" work run_result.code;
  if run_result.code <> 3 then (
    let map = run work "map --json" in
    print_string map.stdout;
    failwith "the overbroad twin must leave the map unknown");
  let map = run work "map --json" in
  check "one attributed claim holds and the overbroad twin is inconclusive"
    (contains map.stdout "\"id\": \"safe\""
    && contains map.stdout "\"state\": \"holds\""
    && contains map.stdout "\"id\": \"expected\""
    && contains map.stdout "\"state\": \"inconclusive\"");
  let record = latest_record work in
  check "the last evidence names twin reach"
    (field "twin_reach" record = Some (`String "neighbour"));
  Io.remove_tree work
