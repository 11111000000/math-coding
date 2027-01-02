# Math Coding attention desk

Math Coding attention desk turns a project's Math Coding specification into a focused queue for people working with coding agents. Its first screen says what only the owner can decide, what an agent can safely do now, and which risks the owner has already accepted.

The plugin is a view over Math Coding. It does not calculate a second verdict. Verdict and claim states always come from the project's `mathc` command, while claim definitions and evidence provide the context needed to understand them.

The plugin reads the project in the schema its own generation wrote it in: the current one, the previous release line, and the two generations before that, which did not number their files. The frame names the generation it read. What a generation does not carry stays unknown: a map without the digest of the program that wrote it is read as a map of an unknown observer, a record without an environment is read as a record of an unknown environment, and the words of a state the current method does not have are kept as that generation wrote them.

## What it shows

The workspace panel has three views, and its interface speaks English and Russian; the language follows the host until the human chooses another one in the settings.

- **Now** is the first screen: the queue of the human (the decisions that cannot be delegated), the manual steps a person can take, the standing obligations of the goal, the acceptance of the result, the work an agent can do by itself, and the risks a human already accepted. Above them the frame names the verdict, the counts, the goal with its owner, why the verdict is not a plain green, and the one next action of the map.
- **Shape** shows the project by its areas, the worst state of each first.
- **Catalog** holds the searchable claim list, the proof graph, the declared scope and coverage, and the evidence: observation outcomes with their provenance, kept separate from the current claim states.

A changed source, refutation, unmet human review, missing acceptance criterion, or an expired waiver that is still part of an unresolved claim requires a human decision. Outdated or unchecked claims, inconclusive observations, and uncovered paths are work an agent can investigate without changing the intended contract. A canonical `waived` state is shown as an already accepted risk, never as permission to hide a refutation. Identical work is grouped into one item.

Selecting a claim opens its falsifier, negative control, requirement tree, waiver information, linked observations, and an explicit decision boundary between machine checks and human authority.

The frame names the program that produced the map, and every evidence record names the program that produced it. A record carried over from the previous format names an unknown producer instead of an invented one. When the program reports that the observer changed, the claim card says so: the evidence still applies, but the build that produced it is not the build that reads it.

## Agent briefs

A card can copy a structured brief to the local clipboard for an agent. The brief carries the project goal, the canonical verdict, the coverage gap, the accepted risks and the canonical next action, and it separates the human decision from the agent's permitted investigation. It explicitly forbids weakening verifiers, impersonating a reviewer, or recording human decisions. It is not sent to a model provider and does not create an agent.

## The same console without Paseo

The console is written once and hosted twice. The plugin and the local browser page share the interface, the data contracts and the project operations; only the host surface differs. The local page runs a loopback-only server for one fixed project directory, keeps its settings outside the project, and applies the same read-only boundary and the same confirmation before running checks.

## Setup and permissions

The plugin needs Math Coding installed as `mathc` on the daemon machine. An absolute path to a different binary can be configured in the plugin settings. A program that reports a version names its line with the major of it, and the major is the number of the generation the program serves: for a project of the current generation the selected binary must report `mathc 8`, and a binary of another major is refused before it reads the project. A project of an earlier generation is read by the program of its own line, which may report no version at all and answers with a map instead.

The daemon reads the workspace's `spec.json` and the journal of the generation the project is written in, and executes `mathc` in the workspace. A generation the daemon does not know is refused with an explicit error instead of being read as a green one. It does not send project data to an external service.

A closed action says so. The panel names the switch that opens it and offers the way to the settings of the host, so a grey button is never a button without a reason.

Opening, refreshing, filtering, copying a brief, and navigating are read-only. **Run checks** is disabled by default and is the only action with side effects. After it is enabled in the plugin settings, the action still requires explicit confirmation, executes the verifier and negative-control commands declared by the project, and appends local evidence.

## Limits

Math Coding v5 does not yet contain claim-to-claim or ADR-to-ADR dependency data, so the plugin does not draw those relationships. File coverage is not presented as a percentage because the canonical map does not expose a total file count. A green verdict always remains visible separately from uncovered paths and human acceptance.
