open Domain

(* The moment an observation is made. *)
let now () = int_of_float (Unix.time ())

(* The time a check is allowed to take. The protocol and the price arm of the
   measurer run the same check, so they share one limit: a check that the
   protocol lets finish must not be cut short by the measurer, or the measured
   price is not the price of the work. The heaviest honest check of the home
   project is the cold portable build: the static toolchain is not in any
   public binary cache, and the check pays for it once, about half an hour
   under the contention of the battery. A limit that cut that check short
   would turn an honest price into an infrastructure error, so the limit
   holds the heavy case, and a run that needs a second attempt resumes from
   the derivations the first one already built. *)
let verifier_timeout = 1800.0

(* The time a negative control is allowed to take. *)
let control_timeout = 300.0

(* The time the whole protocol run of a specification may take: for every claim
   it runs the check, the control and the check once more, and no check may
   outlast its own limit. The measurer uses this as its limit, so it never cuts
   a legitimate run short and reports a limit as if it were a measurement. *)
let protocol_timeout claims =
  60.0 +. float_of_int claims *. (2.0 *. verifier_timeout +. control_timeout)

(* A declared environment is a prefix for the whole command: the command runs as
   <environment> sh -c <command>, so every part of it is inside the
   environment and not only its first word. Without a declared environment the
   command runs exactly as it is declared. *)
let command_in_environment environment command =
  match environment with
  | None -> command
  | Some prefix -> prefix ^ " sh -c " ^ Filename.quote command

let evidence_for ?files root (claim : claim) requirement command outcome control_reach =
  let binding =
    Artifact.composite
      (Git.digest_of_scope ?files root ~scope:claim.scope)
      (match claim.artifact with None -> None | Some artifact -> Some artifact.digest)
  in
  { claim_id = claim.id; requirement;
    candidate_tree = Option.value ~default:"unborn" (Git.head_commit root);
    materials_digest = Option.value ~default:"absent" binding;
    definition_digest = Subject.definition_digest claim;
    verifier_digest = Subject.verifier_digest claim;
    environment = Evaluation.environment root;
    tool = Evaluation.tool ();
    producer = { class_ = "mathc"; identity = Sys.executable_name; run = Some command };
    independence = Fresh_context; outcome; issued_at = now (); valid_until = None;
    evidence_ref = None; control_reach }

(* The price of the run, in words: what the machine spent and where. The
   slowest claims come first, because that is what a consumer has to see to
   know which check to look at. *)
let cost_words ~at_a_time (durations : Run_log.priced_claim list) =
  let total =
    List.fold_left (fun sum (priced : Run_log.priced_claim) -> sum +. priced.cost.value) 0.0 durations
  in
  let sorted =
    List.sort (fun (a : Run_log.priced_claim) (b : Run_log.priced_claim) -> compare b.cost.value a.cost.value) durations
  in
  let shown = List.take 10 sorted in
  let header =
    Printf.sprintf "machine time: %.1f s in %d claim(s), %d at a time; the slowest first:"
      total (List.length durations) at_a_time
  in
  let lines =
    List.map (fun (priced : Run_log.priced_claim) ->
        Printf.sprintf "  %.1f s  %s" priced.cost.value priced.claim_id) shown
  in
  let rest =
    match List.length sorted - List.length shown with
    | 0 -> []
    | count -> [ Printf.sprintf "  (%d more claim(s) not shown)" count ]
  in
  String.concat "\n" (header :: lines @ rest)

let report_failure label (result : Process.result) =
  if result.code <> 0 || result.truncated then (
    Printf.eprintf "mathc: %s exited %d%s\n%s%s" label result.code
      (if result.truncated then " (output truncated)" else "") result.stdout result.stderr;
    if result.stdout = "" && result.stderr = "" then prerr_newline ())

(* The result of a check that was stopped: no observation, no reach. The
   constructor is named with its type, because the domain has a state of the
   same name and the reader of the code must not guess. *)
let interrupted_result : Domain.outcome * string option = (Inconclusive, None)

(* An observation enters the journal the moment it is made, so an interrupted
   run keeps everything it has already proven. The journal stays append-only
   and the last observation of a claim and requirement is the one that counts.

   A check that was stopped is not an observation: the claim keeps the
   observation it had, and the run says that it was stopped. *)
let rec execute_leaf ?files ?(quiet = false) ~environment ~cancel root claim emit requirement : Domain.outcome =
  match requirement with
  | Review { authority; _ } ->
      if not quiet then Printf.printf "%s: review by %s is not the method's to do\n" claim.id authority;
      Inconclusive
	  | Verifier command -> (
      let scope_digest = Git.digest_of_scope ?files root ~scope:claim.scope in
	      match
	        match scope_digest with
        | None -> None
        | Some scope -> (
            match claim.artifact with
            | None -> Some scope
            | Some artifact -> (
                match Artifact.validate artifact with
                | Error _ -> None
                | Ok () ->
                    match Artifact.composite (Some scope) (Some artifact.digest) with
                    | Some subject -> Some subject
                    | None -> None))
      with
      | None ->
          if not quiet then Printf.printf "%s: the subject is not whole or does not exist\n" claim.id;
          (* The check could not start, and the record of that is written. The
             old observation cannot stand for a subject that is not there any
             more: a map that keeps it would be green for a claim nobody can
             check. *)
          let evidence = evidence_for ?files root claim requirement command Not_run None in
          emit evidence;
          Inconclusive
      | Some subject ->
          (* The claim runs in its own copy of the tree. The copy is the tree
             as it was: the content that the evidence binds to, with none of
             the traces a check of another claim leaves behind. One claim per
             copy is also what lets the claims of one run go at the same time
             (the decision of 2026-11-28): two claims cannot share one tree,
             because the checks write into _build, into node_modules and into
             the site. The copy has a home of its own: a build that writes
             into the user's cache is the copy's own work, not the user's. *)
          (* `None` is a check that was stopped: it is not an observation, and
             the claim keeps the observation it had. *)
          let observed : (Domain.outcome * string option) option =
            match Isolated_run.with_copy ~scope:claim.scope ~scope_subject:scope_digest ~subject:(Some subject) ~artifact:claim.artifact root (fun ~env copy ->
                (* Every process of the claim runs inside the copy under its
                   own home. The names the tree declares through an
                   environment prefix still travel: only the home and the XDG
                   paths are the copy's own. *)
                let run_in_copy ~timeout command' =
                  Process.run ~timeout ~cancel ~env ~root:copy
                    (command_in_environment environment command')
                in
                (* The live check runs in the copy before anything is
                   mutated: the subject is observed as it was, and the same
                   run proves that the copy can run the check at all. *)
                let live_result = run_in_copy ~timeout:verifier_timeout command in
                if live_result.interrupted then None
                else (
                  report_failure command live_result;
                  if live_result.truncated then Some (Domain.Infrastructure_error, None)
                  else if live_result.code = 0 then (
                    match claim.control with
                    | None ->
                        (* A check without a control is never confirmed: the
                           machine proof is not available. *)
                        Some (Domain.Pass, None)
                    | Some control ->
                        (* The control phase runs in the same copy. The live
                           check above already ran on the unmodified subject,
                           so the old unmodified-copy run is not repeated:
                           the work of a claim is the live check, the
                           mutation and the check once more. *)
                        let artifact_road = List.assoc_opt "MATHC_ARTIFACT" env in
                        let artifact_digest =
                          match artifact_road with
                          | Some road -> ( match Artifact.digest_of_path road with Ok digest -> Some digest | Error _ -> None)
                          | None -> None
                        in
                        let before = Artifact.composite (Git.digest_of_scope copy ~scope:claim.scope) artifact_digest in
                        let mutation = run_in_copy ~timeout:control_timeout control in
                        if mutation.interrupted then None
                        else (
                          report_failure ("negative control: " ^ control) mutation;
                          let after =
                            let artifact_digest =
                              match artifact_road with
                              | Some road -> ( match Artifact.digest_of_path road with Ok digest -> Some digest | Error _ -> None)
                              | None -> None
                            in
                            Artifact.composite (Git.digest_of_scope copy ~scope:claim.scope) artifact_digest
                          in
                          let reach = if before = after then "nothing" else "subject" in
                          let check = run_in_copy ~timeout:verifier_timeout command in
                          if check.interrupted then None
                          else (
                            report_failure ("verifier after negative control: " ^ command) check;
                            if reach = "subject" && check.code = 1 then Some (Domain.Pass, Some reach)
                            else Some ((Domain.Inconclusive : Domain.outcome), Some reach))))
                  else
                    (* The check failed on the unchanged copy. §7 asks the
                       original subject for the cause: the failure is the
                       subject's own only when the subject fails where it
                       stands. A check that passes in the tree and fails in
                       the copy names a copy that cannot execute the check -
                       dependencies a copy does not carry, an environment it
                       did not prepare - and that is `copy-failed`: an
                       inconclusive, never a refutation and never a proof.
                       The original answers once, on the failure path only,
                       in its own environment: the green path stays at three
                       checks. *)
                    match live_result.outcome with
                    | Domain.Fail ->
                        let root_env =
                          match claim.artifact with
                          | Some artifact -> [ ("MATHC_ARTIFACT", artifact.path) ]
                          | None -> []
                        in
                        let original =
                          Process.run ~timeout:verifier_timeout ~cancel ~env:root_env ~root
                            (command_in_environment environment command)
                        in
                        if original.interrupted then None
                        else (
                          report_failure ("verifier in the original tree: " ^ command) original;
                          if not original.truncated && original.code = 0 then
                            Some (Domain.Inconclusive, Some "copy-failed")
                          else Some (Domain.Fail, None))
                    | (Domain.Pass | Domain.Inconclusive | Domain.Infrastructure_error | Domain.Not_run) as outcome ->
                        Some (outcome, None)))
                with
                | Error error ->
                    Printf.eprintf "mathc: the copy of the tree failed: %s\n" error;
                    Some (Domain.Infrastructure_error, None)
                | Ok result -> result
          in
          match observed with
          | None ->
              if not quiet then Printf.printf "%s: the check was stopped\n" claim.id;
              Domain.Inconclusive
          | Some (outcome, reach) ->
              (* The evidence binds to the content of the tree. Nothing runs
                 in the tree itself any more - every check of every claim
                 runs in a copy - so the digests of the tree are the digests
                 the copy carried through the check, and the record stands
                 for the subject the observation was made against. *)
              let evidence = evidence_for ?files root claim requirement command outcome reach in
              emit evidence;
  if not quiet then (
    Printf.printf "%s: %s\n" claim.id (outcome_to_string outcome);
    if outcome = Domain.Pass && reach = Some "subject" then
      Printf.printf "%s: negative control proven (subject changed; verifier failed)\n" claim.id
    else if reach = Some "copy-failed" then
      Printf.printf "%s: the copy cannot run the check (copy-failed); declare the environment the check needs (mathc help add)\n" claim.id
    else if outcome = Domain.Not_run then
      Printf.printf
        "%s: the check was not run - the tool it calls is missing where the check runs; declare the environment the check needs (mathc help environment)\n"
        claim.id);
              outcome)
  | All requirements | Any requirements ->
      (* The order of the work and the point at which the run stops belong to
         the method, not to this arm: the price arm of the measurer shares
         them, so the two arms cannot disagree about the work the protocol
         does. *)
      Requirements.run ~leaf:(execute_leaf ?files ~quiet ~environment ~cancel root claim emit) requirement

(* The requirements of a claim ask for work in an order, and the protocol stops
   at a certain point: the alternatives of a claim stop at the first confirmed
   one, the conjunction stops at the first rejected one and goes on after an
   inconclusive or a failed start, so that a later rejection is not lost. *)
let execute_requirement ?files ?(quiet = false) ~environment ~cancel root claim emit requirement : Domain.outcome =
  Requirements.run ~leaf:(execute_leaf ?files ~quiet ~environment ~cancel root claim emit) requirement
