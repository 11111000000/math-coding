open Domain

type parsed = {
  spec : spec;
  evidence : evidence list;
}

val parse : string -> (parsed, string) result

val run : string -> string -> import:bool -> merge:bool -> int
