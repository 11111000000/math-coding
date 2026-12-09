open Domain

(* The lifecycle selects what the ordinary map asserts: active claims carry
   the gate and the budget, dormant claims stay in the full run, archived
   claims stay as history. The type lives with the claim; these are its
   filters and its codec words. *)

let active_claims (spec : spec) = List.filter (fun (claim : claim) -> claim.status = Active) spec.claims

let dormant_claims (spec : spec) = List.filter (fun (claim : claim) -> claim.status = Dormant) spec.claims

let archived_claims (spec : spec) = List.filter (fun (claim : claim) -> claim.status = Archived) spec.claims

let runnable_claims (spec : spec) = active_claims spec @ dormant_claims spec
