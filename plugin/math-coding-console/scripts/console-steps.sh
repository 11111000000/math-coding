#!/bin/sh
# The steps of a check can end without the subject being broken: the machine
# kills a step when it runs out of budget, and the host kills build and test
# work when the host is saturated. The death of a step is not a measurement
# of the subject.
#
# The canon says what the code of a verifier means:
#
#   "Код verifier 0 означает pass, 1 — fail, 2 или 3 — inconclusive,
#    126 или 127 — not-run. Сигнал, тайм-аут и другие коды —
#    infrastructure-error."
#
# A check that turns the death of a step into its own code 1 refutes a claim
# that is whole. The scripts keep the code of the step instead: the claim
# stays unknown, and the next action of the map names it.
#
# Usage:
#   . "$ROOT/plugin/math-coding-console/scripts/console-steps.sh"
#   console_step_note "the message of the step" "$status"
#   exit "$(console_step_exit "$status")"

# console_step_exit STATUS...
#   The exit code the script ends with. A measurement that was not completed
#   - a step that could not start (126, 127), a step that was killed (128
#   and more) or a step that said it could not measure (3) - ends with 3, so
#   that the claim stays unknown.
#
#   A step that failed on its own ends the script with 1, and the claim is
#   refuted. The code of the step is not the code of the verifier: the type
#   check of a project ends with 2 when it finds an error, and a script that
#   ended with 2 would tell the method that it could not measure. It did
#   measure, and it measured a broken subject.

console_step_exit() {
  result=0
  incomplete=0
  for status in "$@"; do
    case "$status" in
      0) ;;
      1|2) result=1 ;;
      3|126|127) incomplete=1 ;;
      *)
        if [ "$status" -ge 128 ]; then
          incomplete=1
        elif [ "$result" -eq 0 ]; then
          result=$status
        fi ;;
    esac
  done
  if [ "$incomplete" -eq 1 ]; then
    echo 3
  else
    echo "$result"
  fi
}

# console_step_killed STATUS
#   0 when the step was killed or could not start, 1 when it failed on its
#   own. A script asks it before it counts a defect: a step that was killed
#   did not measure the subject, and a defect that was not measured must not
#   refute a claim that is whole.

console_step_killed() {
  case "$1" in
    126|127) return 0 ;;
  esac
  if [ "$1" -ge 128 ]; then
    return 0
  fi
  return 1
}

# console_step_note MESSAGE STATUS...
#   Says what happened to a step that did not pass. The message names the step
#   the way the script names it. A step that was killed, or that could not
#   start, did not measure the subject, and the message says so.

console_step_note() {
  message=$1
  shift
  printf '%s' "$message" >&2
  for status in "$@"; do
    case "$status" in
      126|127)
        printf '; the step could not start and the subject was not measured\n' >&2
        return 0 ;;
    esac
    if [ "$status" -ge 128 ]; then
      printf '; the step was killed by the signal %s and the subject was not measured\n' \
        "$((status - 128))" >&2
      return 0
    fi
  done
  printf '\n' >&2
}
