open Domain

(* The artifact gate is at the door: the declared road names one regular file,
   its bytes answer the recorded digest, and every command that can mutate the
   subject names the copy-local road rather than an escape hatch. *)
let contains_road command =
  let suffix = "$MATHC_ARTIFACT" in
  let rec starts_at offset =
    offset + String.length suffix <= String.length command
    && (String.sub command offset (String.length suffix) = suffix
       || starts_at (offset + 1))
  in
  starts_at 0

let problem claim =
  match claim.artifact with
  | None -> None
  | Some artifact ->
      let used command = contains_road command in
      let checks = List.concat_map Subject.verifier_commands claim.requirements in
      if List.exists used checks && Option.exists used claim.control then None
      else
        Some
          (Printf.sprintf
             "the claim artifact %s is used only when its verifier and control both read $MATHC_ARTIFACT"
             artifact.path)

let of_road = function
  | "" -> Ok None
  | road -> (
      match Artifact.digest_of_path road with
      | Error error -> Error error
      | Ok digest -> Ok (Some { path = road; digest }))

let validate_claims claims =
  match List.find_map problem claims with
  | Some error -> Error error
  | None ->
      match
        List.find_map
          (fun artifact ->
            match Artifact.validate artifact with
            | Ok () -> None
            | Error error -> Some error)
          (List.filter_map (fun claim -> claim.artifact) claims)
      with
      | Some error -> Error error
      | None -> Ok ()

let bytes_of_claims claims =
  List.filter_map (fun claim -> claim.artifact) claims
  |> List.fold_left
       (fun largest artifact ->
         match Unix.stat artifact.path with
         | stat when Int64.of_int stat.Unix.st_size > largest -> Int64.of_int stat.Unix.st_size
         | _ -> largest
         | exception _ -> largest)
       0L
