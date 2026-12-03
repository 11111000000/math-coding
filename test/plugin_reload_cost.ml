open Helpers

(* The price of the reload of the panel is a bound of the project, and the
   check that reads the graph of the panel must refuse a graph that outgrows
   the budget. The check lives in the tree and is read here with a graph of
   its own: a check that cannot fail is not a check. *)

let prepared_packages () =
  let path = Filename.concat (in_repo "") "plugin/math-coding-console/node_modules" in
  if Sys.file_exists path then Some path else None

(* The packages of the panel carry the measuring instrument. A copy of the
   tree carries no packages, and the copy takes them from the tree of the
   project when the tree has them: the network stays outside the copy. *)
let price_of ?(prepared = true) root =
  let prefix =
    match prepared_packages () with
    | Some path when prepared -> "MATHC_CONSOLE_PLUGIN_DEPS=" ^ Filename.quote path ^ " "
    | _ -> ""
  in
  Process.run ~timeout:900.0 ~root (prefix ^ "sh test/plugin_reload_cost.sh")

let append root path text =
  let channel =
    open_out_gen [ Open_wronly; Open_append; Open_creat ] 0o644 (Filename.concat root path)
  in
  Fun.protect ~finally:(fun () -> close_out channel) (fun () -> output_string channel text)

(* A graph that outgrows the budget is a graph with more edges. Sixty imports
   of one module are sixty edges: the graph grows the way a graph grows when
   the panel is extended, one import at a time. *)
let flood =
  String.concat "\n"
    (List.init 60 (fun index ->
         Printf.sprintf "import * as flood%d from \"../shared/domain\";" index))
  ^ "\n"

let () =
  (match Isolated_run.with_copy (in_repo "") (fun ~env:_ root ->
      (* The graph of the panel as it is: the price is within the budget. *)
      let accepted = price_of root in
      check "the graph of the panel is within the budget" (accepted.code = 0);
      (* A graph that outgrows the budget is refused. *)
      write root "plugin/math-coding-console/client/edge-flood.ts" flood;
      append root "plugin/math-coding-console/index.client.tsx" "import \"./client/edge-flood\";\n";
      let refused = price_of root in
      check "a graph that outgrows the budget is refused" (refused.code = 1);
      (* A panel without the packages cannot be measured, and the check says
         so instead of calling the price zero. *)
      Io.remove_tree (Filename.concat root "plugin/math-coding-console/node_modules");
      Sys.remove (Filename.concat root "plugin/math-coding-console/package-lock.json");
      let nothing = price_of ~prepared:false root in
      check "a panel without the packages is not measured" (nothing.code = 3))
    with
    | Ok () -> ()
    | Error error -> failwith error);
  print_endline "plugin-reload-cost: PASS"
